#import "../template.typ": *
#import "../components.typ": *
#import "../diagrams.typ": *

= Performa dan Biaya <bab-23>

Pada September 2025, tim keuangan mengirim pesan singkat ke Dimas. Sejak Juli, Tanya Lumbung dipasang di halaman bantuan aplikasi seluler, dan volumenya naik ke sekitar 40.000 pertanyaan per hari. Tagihan penyedia LLM bulan Agustus untuk semua fitur AI, termasuk ringkasan ulasan, mencapai sekitar Rp370 juta. Setelah kejadian bulan Mei di #bab(18), Lumbung sudah menaikkan anggaran seluruh fitur AI menjadi Rp150 juta per bulan, tetapi tagihan Agustus tetap lebih dari dua kali lipatnya. Kali ini model _gateway_ sudah mencatat biaya per fitur, sehingga penyebabnya cepat terlihat: Tanya Lumbung sendiri menghabiskan sekitar Rp335 juta, atau 90% tagihan itu.

Seminggu kemudian muncul masalah kedua. Saat promo Panen Raya dibuka pukul 20.00, Sari melihat banyak pelanggan menutup jendela obrolan sebelum jawaban muncul. Dasbor menunjukkan p95 waktu token pertama naik dari 1,5 detik, tepat di batas target, menjadi 2,8 detik.

Kedua masalah ini berakar di desain yang sama. Tanya Lumbung mengirim setiap pertanyaan, dari sapaan "halo" sampai keluhan rumit tentang pengembalian dana, ke model paling besar dengan _prompt_ sekitar 4.500 token. Tidak ada yang disimpan untuk dipakai ulang, dan tidak ada yang dipilah. Desain ini wajar untuk prototipe. Untuk 40.000 pertanyaan per hari, desain ini terlalu mahal dan terlalu lambat.

Setelah bab ini, Anda akan bisa memecah latensi aplikasi LLM menjadi bagian yang bisa diukur dan menghitung biaya per permintaan. Anda juga akan bisa memilih teknik _caching_ yang tepat, merancang _router_ model, dan memasang kuota supaya biaya tidak lepas kendali.

== Ke mana perginya waktu

Langkah pertama Dimas adalah mengukur, bukan menebak. Ia menambahkan _span_ di setiap tahap permintaan, memakai _tracing_ dari #bab(15), lalu mengelompokkan hasilnya. Ternyata waktu tunggu pelanggan terbagi ke lima tahap yang sifatnya sangat berbeda.

Tahap pertama dan kedua terjadi di dalam Lumbung. Model kecil menulis ulang pertanyaan menjadi kueri mandiri, lalu _retriever_ mencari potongan dokumen (#bab(19)). Tahap ketiga adalah jaringan ke penyedia model, termasuk TLS dan perjalanan bolak-balik antarbenua. Tahap keempat adalah antrean di sisi penyedia. Saat penyedia sedang ramai, permintaan Anda menunggu giliran sebelum diproses.

Tahap kelima adalah kerja model itu sendiri, yang terdiri atas dua bagian. Bagian pertama disebut _prefill_: model membaca seluruh _prompt_ sekaligus. Makin panjang _prompt_, makin lama _prefill_. Bagian kedua disebut _decode_: model menghasilkan jawaban satu token demi satu token. Kecepatan _decode_ diukur dalam token per detik.

Yang dirasakan pelanggan sebagai "menunggu" adalah waktu token pertama (_time to first token_, TTFT). Waktu ini mencakup semua tahap sampai _prefill_ selesai. @gbr-23-latensi menunjukkan pembagiannya untuk tiga kondisi.

#gambar(
  grafik(
    width: 10.5cm, height: 4.4cm,
    xlabel: [Detik sampai token pertama (p95)],
    xlim: (0, 4.4),
    ylim: (-0.6, 2.6),
    yaxis: (ticks: ((0, [Setelah perbaikan]), (1, [Panen Raya 2025]), (2, [Agustus 2025])), subticks: none),
    legend: (position: right + horizon),
    lq.hbar((0.45, 0.70, 0.18), (2, 1, 0), base: 0, width: 0.55, label: [Tulis ulang kueri]),
    lq.hbar((0.61, 0.92, 0.34), (2, 1, 0), base: (0.45, 0.70, 0.18), width: 0.55, label: [_Retrieval_ + _rerank_]),
    lq.hbar((0.69, 1.01, 0.42), (2, 1, 0), base: (0.61, 0.92, 0.34), width: 0.55, label: [Jaringan]),
    lq.hbar((0.84, 2.11, 0.72), (2, 1, 0), base: (0.69, 1.01, 0.42), width: 0.55, label: [Antrean penyedia]),
    lq.hbar((1.49, 2.81, 1.00), (2, 1, 0), base: (0.84, 2.11, 0.72), width: 0.55, label: [_Prefill_]),
    lq.vlines(1.5, stroke: (paint: warna.tinta, dash: "dashed", thickness: 0.8pt)),
    lq.place(1.53, 2.45, align: left)[target 1,5 detik],
  ),
  [Anatomi waktu token pertama Tanya Lumbung. Saat Panen Raya, antrean di penyedia menjadi bagian terbesar. Setelah perbaikan, penulisan ulang kueri dan _prefill_ menyusut paling banyak. #ilustratif],
  label: <gbr-23-latensi>,
)

Ada tiga hal yang langsung terlihat. Pertama, penulisan ulang kueri memakan hampir sepertiga waktu, padahal sebagian besar pertanyaan adalah pertanyaan pertama dalam percakapan yang tidak perlu ditulis ulang. Kedua, saat Panen Raya, antrean di penyedia melonjak dari 0,15 detik menjadi 1,1 detik. Lonjakan ini di luar kendali Lumbung, karena pada jam yang sama banyak pelanggan penyedia lain juga sedang ramai. Ketiga, _prefill_ sebanding dengan panjang _prompt_. Memangkas _prompt_ dari 4.500 token mempercepat jawaban sekaligus menghemat biaya.

Perhatikan juga apa yang tidak ada di grafik: waktu _decode_. Jawaban rata-rata 250 token. Dengan kecepatan 50 token per detik, jawaban lengkap baru selesai sekitar lima detik setelah token pertama. Waktu ini tidak terasa lama karena satu alasan: _streaming_.

=== Streaming dan rasa cepat

Dengan _streaming_, token dikirim ke layar begitu dihasilkan, misalnya lewat Server-Sent Events (#bab(18)). Pelanggan mulai membaca setelah token pertama, bukan setelah token terakhir. Orang dewasa membaca sekitar empat sampai lima kata per detik. Model menghasilkan jauh lebih cepat dari itu, sehingga pelanggan hampir tidak pernah "menyusul" model. Bagi pelanggan, waktu tunggu yang terasa hanyalah waktu token pertama.

Lumbung menambahkan dua trik kecil. Begitu _retriever_ selesai, antarmuka menampilkan status seperti "Mencari kebijakan pengembalian dana…". Antarmuka juga menampilkan judul dokumen sumber sebelum jawaban mulai mengalir. Keduanya tidak mempercepat apa pun, tetapi pelanggan tahu sistem sedang bekerja. Setelah perubahan ini, jumlah jendela obrolan yang ditutup sebelum jawaban muncul turun dari 9% menjadi 4%.

_Streaming_ juga punya harga. Pemeriksaan keluaran (#bab(22)) lebih sulit, karena teks sudah tampil sebelum jawaban selesai. Lumbung menahan teks per kalimat, memeriksanya, baru mengirimnya. Cara ini menambah sekitar 150 ms pada token pertama. _Streaming_ juga menyulitkan teknik _cascade_ yang dibahas nanti, karena jawaban pertama harus selesai dulu sebelum bisa dinilai.

== Menghitung biaya satu pertanyaan

Penyedia LLM menagih per token, dan harga token keluaran biasanya beberapa kali lipat harga token masukan. Model _gateway_ Lumbung (#bab(18)) mencatat jumlah token setiap panggilan, sehingga tim bisa menghitung biaya per panggilan. @tbl-23-harga berisi harga yang dipakai di bab ini, sama dengan harga ilustratif di #bab(18). Harga sebenarnya berubah setiap beberapa bulan, tetapi perbandingan antarmodelnya cenderung serupa.

#figure(
  table(
    columns: (1.1fr, 1fr, 1fr, 1.6fr),
    [Alias model], [Masukan per 1 juta token], [Keluaran per 1 juta token], [Dipakai untuk],
    [`lumbung-besar`], [Rp48.000], [Rp240.000], [Jawaban yang butuh penalaran],
    [`lumbung-sedang`], [Rp16.000], [Rp80.000], [Sebagian besar jawaban FAQ],
    [`lumbung-kecil`], [Rp2.400], [Rp9.600], [Klasifikasi, tulis ulang kueri, ringkasan],
  ),
  caption: [Harga ilustratif per alias model yang dipakai di bab ini.],
) <tbl-23-harga>

Dengan harga itu, @tbl-23-hitung menghitung biaya satu pertanyaan Tanya Lumbung versi Agustus 2025. Hitungannya sederhana: jumlah token dikali harga per token, untuk masukan dan keluaran secara terpisah.

#figure(
  table(
    columns: (2fr, 0.8fr, 1.1fr, 0.9fr),
    [Komponen], [Token], [Harga per 1 juta], [Biaya],
    [Tulis ulang kueri (`lumbung-kecil`), masukan], [1.200], [Rp2.400], [Rp2,9],
    [Tulis ulang kueri, keluaran], [30], [Rp9.600], [Rp0,3],
    [Jawaban (`lumbung-besar`), masukan], [4.500], [Rp48.000], [Rp216,0],
    [Jawaban, keluaran], [250], [Rp240.000], [Rp60,0],
    [*Total per pertanyaan*], [], [], [*Rp279,2*],
    [*Per bulan* (40.000 × 30 = 1,2 juta pertanyaan)], [], [], [*± Rp335 juta*],
  ),
  caption: [Biaya satu pertanyaan Tanya Lumbung sebelum perbaikan. Model _embedding_ dan _reranker_ berjalan di server sendiri dan tidak dihitung di sini.],
) <tbl-23-hitung>

Tabel ini membuat prioritas menjadi jelas. Lebih dari 77% biaya datang dari token masukan ke model besar. Menghemat token keluaran berguna, tetapi dampaknya lebih kecil. Penulisan ulang kueri, yang memakan sepertiga waktu, hanya memakan 1% biaya. Waktu dan biaya ternyata punya penyebab yang berbeda, sehingga perbaikannya juga berbeda.

Satu hal lagi: angka per pertanyaan menyembunyikan sebaran. Sebagian pertanyaan memicu dua atau tiga panggilan _tool_, dan setiap putaran mengirim ulang seluruh _prompt_. Pertanyaan seperti itu bisa berbiaya Rp800 atau lebih. Karena itu Lumbung melacak biaya per pertanyaan sebagai histogram, bukan hanya rata-rata, sama seperti latensi.

Ada juga biaya yang tidak muncul di tabel. Permintaan yang gagal di tengah jalan lalu dicoba ulang tetap ditagih untuk token yang sudah diproses. Evaluasi harian dengan LLM sebagai penilai (#bab(21)) memanggil `lumbung-penilai` ribuan kali. Lingkungan _staging_ dan eksperimen _prompt_ oleh engineer juga memakai akun yang sama. Di Lumbung, ketiganya pernah menyumbang sekitar 12% tagihan bulanan tanpa terlihat, karena semuanya memakai kunci yang sama dengan produksi. Sejak itu, setiap lingkungan memakai kunci API sendiri di model _gateway_, sehingga biayanya terpisah di laporan.

== Prompt caching

Dari 4.500 token di setiap _prompt_, sekitar 2.000 token selalu sama: instruksi sistem, definisi _tool_, dan beberapa contoh jawaban. Setiap pertanyaan membuat model membaca ulang 2.000 token itu dari awal, dan Lumbung membayarnya setiap kali.

_Prompt caching_ menghapus pemborosan ini di sisi penyedia. Saat memproses _prompt_, model menghasilkan perhitungan antara untuk setiap token (KV _cache_, #bab(24)). Penyedia bisa menyimpan hasil perhitungan untuk bagian awal _prompt_ selama beberapa menit. Jika permintaan berikutnya diawali token yang persis sama, bagian itu tidak perlu dihitung ulang. _Prefill_ menjadi lebih cepat, dan token dari _cache_ ditagih jauh lebih murah. Pada Anthropic, misalnya, token yang dibaca dari _cache_ ditagih sepersepuluh harga masukan biasa, sedangkan penulisan ke _cache_ ditagih 1,25 kali harga biasa.#footnote[Anthropic, "Prompt caching", dokumentasi Claude API, diakses Desember 2026. Tarif 1,25 kali berlaku untuk masa simpan lima menit; untuk masa simpan satu jam, penulisan ditagih dua kali harga biasa.]

Syarat utamanya ketat: awalan harus identik sampai ke tiap karakter. Satu spasi yang berbeda di awal _prompt_ membuat seluruh _cache_ tidak terpakai. Karena itu, urutan bagian _prompt_ menjadi keputusan desain. @gbr-23-susunan menunjukkan susunan yang dipakai Lumbung.

#gambar(
  arsitektur(
    spacing: (6mm, 1.6mm),
    svc((0, 0), [Instruksi sistem], ket: [900 token · tetap], width: 50mm),
    svc((0, 1), [Definisi _tool_ (urut nama)], ket: [700 token · tetap], width: 50mm),
    svc((0, 2), [Contoh jawaban], ket: [400 token · tetap], width: 50mm),
    kotak((0, 3), [Riwayat percakapan], ket: [± 450 token · per percakapan], width: 50mm),
    kotak((0, 4), [Potongan dokumen], ket: [± 2.000 token · per pertanyaan], width: 50mm),
    kotak((0, 5), [Pertanyaan + tanggal hari ini], ket: [± 50 token · per pertanyaan], width: 50mm),
    edge((1, -0.3), (1, 2.3), "|-|", stroke: 1pt + rgb("#16806f")),
    edge((1, 2.7), (1, 5.3), "|-|", stroke: 1pt + rgb("#b8661a")),
    node((1.9, 1), align(left, text(fill: rgb("#16806f"), weight: "semibold")[Awalan stabil\ dibaca dari _cache_\ (± 2.000 token)])),
    node((1.9, 4), align(left, text(fill: rgb("#b8661a"), weight: "semibold")[Selalu dihitung ulang\ (± 2.500 token)])),
  ),
  [Susunan _prompt_ Tanya Lumbung. Bagian yang tetap diletakkan paling depan supaya awalannya sama di setiap permintaan.],
  label: <gbr-23-susunan>,
)

Aturan yang Lumbung pakai sederhana:

- Yang tetap di depan, yang berubah di belakang. Tanggal, nama pelanggan, dan nomor permintaan tidak boleh muncul di bagian awal.
- Definisi _tool_ diurutkan berdasarkan nama. Jika urutannya mengikuti urutan pendaftaran di kode, dua pod bisa menghasilkan urutan berbeda, dan _cache_ tidak pernah kena.
- Setiap perubahan versi _prompt_ membuat isi _cache_ lama tidak terpakai. Lumbung merilis perubahan _prompt_ di luar jam sibuk dan menerima bahwa biaya beberapa menit pertama setelah rilis lebih tinggi.

Hasilnya, sekitar 85% token di bagian awal dibaca dari _cache_. Biaya masukan model besar turun sekitar 28%, dan _prefill_ menjadi lebih pendek. Inilah penyebab terbesar turunnya batang _prefill_ di @gbr-23-latensi.

#insiden(judul: [Satu baris tanggal yang mahal])[
  Pada November 2025, seorang engineer menambahkan baris `Waktu sekarang: 2025-11-14 09:12` di awal instruksi sistem. Tujuannya baik: model perlu tahu tanggal untuk menghitung batas pengembalian dana. Baris itu berubah setiap menit, sehingga awalan _prompt_ tidak pernah sama.

  Rasio token dari _cache_ turun dari 85% ke hampir nol. Biaya masukan naik 38% dalam seminggu. Tidak ada tes yang gagal, karena jawaban tetap benar. Masalah ini baru terlihat saat seseorang membaca laporan biaya mingguan.

  Perbaikannya: tanggal dipindah ke akhir _prompt_, tanpa jam. Dasbor biaya kini menampilkan rasio token dari _cache_ per fitur, dengan _alert_ jika angkanya turun di bawah 60% selama satu jam.
]

== Semantic cache

_Prompt caching_ tetap menghasilkan jawaban baru di setiap permintaan; yang dihemat hanya pemrosesan awalan. _Semantic cache_ melangkah lebih jauh. Ia menyimpan jawaban lengkap. Jika pertanyaan baru maknanya cukup dekat dengan pertanyaan yang sudah pernah dijawab, jawaban lama langsung dikembalikan tanpa memanggil LLM sama sekali.

Ukuran "cukup dekat" memakai _embedding_ yang sama seperti di RAG. _Cache_ mengubah pertanyaan menjadi vektor, lalu membandingkannya dengan vektor pertanyaan yang tersimpan memakai _cosine similarity_ (#bab(19)). Jika skor tertinggi melewati ambang, misalnya 0,95, jawaban yang tersimpan dipakai. @kode-23-semantik menunjukkan versi sederhananya.

#figure(
  ```python
  import time
  from dataclasses import dataclass, field

  import numpy as np

  Entri = tuple[np.ndarray, str, float]  # vektor, jawaban, waktu


  @dataclass
  class SemanticCache:
      embedder: EmbeddingClient
      ambang: float = 0.95
      umur: int = 6 * 3600  # detik
      _isi: dict[str, list[Entri]] = field(default_factory=dict)

      async def _satuan(self, teks: str) -> np.ndarray:
          [v] = await self.embedder.embed([teks])
          arr = np.asarray(v, dtype=np.float32)
          return arr / np.linalg.norm(arr)

      async def cari(self, pertanyaan: str) -> str | None:
          isi = [e for daftar in self._isi.values() for e in daftar]
          if not isi:
              return None
          q = await self._satuan(pertanyaan)
          skor = np.stack([v for v, _, _ in isi]) @ q  # cosine similarity
          i = int(np.argmax(skor))
          _, jawaban, dibuat = isi[i]
          if skor[i] < self.ambang or time.time() - dibuat > self.umur:
              return None
          return jawaban

      async def simpan(
          self, kategori: str, pertanyaan: str, jawaban: str
      ) -> None:
          v = await self._satuan(pertanyaan)
          entri = (v, jawaban, time.time())
          self._isi.setdefault(kategori, []).append(entri)

      def kosongkan(self, kategori: str) -> None:
          self._isi.pop(kategori, None)  # dipicu event DokumenDiperbarui
  ```,
  caption: [_Semantic cache_ di memori, dipisah per kategori. Di produksi, Lumbung menyimpan vektornya di Redis supaya bisa dipakai bersama oleh semua pod.],
) <kode-23-semantik>

Keuntungannya besar untuk pertanyaan yang berulang. Jawaban dari _cache_ keluar dalam sekitar 30 ms dan biayanya hampir nol. Pertanyaan seperti "berapa ongkir ke Bekasi?" atau "jam berapa batas pesan untuk dikirim hari ini?" ditanyakan ratusan kali per hari dengan kalimat yang sedikit berbeda.

Risikonya juga besar. Dua pertanyaan bisa mirip secara makna tetapi butuh jawaban berbeda. "Berapa lama batas _refund_ untuk sayur?" dan "Berapa lama batas _refund_ untuk beras?" hanya berbeda satu kata. Skor kemiripannya bisa di atas 0,95, padahal jawabannya berbeda: 3 hari untuk produk segar, 7 hari untuk produk kering. Model _embedding_ menangkap topik, bukan detail kecil yang menentukan jawaban.

Ambang adalah tombol pengatur antara hemat dan benar. @gbr-23-ambang menunjukkan hasil uji Lumbung pada 5.000 pertanyaan nyata yang sudah dilabeli. Grafik itu memperlihatkan berapa persen pertanyaan yang terjawab dari _cache_, dan berapa persen jawaban _cache_ yang ternyata salah.

#gambar(
  grafik(
    xlabel: [Ambang kemiripan],
    ylabel: [Persen],
    xlim: (0.795, 0.985),
    ylim: (0, 42),
    legend: (position: top + right),
    lq.plot((0.80, 0.85, 0.90, 0.93, 0.95, 0.97), (38, 30, 21, 15, 11, 6), mark: "o", label: [Pertanyaan yang terjawab dari _cache_]),
    lq.plot((0.80, 0.85, 0.90, 0.93, 0.95, 0.97), (21, 11, 4.5, 1.8, 0.6, 0.2), mark: "s", label: [Jawaban _cache_ yang salah]),
  ),
  [_Hit rate_ dan tingkat kesalahan _semantic cache_ pada berbagai ambang. Lumbung memilih 0,95: hanya 11% pertanyaan yang terbantu, tetapi kesalahannya di bawah 1%. #ilustratif],
  label: <gbr-23-ambang>,
)

Lumbung akhirnya memakai _semantic cache_ dengan tiga batasan. Pertama, hanya jawaban dari kategori yang ditandai aman, yaitu FAQ umum dan kebijakan, yang boleh disimpan. _Router_ di subbab berikutnya menentukan kategori itu saat jawaban pertama kali dibuat. Pencarian di _cache_ sendiri berjalan sebelum _router_, sehingga `cari()` memeriksa semua kategori sekaligus. Kedua, jawaban yang memakai _tool_ atau menyebut data pelanggan tidak pernah disimpan. Ketiga, _event_ `DokumenDiperbarui` dari #bab(19) mengosongkan _cache_ kategori yang terkait, sehingga perubahan kebijakan tidak tertahan oleh jawaban lama.

#insiden(judul: [Jawaban milik orang lain])[
  Pada uji coba pertama, _semantic cache_ menyimpan semua jawaban tanpa memilah kategori. Uji coba itu hanya berjalan untuk karyawan Lumbung. Pada hari kedua, seorang karyawan bertanya "pesanan saya kok belum sampai?" dan mendapat jawaban yang menyebut nomor pesanan dan kota tujuan milik karyawan lain. Pertanyaan keduanya hampir sama persis, sehingga skornya 0,98.

  Jawaban pertama dibuat dari hasil _tool_ `cek_status_pesanan`. Jawaban itu benar untuk penanya pertama, tetapi tidak boleh dilihat orang lain. Tim mengganti aturannya dari daftar larangan menjadi daftar izin: hanya kategori yang secara eksplisit ditandai aman yang boleh masuk _cache_. Mereka juga menambahkan tes otomatis yang memastikan jawaban dengan panggilan _tool_ tidak pernah tersimpan.
]

== Model routing dan cascade

Dimas lalu mengambil 2.000 pertanyaan acak dan meminta tim Sari menilai tingkat kesulitannya. Hasilnya terbagi tiga:

- 25% ringan: sapaan, ucapan terima kasih, dan cek status yang hanya butuh satu _tool_.
- 55% sedang: FAQ dan kebijakan yang jawabannya jelas tertulis di dokumen.
- 20% berat: keluhan dengan beberapa syarat, kasus pengecualian, dan pertanyaan yang menggabungkan beberapa kebijakan.

Mengirim semuanya ke model besar sama dengan meminta dokter spesialis menjawab telepon resepsionis.

_Model routing_ memilih model sesuai kesulitan pertanyaan. Sebuah _router_ menilai pertanyaan lebih dulu, lalu meneruskannya ke model yang cukup mampu dan paling murah. @gbr-23-router menunjukkan alur yang dipakai Lumbung.

#gambar(
  arsitektur(
    spacing: (10mm, 7mm),
    aktor((0, 0), [Pertanyaan]),
    keputusan((1, 0), [Ada di _semantic_\ _cache_?]),
    kotak((2, 0), [Jawaban _cache_], ket: [± 30 ms, hampir gratis]),
    llm((1, 1), [_Router_], ket: [`lumbung-kecil`, tulis ulang + kategori]),
    llm((0, 2), [`lumbung-kecil`], ket: [ringan · 25%]),
    llm((1, 2), [`lumbung-sedang`], ket: [sedang · 55%]),
    llm((2, 2), [`lumbung-besar`], ket: [berat · 20%]),
    edge((0, 0), (1, 0), "-|>"),
    edge((1, 0), (2, 0), "-|>", [ya]),
    edge((1, 0), (1, 1), "-|>", [tidak]),
    edge((1, 1), (0, 2), "-|>"),
    edge((1, 1), (1, 2), "-|>"),
    edge((1, 1), (2, 2), "-|>"),
  ),
  [_Router_ Tanya Lumbung. Satu panggilan ke model kecil sekaligus menulis ulang kueri dan menentukan kategori serta tingkat kesulitan.],
  label: <gbr-23-router>,
)

Ada satu trik yang membuat _router_ ini hampir gratis. Lumbung sudah memanggil model kecil untuk menulis ulang kueri. Panggilan yang sama kini juga diminta mengembalikan kategori dan tingkat kesulitan dalam format JSON. Tidak ada panggilan tambahan, hanya beberapa token keluaran lagi.

_Cascade_ adalah pendekatan lain. Sistem mengirim pertanyaan dulu ke model yang lebih murah, lalu memeriksa jawabannya. Jika pemeriksaan gagal, pertanyaan dikirim ulang ke model yang lebih mahal. Makalah FrugalGPT mempopulerkan ide ini. Penulisnya menunjukkan bahwa rangkaian model murah ke mahal bisa menyamai kualitas model termahal dengan biaya jauh lebih kecil.#footnote[Lingjiao Chen, Matei Zaharia, dan James Zou, "FrugalGPT: How to Use Large Language Models While Reducing Cost and Improving Performance", arXiv:2305.05176, 2023.] @kode-23-rute menunjukkan keduanya.

#figure(
  ```python
  from typing import Literal

  from pydantic import BaseModel, ValidationError

  Tingkat = Literal["ringan", "sedang", "berat"]
  MODEL: dict[Tingkat, str] = {
      "ringan": "lumbung-kecil",
      "sedang": "lumbung-sedang",
      "berat": "lumbung-besar",
  }


  class HasilRouter(BaseModel):
      kueri: str  # kueri mandiri hasil tulis ulang
      kategori: str
      tingkat: Tingkat


  async def rute(
      llm: LLMClient, riwayat: list[Message]
  ) -> tuple[HasilRouter | None, str]:
      resp = await llm.generate(
          [Message(role="system", content=INSTRUKSI_ROUTER), *riwayat],
          model="lumbung-kecil", max_tokens=80, temperature=0.0,
      )
      try:
          hasil = HasilRouter.model_validate_json(resp.text)
      except ValidationError:
          return None, "lumbung-besar"  # ragu? pakai model paling mampu
      return hasil, MODEL[hasil.tingkat]


  async def jawab_cascade(
      llm: LLMClient, pesan: list[Message]
  ) -> LLMResponse:
      pertama = await llm.generate(pesan, model="lumbung-sedang")
      if lolos_cek_murah(pertama.text):
          return pertama
      return await llm.generate(pesan, model="lumbung-besar")


  def lolos_cek_murah(jawaban: str) -> bool:
      # Tanpa LLM: ada nomor sumber dan model tidak menyerah.
      return "[" in jawaban and "tidak tahu" not in jawaban.lower()
  ```,
  caption: [_Router_ yang sekaligus menulis ulang kueri, dan _cascade_ dua tingkat dengan pemeriksaan murah.],
) <kode-23-rute>

Perhatikan cabang `except` di fungsi `rute`. Jika keluaran _router_ tidak valid, pertanyaan dikirim ke model besar. Kesalahan _router_ ke arah mahal hanya membuang uang. Kesalahan ke arah murah bisa memberi jawaban buruk kepada pelanggan. Pilih arah kegagalan yang aman dengan sadar.

Awasi juga _router_ setelah dirilis. Pembagian 25/55/20 bisa bergeser, misalnya saat ada promo baru yang syaratnya rumit. Lumbung memantau dua angka: proporsi tiap tingkat per hari, dan skor kualitas per tingkat dari sampel percakapan. Jika proporsi "ringan" tiba-tiba naik sepuluh poin, kemungkinan besar _router_-nya yang berubah perilaku, bukan pelanggannya. Setiap bulan, tim Sari melabeli ulang 300 pertanyaan untuk mengecek akurasi _router_ itu sendiri.

#tradeoff(judul: [Router atau cascade?])[
  _Router_ memutuskan sebelum menjawab, sehingga cocok dengan _streaming_: jawaban langsung mengalir dari model yang dipilih. Kelemahannya, _router_ bisa salah menilai kesulitan. _Cascade_ memutuskan setelah melihat jawaban, sehingga penilaiannya lebih akurat. Harganya, pertanyaan yang naik tingkat membayar dua kali dan menunggu dua kali, dan jawaban pertama tidak bisa di-_stream_ sebelum lolos pemeriksaan. Lumbung memakai _router_ untuk Tanya Lumbung, dan _cascade_ untuk pekerjaan latar belakang seperti ringkasan ulasan, yang tidak punya pengguna yang sedang menunggu.
]

Sebelum memilih, Dimas menghitung biaya bulanan beberapa strategi memakai harga di @tbl-23-harga. Ia mengukur kualitas setiap strategi dengan himpunan evaluasi dari #bab(21). @gbr-23-strategi merangkum hasilnya.

#gambar(
  grafik(
    width: 10cm, height: 4.6cm,
    xlabel: [Biaya per bulan (juta rupiah)],
    xlim: (0, 520),
    ylim: (-0.6, 4.6),
    yaxis: (ticks: ((0, [Router + _caching_]), (1, [Router tiga tingkat]), (2, [_Cascade_ sedang → besar]), (3, [Semua `lumbung-sedang`]), (4, [Semua `lumbung-besar`])), subticks: none),
    lq.hbar(
      (87, 135, 174, 114, 335), (0, 1, 2, 3, 4), width: 0.55,
      fill: (rgb("#2f6db3"), rgb("#2f6db3"), rgb("#c4705f"), rgb("#2f6db3"), rgb("#c4705f")),
    ),
    ..((87, 135, 174, 114, 335).zip((90, 90, 90, 84, 91)).enumerate().map(((i, (b, s))) => lq.place(b + 6, i, align: left + horizon)[Rp#b juta · skor #s%])),
  ),
  [Biaya bulanan dan skor kualitas beberapa strategi untuk 1,2 juta pertanyaan per bulan. Batang merah melewati anggaran Rp150 juta. "Router + _caching_" menggabungkan _router_, _prompt caching_, dan _semantic cache_. #ilustratif],
  label: <gbr-23-strategi>,
)

Memakai `lumbung-sedang` untuk semua pertanyaan terlihat menarik dari sisi biaya, tetapi skornya turun tujuh poin. Penurunan itu hampir seluruhnya terjadi di 20% pertanyaan berat, yaitu pertanyaan yang paling mungkin berakhir dengan keluhan. Kombinasi _router_ dan dua jenis _caching_ memberi skor hampir sama dengan model besar, dengan biaya sekitar seperempatnya.

== Batch dan paralelisasi

Tidak semua pekerjaan AI punya pengguna yang menunggu. Lumbung membuat ulang ringkasan ulasan produk setiap malam untuk sekitar 20.000 produk yang mendapat ulasan baru. Pelabelan kategori tiket yang sudah ditutup juga bisa menunggu beberapa jam. Untuk pekerjaan seperti ini, latensi per permintaan tidak penting. Yang penting adalah biaya total dan waktu selesai seluruh pekerjaan.

Beberapa penyedia besar menawarkan API _batch_ untuk keperluan ini. Anda mengirim ribuan permintaan sekaligus dalam satu berkas, lalu mengambil hasilnya beberapa jam kemudian, paling lama 24 jam. Sebagai imbalan menunggu, harganya dipotong, sering kali sampai separuh harga.#footnote[Anthropic, "Batch processing", dokumentasi Claude API, diakses Desember 2026.] Untuk ringkasan ulasan Lumbung, potongan ini menghemat sekitar Rp4 juta per bulan tanpa mengubah kualitas.

Jika API _batch_ tidak tersedia, atau hasilnya dibutuhkan dalam hitungan menit, pekerjaan bisa diparalelkan. Kuncinya adalah membatasi jumlah permintaan yang berjalan bersamaan. Tanpa batas, 20.000 permintaan dikirim serentak, penyedia membalas HTTP 429 (terlalu banyak permintaan), dan _retry_ memperparah keadaan (#bab(13)).

Batas di sisi klien saja belum cukup. Pekerjaan malam dan Tanya Lumbung memakai penyedia yang sama, dan penyedia membatasi jumlah token per menit untuk setiap akun. Jika pekerjaan malam berjalan terlalu agresif, jatah itu habis, dan pelanggan yang bertanya pukul 23.00 ikut kena HTTP 429. Model _gateway_ Lumbung memisahkan jatah keduanya: pekerjaan _batch_ hanya boleh memakai 30% dari batas akun. Ini pola Bulkhead dari #bab(13), diterapkan pada kuota token. Di sisi klien, @kode-23-paralel memakai `asyncio.Semaphore` untuk membatasi jumlah permintaan yang berjalan bersamaan.

#figure(
  ```python
  import asyncio

  BATAS_PARALEL = 16


  async def ringkas_semua(
      llm: LLMClient, produk: dict[str, list[str]]
  ) -> dict[str, str]:
      """produk: id produk -> ulasan baru sejak ringkasan terakhir."""
      rem = asyncio.Semaphore(BATAS_PARALEL)

      async def ringkas(pid: str, ulasan: list[str]) -> tuple[str, str]:
          teks = "\n".join(f"- {u}" for u in ulasan[:40])  # batasi masukan
          async with rem:
              resp = await llm.generate(
                  [Message(role="system", content=INSTRUKSI_RINGKASAN),
                   Message(role="user", content=teks)],
                  model="lumbung-kecil", max_tokens=150,
              )
          return pid, resp.text

      tugas = [ringkas(pid, u) for pid, u in produk.items()]
      hasil = await asyncio.gather(*tugas, return_exceptions=True)
      # yang gagal dicatat dan dicoba lagi pada putaran berikutnya
      return dict(h for h in hasil if not isinstance(h, BaseException))
  ```,
  caption: [Membuat ringkasan ulasan secara paralel dengan batas 16 permintaan bersamaan.],
) <kode-23-paralel>

== Anggaran token dan kuota

Teknik di subbab sebelumnya mengurangi harga per token. Cara yang lebih langsung adalah mengurangi jumlah token. Lumbung menetapkan anggaran untuk setiap bagian _prompt_, sama seperti anggaran latensi di #bab(2).

Riwayat percakapan adalah bagian yang paling mudah membengkak. Percakapan panjang tentang satu keluhan bisa mencapai 30 giliran. Seperti di #bab(18), Lumbung mengirim enam giliran terakhir apa adanya. Giliran yang lebih lama diringkas `lumbung-kecil` menjadi paling banyak 200 token. Ringkasan dibuat ulang setiap enam giliran, bukan setiap pertanyaan, supaya biayanya tidak ikut membengkak.

Potongan dokumen dibatasi lima, sesuai hasil pengukuran _recall_ di #bab(19). Menambah potongan ke sepuluh hanya menaikkan _recall_ tiga poin tetapi menambah 2.000 token. Konteks yang lebih panjang juga tidak selalu lebih baik untuk kualitas. Seperti dibahas di #bab(18), model cenderung lebih jarang memakai informasi yang terletak di tengah konteks panjang.#footnote[Nelson F. Liu dkk., "Lost in the Middle: How Language Models Use Long Contexts", _Transactions of the Association for Computational Linguistics_, 2024.]

Lumbung membatasi token keluaran dengan dua cara. Parameter `max_tokens` bernilai 600 sebagai pagar keras. Instruksi sistem meminta jawaban paling banyak 120 kata kecuali pelanggan meminta rincian. Pagar keras saja tidak cukup, karena jawaban yang terpotong di tengah kalimat lebih buruk daripada jawaban pendek yang utuh.

=== Biaya per fitur dan per pelanggan

Tagihan penyedia hanya menunjukkan total. Untuk mengambil keputusan, Lumbung perlu tahu biaya per fitur dan per pelanggan. Model _gateway_ mewajibkan setiap panggilan membawa dua label: nama fitur dan identitas pelanggan. Dari label itu, dasbor biaya bisa menjawab pertanyaan seperti "berapa biaya ringkasan ulasan bulan ini?" atau "pelanggan mana yang memakai Tanya Lumbung secara tidak wajar?".

Data per pelanggan juga menjadi dasar kuota. #bab(22) menceritakan malam Januari 2026, saat sebuah skrip memakai Tanya Lumbung sebagai LLM gratis, dan anggaran token harian yang dipasang sesudahnya. Lumbung kemudian mengganti satuan anggaran itu menjadi rupiah. Satu token `lumbung-besar` dua puluh kali lebih mahal daripada satu token `lumbung-kecil`, sehingga batas dalam token tidak mencerminkan biaya setelah ada _router_. @kode-23-kuota menunjukkan pencatatan biaya dan pemeriksaan kuota harian memakai Redis.

#figure(
  ```python
  from datetime import date

  from redis.asyncio import Redis

  HARGA = {  # rupiah per token (masukan, keluaran), ilustratif
      "lumbung-besar": (0.048, 0.24),
      "lumbung-sedang": (0.016, 0.08),
      "lumbung-kecil": (0.0024, 0.0096),
  }
  KUOTA_HARIAN_RP = 1_500.0  # per pelanggan, semua fitur AI


  class KuotaHabis(Exception):
      pass


  def biaya(resp: LLMResponse) -> float:
      masuk, keluar = HARGA[resp.model]
      return resp.input_tokens * masuk + resp.output_tokens * keluar


  async def periksa_kuota(redis: Redis, pelanggan_id: str) -> None:
      terpakai = await redis.get(f"kuota:{pelanggan_id}:{date.today()}")
      if terpakai is not None and float(terpakai) >= KUOTA_HARIAN_RP:
          raise KuotaHabis(pelanggan_id)


  async def catat(
      redis: Redis, pelanggan_id: str, fitur: str, resp: LLMResponse
  ) -> None:
      hari = date.today().isoformat()
      kunci, rp = f"kuota:{pelanggan_id}:{hari}", biaya(resp)
      async with redis.pipeline(transaction=True) as pipe:
          pipe.incrbyfloat(kunci, rp)
          pipe.expire(kunci, 2 * 24 * 3600)  # cukup untuk laporan kemarin
          pipe.hincrbyfloat(f"biaya-fitur:{hari}", fitur, rp)
          await pipe.execute()
  ```,
  caption: [Mencatat biaya setiap panggilan per pelanggan dan per fitur, lalu menolak permintaan jika kuota harian habis.],
) <kode-23-kuota>

Kuota Rp1.500 per hari setara sekitar lima pertanyaan berat atau puluhan pertanyaan ringan. Lumbung memilih angka ini dari data: 99,8% pelanggan tidak pernah memakai lebih dari Rp400 per hari. Pelanggan yang melewati kuota tidak ditolak mentah-mentah; Tanya Lumbung mengarahkan mereka ke formulir dukungan biasa. Jika banyak pelanggan menyentuh kuota pada hari yang sama, tim Sari menerima notifikasi. Kejadian seperti itu biasanya tanda ada masalah di tempat lain, misalnya pengiriman yang terlambat secara massal.

Ada satu celah yang sengaja diterima. Pemeriksaan dan pencatatan terjadi di dua langkah terpisah, sehingga beberapa permintaan bersamaan bisa sedikit melewati kuota. Untuk kuota biaya harian, selisih satu atau dua pertanyaan tidak masalah. Untuk kuota yang menyangkut uang pelanggan, misalnya saldo kredit berbayar, pemeriksaan dan pengurangan harus atomik.

#daftar-periksa(
  [Apakah waktu token pertama sudah dipecah per tahap (kueri ulang, _retrieval_, jaringan, antrean, _prefill_) di _trace_?],
  [Berapa biaya per permintaan, termasuk sebarannya (p50 dan p95), bukan hanya rata-rata?],
  [Apakah bagian _prompt_ yang tetap diletakkan di depan, dan adakah _alert_ jika rasio token dari _cache_ turun?],
  [Jawaban mana yang boleh masuk _semantic cache_? Apakah aturannya berupa daftar izin, dan apakah _cache_ dikosongkan saat dokumen berubah?],
  [Jika _router_ ragu atau gagal, ke model mana permintaan dikirim, dan apakah arah itu aman?],
  [Apakah pekerjaan latar belakang punya jatah kuota penyedia sendiri, terpisah dari fitur yang melayani pengguna?],
  [Apakah setiap panggilan LLM membawa label fitur dan pelanggan, dan adakah kuota per pelanggan?],
)

#latihan(
  [Hitung ulang @tbl-23-hitung untuk aplikasi Anda sendiri: perkirakan token masukan dan keluaran per permintaan, jumlah permintaan per hari, lalu biaya per bulan dengan harga di @tbl-23-harga. Bagian mana yang paling mahal?],
  [Ambil satu _prompt_ dari sistem Anda. Tandai bagian yang tetap dan bagian yang berubah. Susun ulang supaya awalan stabilnya sepanjang mungkin, lalu perkirakan penghematannya jika 85% awalan dibaca dari _cache_.],
  [Ubah @kode-23-semantik agar setiap kategori bisa punya ambang dan umur _cache_ sendiri. Kategori mana yang menurut Anda layak memakai ambang di bawah 0,95, dan mengapa?],
  [Tulis ADR singkat untuk memilih antara _router_ dan _cascade_ di sebuah fitur yang hasilnya dikirim lewat email, bukan ditampilkan langsung. Apakah jawabannya berbeda dengan Tanya Lumbung?],
  [@kode-23-kuota punya celah antara pemeriksaan dan pencatatan. Rancang versi atomik memakai skrip Lua atau transaksi `WATCH` di Redis, lalu jelaskan kapan kerumitan tambahan itu layak.],
)

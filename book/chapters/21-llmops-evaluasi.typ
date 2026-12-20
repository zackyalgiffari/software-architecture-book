#import "../template.typ": *
#import "../components.typ": *
#import "../diagrams.typ": *

// Diagram waterfall sederhana untuk satu trace.
// baris: (nama, mulai, selesai, warna, label durasi, mulai-stream atau none)
#let waterfall(baris, total: 3000, lebar: 78mm) = {
  set text(font: font-sans, size: 7.2pt)
  let skala = lebar / total
  let sumbu = box(width: lebar, height: 8pt, {
    for t in (0, 1000, 2000, 3000) {
      place(dx: t * skala - 6pt, text(fill: warna.abu)[#if t == 0 [0] else [#(t / 1000) s]])
    }
  })
  grid(
    columns: (40mm, lebar, 16mm),
    row-gutter: 3.5pt,
    column-gutter: 5pt,
    align: (right + horizon, left + horizon, left + horizon),
    [], sumbu, [],
    ..baris.map(((nama, mulai, selesai, isi, label, stream)) => (
      text(fill: warna.tinta)[#nama],
      box(width: lebar, height: 9pt, {
        place(dx: mulai * skala, box(
          width: (selesai - mulai) * skala, height: 9pt,
          fill: isi.fill, stroke: 0.6pt + isi.stroke, radius: 1pt,
        ))
        if stream != none {
          place(dx: stream * skala, box(
            width: (selesai - stream) * skala, height: 9pt,
            fill: isi.stroke.lighten(35%), radius: 1pt,
          ))
        }
      }),
      text(fill: warna.abu)[#label],
    )).flatten(),
  )
}

#let w(nama, mulai, selesai, isi, label, stream: none) = (nama, mulai, selesai, isi, label, stream)

= LLMOps dan Evaluasi <bab-21>

Pada Juli 2025, Sari meminta jawaban Tanya Lumbung dibuat lebih singkat. Pelanggan mengeluh jawabannya terlalu panjang untuk dibaca di ponsel. Dimas menambah satu kalimat di _prompt_ sistem: "Jawab paling banyak tiga kalimat." Semua tes lulus, karena tes memakai `LLMClient` palsu. Dimas merilis perubahan itu Jumat sore.

Senin pagi, tingkat eskalasi ke petugas naik dari 11% menjadi 16%. Setelah dua hari membaca percakapan, tim menemukan penyebabnya. Untuk menghemat kalimat, model berhenti menyebut syarat penting, misalnya bahwa batas pengembalian dana 3 hari hanya berlaku untuk produk segar. Model juga sering menghapus tawaran untuk menghubungkan ke petugas. Pelanggan yang bingung akhirnya meminta petugas sendiri.

Satu kalimat di _prompt_ menurunkan kualitas, dan tidak ada yang tahu sebelum pelanggan merasakannya. Masalahnya bukan pada Dimas. Masalahnya, Lumbung belum punya cara mengukur kualitas jawaban sebelum rilis.

Praktik untuk mengukur dan mengoperasikan komponen LLM sering disebut LLMOps. Setelah bab ini, Anda akan bisa menyusun himpunan evaluasi dari data nyata, memilih cara menilai jawaban, dan memakai LLM sebagai penilai dengan sadar akan biasnya. Anda juga akan bisa memasang gerbang evaluasi di CI, menelusuri satu permintaan dari ujung ke ujung, dan mengubah kegagalan di produksi menjadi kasus uji baru.

== Mengapa tes biasa tidak cukup

Tes unit bekerja dengan pola sederhana: masukan tetap, keluaran yang diharapkan, lalu `assert`. Pola ini tidak cocok untuk keluaran LLM karena tiga alasan.

Pertama, keluarannya tidak deterministik. Pertanyaan yang sama bisa menghasilkan kalimat yang berbeda, bahkan dengan _temperature_ rendah. Kedua, ada banyak jawaban yang benar. "Pengembalian dana untuk sayur bisa diajukan dalam 3 hari" dan "Anda punya waktu tiga hari sejak barang diterima" sama-sama benar, tetapi tidak sama secara teks. Ketiga, kualitas komponen LLM berupa persentase, bukan lulus atau gagal. Versi baru jarang rusak total. Yang terjadi biasanya: jawaban yang benar turun dari 91% menjadi 86%.

#definisi([Evaluasi])[
  Menjalankan sistem pada sekumpulan masukan yang mewakili pemakaian nyata, menilai setiap keluaran dengan kriteria tertulis, lalu membandingkan skor gabungannya dengan versi sebelumnya. Hasil evaluasi adalah angka per kriteria, bukan satu tanda lulus.
]

Evaluasi juga menjawab pertanyaan yang sering muncul di rapat: bolehkah kita pindah ke model yang lebih murah? Tanpa evaluasi, jawabannya selera. Dengan evaluasi, jawabannya angka per kriteria dan daftar kasus yang memburuk. Dalam bahasa #bab(17), himpunan evaluasi adalah _fitness function_ untuk komponen LLM.

Tes unit tetap dibutuhkan. Tes dengan `LLMClient` palsu, seperti di #bab(20), menangani bagian yang deterministik: penyusunan _prompt_, pembacaan permintaan _tool_, validasi, dan aturan _routing_. Evaluasi menangani bagian yang tidak bisa dites dengan cara itu. @tbl-21-tes-eval membandingkan keduanya.

#figure(
  table(
    columns: (0.9fr, 1.4fr, 1.6fr),
    [Aspek], [Tes unit], [Evaluasi],
    [Yang diuji], [Kode deterministik di sekitar model], [Kualitas keluaran model dalam sistem utuh],
    [Hasil], [Lulus atau gagal], [Skor per kriteria, dibandingkan dengan versi dasar],
    [Biaya per _run_], [Hampir nol], [Ratusan sampai ribuan panggilan LLM],
    [Waktu], [Detik], [Menit sampai puluhan menit],
    [Kapan dijalankan], [Setiap _commit_], [Saat _prompt_, model, atau konfigurasi _retrieval_ berubah],
  ),
  caption: [Tes unit dan evaluasi saling melengkapi.],
) <tbl-21-tes-eval>

== Himpunan evaluasi dari data nyata

Evaluasi hanya sebaik kasus ujinya. Kumpulan kasus uji ini sering disebut _golden set_ atau himpunan evaluasi. Untuk Tanya Lumbung, sumber terbaiknya adalah percakapan nyata: tiket lama, log percakapan yang sudah disamarkan, dan pertanyaan yang sering diterima petugas.

Pertanyaan sintetis buatan LLM memang mudah dibuat dalam jumlah besar, tetapi terlalu rapi. Pelanggan nyata menulis "kak sayur sy busuk smua gmn refund nya", mencampur bahasa daerah, dan menanyakan dua hal sekaligus. Lumbung memakai pertanyaan sintetis hanya untuk mengisi kategori yang jarang muncul di data, dan menandainya dengan tag `sintetis`.

Himpunan evaluasi Tanya Lumbung berisi 450 kasus:

- 300 pertanyaan dari himpunan uji pencarian di #bab(19), kini dilengkapi kriteria jawaban.
- 90 pertanyaan tentang status pesanan, dengan data pesanan palsu yang disiapkan untuk evaluasi.
- 40 pertanyaan di luar cakupan, misalnya resep masakan, yang harus ditolak dengan sopan.
- 20 percakapan beberapa giliran, untuk menguji penulisan ulang kueri.

Setiap kasus menyimpan pertanyaan, riwayat percakapan jika ada, kategori, potongan dokumen yang relevan, dan daftar kriteria. Lumbung menyimpan kasus sebagai berkas JSONL di repositori yang sama dengan _prompt_, satu kasus per baris. Menambah atau mengubah kasus harus lewat _pull request_ yang ditinjau Sari, sama seperti mengubah kode.

Tim memberi tag `kritis` pada 48 kasus. Kasus ini menyangkut uang atau kebijakan, misalnya batas pengembalian dana. Kasus serangan dan uji keamanan disimpan di himpunan terpisah yang dibahas di #bab(22).

=== Berapa banyak kasus yang cukup?

Ukuran himpunan menentukan perbedaan sekecil apa yang bisa Anda percaya. Jika 85% jawaban lulus satu kriteria dari 450 kasus, kesalahan bakunya $sqrt("0,85" times "0,15" \/ 450) approx "0,017"$. Rentang kepercayaan 95% kira-kira ±3,3 poin persentase. Artinya, perbedaan 2 poin antara dua versi _prompt_ belum tentu nyata. Bisa jadi itu hanya variasi acak.

Untuk satu kategori kecil berisi 40 kasus, rentangnya melebar menjadi sekitar ±11 poin. Karena itu Lumbung tidak menilai kategori kecil dengan persentase. Kasus di kategori kecil diperlakukan seperti tes: seseorang membaca setiap kasus yang berubah dari lulus menjadi gagal.

=== Menjaga agar tidak bocor

Kasus evaluasi tidak boleh masuk ke _prompt_. Kebocoran ini sering terjadi tanpa sengaja: engineer menyalin contoh dari himpunan evaluasi sebagai contoh _few-shot_, yaitu contoh tanya-jawab di _prompt_ yang ditiru model, lalu skor naik karena model sudah melihat jawabannya. Skor itu tidak lagi mengukur kemampuan menjawab pertanyaan baru.

Lumbung membagi himpunannya menjadi dua. Himpunan pengembangan berisi 150 kasus yang boleh dibaca siapa pun saat menulis _prompt_. Himpunan uji berisi 300 kasus yang isinya dikunci. Engineer hanya melihat skor gabungan dan daftar ID kasus yang berubah, sedangkan isi kasusnya dibaca Sari saat meninjau. Setiap kuartal, 50 kasus baru dari produksi masuk ke himpunan uji.

Himpunan evaluasi juga perlu pemilik. Saat kebijakan pengembalian dana berubah, kasus yang mengharapkan jawaban "7 hari" harus diperbarui. Kasus yang kedaluwarsa membuat sistem yang benar terlihat salah. Di Lumbung, pemiliknya adalah Sari, karena ia yang paling tahu jawaban yang benar.

== Cara menilai jawaban

Ada tiga tingkat cara menilai, dari yang paling murah sampai yang paling mahal.

Tingkat pertama adalah pemeriksaan dengan kode. Contohnya: apakah JSON valid, apakah jawaban menyebut setidaknya satu nomor sumber seperti `[2]`, apakah jawaban tentang produk segar memuat "3 hari", dan apakah panjangnya di bawah 120 kata. Pemeriksaan ini murah, cepat, dan tidak pernah berubah pendapat. Pakai sebanyak mungkin.

Tingkat kedua adalah rubrik yang dinilai LLM. Rubrik adalah daftar kriteria tertulis, misalnya "jawaban menyebut batas waktu yang berlaku untuk jenis produk yang ditanyakan". Lumbung menulis setiap kriteria sebagai pertanyaan ya atau tidak, bukan skala 1 sampai 10. Penilai, manusia maupun LLM, tidak konsisten membedakan nilai 6 dan 7, tetapi cukup konsisten menjawab ya atau tidak.

Tingkat ketiga adalah penilaian manusia dengan rubrik yang sama. Cara ini paling mahal, sehingga Lumbung memakainya untuk mengkalibrasi penilai LLM dan membaca kasus yang berubah, bukan untuk setiap perubahan.

=== LLM sebagai penilai dan biasnya

Lianmin Zheng dan rekan-rekannya menguji LLM sebagai penilai pada 2023.#footnote[Lianmin Zheng dkk., "Judging LLM-as-a-Judge with MT-Bench and Chatbot Arena", _NeurIPS Datasets and Benchmarks Track_, 2023.] Mereka menemukan bahwa penilai yang kuat setuju dengan preferensi manusia di lebih dari 80% kasus, setara dengan tingkat kesepakatan antarmanusia. Mereka juga menemukan tiga bias:

- Bias posisi: saat membandingkan dua jawaban, penilai cenderung memilih jawaban di posisi tertentu, biasanya yang pertama.
- Bias panjang: penilai cenderung memilih jawaban yang lebih panjang, walaupun tidak lebih benar.
- Bias preferensi diri: penilai cenderung menyukai jawaban yang dibuat model yang sama dengan dirinya.

Setiap bias punya penangkal yang sederhana. Untuk perbandingan dua jawaban, jalankan penilaian dua kali dengan urutan ditukar, dan hanya hitung putusan yang konsisten. Untuk bias panjang, jangan jadikan kelengkapan sebagai satu kriteria kabur; pecah menjadi fakta-fakta yang harus ada, dan ukur panjang dengan kode. Untuk bias preferensi diri, pakai model penilai yang berbeda dari model yang dinilai jika memungkinkan. @kode-21-penilai menunjukkan penilai Lumbung.

#figure(
  ```python
  from pydantic import BaseModel, ValidationError

  RUBRIK = """Nilai JAWABAN berdasarkan KONTEKS dan PERTANYAAN.
  Tulis alasan singkat dulu, lalu isi setiap kriteria dengan true/false.
  - sesuai_konteks: setiap klaim didukung KONTEKS.
  - menjawab: jawaban menjawab PERTANYAAN secara langsung.
  - syarat_lengkap: syarat penting di KONTEKS (batas waktu, jenis
    produk) disebut jika relevan.
  Panjang jawaban BUKAN kriteria. Balas hanya dengan JSON."""


  class Penilaian(BaseModel):
      alasan: str  # sengaja di depan: model menalar dulu, baru memutus
      sesuai_konteks: bool
      menjawab: bool
      syarat_lengkap: bool


  async def nilai(
      llm: LLMClient, pertanyaan: str, konteks: str, jawaban: str
  ) -> Penilaian:
      isi = (f"PERTANYAAN:\n{pertanyaan}\n\nKONTEKS:\n{konteks}"
             f"\n\nJAWABAN:\n{jawaban}")
      pesan = [Message(role="system", content=RUBRIK),
               Message(role="user", content=isi)]
      for _ in range(2):  # satu kali coba ulang jika JSON tidak valid
          r = await llm.generate(
              pesan, model="lumbung-penilai", temperature=0.0
          )
          try:
              return Penilaian.model_validate_json(r.text)
          except ValidationError:
              continue
      raise ValueError("penilai tidak menghasilkan JSON yang valid")
  ```,
  caption: [Penilai LLM dengan keluaran terstruktur. Setiap kriteria berupa ya atau tidak.],
) <kode-21-penilai>

Perhatikan urutan kolom di `Penilaian`. Kolom `alasan` diletakkan pertama, sehingga model menulis pertimbangannya sebelum memutuskan. Jika putusan ditulis dulu, alasan yang menyusul cenderung hanya membenarkan putusan itu. Perhatikan juga alias `lumbung-penilai`. Model penilai punya alias sendiri, terpisah dari model yang dinilai. Insiden di akhir bab ini menjelaskan alasannya.

=== Mengkalibrasi penilai terhadap manusia

Penilai LLM baru boleh dipercaya setelah dibandingkan dengan penilai manusia. Sari dan dua rekannya menilai 200 jawaban secara manual. Setiap jawaban dinilai dua orang, dan keduanya mendiskusikan perbedaan pendapat sampai sepakat. Tim lalu membandingkan hasilnya dengan putusan penilai LLM untuk setiap kriteria.

Angka kesepakatan mentah bisa menipu. Jika 95% jawaban memang benar, penilai yang selalu menjawab "ya" pun mendapat kesepakatan 95%. Karena itu Lumbung juga menghitung Cohen's kappa, ukuran kesepakatan yang sudah dikoreksi terhadap kebetulan. Nilai 1 berarti sepakat sempurna; nilai 0 berarti tidak lebih baik daripada menebak. Aturan Lumbung: kriteria hanya dipakai di gerbang otomatis jika kappa-nya minimal 0,6. @gbr-21-kesepakatan menunjukkan hasil kalibrasi pertama.

#gambar(
  grafik(
    width: 10.5cm,
    ylabel: [Cohen's kappa],
    ylim: (0, 1.05),
    legend: (position: top + right),
    xaxis: (ticks: ((0, [Menyebut\ sumber]), (1, [Sesuai\ konteks]), (2, [Menjawab]), (3, [Syarat\ lengkap]), (4, [Nada\ sopan])), subticks: none),
    lq.bar((0, 1, 2, 3, 4), (0.92, 0.78, 0.74, 0.66, 0.41), offset: -0.2, width: 0.38, label: [LLM vs manusia]),
    lq.bar((0, 1, 2, 3, 4), (0.95, 0.83, 0.80, 0.75, 0.62), offset: 0.2, width: 0.38, label: [Manusia vs manusia]),
    lq.plot((-0.5, 4.5), (0.6, 0.6), mark: none, stroke: (dash: "dashed", paint: rgb("#b42318")), label: [Ambang 0,6]),
  ),
  [Kesepakatan penilai LLM dan penilai manusia per kriteria, pada 200 jawaban. Kriteria "nada sopan" tidak lolos ambang dan ditulis ulang. #ilustratif],
  label: <gbr-21-kesepakatan>,
)

Grafik itu memberi dua pelajaran. Pertama, makin kabur kriterianya, makin rendah kesepakatan, bahkan antarmanusia. "Nada sopan" hanya mendapat 0,62 di antara manusia sendiri. Tim lalu memecahnya menjadi kriteria yang lebih konkret: "tidak menyalahkan pelanggan" dan "menawarkan langkah berikutnya". Kedua, penilai LLM tidak perlu sempurna. Ia cukup mendekati tingkat kesepakatan antarmanusia untuk kriteria yang sama.

=== Menilai percakapan dan pemakaian tool

Sebagian kasus tidak bisa dinilai dari jawaban akhir saja. Untuk 20 percakapan beberapa giliran, Lumbung juga memeriksa kueri hasil penulisan ulang: jika pelanggan bertanya "kalau sayur gimana?" setelah membahas pengembalian dana, kueri harus memuat kata "sayur" dan "pengembalian dana". Untuk 90 pertanyaan status pesanan, penilai memeriksa apakah `cek_status_pesanan` dipanggil dengan nomor pesanan yang benar. Kode bisa memeriksa keduanya, karena _trace_ sudah mencatat kueri dan argumen _tool_.

Untuk _agent_, aturannya sama dengan skenario di #bab(20): nilai keadaan akhir dan aksi yang dijalankan, bukan urutan langkahnya. Hitung juga jumlah langkah dan token per skenario, karena _agent_ yang benar tetapi memakai 40 langkah tetap bermasalah.

== Metrik untuk sistem RAG

Untuk sistem RAG, yang mengambil potongan dokumen sebelum menjawab, menilai jawaban akhir saja tidak cukup. Seperti dibahas di #bab(19), ada dua bagian yang bisa salah: pencarian yang tidak menemukan potongan yang tepat, dan model yang salah memakai potongan yang sudah tepat. Metrik harus bisa menunjuk bagian mana yang salah.

Kerangka RAGAS dari Shahul Es dan rekan-rekannya mempopulerkan cara menilai RAG tanpa selalu membutuhkan jawaban acuan buatan manusia.#footnote[Shahul Es, Jithin James, Luis Espinosa-Anke, dan Steven Schockaert, "RAGAS: Automated Evaluation of Retrieval Augmented Generation", arXiv:2309.15217, 2023.] Pustaka RAGAS kini menyediakan beberapa metrik. @tbl-21-metrik merangkum yang dipakai Lumbung.

#figure(
  table(
    columns: (1fr, 1.7fr, 1.4fr),
    [Metrik], [Pertanyaan yang dijawab], [Butuh acuan manusia?],
    [_Faithfulness_], [Berapa bagian klaim di jawaban yang didukung konteks? Jawaban dipecah menjadi klaim, lalu setiap klaim dicek.], [Tidak],
    [Relevansi jawaban], [Apakah jawaban langsung menjawab pertanyaan, tanpa melantur?], [Tidak],
    [Presisi konteks], [Apakah potongan yang relevan berada di urutan atas konteks?], [Ya, label relevansi potongan (ada varian tanpa acuan)],
    [_Recall_ konteks], [Apakah semua informasi yang dibutuhkan jawaban ada di konteks?], [Ya, jawaban acuan],
    [Kebenaran jawaban], [Apakah isi jawaban sama dengan jawaban acuan?], [Ya, jawaban acuan],
  ),
  caption: [Metrik evaluasi untuk sistem RAG.],
) <tbl-21-metrik>

Metrik-metrik ini paling berguna jika dibaca bersama. Jika _recall_ konteks rendah, masalahnya ada di pencarian; perbaiki _chunking_ atau _retriever_. Jika _recall_ konteks tinggi tetapi _faithfulness_ rendah, model menambahkan hal yang tidak ada di dokumen; perbaiki _prompt_ atau ganti model. Kasus di awal bab ini menunjukkan mengapa satu metrik tidak cukup. Setelah perubahan "tiga kalimat", _faithfulness_ tetap 94%. Semua yang dikatakan model memang benar. Yang turun adalah "syarat lengkap", dari 88% menjadi 71%.

== Eval runner dan gerbang di CI

Dengan himpunan evaluasi dan penilai, Anda bisa menjalankan evaluasi setiap kali ada perubahan. @kode-21-runner menunjukkan inti _eval runner_ Lumbung. Ia menjalankan sistem pada setiap kasus secara paralel, paling banyak delapan sekaligus, menerapkan semua penilai, lalu menghitung skor per kategori.

#figure(
  ```python
  import asyncio
  from collections import defaultdict
  from collections.abc import Awaitable, Callable

  from pydantic import BaseModel


  class KasusEval(BaseModel):
      id: str
      pertanyaan: str
      kategori: str
      harus_memuat: list[str] = []
      kritis: bool = False


  Sistem = Callable[[str], Awaitable[str]]
  Penilai = Callable[[KasusEval, str], Awaitable[dict[str, bool]]]
  Hasil = dict[str, dict[str, bool]]  # id kasus -> kriteria -> lulus


  async def jalankan_eval(
      kasus: list[KasusEval], sistem: Sistem,
      penilai: list[Penilai], paralel: int = 8,
  ) -> Hasil:
      batas = asyncio.Semaphore(paralel)  # hormati batas laju gateway

      async def satu(k: KasusEval) -> tuple[str, dict[str, bool]]:
          async with batas:
              jawaban = await sistem(k.pertanyaan)
              skor: dict[str, bool] = {}
              for p in penilai:
                  skor |= await p(k, jawaban)
              return k.id, skor

      return dict(await asyncio.gather(*(satu(k) for k in kasus)))


  def ringkas(kasus: list[KasusEval], hasil: Hasil) -> dict[str, float]:
      nilai: dict[str, list[bool]] = defaultdict(list)
      for k in kasus:
          for kriteria, lulus in hasil[k.id].items():
              nilai[f"{k.kategori}/{kriteria}"].append(lulus)
      return {kunci: sum(v) / len(v) for kunci, v in nilai.items()}
  ```,
  caption: [_Eval runner_ sederhana. Hasil per kasus disimpan, bukan hanya skor gabungan.],
) <kode-21-runner>

_Eval runner_ sengaja menyimpan hasil per kasus secara utuh. Bagian laporan evaluasi yang paling sering dibaca di Lumbung bukan tabel skor, melainkan daftar kasus yang berubah dari lulus menjadi gagal, dan sebaliknya. Membaca sepuluh kasus yang berubah memberi lebih banyak pemahaman daripada melihat angka turun dua poin.

=== Yang diberi versi: seluruh konfigurasi

#bab(18) membahas _prompt_ sebagai artefak yang disimpan di repo. Untuk evaluasi, satuan yang diberi versi lebih besar dari _prompt_. Kualitas jawaban ditentukan oleh gabungan _prompt_, alias model, parameter seperti _temperature_, dan konfigurasi _retrieval_. Lumbung menyebut gabungan ini konfigurasi jawaban dan memberinya nama, misalnya `tl-jawab@v15`.

Registri konfigurasi mencatat versi mana yang aktif di setiap lingkungan. Setiap _trace_ di produksi menyimpan nama versi itu. Jika versi baru bermasalah, _rollback_ cukup dengan mengembalikan penunjuk ke versi sebelumnya, tanpa merilis ulang kode.

=== Gerbang evaluasi

Lumbung menjalankan evaluasi otomatis di CI untuk setiap _pull request_ yang menyentuh _prompt_, konfigurasi model, atau kode _retrieval_. @gbr-21-gerbang menunjukkan tahapannya.

#gambar(
  arsitektur(
    spacing: (9mm, 9mm),
    aktor((0, 0), [_Pull request_], ket: [_prompt_ / konfigurasi]),
    svc((1, 0), [Tes unit], ket: [LLM palsu, detik]),
    svc((2, 0), [Eval cepat], ket: [100 kasus, 3 menit]),
    svc((3, 0), [Eval penuh], ket: [450 kasus, 12 menit]),
    keputusan((3, 1.3), [Lolos aturan\ gerbang?]),
    kotak((2, 1.3), [Tinjauan manusia], ket: [kasus yang berubah]),
    kotak((1, 1.3), [_Merge_]),
    kotak((0, 1.3), [Canary], ket: [#bab(16)]),
    bahaya((3, 2.8), [Ditolak], ket: [dengan laporan]),
    edge((0, 0), (1, 0), "-|>"),
    edge((1, 0), (2, 0), "-|>"),
    edge((2, 0), (3, 0), "-|>"),
    edge((3, 0), (3, 1.3), "-|>"),
    edge((3, 1.3), (2, 1.3), "-|>", [ya]),
    edge((3, 1.3), (3, 2.8), "-|>", [tidak]),
    edge((2, 1.3), (1, 1.3), "-|>"),
    edge((1, 1.3), (0, 1.3), "-|>"),
  ),
  [Gerbang evaluasi di CI. Eval cepat memakai himpunan pengembangan agar umpan balik datang dalam beberapa menit.],
  label: <gbr-21-gerbang>,
)

Aturan gerbangnya ada tiga:

1. Semua 48 kasus `kritis` harus lulus.
2. Tidak ada kriteria gabungan yang turun lebih dari 3 poin persentase dibanding versi di cabang utama. Lumbung memilih angka 3 karena sesuai dengan rentang kepercayaan untuk 450 kasus.
3. Biaya rata-rata per jawaban dan panjang jawaban p95 tidak naik lebih dari 15%.

Satu _run_ eval penuh memanggil LLM sekitar 1.800 kali dan berbiaya sekitar Rp40.000. Biaya ini kecil dibanding satu hari eskalasi tambahan seperti di awal bab. Seandainya gerbang ini sudah ada pada Juli 2025, perubahan "tiga kalimat" akan tertahan: lima kasus `kritis` gagal, dan "syarat lengkap" turun 17 poin.

== Evaluasi online

Himpunan evaluasi _offline_ tidak bisa meramal semuanya. Saat Panen Raya, misalnya, pertanyaan tentang syarat promo naik 15 kali lipat, dan banyak di antaranya tidak mirip kasus mana pun di himpunan evaluasi. Karena itu kualitas juga harus diukur di produksi.

Untuk perubahan besar, Lumbung memakai A/B test. Pembagian kelompoknya memakai _hash_ ID pengguna, sehingga satu pengguna selalu mendapat versi yang sama. Metrik utamanya adalah tingkat eskalasi ke petugas, karena itulah yang paling dipedulikan tim Dukungan Pelanggan. Dengan tingkat eskalasi sekitar 11%, mendeteksi perubahan 1 poin butuh sekitar 15.000 percakapan per kelompok. Tanya Lumbung menerima sekitar 25.000 percakapan per hari, jadi jumlah itu tercapai dalam dua hari. Lumbung tetap menjalankan pengujian itu selama satu minggu penuh, karena pola pertanyaan hari kerja dan akhir pekan berbeda.

Selain eskalasi, Lumbung memantau dua jenis umpan balik:

- Umpan balik eksplisit: tombol jempol naik dan turun. Hanya sekitar 3% jawaban yang dinilai, dan penilainya condong ke pelanggan yang kesal. Angka ini berguna untuk menemukan kasus buruk, bukan untuk mengukur rata-rata.
- Umpan balik implisit: pelanggan mengulang pertanyaan dengan kata lain dalam dua menit, membuka tautan sumber, atau meninggalkan percakapan di tengah jalan. Sinyal ini tersedia untuk semua percakapan, tetapi tafsirnya tidak selalu jelas.

Tidak semua perubahan butuh A/B test. Perubahan kecil, seperti memperbaiki satu kalimat instruksi, cukup dirilis lewat canary seperti di #bab(16): 5% lalu lintas selama sekitar dua hari, dengan pengaman berupa tingkat eskalasi, waktu token pertama, dan biaya per percakapan. Lumbung memakai A/B test hanya untuk perubahan yang hasilnya benar-benar tidak pasti, misalnya mengganti model atau mengubah strategi _retrieval_.

Lumbung juga menjalankan penilai LLM dari @kode-21-penilai pada sampel 5% percakapan produksi. Jika _faithfulness_ harian, yaitu kriteria `sesuai_konteks`, turun di bawah 90%, tim mendapat peringatan. Sampel ini sering menjadi tanda pertama bahwa ada dokumen baru yang bermasalah di indeks.

== Tracing dan data pribadi

Saat satu jawaban salah, tim perlu tahu kueri apa yang dicari, potongan mana yang ditemukan, versi _prompt_ mana yang dipakai, dan berapa lama setiap langkah. _Trace_ menjawab semua pertanyaan itu. #bab(15) membahas _distributed tracing_ secara umum. @gbr-21-trace menunjukkan _trace_ satu pertanyaan di Tanya Lumbung.

#gambar(
  waterfall((
    w([`POST /tanya`], 0, 2900, palet.service, [2.900 ms]),
    w([muat riwayat], 0, 25, palet.data, [25 ms]),
    w([tulis ulang kueri (`kecil`)], 25, 390, palet.ai, [365 ms]),
    w([pencarian vektor], 390, 425, palet.data, [35 ms]),
    w([pencarian kata kunci], 390, 418, palet.data, [28 ms]),
    w([_rerank_], 425, 545, palet.ai, [120 ms]),
    w([jawaban (`besar`)], 550, 2880, palet.ai, [2.330 ms], stream: 1180),
    w([cek keluaran], 1180, 2895, palet.bahaya, [1.715 ms]),
  )),
  [_Trace_ satu pertanyaan. Bagian gelap pada _span_ jawaban adalah _streaming_ setelah token pertama, yang muncul pada 1,18 detik, di bawah target 1,5 detik. Cek keluaran berjalan bersamaan dengan _streaming_.],
  label: <gbr-21-trace>,
)

_Trace_ ini langsung menunjukkan tempat waktu habis. Penulisan ulang kueri memakan 365 ms, lebih lama dari seluruh pencarian dan _rerank_. Dari _trace_ seperti inilah tim memutuskan menjalankan penulisan ulang kueri hanya jika pertanyaan merujuk ke giliran sebelumnya.

Untuk atribut _span_, Lumbung mengikuti konvensi semantik GenAI dari OpenTelemetry, misalnya `gen_ai.request.model` dan `gen_ai.usage.input_tokens`. Konvensi ini masih berstatus _development_, sehingga nama atributnya bisa berubah. Lumbung menulis semua nama atribut di satu modul, sehingga perubahan nama cukup di satu tempat. Berbeda dengan contoh di #bab(15), @kode-21-trace memasang _span_ tanpa mengotori kode orkestrator: satu `LLMClient` membungkus `LLMClient` lain.

#figure(
  ```python
  from opentelemetry import trace
  from opentelemetry.trace import SpanKind

  tracer = trace.get_tracer("lumbung.llm")


  class LLMClientBerjejak:
      """Membungkus LLMClient lain dan mencatat span per panggilan."""

      def __init__(self, dalam: LLMClient, prompt: str, versi: str) -> None:
          self.dalam, self.prompt, self.versi = dalam, prompt, versi

      async def generate(
          self, messages: list[Message], *, model: str,
          max_tokens: int = 1024, temperature: float = 0.2,
          tools: list[ToolSpec] | None = None,
      ) -> LLMResponse:
          with tracer.start_as_current_span(
              f"chat {model}", kind=SpanKind.CLIENT
          ) as span:
              span.set_attribute("gen_ai.operation.name", "chat")
              span.set_attribute("gen_ai.request.model", model)
              span.set_attribute("gen_ai.prompt.name", self.prompt)
              span.set_attribute("gen_ai.prompt.version", self.versi)
              r = await self.dalam.generate(
                  messages, model=model, max_tokens=max_tokens,
                  temperature=temperature, tools=tools,
              )
              span.set_attribute("gen_ai.response.model", r.model)
              span.set_attribute("gen_ai.usage.input_tokens",
                                 r.input_tokens)
              span.set_attribute("gen_ai.usage.output_tokens",
                                 r.output_tokens)
              return r
      ...  # stream() dibungkus dengan cara yang sama
  ```,
  caption: [_Tracing_ sebagai pembungkus di sekitar port `LLMClient`. Isi pesan tidak dicatat di atribut span.],
) <kode-21-trace>

Isi pesan dan jawaban sengaja tidak dicatat di atribut _span_. Isi percakapan pelanggan mengandung nama, alamat, dan nomor telepon. Jika isi itu masuk ke sistem _tracing_ apa adanya, data pribadi tersebar ke semua orang yang punya akses ke dasbor observabilitas, dan tersimpan selama masa retensi _trace_.

Lumbung memisahkan keduanya. _Span_ hanya berisi metadata: model, versi, jumlah token, durasi, dan ID percakapan. Salinan isi percakapan untuk penyelidikan disimpan terpisah setelah disamarkan dengan fungsi dari #bab(22). Penyimpanan itu punya masa retensi 30 hari dan hanya bisa dibuka tim AI dan tim Dukungan Pelanggan. Setiap akses dicatat.

Ada satu pertanyaan praktis: berapa banyak _trace_ yang disimpan? Untuk _service_ biasa, Lumbung hanya menyimpan sebagian _trace_ lewat _sampling_ (#bab(15)). Untuk panggilan LLM, Lumbung menyimpan metadata semua panggilan, karena data token dan biaya per panggilan dipakai untuk tagihan internal per fitur. Yang dibatasi adalah isi percakapan, bukan metadatanya.

== Lingkaran umpan balik

Semua bagian di bab ini baru berguna jika tersambung menjadi satu lingkaran. Kegagalan di produksi harus berakhir sebagai kasus uji baru, supaya kegagalan yang sama tidak lolos lagi. Untuk kode biasa, prinsip ini sudah lama dikenal: setiap _bug_ menjadi tes. Untuk komponen LLM, setiap jawaban buruk menjadi kasus evaluasi. @gbr-21-lingkaran menunjukkan lingkaran yang dijalankan Lumbung.

#gambar(
  arsitektur(
    spacing: (14mm, 11mm),
    svc((0, 0), [Produksi], ket: [_trace_ + umpan balik]),
    kotak((1, 0), [Triase mingguan], ket: [Sari + Dimas, 1 jam]),
    store((2, 0), [Himpunan evaluasi], ket: [kasus baru]),
    svc((2, 1.4), [Perbaikan], ket: [_prompt_, _retrieval_, _tool_]),
    keputusan((1, 1.4), [Gerbang CI]),
    svc((0, 1.4), [Rilis canary], ket: [A/B jika perlu]),
    edge((0, 0), (1, 0), "-|>", [sampel]),
    edge((1, 0), (2, 0), "-|>", [kasus]),
    edge((2, 0), (2, 1.4), "-|>"),
    edge((2, 1.4), (1, 1.4), "-|>"),
    edge((1, 1.4), (0, 1.4), "-|>", [lolos]),
    edge((0, 1.4), (0, 0), "-|>"),
  ),
  [Lingkaran evaluasi Tanya Lumbung. Kasus baru masuk himpunan evaluasi sebelum perbaikannya ditulis.],
  label: <gbr-21-lingkaran>,
)

Triase berlangsung setiap Selasa selama satu jam. Sari dan Dimas membaca sampel jawaban berjempol turun, 50 percakapan acak, dan percakapan yang ditandai penilai _online_. Mereka memberi setiap kegagalan satu kategori: pencarian meleset, salah membaca konteks, dokumen sudah kedaluwarsa, di luar cakupan, atau masalah nada. Kegagalan yang nyata menjadi kasus evaluasi setelah data pribadinya disamarkan.

Tidak semua kegagalan perlu diperbaiki dengan mengubah _prompt_. Sekitar sepertiga kegagalan yang ditemukan pada enam bulan pertama ternyata berasal dari dokumen: kebijakan yang ditulis ambigu, FAQ yang saling bertentangan, atau informasi yang memang tidak pernah ditulis. Perbaikannya ada di tim yang menulis dokumen, bukan di kode. Triase membantu mengirim masalah ke pemilik yang tepat.

Urutannya penting: tim menambahkan kasus dulu, baru menulis perbaikannya. Dengan begitu tim bisa melihat kasus itu gagal pada versi lama dan lulus pada versi baru, sama seperti menulis tes yang gagal sebelum memperbaiki _bug_. Dalam enam bulan, himpunan evaluasi tumbuh dari 450 menjadi 610 kasus. Sebagian besar tambahan ada di kategori promo dan pengiriman antarpulau.

#insiden(judul: [Penilai yang ikut berubah])[
  Pada September 2025, tim platform memetakan ulang alias `lumbung-besar` ke versi model vendor yang lebih baru. Saat itu penilai masih memakai alias yang sama. Malam itu juga, skor "syarat lengkap" di cabang utama naik 6 poin tanpa ada perubahan _prompt_ atau kode di Tanya Lumbung.

  Kenaikan palsu itu menutupi penurunan nyata. Dua _pull request_ yang menurunkan kualitas sekitar 4 poin lolos gerbang minggu itu, karena skor dasarnya ikut naik. Masalah baru ketahuan saat triase Selasa berikutnya menemukan jawaban yang tidak lengkap.

  Sejak itu penilai memakai alias `lumbung-penilai` yang dipetakan ke versi model yang dipatok. Alias ini hanya berubah lewat ADR. Setiap kali penilai berubah, tim mengkalibrasinya ulang terhadap 200 jawaban berlabel manusia dan menghitung ulang skor dasar sebelum gerbang dipakai lagi.
]

Penilai adalah alat ukur. Jika alat ukurnya berubah, semua angka sebelum dan sesudahnya tidak bisa lagi dibandingkan. Hal yang sama berlaku untuk himpunan evaluasi. Setiap kali kasus ditambah atau diubah, Lumbung menyimpan versinya, dan laporan evaluasi selalu menyebut versi himpunan dan versi penilai yang dipakai.

#daftar-periksa(
  [Apakah ada himpunan evaluasi dari data nyata, dengan pemilik yang menjaga jawabannya tetap benar?],
  [Apakah kasus evaluasi terlindung dari kebocoran ke _prompt_ atau contoh _few-shot_?],
  [Apakah ukuran himpunan cukup untuk membedakan perubahan yang Anda pedulikan dari variasi acak?],
  [Apakah penilai LLM sudah dikalibrasi terhadap penilaian manusia, per kriteria?],
  [Apakah model penilai dipatok versinya dan tidak ikut berubah saat model produksi berubah?],
  [Apakah perubahan _prompt_, model, atau _retrieval_ melewati gerbang evaluasi di CI?],
  [Apakah setiap _trace_ menyimpan versi konfigurasi jawaban yang dipakai?],
  [Apakah data pribadi dijauhkan dari atribut _span_ dan log biasa?],
)

#latihan(
  [Ambil 30 percakapan nyata dari sistem LLM yang Anda kelola. Tulis tiga kriteria ya-atau-tidak untuk menilainya. Minta satu rekan menilai 30 percakapan yang sama, lalu hitung kesepakatan Anda berdua. Kriteria mana yang paling sering diperdebatkan?],
  [Hitung rentang kepercayaan 95% untuk kriteria yang lulus 80% pada himpunan 200 kasus. Berapa kasus yang dibutuhkan agar rentangnya menjadi ±2 poin?],
  [Lengkapi @kode-21-runner dengan fungsi yang membandingkan dua `Hasil` dan mengembalikan daftar kasus yang berubah dari lulus menjadi gagal.],
  [Tulis ADR untuk pemilihan model penilai. Sertakan cara mendeteksi jika penilai mulai menyimpang dari penilaian manusia.],
  [Gambar _trace_ untuk satu permintaan di sistem Anda yang memanggil LLM. _Span_ mana yang paling lama? Atribut apa yang Anda butuhkan untuk menyelidiki jawaban yang salah?],
)

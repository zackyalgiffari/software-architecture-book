#import "../template.typ": *
#import "../components.typ": *
#import "../diagrams.typ": *

= Studi Kasus End-to-End: Tanya Lumbung <bab-25>

Pada Oktober 2025, Sari meminta Dimas menggambar arsitektur Tanya Lumbung di papan tulis. Dimas butuh 40 menit dan tiga warna spidol. Hasilnya penuh panah yang saling menyilang. Tanya Lumbung tumbuh sepotong demi sepotong sepanjang 2025: RAG setelah jawaban "7 hari" yang basi, _tool_ status pesanan, _guardrail_, _router_, dan dua jenis _cache_. Tim menambahkan hampir setiap potongan setelah sebuah insiden. Semua kodenya tinggal di dalam _service_ Dukungan Pelanggan, yang dipisah dari aplikasi inti pada awal 2025, sehingga mengubah _retriever_ berarti ikut merilis ulang _helpdesk_ yang dipakai 200 petugas.

Pada saat yang sama, Sari mendapat target untuk 2026. Tanya Lumbung harus menjadi pintu pertama untuk semua pertanyaan pelanggan di web dan aplikasi. Tingkat eskalasi ke petugas harus turun dari 11% ke paling tinggi 9%. Pelanggan juga harus bisa bertanya tentang riwayat pesanan dan pengembalian dana, bukan hanya status pengiriman.

Dimas, Sari, Rina dari tim Pesanan, dan Bagas, pemimpin tim platform, lalu menulis dokumen desain Tanya Lumbung v2. Bab ini mengikuti dokumen itu dari kebutuhan sampai bulan pertama di produksi. Hampir tidak ada konsep baru di sini. Yang baru adalah cara merangkai bagian-bagian dari bab sebelumnya menjadi satu sistem.

Setelah bab ini, Anda akan melihat bagaimana keputusan di satu bab membatasi pilihan di bab lain. Anda juga akan punya satu contoh lengkap yang bisa Anda tiru saat menulis dokumen desain sistem AI sendiri.

== Kebutuhan dan target kualitas

Dokumen desain dimulai dari apa yang harus bisa dilakukan sistem. Tanya Lumbung v2 punya enam kebutuhan fungsional:

- Menjawab pertanyaan tentang kebijakan dan produk, dengan menyebut sumbernya.
- Menjawab pertanyaan tentang pesanan, pengiriman, dan pengembalian dana milik pelanggan yang sedang login.
- Menolak pertanyaan di luar cakupan dengan sopan, misalnya resep atau terjemahan.
- Menyerahkan percakapan ke petugas, lengkap dengan ringkasannya, jika pelanggan meminta atau jika sistem tidak yakin.
- Mengirim jawaban secara _streaming_ di web dan aplikasi.
- Memberi petugas akses ke percakapan beserta sumber dan hasil _tool_ yang dipakai.

Tim sengaja menulis satu hal sebagai di luar cakupan: Tanya Lumbung v2 tidak mengubah apa pun. Ia tidak membatalkan pesanan dan tidak memproses pengembalian dana. Ia hanya membaca. Keputusan ini mengikuti aturan dari #bab(22): konten tidak tepercaya tidak boleh berkumpul dengan kemampuan mengubah data. Pelanggan tetap mengajukan pengembalian dana lewat formulir yang sudah ada, dan Tanya Lumbung cukup memberi tautannya.

@tbl-25-target merangkum target kualitas. Setiap target punya cara ukur, karena target yang tidak bisa diukur hanya menjadi harapan (#bab(2)).

#figure(
  table(
    columns: (1.15fr, 1.05fr, 2fr),
    [Atribut], [Target], [Cara mengukur],
    [Token pertama], [p95 < 1,5 detik], [Diukur di klien (#bab(18)).],
    [Ketersediaan], [99,5% per 30 hari], [Dijawab, atau dialihkan dengan benar ke FAQ.],
    [Ketepatan jawaban], [≥ 90%], [Himpunan evaluasi; semua kasus kritis lolos (#bab(21)).],
    [_Faithfulness_], [≥ 95%], [Penilai LLM yang sudah dikalibrasi.],
    [Tingkat eskalasi], [≤ 9% (v1: 11%)], [Evaluasi online mingguan.],
    [Kebocoran data], [0 kasus], [80 kasus adversarial dan sampel (#bab(22)).],
    [Biaya model], [≤ Rp80 per tanya], [Log di model _gateway_. #ilustratif],
  ),
  caption: [Target kualitas Tanya Lumbung v2.],
) <tbl-25-target>

Target ketersediaan 99,5% sengaja lebih rendah dari checkout yang 99,9%. Jika Tanya Lumbung mati, pelanggan masih punya jalan lain: pencarian FAQ biasa dan formulir ke petugas. Jika checkout mati, Lumbung kehilangan uang setiap menit. Setiap angka sembilan tambahan butuh biaya dan kerumitan. Untuk 99,9%, Tanya Lumbung harus punya rute cadangan untuk setiap komponen, termasuk penyedia LLM kedua yang lulus evaluasi dengan skor setara. Biaya itu tidak sebanding dengan manfaatnya.

=== Karakteristik yang dipilih

Seperti dibahas di #bab(2), tidak ada sistem yang unggul di semua karakteristik sekaligus. Tim memilih lima, diurutkan dari yang paling menentukan:

+ *Keamanan dan privasi data.* Tanya Lumbung membaca data pesanan dan alamat pelanggan. Satu kebocoran lebih merusak daripada seratus jawaban yang lambat.
+ *Ketepatan jawaban.* Jawaban salah tentang uang atau batas waktu pengembalian membuat pelanggan rugi dan petugas bekerja dua kali.
+ *Latensi token pertama.* Pelanggan menutup jendela obrolan jika menunggu terlalu lama (#bab(23)).
+ *Biaya per pertanyaan.* Volume naik dari 40.000 menjadi sekitar 45.000 pertanyaan per hari.
+ *Kemudahan mengganti model.* Model baru muncul setiap beberapa bulan. Mengganti model harus cukup dengan perubahan konfigurasi yang lolos evaluasi, bukan pekerjaan berminggu-minggu.

Skalabilitas tidak masuk daftar. Sekitar 45.000 pertanyaan per hari berarti rata-rata kurang dari satu pertanyaan per detik. Saat Panen Raya, angkanya naik menjadi belasan per detik. Beban ini kecil untuk API dan basis data. Batasnya ada di kuota penyedia LLM, dan model _gateway_ sudah mengaturnya.

== Tiga keputusan besar

Dokumen desain memuat sembilan ADR. Enam di antaranya relatif kecil, misalnya memakai SSE dan bukan WebSocket untuk _streaming_, masa simpan riwayat 90 hari, dan pemisahan _retriever_ menjadi _service_ sendiri. Tiga sisanya paling banyak diperdebatkan dan paling mahal jika salah.

#adr(
  nomor: "0041",
  judul: "pgvector di instans PostgreSQL khusus untuk indeks Tanya Lumbung",
  konteks: [Indeks berisi sekitar 220.000 potongan dokumen (#bab(19)). Tim sudah menjalankan PostgreSQL untuk semua _service_ dan punya keahlian _backup_, pemantauan, dan _tuning_ untuk itu. Pilihan lainnya adalah basis data vektor terkelola. Pencarian vektor juga bisa berebut sumber daya dengan basis data _helpdesk_ jika keduanya berbagi instans.],
  keputusan: [Pakai pgvector dengan indeks HNSW di instans PostgreSQL tersendiri, terpisah dari basis data _helpdesk_. Pencarian kata kunci untuk _hybrid search_ berjalan di instans yang sama.],
  konsekuensi: [Tidak ada sistem baru yang harus dipelajari dan dioperasikan. Vektor, teks, dan metadata tersimpan dan diperbarui dalam satu transaksi. Instans khusus menambah biaya sekitar Rp6 juta per bulan. Tim meninjau ulang keputusan ini jika indeks melewati 10 juta potongan atau p95 pencarian melewati 150 ms.],
)

#adr(
  nomor: "0042",
  judul: "Semua panggilan model lewat model gateway internal",
  konteks: [Tanya Lumbung v1 masih punya dua panggilan langsung ke SDK vendor, sisa eksperimen awal. Panggilan itu tidak tercatat di laporan biaya dan tidak ikut beralih saat vendor bermasalah. Model _gateway_ milik tim platform (#bab(18)) sudah dipakai fitur lain.],
  keputusan: [Semua panggilan LLM dan _embedding_ eksternal lewat model _gateway_, memakai alias. Kode Tanya Lumbung tidak memegang kunci API vendor.],
  konsekuensi: [Biaya, batas laju, dan _fallback_ diatur di satu tempat. Mengganti model cukup dengan memetakan ulang alias setelah lolos evaluasi. Setiap panggilan bertambah 5–15 ms. _Gateway_ menjadi dependensi kritis, sehingga tim platform memasang SLO 99,95% untuknya. Jika _gateway_ mati, Tanya Lumbung beralih ke pencarian FAQ tanpa LLM.],
)

#adr(
  nomor: "0043",
  judul: "Data pesanan diambil lewat tool, bukan dimasukkan ke indeks RAG",
  konteks: [v2 harus menjawab pertanyaan tentang riwayat pesanan dan pengembalian dana. Ada usulan untuk menyalin data pesanan setiap pelanggan ke indeks vektor, supaya satu jalur _retrieval_ menjawab semuanya tanpa _tool_ baru.],
  keputusan: [Tanya Lumbung mengambil data pesanan dan pengiriman saat dibutuhkan lewat tiga _tool_ baca-saja. _Tool_ itu memanggil API Pesanan dan Pengiriman dengan token pengguna. Indeks RAG hanya berisi dokumen publik.],
  konsekuensi: [Status pesanan selalu terbaru, padahal data itu berubah setiap beberapa menit. API Pesanan sendiri yang menegakkan hak akses, bukan filter di indeks. Alamat dan nomor telepon tidak pernah masuk indeks. Sebagai gantinya, Tanya Lumbung bergantung pada ketersediaan dua API itu dan butuh tes kontrak dengan tim Pesanan. Pertanyaan pesanan juga bertambah sekitar 400 ms.],
)

Keputusan ketiga paling ramai dibahas. Usulan menyalin data ke indeks terdengar sederhana, tetapi Rina menunjukkan tiga masalahnya. Data pesanan berubah terus, sehingga indeks selalu tertinggal. Setiap potongan harus diberi filter pemilik, dan satu _bug_ di filter itu berarti pelanggan melihat pesanan orang lain. Indeks juga akan berisi alamat pelanggan, padahal tim hukum sedang berusaha mengurangi salinan data pribadi (#bab(24)). Dengan _tool_, aturan akses tetap berada di satu tempat yang sudah teruji.

== Gambaran sistem

Tim memakai model C4 dari #bab(4) untuk menggambar sistem di dua tingkat. @gbr-25-konteks menunjukkan tingkat konteks: siapa yang memakai Tanya Lumbung, dan sistem lain apa yang ia butuhkan.

#gambar(
  arsitektur(
    spacing: (20mm, 11mm),
    aktor((0, 0), [Pelanggan], ket: [web dan aplikasi]),
    aktor((2, 0), [Petugas Dukungan]),
    ext((0, 1), [CMS Kebijakan], ket: [FAQ, PDF kebijakan]),
    svc((1, 1), [Tanya Lumbung v2], ket: [asisten _customer support_]),
    ext((2, 1), [Sistem _helpdesk_], ket: [tiket dan antrean petugas]),
    ext((1, 2), [Platform Lumbung], ket: [Akun, Pesanan, Pengiriman, model _gateway_]),
    ext((2, 2), [Penyedia LLM], ket: [lewat _gateway_]),
    edge((0, 0), (1, 1), "-|>", [bertanya], label-side: right),
    edge((2, 0), (2, 1), "-|>", [menangani tiket]),
    edge((0, 1), (1, 1), "-|>", [dokumen]),
    edge((1, 1), (2, 1), "-|>", [eskalasi]),
    edge((1, 1), (1, 2), "-|>", [data pesanan, model]),
    edge((1, 2), (2, 2), "-|>", [LLM]),
  ),
  [Diagram konteks Tanya Lumbung v2. Penyedia LLM tidak dipanggil langsung, melainkan lewat model _gateway_ di Platform Lumbung.],
  label: <gbr-25-konteks>,
)

@gbr-25-kontainer membuka kotak Tanya Lumbung. Setiap kotak di dalam batas adalah unit yang dirilis sendiri-sendiri, dan semuanya dimiliki tim Dukungan Pelanggan.

#gambar(
  arsitektur(
    spacing: (10mm, 11mm),
    svc((0, 0), [Widget obrolan], ket: [web + aplikasi]),
    svc((1, 0), [API Tanya], ket: [FastAPI · SSE\ orkestrator]),
    svc((2, 0), [_Retriever_], ket: [_hybrid_ + _rerank_]),
    llm((3, 0), [_Embedding_ & _reranker_], ket: [GPU sendiri]),
    store((0, 1), [Riwayat & _cache_], ket: [PostgreSQL + Redis]),
    store((2, 1), [Indeks], ket: [pgvector · 220.000]),
    svc((3, 1), [_Worker_ ingestion]),
    ext((1, 2), [Model _gateway_]),
    ext((2, 2), [Pesanan & Pengiriman]),
    antrean((3, 2), [Kafka], ket: [`DokumenDiperbarui`]),
    edge((0, 0), (1, 0), "-|>", [SSE]),
    edge((1, 0), (2, 0), "-|>"),
    edge((2, 0), (3, 0), "-|>"),
    edge((2, 0), (2, 1), "-|>"),
    edge((1, 0), (0, 1), "-|>"),
    edge((1, 0), (1, 2), "-|>", [alias], label-side: left),
    edge((1, 0), (2, 2), "-|>", [_tool_], label-side: right),
    edge((3, 2), (3, 1), "-|>"),
    edge((3, 1), (2, 1), "-|>", [tulis]),
    zona(((0, 0), (3, 1)), [], warna-garis: rgb("#2f6db3")),
    node((-0.3, -0.6), text(size: 0.8em, weight: "semibold", fill: rgb("#2f6db3"))[Tanya Lumbung v2], fill: white, inset: 2pt),
  ),
  [Diagram kontainer Tanya Lumbung v2. Kotak di bawah batas biru dimiliki tim lain.],
  label: <gbr-25-kontainer>,
)

Pembagian ini mengikuti dua alasan dari #bab(3) dan #bab(7). _Retriever_ dipisah dari API karena ritme perubahannya berbeda: tim sering mengubah _retriever_ saat bereksperimen dengan _chunking_ dan _reranker_, sedangkan API jarang berubah. _Worker_ ingestion dipisah karena bebannya datang dalam gelombang besar saat dokumen diperbarui, dan gelombang itu tidak boleh memperlambat jawaban.

Yang tidak dipisah juga sama pentingnya. _Router_, _guardrail_, dan pemanggil _tool_ tetap berada di dalam API Tanya. Ketiganya berjalan di setiap pertanyaan, berubah bersama, dan dirawat orang yang sama. Memisahkannya hanya menambah lompatan jaringan di jalur yang anggaran latensinya sudah ketat. Tim juga hanya berisi lima engineer. Setiap _service_ tambahan berarti satu _pipeline_ rilis, satu dasbor, dan satu jadwal _on-call_ lagi (#bab(7)).

=== Alur utama: satu pertanyaan, dua sumber data

Pertanyaan yang paling menguji desain adalah pertanyaan yang butuh RAG dan _tool_ sekaligus. Contohnya: "Pesanan LMB-2604-0457 belum sampai, bisa minta pengembalian dana?" Jawabannya butuh status pesanan dari _tool_ dan aturan pengembalian dana dari dokumen kebijakan. @gbr-25-urutan menunjukkan alurnya.

#gambar(
  urutan(
    ("Pelanggan", "API Tanya", "Gateway", "Retriever", "Pesanan"),
    (
      ("Pelanggan", "API Tanya", "POST /tanya/stream"),
      ("API Tanya", "Gateway", "router (kecil)"),
      ("Gateway", "API Tanya", "kategori: pesanan", "balas"),
      ("API Tanya", "Retriever", "cari kueri kebijakan"),
      ("API Tanya", "Gateway", "pilih tool (kecil)"),
      ("API Tanya", "Pelanggan", "status: mengecek", "balas"),
      ("Gateway", "API Tanya", "cek_status_pesanan", "balas"),
      ("API Tanya", "Pesanan", "GET, token pengguna"),
      ("Pesanan", "API Tanya", "tertahan di gudang", "balas"),
      ("Retriever", "API Tanya", "5 potongan", "balas"),
      ("API Tanya", "Gateway", "stream jawaban"),
      ("Gateway", "API Tanya", "token", "balas"),
      ("API Tanya", "Pelanggan", "event: token", "balas"),
    ),
    lebar-kolom: 26mm, tinggi-baris: 6.6mm,
  ),
  [Alur pertanyaan yang memakai _tool_ dan RAG sekaligus. Pencarian dokumen berjalan paralel dengan pemilihan dan pemanggilan _tool_.],
  label: <gbr-25-urutan>,
)

Tim menyusun urutan ini untuk target 1,5 detik. _Router_ dari #bab(23) butuh sekitar 180 ms. Setelah itu, pencarian dokumen dan pemilihan _tool_ berjalan paralel. Pemilihan _tool_ memakai `lumbung-kecil`, karena tugasnya sempit: memilih satu dari tiga _tool_ dan mengisi nomor pesanan. Pemanggilan API Pesanan menambah sekitar 150 ms. Jawaban akhir mulai mengalir sekitar 1,2 detik setelah pertanyaan dikirim. Selama itu, pelanggan sudah melihat tulisan "Mengecek pesanan Anda…" sejak detik pertama.

Pertanyaan seperti ini hanya sekitar seperlima dari semua pertanyaan. Sebagian besar sisanya adalah pertanyaan kebijakan biasa, misalnya "berapa lama pengembalian dana?". Untuk pertanyaan itu, langkah _tool_ dilewati, dan token pertama muncul sekitar 0,9 detik setelah pertanyaan dikirim. Sekitar satu dari sepuluh pertanyaan bahkan tidak sampai ke _router_, karena _semantic cache_ sudah menjawabnya dalam waktu kurang dari 100 ms.

== Kerangka kode integrasi

Kode berikut menunjukkan cara menyambung bagian-bagian itu. Hampir setiap fungsi yang dipanggil sudah muncul di bab sebelumnya. _Guardrail_ masukan dan _semantic cache_ berjalan sebelum orkestrator, sedangkan pemeriksaan keluaran berjalan per kalimat sebelum teks dikirim. Ketiganya tidak ditampilkan supaya alurnya terlihat jelas.

#figure(
  ```python
  import asyncio
  from collections.abc import AsyncIterable, AsyncIterator
  from dataclasses import dataclass
  from typing import Annotated

  from fastapi import Depends, FastAPI
  from fastapi.sse import EventSourceResponse, ServerSentEvent

  @dataclass
  class Orkestrator:
      llm: LLMClient           # ke model gateway (Bab 18)
      retriever: Retriever     # hybrid + rerank (Bab 19)
      alat: dict[str, Alat]    # allowlist tool (Bab 20, Bab 22)

      async def jalankan(
          self, q: Pertanyaan, pengguna: Pengguna
      ) -> AsyncIterator[tuple[str, str]]:
          pesan = [*await muat_riwayat(q, pengguna), q.sebagai_pesan()]
          hasil, model = await rute(self.llm, pesan)  # Bab 23
          kueri = hasil.kueri if hasil else q.teks
          cari = asyncio.create_task(self.retriever.cari(kueri, k=5))
          if hasil and hasil.kategori == "pesanan":
              yield "status", "Mengecek pesanan Anda..."
              pesan += await self.pakai_tool(pesan, pengguna)
          prompt = susun_prompt(await cari, pesan)
          async for teks in self.llm.stream(prompt, model=model):
              yield "token", teks

  app = FastAPI()

  @app.post("/tanya/stream", response_class=EventSourceResponse)
  async def tanya_stream(
      q: Pertanyaan,
      pengguna: Annotated[Pengguna, Depends(pengguna_login)],
      ork: Annotated[Orkestrator, Depends(ambil_orkestrator)],
  ) -> AsyncIterable[ServerSentEvent]:
      async for jenis, isi in ork.jalankan(q, pengguna):
          yield ServerSentEvent(data={"teks": isi}, event=jenis)
      yield ServerSentEvent(raw_data="[DONE]", event="selesai")
  ```,
  caption: [_Endpoint_ _streaming_ dan orkestrator Tanya Lumbung v2. Penanganan _error_ di tengah _streaming_ sama seperti di #bab(18).],
) <kode-25-orkestrator>

Orkestrator tidak tahu vendor model, nama tabel indeks, atau alamat API Pesanan. Ia hanya tahu `LLMClient`, `Retriever`, dan daftar `Alat`. Setiap dependensi bisa diganti dengan versi palsu saat pengujian, seperti pola _port_ dan _adapter_ di #bab(5). Himpunan evaluasi di CI menjalankan orkestrator ini dengan API Pesanan palsu berisi data uji.

Metode `pakai_tool` adalah versi pendek dari _loop_ di #bab(20). Batasnya dua putaran, bukan dua belas, dengan `lumbung-kecil` dan _temperature_ 0. Metode ini menambahkan hasil _tool_ ke pesan sebagai JSON. Tanya Lumbung bukan _agent_. Ia _workflow_ dengan satu langkah yang boleh memanggil _tool_, dan batas sempit itu membuat perilakunya mudah diuji. @kode-25-tool menunjukkan salah satu _tool_-nya.

#figure(
  ```python
  from typing import Any

  import httpx
  from pydantic import BaseModel, Field


  class ArgStatusPesanan(BaseModel):
      nomor: str = Field(pattern=r"^LMB-\d{4}-\d{4}$")


  async def cek_status_pesanan(
      arg: ArgStatusPesanan, pengguna: Pengguna
  ) -> dict[str, Any]:
      # Token pengguna, bukan kunci layanan: API Pesanan sendiri
      # yang menolak pesanan milik orang lain.
      try:
          r = await http_pesanan.get(
              f"/v1/pesanan/{arg.nomor}",
              headers={"Authorization": f"Bearer {pengguna.token}"},
              timeout=0.8,
          )
      except httpx.TransportError:  # termasuk timeout
          return {"error": "data_pesanan_belum_bisa_diambil"}
      if r.status_code in (403, 404):
          return {"error": "pesanan_tidak_ditemukan"}
      r.raise_for_status()
      p = r.json()
      # Kirim hanya yang dibutuhkan jawaban; alamat tidak ikut.
      return {k: p[k] for k in ("status", "perkiraan_tiba", "kurir")}
  ```,
  caption: [_Tool_ `cek_status_pesanan`. Pydantic memvalidasi argumennya sebelum fungsi ini dipanggil, seperti di #bab(20).],
) <kode-25-tool>

Tiga detail kecil di kode ini lahir dari pengalaman. Kode 403 dan 404 sengaja menghasilkan pesan yang sama, supaya penanya tidak bisa membedakan pesanan milik orang lain dari nomor yang tidak ada. Batas waktu 0,8 detik menjaga anggaran 1,5 detik. _Tool_ juga hanya mengembalikan tiga _field_, karena setiap _field_ yang dikirim ke model adalah data yang bisa bocor di jawaban.

== Menjalankannya di produksi

=== Topologi _deployment_

@gbr-25-deploy menunjukkan di mana setiap kontainer berjalan. Tanya Lumbung v2 punya _namespace_ Kubernetes sendiri. Tim Dukungan Pelanggan memegang _pipeline_ rilis dan jadwal _on-call_-nya.

#gambar(
  arsitektur(
    spacing: (9mm, 12mm),
    svc((0, 0), [API Tanya], ket: [3–12 pod · HPA]),
    svc((1, 0), [_Retriever_], ket: [2–6 pod]),
    svc((2, 0), [_Worker_ ingestion], ket: [1 pod]),
    llm((3, 0), [_Embedding_ & _reranker_], ket: [2 pod · 1 GPU]),
    store((0, 1), [PostgreSQL riwayat], ket: [primer + replika]),
    store((1, 1), [PostgreSQL pgvector], ket: [instans khusus]),
    store((2, 1), [Redis], ket: [_cache_ + kuota]),
    ext((0, 2), [Model _gateway_], ket: [_namespace_ platform]),
    ext((1, 2), [Pesanan & Pengiriman], ket: [_namespace_ tim Pesanan]),
    ext((2, 2), [Kafka], ket: [klaster bersama]),
    ext((3, 2), [Penyedia LLM], ket: [internet]),
    edge((0, 2), (3, 2), "-|>", [HTTPS keluar], bend: -18deg),
    zona(((0, 0), (2, 0)), [Kelompok node umum · 3 zona], warna-garis: rgb("#2f6db3")),
    zona(((3, 0), (3, 0)), [Node GPU · 2 zona], warna-garis: rgb("#6b3fc4")),
    zona(((0, 1), (2, 1)), [Layanan terkelola], warna-garis: rgb("#b8661a")),
  ),
  [Topologi _deployment_ Tanya Lumbung v2. Baris atas dan tengah milik tim Dukungan Pelanggan; tim lain menjalankan baris bawah.],
  label: <gbr-25-deploy>,
)

Setiap komponen dengan lebih dari satu replika tersebar di beberapa zona ketersediaan, dengan PodDisruptionBudget seperti yang Lumbung pelajari di #bab(24). _Prompt_, alias model, dan ambang _router_ tersimpan sebagai konfigurasi berversi. Perubahannya lewat _pipeline_ yang sama dengan kode: evaluasi di CI, lalu rilis _canary_ (#bab(16)).

=== Evaluasi

Rencana evaluasi memakai yang sudah ada dan menambah yang baru. Himpunan evaluasi dari #bab(21), yang terus bertambah sejak 450 kasus pertama, dan 80 kasus adversarial dari #bab(22) tetap menjadi gerbang di CI. v2 menambah dua kelompok kasus. Kelompok pertama berisi 60 pertanyaan tentang riwayat pesanan dan pengembalian dana, dengan data palsu di API Pesanan uji. Kelompok kedua berisi 30 kasus saat _tool_ gagal: _timeout_, pesanan tidak ditemukan, dan pesanan milik akun lain.

Di produksi, tim memantau tiga hal. Pertama, tingkat eskalasi per minggu, sebagai metrik utama. Kedua, umpan balik jempol dari pelanggan. Ketiga, skor penilai LLM pada sampel 5% percakapan, ditambah triase mingguan oleh Sari dan Dimas (#bab(21)). Percakapan yang gagal masuk ke himpunan evaluasi sebelum perbaikannya ditulis.

Tim memakai gerbang yang sama saat mengganti model, dan di sinilah karakteristik kelima diuji. Mengganti model berarti mengubah pemetaan alias di model _gateway_ untuk lingkungan uji, menjalankan seluruh himpunan evaluasi, lalu membandingkan skornya per kategori. Jika lolos, tim merilis perubahan itu lewat _canary_ seperti perubahan _prompt_. Targetnya, satu pergantian model selesai dalam dua hari kerja tanpa menyentuh kode orkestrator.

=== Dasbor observabilitas

Setiap pertanyaan menghasilkan satu _trace_ dengan _span_ untuk _router_, _retrieval_, _tool_, dan model. _Trace_ menyimpan versi _prompt_, alias, dan model nyata yang dipakai, tetapi tidak menyimpan isi percakapan. Seperti di #bab(21), isi percakapan tersimpan terpisah setelah data pribadinya disamarkan.

@tbl-25-dasbor menunjukkan isi dasbor utama. Setiap panel punya ambang _alert_, karena orang baru melihat dasbor tanpa _alert_ setelah pelanggan mengeluh (#bab(15)).

#figure(
  table(
    columns: (0.75fr, 2fr, 1.35fr),
    [Panel], [Isi], [_Alert_],
    [Latensi], [TTFT p50 dan p95 di klien; waktu per tahap.], [p95 > 1,5 detik, 10 menit.],
    [Kualitas], [Eskalasi harian, jempol turun, _faithfulness_ sampel.], [Eskalasi > 12% sehari.],
    [_Tool_], [_Error_ dan latensi per _tool_; status Circuit Breaker.], [_Error_ > 5%, 5 menit.],
    [Biaya], [Rupiah per pertanyaan; rasio _prompt cache_; _hit rate semantic cache_.], [> Rp90 per tanya, atau _cache_ < 60%.],
    [Keamanan], [Pertanyaan yang diblokir; akun dengan pola penyalahgunaan.], [Naik tiga kali rata-rata.],
  ),
  caption: [Panel dasbor utama Tanya Lumbung v2.],
) <tbl-25-dasbor>

=== Kontrol keamanan

Tim menyusun kontrol keamanan berlapis, mengikuti #bab(14) dan #bab(22):

- _Tool_ memakai token pengguna, bukan kunci layanan dengan akses penuh. Semua _tool_ di _allowlist_ hanya membaca.
- Data pribadi disamarkan sebelum dikirim ke model dan sebelum isi percakapan disimpan.
- Indeks RAG hanya berisi dokumen publik. Deskripsi produk dari pemasok diberi label sebagai konten tidak tepercaya.
- Keluaran disaring sebelum ditampilkan. Kode promo dicek ke _service_ Promo, dan tautan ke domain di luar Lumbung dibuang.
- Batas laju dan kuota harian per pengguna dicatat di Redis (#bab(23)). Anggaran bulanan per fitur dipegang model _gateway_.
- Riwayat percakapan disimpan 90 hari, lalu dihapus.

Tim menambahkan dua kontrol di daftar ini saat v2 sedang dibangun. Pada Januari 2026, skrip yang memakai Tanya Lumbung sebagai LLM gratis membuat kuota per pengguna menjadi kebutuhan, bukan sekadar rencana. Pada Februari 2026, deskripsi produk berisi instruksi tersembunyi membuat pemeriksaan kode promo di lapisan keluaran menjadi wajib (#bab(22)). Dokumen desain yang baik terus diperbarui selama sistemnya dibangun.

=== Perkiraan biaya bulanan

@tbl-25-biaya menunjukkan perkiraan biaya untuk 1,35 juta pertanyaan per bulan. Biaya model memakai harga ilustratif dan hasil _routing_ serta _caching_ dari #bab(23), ditambah langkah pemilihan _tool_ yang murah.

#figure(
  table(
    columns: (2fr, 1fr),
    align: (left, right),
    [Komponen], [Per bulan],
    [Panggilan model lewat _gateway_ (± Rp73 per pertanyaan)], [Rp99 juta],
    [GPU untuk _embedding_ dan _reranker_ (2 GPU 24 GB)], [Rp24 juta],
    [Kubernetes: porsi API, _retriever_, _worker_], [Rp12 juta],
    [PostgreSQL: riwayat dan pgvector], [Rp9 juta],
    [Redis], [Rp3 juta],
    [Observabilitas: log, metrik, _trace_], [Rp6 juta],
    [Evaluasi di CI (± 100 _run_ penuh)], [Rp4 juta],
    [*Total*], [*± Rp157 juta*],
  ),
  caption: [Perkiraan biaya bulanan Tanya Lumbung v2. #ilustratif],
) <tbl-25-biaya>

Total itu sekitar Rp116 per pertanyaan. Angka ini baru berarti jika dibandingkan dengan sesuatu. Satu tiket yang ditangani petugas berbiaya sekitar Rp8.000. Jika Tanya Lumbung mencegah tiket untuk 2% saja dari semua pertanyaan, penghematannya sudah lebih besar dari seluruh biayanya. Perbandingan seperti ini membuat diskusi anggaran dengan tim keuangan jauh lebih mudah.

Tabel ini juga menunjukkan di mana risiko biayanya. Hampir dua pertiga total adalah panggilan model, dan angka itu sangat peka terhadap tiga hal: harga `lumbung-besar`, porsi pertanyaan yang dinilai berat oleh _router_, dan rasio token dari _prompt cache_. Jika rasio _cache_ turun dari 85% ke 40%, misalnya karena perubahan susunan _prompt_ seperti insiden di #bab(23), biaya model bisa naik sekitar 15%. Karena itu ketiga angka tersebut punya panel sendiri di dasbor.

== Rilis bertahap

Sebelum pelanggan mana pun melihat v2, tim menjalankan _parallel run_ selama seminggu (#bab(17)). Salinan setiap pertanyaan dikirim ke v2, tetapi jawabannya hanya disimpan dan tidak ditampilkan. Tim membandingkan jawaban v1 dan v2 untuk 2.000 pertanyaan dengan penilai LLM, lalu membaca sendiri 200 yang paling berbeda. Dari situ mereka menemukan dua _bug_ di penyusunan riwayat percakapan yang lolos dari himpunan evaluasi.

Setelah itu tim merilis v2 berdampingan dengan v1. Pengguna dibagi berdasarkan _hash_ ID pengguna, sehingga satu pelanggan selalu mendapat versi yang sama selama percobaan (#bab(16), #bab(21)). Tim menetapkan kriteria sebelum rilis dimulai, bukan sambil jalan.

Lanjut ke tahap berikutnya jika, selama minimal tiga hari di tahap itu:

- TTFT p95 di bawah 1,5 detik.
- Tingkat eskalasi v2 tidak lebih tinggi dari v1.
- Laju _error_ _tool_ di bawah 2%.
- Tidak ada insiden keamanan atau kebocoran data.

Mundur otomatis lewat _feature flag_ jika TTFT p95 melewati 2,5 detik selama 15 menit atau laju _error_ melewati 3% selama 10 menit. Mundur manual jika ada jawaban salah tentang uang yang dikirim ke lebih dari sepuluh pelanggan.

#gambar(
  grafik(
    width: 10cm, height: 4.6cm,
    xlabel: [Hari sejak rilis bertahap dimulai (16 April 2026)],
    ylabel: [Lalu lintas ke v2 (%)],
    xlim: (0, 24), ylim: (0, 115),
    lq.plot((0, 7, 9, 12, 18, 24), (5, 25, 5, 25, 100, 100), step: end, mark: none, stroke: 1.4pt),
    lq.place(9, 36, align: center + bottom)[mundur ke 5%\ TTFT p95 2,9 detik],
    lq.place(18.3, 104, align: left + bottom)[100%],
  ),
  [Rilis bertahap Tanya Lumbung v2. Pada hari ke-9, kriteria mundur otomatis terpenuhi dan lalu lintas kembali ke 5%.],
  label: <gbr-25-rilis>,
)

Tahap 5% berjalan tujuh hari. Tahap ini sekaligus menjadi A/B test: sekitar 15.000 pertanyaan cukup untuk melihat bahwa eskalasi v2 berada di 9,4%, lebih rendah dari v1. Pada hari ke-7, v2 naik ke 25%.

Dua hari kemudian, tanggal 25 April, Lumbung menjalankan promo gajian. TTFT p95 v2 naik ke 2,9 detik, dan _feature flag_ otomatis mengembalikan v2 ke 5%. Penyebabnya ternyata bukan di Tanya Lumbung. v2 saat itu memakai _reranker_ bersama milik tim Katalog & Pencarian, dan pencarian produk melonjak saat promo. Antrean di GPU _reranker_ membuat retrieval Tanya Lumbung naik dari 160 ms ke lebih dari satu detik. Ini kasus klasik untuk pola Bulkhead di #bab(13). Tanya Lumbung lalu mendapat _deployment_ _reranker_ sendiri di dua GPU. Itulah asal baris GPU di @tbl-25-biaya. Pada hari ke-12 v2 kembali ke 25%, dan pada hari ke-18 menjadi 100%. Dua minggu kemudian, tim mematikan v1 dan menghapus kodenya dari _service_ Dukungan Pelanggan. Langkah terakhir ini sering terlupa. Tanpa langkah itu, perpindahan seperti pola Strangler Fig di #bab(17) tidak pernah benar-benar selesai.

== Bulan pertama di produksi

Rilis 100% bukan akhir pekerjaan. Bulan pertama, Mei 2026, membawa dua insiden. Keduanya terjadi di jalur yang jarang dilewati dan tidak tertangkap oleh evaluasi.

#insiden(judul: [Status pengiriman yang dikarang])[
  Pada 12 Mei 2026, API Pesanan melambat selama hampir lima jam karena migrasi basis data yang berjalan lebih lama dari rencana. Banyak panggilan `cek_status_pesanan` berakhir dengan _timeout_. Versi awal _tool_ mengembalikan `{"error": "timeout"}`. Model membaca _error_ itu, lalu tetap menjawab dengan kalimat yang terdengar meyakinkan: "Pesanan Anda sedang dalam perjalanan dan diperkirakan tiba besok." Sekitar 1.900 pelanggan menerima jawaban karangan seperti ini.

  Perbaikannya ada di tiga lapisan. Tim mengganti pesan _error_ dari _tool_ dengan kode yang jelas, `data_pesanan_belum_bisa_diambil`, dan instruksi sistem kini menyebut apa yang harus dikatakan saat kode itu muncul. Tim juga memasang Circuit Breaker di depan API Pesanan (#bab(13)). Saat terbuka, _router_ tidak menawarkan _tool_ sama sekali, dan jawabannya memakai templat. Pemeriksaan keluaran juga menolak jawaban yang menyebut status pengiriman jika tidak ada hasil _tool_ yang berhasil. Tiga puluh kasus kegagalan _tool_ di himpunan evaluasi lahir dari insiden ini.
]

#insiden(judul: [Kebijakan lama di _semantic cache_])[
  Pada 20 Mei 2026, batas minimal belanja untuk gratis ongkos kirim naik dari Rp100.000 menjadi Rp150.000. Dokumen kebijakan di CMS berubah pukul 10.00, dan indeks ikut diperbarui dalam lima menit. Namun Tanya Lumbung tetap menjawab "Rp100.000" untuk pertanyaan "minimal belanja untuk gratis ongkir berapa?" selama hampir enam jam.

  Penyebabnya ada di _semantic cache_ dari #bab(23). Pada v1, _cache_ dikosongkan saat _event_ `DokumenDiperbarui` tiba. Saat pindah ke v2, nama _topic_ Kafka berubah, tetapi konsumen pengosong _cache_ masih mendengarkan _topic_ lama. Tidak ada yang gagal secara terlihat. _Cache_ hanya berhenti dikosongkan, dan jawaban lama bertahan sampai umurnya habis.

  Tim menambahkan tes di _staging_ yang menerbitkan _event_ palsu lalu memeriksa bahwa _cache_ benar-benar kosong. Setiap entri _cache_ kini juga menyimpan versi dokumen sumbernya. Saat membaca entri, _cache_ membandingkan versi itu dengan versi di indeks dan mengabaikan entri yang basi. Jalur pengosongan _cache_ sekarang diuji sama ketatnya dengan jalur utama.
]

Kedua insiden punya pola yang sama. Jalur utama sudah diuji dengan baik. Yang gagal adalah jalur saat sesuatu tidak berjalan semestinya: _tool_ yang lambat dan _event_ yang tidak sampai. Pada sistem AI, kegagalan di jalur seperti ini lebih berbahaya, karena model tetap menghasilkan jawaban yang terdengar benar. Sistem biasa yang gagal biasanya menampilkan _error_. Sistem LLM yang gagal sering menampilkan jawaban.

Di luar dua insiden itu, angka bulan pertama mendekati target. TTFT p95 berada di 1,2 detik. Tingkat eskalasi turun ke 8,7%, dan skor _faithfulness_ dari sampel mingguan 96%. Biaya model rata-rata Rp71 per pertanyaan. Satu target belum tercapai: ketersediaan bulan Mei hanya 99,3%, karena hampir lima jam insiden API Pesanan ikut terhitung. Tim tidak mengubah targetnya. Mereka memasukkan tes kegagalan untuk setiap dependensi ke rencana bulan berikutnya, lalu mengukur ulang pada Juni.

== Setelah buku ini

Tanya Lumbung v2 bukan versi terakhir. Saat Anda membaca ini, sebagian modelnya mungkin sudah diganti dan sebagian keputusannya sudah ditinjau ulang. Arsitektur yang baik tidak diukur dari berapa lama ia bertahan tanpa perubahan, tetapi dari seberapa murah ia diubah saat keadaan berubah.

Menurut pengalaman saya, cara belajar yang paling berguna cukup sederhana. Baca laporan insiden, terutama milik tim Anda sendiri, dan tanyakan keputusan desain mana yang membuat insiden itu mungkin terjadi. Buka lagi ADR lama setahun kemudian dan lihat mana yang terbukti benar. Baca sumber aslinya, bukan hanya ringkasannya; sebagian besar makalah yang dikutip di buku ini bisa dibaca dalam satu sore. Terakhir, jelaskan sistem Anda kepada rekan dari tim lain dengan satu diagram. Bagian yang sulit dijelaskan biasanya bagian yang paling perlu diperbaiki.

#daftar-periksa(
  [Apakah setiap target kualitas punya cara ukur dan pemilik?],
  [Apakah keputusan yang mahal jika salah sudah ditulis sebagai ADR, lengkap dengan syarat peninjauan ulangnya?],
  [Apakah ada diagram konteks dan kontainer yang masih sesuai dengan sistem yang berjalan?],
  [Apakah _tool_ berjalan dengan hak pengguna, dan apakah hasilnya dipangkas ke _field_ yang benar-benar dibutuhkan?],
  [Apa yang dikatakan sistem saat _tool_ gagal? Apakah kasus itu ada di himpunan evaluasi?],
  [Apakah kriteria lanjut dan mundur rilis ditulis sebelum rilis dimulai?],
  [Apakah jalur pengosongan _cache_ dan jalur _event_ lain diuji seperti jalur utama?],
)

#latihan(
  [Gambar diagram kontainer untuk satu fitur AI di tempat kerja Anda. Tandai komponen mana yang dimiliki tim lain, dan tulis apa yang terjadi jika masing-masing mati.],
  [Tulis satu ADR lagi untuk Tanya Lumbung v2: apakah riwayat percakapan perlu dipakai untuk personalisasi jawaban? Pertimbangkan privasi, biaya token, dan kualitas.],
  [Tambahkan _tool_ `riwayat_pesanan` ke @kode-25-tool. Tentukan argumennya, batas jumlah pesanan yang dikembalikan, dan _field_ apa saja yang boleh dikirim ke model.],
  [Hitung ulang @tbl-25-biaya jika volume naik dua kali lipat. Komponen mana yang naik lurus, dan mana yang hampir tetap?],
  [Susun kriteria lanjut dan mundur untuk rilis bertahap fitur AI berikutnya di tempat Anda. Berapa lama setiap tahap harus berjalan supaya datanya cukup?],
)

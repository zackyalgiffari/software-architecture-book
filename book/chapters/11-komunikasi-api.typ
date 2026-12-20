#import "../template.typ": *
#import "../components.typ": *
#import "../diagrams.typ": *

= Komunikasi dan API <bab-11>

Pada Agustus 2024, tim Pengiriman Lumbung merapikan API mereka. Status pengiriman `DIKIRIM` dipecah menjadi dua: `DIJEMPUT_KURIR` dan `DALAM_PERJALANAN`. Perubahan itu masuk akal. Kurir memang melaporkan dua tahap itu secara terpisah, dan pelanggan ingin tahu bedanya.

Sore harinya, keluhan mulai masuk. Halaman lacak pesanan di aplikasi Android versi lama menampilkan layar kosong. Aplikasi itu hanya mengenal lima nilai status dan berhenti merender saat menerima nilai keenam. Sekitar 18% pengguna masih memakai versi lama itu, dan mereka tidak bisa dipaksa memperbarui aplikasi dalam semalam.

Tidak ada yang menulis kode buruk di cerita ini. Masalahnya ada di kontrak. Tim Pengiriman menganggap API itu milik mereka sendiri. Bagi aplikasi Android yang sudah terpasang di ponsel pembeli, API itu janji yang tidak boleh berubah diam-diam. Begitu sistem terdiri atas beberapa _service_, cara bagian-bagiannya berbicara dan janji yang mereka buat satu sama lain menjadi keputusan arsitektur.

Setelah bab ini, Anda akan bisa memilih antara komunikasi sinkron dan asinkron, merancang REST API yang bisa berubah tanpa merusak klien, dan menimbang REST, gRPC, serta GraphQL. Anda juga akan bisa membuat _webhook_ yang aman dikirim ulang dan menempatkan API gateway serta Backend for Frontend di tempat yang tepat.

== Sinkron atau asinkron

Pertanyaan pertama dalam setiap komunikasi antar-_service_ adalah apakah pemanggil menunggu jawaban. Pada komunikasi sinkron, pemanggil mengirim permintaan lalu berhenti sampai jawabannya datang. Pada komunikasi asinkron, pemanggil menitipkan pesan lalu melanjutkan pekerjaannya. Penerima memproses pesan itu nanti, bisa sedetik kemudian, bisa sepuluh menit kemudian.

Komunikasi sinkron lebih mudah dipahami. Alurnya terlihat di satu tempat, dan _error_ langsung kembali ke pemanggil. Harganya adalah _coupling_ waktu: pemanggil hanya bisa bekerja jika penerima sedang hidup dan cepat. Misalkan checkout memanggil lima _service_ secara berurutan dan masing-masing tersedia 99,9% waktu. Ketersediaan gabungannya paling tinggi sekitar 99,5%, atau hampir empat jam gangguan per bulan. Latensinya juga ikut dijumlahkan.

Komunikasi asinkron memutus ikatan waktu itu. _Service_ Notifikasi boleh mati sepuluh menit tanpa mengganggu checkout, karena _event_ `PesananDibayar` menunggu di Kafka sampai Notifikasi hidup lagi. Harganya, alur menjadi tersebar dan hasilnya tidak langsung terlihat. Anda juga harus mengurus pesan yang datang dua kali atau terlambat (#bab(8)).

Lumbung memakai aturan yang sederhana. Jika pemanggil butuh jawaban untuk melanjutkan langkahnya, pakai sinkron. Checkout harus tahu stok tersedia sebelum menagih pembayaran. Jika pemanggil hanya memberi tahu bahwa sesuatu sudah terjadi, pakai asinkron. Checkout tidak perlu menunggu email konfirmasi terkirim.

=== Antrean dan pub/sub

Komunikasi asinkron sendiri punya dua bentuk. Pada antrean, setiap pesan diproses oleh tepat satu konsumen. Bentuk ini cocok untuk membagi pekerjaan, misalnya 40 _worker_ yang bergantian membuat gambar mini produk. Pada pub/sub (_publish-subscribe_), setiap penerima yang berlangganan sebuah topik mendapat salinan pesannya sendiri. Bentuk ini cocok untuk _event_: `PesananDibuat` dibaca oleh Notifikasi, Promo, dan gudang data secara terpisah. Kafka mendukung keduanya lewat _consumer group_, yang dibahas di #bab(8).

== Merancang REST API

REST adalah gaya arsitektur yang dirumuskan Roy Fielding dalam disertasinya.#footnote[Roy T. Fielding, "Architectural Styles and the Design of Network-based Software Architectures", disertasi doktoral, University of California, Irvine, 2000.] Dalam percakapan sehari-hari, "REST API" biasanya berarti API berbasis HTTP yang memakai _resource_, metode HTTP, dan kode status secara konsisten. Buku ini memakai arti praktis itu.

_Resource_ adalah benda yang dikelola API, ditulis sebagai kata benda: `/pesanan`, `/pesanan/{id}`, `/pemasok/{id}/produk`. Aksi diungkapkan lewat metode HTTP, bukan lewat nama URL. Pesanan baru dibuat dengan `POST /pesanan`, bukan `POST /buatPesanan`. Untuk aksi yang tidak cocok dengan pola baca-tulis biasa, Lumbung memakai _sub-resource_. Membatalkan pesanan ditulis `POST /pesanan/{id}/pembatalan`. Pembatalan diperlakukan sebagai benda baru, lengkap dengan alasan dan waktunya.

Metode HTTP membawa janji yang dipakai oleh klien, _proxy_, dan pustaka _retry_.#footnote[R. Fielding, M. Nottingham, dan J. Reschke (ed.), RFC 9110, "HTTP Semantics", IETF, Juni 2022.] @tbl-11-metode merangkumnya. "Aman" berarti tidak mengubah data. Idempoten berarti mengirim permintaan yang sama dua kali memberi efek yang sama di server dengan mengirimnya sekali (#bab(10)).

#figure(
  table(
    columns: (0.7fr, 0.6fr, 0.8fr, 2fr),
    [Metode], [Aman], [Idempoten], [Dipakai di Lumbung untuk],
    [`GET`], [Ya], [Ya], [Membaca _resource_. Boleh di-_cache_ dan diulang kapan saja.],
    [`POST`], [Tidak], [Tidak], [Membuat pesanan, memicu proses. Wajib membawa `Idempotency-Key` (#bab(10)).],
    [`PUT`], [Tidak], [Ya], [Mengganti seluruh isi, misalnya alamat kirim tersimpan.],
    [`PATCH`], [Tidak], [Tidak], [Mengubah sebagian _field_, misalnya jumlah item di keranjang.],
    [`DELETE`], [Tidak], [Ya], [Menghapus, misalnya produk dari daftar favorit.],
  ),
  caption: [Janji setiap metode HTTP.],
) <tbl-11-metode>

Janji yang paling sering dilanggar adalah `GET` yang mengubah data. Jika `GET /keranjang/kosongkan` benar-benar mengosongkan keranjang, fitur _prefetch_ di _browser_ bisa menghapus keranjang pengguna tanpa sengaja. Pustaka _retry_ juga akan mengulang `GET` tanpa ragu, karena mengira permintaan itu aman.

=== Kode status yang jujur

Kode status memberi tahu klien apa yang harus dilakukan selanjutnya. Kelompok 4xx berarti kesalahan ada di permintaan, sehingga mengulang permintaan yang sama umumnya tidak menolong. Kelompok 5xx berarti kesalahan ada di server, sehingga mengulang nanti mungkin berhasil. Perbedaan ini menentukan perilaku _retry_ di seluruh sistem (#bab(13)).

Beberapa kode yang sering dipakai Lumbung adalah `201` untuk pesanan baru dan `202` untuk pekerjaan yang diproses nanti, misalnya impor katalog pemasok. Kode `409` dipakai saat stok sudah habis ketika dibayar. Kode `422` dipakai untuk data yang bentuknya benar tetapi isinya tidak masuk akal. Kode `429` dikirim saat klien melewati batas laju. Kode ini pengecualian di kelompok 4xx: klien boleh mencoba lagi setelah jeda yang disebut di _header_ `Retry-After`.

Kesalahan yang paling merusak adalah membalas `200 OK` dengan `{"sukses": false}` di dalam isi respons. Klien, _proxy_, dan dasbor metrik akan menghitungnya sebagai keberhasilan. Lumbung pernah punya _endpoint_ seperti ini di modul Promo. Dasbor menunjukkan tingkat _error_ 0% selama dua hari, padahal 30% klaim voucher gagal.

=== Satu format error untuk semua service

Dulu setiap tim di Lumbung punya format _error_ sendiri. Katalog mengembalikan `{"error": "..."}`, Pembayaran memakai `{"code": 4012, "msg": "..."}`, dan Pesanan memakai format bawaan FastAPI. Aplikasi mobile akhirnya punya tiga cara membaca _error_.

RFC 9457 memberi satu format standar yang disebut _Problem Details_.#footnote[M. Nottingham, E. Wilde, dan S. Dalal, RFC 9457, "Problem Details for HTTP APIs", IETF, Juli 2023. RFC ini menggantikan RFC 7807.] Respons _error_ memakai tipe media `application/problem+json` dan berisi beberapa anggota baku: `type`, `title`, `status`, `detail`, dan `instance`. Anda boleh menambah anggota sendiri. Lumbung menambahkan `kode` yang stabil untuk dibaca mesin dan `trace_id` untuk mempermudah _debugging_ (#bab(15)). @kode-11-problem menunjukkan penerapannya di FastAPI.

#figure(
  ```python
  from fastapi import FastAPI, Request
  from fastapi.responses import JSONResponse
  from pydantic import BaseModel


  class Problem(BaseModel):
      type: str
      title: str
      status: int
      detail: str | None = None
      instance: str | None = None
      kode: str  # tambahan Lumbung: stabil, dibaca mesin
      trace_id: str | None = None  # diisi middleware tracing


  class MasalahDomain(Exception):
      def __init__(
          self, status: int, kode: str, judul: str, detail: str
      ) -> None:
          super().__init__(detail)
          self.status, self.kode = status, kode
          self.judul, self.detail = judul, detail


  app = FastAPI()


  @app.exception_handler(MasalahDomain)
  async def tangani(request: Request, exc: MasalahDomain) -> JSONResponse:
      problem = Problem(
          type=f"https://docs.lumbung.id/masalah/{exc.kode}",
          title=exc.judul,
          status=exc.status,
          detail=exc.detail,
          instance=request.url.path,
          kode=exc.kode,
          trace_id=getattr(request.state, "trace_id", None),
      )
      return JSONResponse(
          problem.model_dump(exclude_none=True),
          status_code=exc.status,
          media_type="application/problem+json",
      )
  ```,
  caption: [Semua _error_ domain diubah menjadi _Problem Details_ di satu tempat.],
  placement: auto,
) <kode-11-problem>

Kode _use case_ cukup melempar `MasalahDomain(409, "stok-habis", ...)`. Perhatikan pembagian peran antara `title` dan `kode`. Teks `title` boleh diubah kapan saja, misalnya saat tim produk memperbaiki kalimatnya. Nilai `kode` tidak boleh berubah, karena aplikasi mobile memakai nilai itu untuk memilih tampilan. Lumbung juga mendaftarkan _handler_ yang sama untuk `RequestValidationError`, sehingga _error_ validasi bawaan FastAPI ikut keluar dalam format ini.

=== Paginasi berbasis kursor

Daftar pesanan sebuah restoran bisa berisi ribuan baris, sehingga API harus mengembalikannya per halaman. Cara yang paling umum adalah _offset_: `GET /pesanan?offset=4000&limit=20`. Cara ini punya dua masalah.

Masalah pertama adalah performa. Untuk `OFFSET 4000`, basis data tetap membaca 4.020 baris lalu membuang 4.000 di antaranya. Semakin dalam halamannya, semakin lambat kuerinya. @gbr-11-paginasi menunjukkan pola ini pada tabel pesanan Lumbung.

Masalah kedua adalah ketepatan. Jika ada pesanan baru masuk saat pengguna berpindah dari halaman 1 ke halaman 2, semua baris bergeser satu posisi. Satu pesanan muncul dua kali. Jika ada pesanan yang dihapus, satu pesanan lain terlewat tanpa ada yang sadar.

#gambar(
  grafik(
    xlabel: [Nomor halaman yang diminta (20 baris per halaman)],
    ylabel: [Waktu kueri (ms)],
    legend: (position: top + left),
    xaxis: (exponent: 0),
    lq.plot((1, 100, 200, 400, 600, 800, 1000), (2, 14, 27, 52, 79, 104, 131), mark: "o", label: [_Offset_]),
    lq.plot((1, 100, 200, 400, 600, 800, 1000), (2, 2.1, 2, 2.2, 2.1, 2.1, 2.2), mark: "s", label: [Kursor]),
  ),
  [Waktu kueri daftar pesanan terhadap kedalaman halaman. Dengan _offset_, waktu naik lurus mengikuti jumlah baris yang dilewati. Dengan kursor, setiap halaman memakai indeks secara langsung. #ilustratif],
  label: <gbr-11-paginasi>,
)

Paginasi berbasis kursor (_keyset pagination_) menyelesaikan kedua masalah itu. Posisi tidak lagi dinyatakan sebagai angka, tetapi sebagai baris terakhir yang sudah dikirim. Halaman berikutnya diminta dengan pesan "beri saya 20 baris setelah baris ini". Kueri seperti ini langsung melompat ke posisi yang tepat lewat indeks, sehingga halaman ke-1.000 secepat halaman pertama. @kode-11-kursor menunjukkan versi Lumbung.

#figure(
  ```python
  @app.get("/v1/pesanan")
  async def daftar_pesanan(
      sesi: Annotated[AsyncSession, Depends(ambil_sesi)],
      pembeli: Annotated[Pembeli, Depends(pembeli_saat_ini)],
      kursor: str | None = None,
      batas: Annotated[int, Query(ge=1, le=100)] = 20,
  ) -> HalamanPesanan:
      kueri = (
          select(Pesanan)
          .where(Pesanan.pembeli_id == pembeli.id)
          .order_by(Pesanan.dibuat_pada.desc(), Pesanan.id.desc())
          .limit(batas + 1)  # satu baris ekstra: ada halaman berikutnya?
      )
      if kursor:
          waktu, id_akhir = baca_kursor(kursor)
          urutan = tuple_(Pesanan.dibuat_pada, Pesanan.id)
          kueri = kueri.where(urutan < (waktu, id_akhir))
      baris = list((await sesi.scalars(kueri)).all())
      ada_lagi = len(baris) > batas
      baris = baris[:batas]
      berikutnya = None
      if ada_lagi:
          berikutnya = buat_kursor(baris[-1].dibuat_pada, baris[-1].id)
      return HalamanPesanan(
          data=[RingkasanPesanan.dari(p) for p in baris],
          kursor_berikutnya=berikutnya,
      )
  ```,
  caption: [Paginasi berbasis kursor. Urutan memakai `id` sebagai pemecah seri agar dua pesanan dengan waktu sama tidak tertukar atau terlewat.],
) <kode-11-kursor>

Kursor punya tiga syarat. Pertama, urutan harus unik. Dua pesanan bisa dibuat pada milidetik yang sama, sehingga `id` ikut menjadi pemecah seri. Kedua, kueri butuh indeks yang cocok, yaitu `(pembeli_id, dibuat_pada, id)`. Ketiga, bagi klien, kursor adalah teks tanpa makna (_opaque_). Isinya JSON yang di-_encode_ base64, tetapi klien tidak boleh membongkar atau menyusunnya sendiri. Dengan begitu Lumbung bebas mengubah isinya kelak.

Paginasi kursor punya harga. Klien tidak bisa melompat langsung ke halaman 37, dan menghitung jumlah total halaman tetap mahal. Untuk daftar yang digulir terus ke bawah, seperti riwayat pesanan di aplikasi, harga ini tidak terasa. Untuk halaman admin yang butuh nomor halaman, Lumbung tetap memakai _offset_, tetapi membatasi kedalamannya sampai 50 halaman.

== Mengubah API tanpa merusak klien

Begitu sebuah API punya pemakai, setiap perubahan adalah negosiasi. Hyrum Wright merumuskan pengamatan yang dikenal sebagai Hukum Hyrum. Jika pemakai sebuah API cukup banyak, setiap perilaku yang bisa diamati akan diandalkan oleh seseorang, apa pun yang tertulis di kontrak.#footnote[Hyrum Wright, "Hyrum's Law", hyrumslaw.com. Pengamatan ini juga dibahas dalam Titus Winters, Tom Manshreck, dan Hyrum Wright, _Software Engineering at Google_, O'Reilly, 2020.] Urutan _field_, format tanggal, bahkan isi pesan _error_ akan dipakai oleh klien yang tidak Anda kenal.

@tbl-11-kompatibel membagi perubahan menjadi dua kelompok. Perubahan di kolom kiri boleh dirilis kapan saja di versi yang sama. Perubahan di kolom kanan butuh versi baru atau masa transisi.

#figure(
  table(
    columns: (1fr, 1fr),
    [Umumnya aman], [Merusak klien],
    [Menambah _field_ baru di respons], [Menghapus atau mengganti nama _field_],
    [Menambah _endpoint_ baru], [Mengubah tipe _field_, misalnya angka menjadi teks],
    [Menambah parameter opsional dengan nilai _default_], [Menambah _field_ wajib di permintaan],
    [Menerima nilai baru di permintaan], [Memperketat validasi yang dulu longgar],
    [Menambah nilai _enum_ di respons, jika klien sudah siap], [Mengubah arti sebuah nilai atau kode status],
  ),
  caption: [Aturan kompatibilitas mundur untuk API Lumbung.],
) <tbl-11-kompatibel>

Insiden di awal bab terjadi di baris terakhir tabel itu: nilai _enum_ baru dikirim ke klien yang belum siap. Menambah nilai _enum_ hanya aman jika klien sudah ditulis untuk menerima nilai yang tidak dikenalnya. Martin Fowler menyebut sikap ini _Tolerant Reader_: klien hanya membaca _field_ yang ia butuhkan, mengabaikan _field_ asing, dan punya perilaku cadangan untuk nilai yang tidak dikenal.#footnote[Martin Fowler, "TolerantReader", martinfowler.com, 2011.] Setelah insiden itu, setiap _enum_ di aplikasi mobile Lumbung punya nilai `TIDAK_DIKENAL` yang ditampilkan sebagai "Sedang diproses". Dokumentasi API juga menulis dengan jelas bahwa daftar status bisa bertambah.

=== Versi API

Jika perubahan yang merusak tidak bisa dihindari, buat versi baru. Lumbung menaruh versi mayor di _path_: `/v1/pesanan` dan `/v2/pesanan`. Pilihan lain adalah menaruh versi di _header_ atau di tipe media. Versi di _path_ paling mudah terlihat di log, _cache_, dan dokumentasi, sehingga Lumbung memilihnya.

Membuat `/v2` itu mudah. Yang sulit adalah mematikan `/v1`. Lumbung menjalankan kedua versi berdampingan minimal enam bulan. Respons `/v1` diberi _header_ `Deprecation` (RFC 9745) dan `Sunset` (RFC 8594) agar klien tahu tanggal penghentiannya. Pemakaian setiap versi dipantau per klien. Versi lama baru dimatikan saat lalu lintasnya di bawah 1%, bukan saat tanggalnya tiba.

== gRPC dan GraphQL

Dua pilihan lain yang sering muncul adalah gRPC dan GraphQL. gRPC cocok untuk panggilan antar-_service_ yang sangat sering. GraphQL cocok untuk klien yang butuh bentuk data berbeda-beda.

=== gRPC untuk panggilan antar-service

gRPC adalah _framework_ RPC yang dibuat Google dan dirilis sebagai proyek terbuka pada 2015. Kontraknya ditulis dalam Protocol Buffers (protobuf), format biner dengan skema yang ketat. Dari berkas `.proto`, alat bantu membuat kode klien dan server untuk banyak bahasa. Panggilan berjalan di atas HTTP/2. Banyak panggilan bisa berbagi satu koneksi, dan _streaming_ dua arah tersedia secara bawaan.

#figure(
  ```protobuf
  syntax = "proto3";
  package lumbung.katalog.v1;

  service Katalog {
    rpc CekHargaStok(CekHargaStokReq) returns (CekHargaStokResp);
    rpc PantauStok(PantauStokReq) returns (stream PerubahanStok);
  }

  message CekHargaStokReq {
    string produk_id = 1;
    int32 jumlah = 2;
    string kota = 3;  // ditambah belakangan; klien lama tetap jalan
    reserved 4;       // field yang sudah dihapus; nomornya terkunci
  }
  ```,
  caption: [Kontrak gRPC antara Pesanan dan Katalog. Nomor _field_, bukan namanya, yang dikirim lewat jaringan.],
) <kode-11-proto>

Lumbung memakai gRPC antara Pesanan dan Katalog. Saat Panen Raya, Pesanan memeriksa harga dan stok ribuan kali per detik. Format biner protobuf lebih kecil daripada JSON dan lebih cepat diurai, dan kode klien yang dibuat otomatis mencegah salah ketik nama _field_. Aturan kompatibilitasnya juga jelas: jangan pernah mengubah atau memakai ulang nomor _field_.

gRPC punya harga. _Browser_ tidak bisa memanggil gRPC secara langsung tanpa lapisan perantara seperti gRPC-Web. Pesan biner tidak bisa dibaca dengan `curl` biasa, sehingga tim butuh alat seperti grpcurl. Ada juga jebakan di _load balancing_. HTTP/2 memakai koneksi yang hidup lama. _Load balancer_ yang hanya melihat koneksi (L4) akan mengirim semua panggilan dari satu pod Pesanan ke pod Katalog yang sama. Lumbung baru menyadarinya saat satu pod Katalog sibuk 90% sementara tiga lainnya hampir menganggur. Perbaikannya adalah _load balancing_ per panggilan (L7), misalnya lewat Envoy, atau _load balancing_ di sisi klien.

=== GraphQL untuk klien yang beragam

GraphQL dirilis Facebook sebagai spesifikasi terbuka pada 2015. GraphQL membalik arah kendali. Klien menulis kueri yang menyebut persis _field_ yang ia butuhkan, lalu server mengembalikan data dengan bentuk yang sama. Satu permintaan bisa mengambil pesanan, item-itemnya, dan nama pemasok setiap item.

Kekuatan ini terasa saat kliennya beragam. Portal pemasok, aplikasi mobile, dan halaman web butuh potongan data yang berbeda dari objek yang sama. Dengan REST, Anda harus memilih antara respons gemuk yang membawa data tak terpakai dan banyak _endpoint_ kecil yang dipanggil berurutan. Dengan GraphQL, setiap klien mengambil yang ia perlukan saja.

Harganya ada di sisi server. Setiap _field_ di GraphQL dijawab oleh fungsi yang disebut _resolver_. Jika kueri meminta 50 pesanan, dan setiap pesanan meminta data pemasoknya, _resolver_ pemasok dipanggil 50 kali. Hasilnya 1 kueri untuk pesanan ditambah 50 kueri untuk pemasok. Pola ini disebut masalah N+1. Solusi bakunya adalah pola DataLoader. Semua permintaan pemasok dalam satu putaran dikumpulkan dulu, lalu diambil dengan satu kueri `WHERE id IN (...)`.

Masalah kedua adalah biaya kueri yang tidak bisa ditebak. Klien bisa menulis kueri bersarang sepuluh tingkat yang membuat server bekerja keras. Karena itu server GraphQL di produksi butuh batas kedalaman dan batas kompleksitas. Setiap _field_ diberi bobot, dan kueri yang total bobotnya melewati anggaran ditolak sebelum dijalankan. Untuk aplikasi milik sendiri, pilihan yang lebih ketat adalah _persisted query_: server hanya menerima kueri yang sudah didaftarkan saat aplikasi dirilis.

#insiden(judul: [Satu kueri, 12.000 kueri SQL])[
  Pada 2024, Lumbung mencoba GraphQL untuk portal pemasok. Tim membuat dasbor yang menampilkan pesanan 30 hari terakhir, lengkap dengan item, produk, dan ulasan setiap produk. Di lingkungan uji dengan 20 pesanan, dasbor terasa cepat.

  Di produksi, seorang distributor besar punya 2.400 pesanan dalam 30 hari. Satu kali membuka dasbor memicu sekitar 12.000 kueri SQL. Latensi p95 portal naik menjadi 9 detik, dan basis data Katalog ikut melambat untuk semua pengguna. Perbaikannya ada tiga: DataLoader untuk setiap relasi, batas kompleksitas per kueri, dan paginasi wajib pada setiap daftar. Pelajarannya, GraphQL memindahkan keputusan "data apa yang diambil" ke klien, sehingga server harus menjaga batasnya sendiri.
]

@tbl-11-gaya merangkum perbandingan ketiga pilihan.

#figure(
  table(
    columns: (0.9fr, 1.3fr, 1.3fr, 1.3fr),
    [Aspek], [REST], [gRPC], [GraphQL],
    [Format], [JSON di atas HTTP], [Protobuf biner di atas HTTP/2], [JSON, biasanya lewat satu _endpoint_ `POST`],
    [Kontrak], [OpenAPI, sering opsional], [Berkas `.proto`, wajib], [Skema GraphQL, wajib],
    [Dari _browser_], [Langsung], [Butuh gRPC-Web], [Langsung],
    [_Cache_ HTTP], [Mudah untuk `GET`], [Tidak ada], [Sulit, perlu _cache_ di klien],
    [_Streaming_], [Lewat SSE atau WebSocket], [Bawaan, dua arah], [Lewat _subscription_],
    [Risiko utama], [Banyak panggilan bolak-balik], [Sulit di-_debug_, _load balancing_], [N+1, kueri mahal],
    [Dipakai Lumbung untuk], [API publik dan sebagian besar API internal], [Pesanan ke Katalog (volume tinggi)], [Tidak dipakai lagi setelah 2024],
  ),
  caption: [REST, gRPC, dan GraphQL.],
) <tbl-11-gaya>

Lumbung akhirnya kembali ke REST untuk portal pemasok, dengan bantuan Backend for Frontend yang dibahas di subbab berikutnya. Keputusan ini bukan penilaian bahwa GraphQL buruk. Dengan tiga klien yang semuanya dibuat oleh tim Lumbung sendiri, keluwesan GraphQL tidak sebanding dengan biaya menjaga batasnya.

== Webhook

_Webhook_ adalah panggilan HTTP yang dikirim sistem Anda ke sistem pihak lain saat sesuatu terjadi. Arahnya terbalik dari API biasa. Bukan pihak lain yang bertanya, tetapi Anda yang memberi tahu. Di Lumbung, sekitar 140 distributor besar menyambungkan sistem gudang mereka. Mereka menerima _webhook_ `pesanan.dibuat` dan `pesanan.dibatalkan`, sehingga tidak perlu menanyakan pesanan baru setiap menit.

_Webhook_ membawa tiga masalah. Penerima harus yakin pesan itu benar-benar dari Lumbung. Penerima bisa sedang mati, sehingga pesan harus dikirim ulang. Pengiriman ulang berarti penerima bisa menerima pesan yang sama lebih dari sekali.

Masalah pertama diselesaikan dengan tanda tangan HMAC. Lumbung berbagi satu kunci rahasia dengan setiap pemasok. Sebelum mengirim, Lumbung menghitung HMAC-SHA256 dari gabungan waktu kirim dan isi pesan, lalu menaruh hasilnya di _header_. Penerima menghitung ulang dengan kunci yang sama. Jika hasilnya cocok, pesan itu memang dari Lumbung dan tidak diubah di jalan. Waktu kirim ikut ditandatangani supaya pesan lama yang direkam penyerang tidak bisa dikirim ulang. Penerima menolak pesan yang umurnya lebih dari lima menit. @kode-11-webhook menunjukkan fungsi tanda tangan dan contoh penerimanya.

#figure(
  ```python
  import hashlib
  import hmac
  import time


  def tanda_tangan(rahasia: bytes, waktu: int, body: bytes) -> str:
      pesan = f"{waktu}.".encode() + body
      return hmac.new(rahasia, pesan, hashlib.sha256).hexdigest()


  # Contoh penerima di dokumentasi Lumbung untuk pemasok
  @app.post("/webhook/lumbung", status_code=204)
  async def terima_webhook(request: Request) -> None:
      body = await request.body()  # byte mentah, bukan JSON hasil urai
      h = request.headers
      waktu = int(h["Lumbung-Timestamp"])
      if abs(time.time() - waktu) > 300:
          raise HTTPException(400, "Pesan terlalu lama")
      harapan = "v1=" + tanda_tangan(RAHASIA, waktu, body)
      if not hmac.compare_digest(harapan, h["Lumbung-Signature"]):
          raise HTTPException(401, "Tanda tangan tidak cocok")
      # INSERT ... ON CONFLICT DO NOTHING; False jika id sudah ada
      if not await catat_jika_baru(h["Lumbung-Event-Id"]):
          return  # duplikat: jangan diproses lagi, tetap balas sukses
      await antrean_lokal.kirim(body)  # proses nanti, balas secepatnya
  ```,
  caption: [Membuat dan memeriksa tanda tangan _webhook_, lalu menyaring duplikat berdasarkan id _event_.],
  placement: auto,
) <kode-11-webhook>

Dua detail di kode itu mudah hilang saat ditulis ulang. Tanda tangan dihitung dari byte mentah. JSON yang sudah diurai lalu disusun ulang bisa berbeda urutan atau spasinya, sehingga tanda tangannya tidak cocok. Perbandingan memakai `hmac.compare_digest`, yang waktunya tidak bergantung pada posisi karakter pertama yang berbeda. Perbandingan `==` biasa bisa membocorkan informasi lewat waktu respons.

Masalah kedua dan ketiga saling terkait. Lumbung mengirim ulang _webhook_ yang gagal dengan jeda yang makin panjang: 30 detik, 2 menit, 10 menit, 1 jam, lalu 6 jam. Setelah 24 jam, pengiriman berhenti dan _endpoint_ itu ditandai tidak sehat. Pemasok bisa memutar ulang _event_ yang terlewat dari portal. @gbr-11-webhook menunjukkan kasus yang paling licin: penerima sudah memproses pesan, tetapi balasannya hilang di jalan.

#gambar(
  urutan(
    ("Pesanan", "Pengirim", "Pemasok", "Tabel event"),
    (
      ("Pesanan", "Pengirim", "pesanan.dibuat (evt_81)"),
      ("Pengirim", "Pemasok", "POST evt_81"),
      ("Pemasok", "Pengirim", "503", "balas"),
      ("Pengirim", "Pemasok", "+30 dtk: POST ulang"),
      ("Pemasok", "Tabel event", "simpan evt_81"),
      ("Pemasok", "Pengirim", "balasan hilang", "balas"),
      ("Pengirim", "Pemasok", "+2 mnt: POST ulang"),
      ("Pemasok", "Tabel event", "evt_81 sudah ada"),
      ("Pemasok", "Pengirim", "204, tidak diproses", "balas"),
    ),
    lebar-kolom: 32mm,
  ),
  [_Webhook_ dengan pengiriman ulang. Percobaan kedua sebenarnya berhasil, tetapi pengirim tidak tahu. Penerima yang mencatat id _event_ bisa menerima percobaan ketiga dengan aman.],
  label: <gbr-11-webhook>,
)

Karena pengiriman ulang, urutan kedatangan juga tidak dijamin. _Webhook_ `pesanan.dibatalkan` bisa tiba lebih dulu daripada percobaan ulang `pesanan.dibuat`. Karena itu setiap _payload_ Lumbung membawa `versi` pesanan. Penerima mengabaikan _event_ yang versinya lebih lama dari yang sudah ia simpan.

== API gateway dan Backend for Frontend

Pada 2024, aplikasi mobile Lumbung memanggil _service_ secara langsung. Halaman detail pesanan memanggil tujuh _endpoint_ di empat _service_. Di jaringan seluler yang lambat, tujuh panggilan itu butuh lebih dari tiga detik. Setiap _service_ juga harus memeriksa token, membatasi laju, dan mencatat log dengan caranya sendiri.

API gateway adalah satu pintu masuk untuk semua lalu lintas dari luar. Ia mengurus hal-hal yang sama untuk semua _service_: TLS, verifikasi token (#bab(14)), pembatasan laju (#bab(13)), _routing_, dan pencatatan. Contohnya Kong, Envoy, atau layanan gateway milik penyedia _cloud_.

Gateway tidak menyelesaikan masalah tujuh panggilan tadi. Untuk itu Lumbung memakai pola Backend for Frontend (BFF) yang dipopulerkan Sam Newman.#footnote[Sam Newman, "Pattern: Backends For Frontends", samnewman.io, 2015.] BFF adalah _service_ kecil yang dibuat khusus untuk satu jenis antarmuka pengguna. Pemiliknya adalah tim yang membuat antarmuka itu. BFF Mobile menggabungkan tujuh panggilan tadi menjadi satu _endpoint_, `GET /layar/detail-pesanan/{id}`. Panggilan ke _service_ di belakangnya berjalan paralel di dalam pusat data. Latensi halaman itu turun dari 3,1 detik menjadi 450 ms. @gbr-11-bff menunjukkan susunannya. Mitra yang memakai API publik masuk lewat gateway yang sama, tetapi tanpa BFF.

#gambar(
  arsitektur(
    spacing: (10mm, 5mm),
    aktor((0, 0), [Web pembeli]),
    aktor((0, 1), [Aplikasi mobile]),
    aktor((0, 2), [Portal pemasok]),
    svc((1, 1), [API Gateway], ket: [TLS, token,\ batas laju, _routing_]),
    svc((2, 0), [BFF Web]),
    svc((2, 1), [BFF Mobile]),
    svc((2, 2), [BFF Pemasok]),
    svc((3, -0.5), [Katalog]),
    svc((3, 0.5), [Pesanan]),
    svc((3, 1.5), [Pengiriman]),
    svc((3, 2.5), [Pembayaran]),
    node((2, -0.75), text(fill: rgb("#6b3fc4"), weight: "semibold")[dimiliki tim antarmuka]),
    edge((0, 0), (1, 1), "-|>"),
    edge((0, 1), (1, 1), "-|>"),
    edge((0, 2), (1, 1), "-|>"),
    edge((1, 1), (2, 0), "-|>"),
    edge((1, 1), (2, 1), "-|>"),
    edge((1, 1), (2, 2), "-|>"),
    edge((2, 0), (3, -0.5), "-|>"),
    edge((2, 0), (3, 0.5), "-|>"),
    edge((2, 1), (3, 0.5), "-|>"),
    edge((2, 1), (3, 1.5), "-|>"),
    edge((2, 2), (3, 1.5), "-|>"),
    edge((2, 2), (3, 2.5), "-|>"),
  ),
  [API gateway dan Backend for Frontend di Lumbung. Gateway mengurus hal yang sama untuk semua klien. Setiap BFF menyusun data untuk satu jenis antarmuka dan dimiliki tim yang membuat antarmuka itu. Hanya sebagian panggilan yang digambar.],
  label: <gbr-11-bff>,
)

Lumbung memegang dua aturan agar susunan ini tidak membusuk. Aturan pertama: gateway tidak boleh berisi logika bisnis. James Lewis dan Martin Fowler menyebut prinsip ini _smart endpoints and dumb pipes_.#footnote[James Lewis dan Martin Fowler, "Microservices", martinfowler.com, 2014.] Begitu gateway mulai menghitung diskon atau memeriksa stok, ia menjadi _monolith_ baru yang harus dirilis setiap kali aturan bisnis berubah.

Aturan kedua: BFF hanya menyusun dan menyaring data untuk tampilan. Aturan domain, seperti batas pembatalan pesanan, tetap tinggal di _service_ pemiliknya. Jika dua BFF mulai menulis logika yang sama, logika itu sudah salah tempat dan harus pindah ke _service_.

#tradeoff(judul: [Satu BFF per pengalaman, bukan per perangkat])[
  BFF menambah satu lompatan jaringan dan satu _service_ untuk dirawat. Jika jumlahnya mengikuti jumlah perangkat (iOS, Android, tablet, web desktop, web seluler), tim akan merawat lima BFF yang isinya hampir sama. Lumbung menghitung BFF berdasarkan pengalaman pengguna yang benar-benar berbeda. Pembeli di web dan pembeli di mobile melihat hal yang mirip tetapi dirilis oleh tim berbeda, sehingga mendapat dua BFF. Aplikasi Android dan iOS berbagi satu BFF Mobile.
]

== Kontrak sebagai artefak

FastAPI membuat dokumen OpenAPI secara otomatis dari _type hints_ dan model Pydantic. Dokumen ini bisa diambil dari `/openapi.json` atau dihasilkan dari kode lewat `app.openapi()`. Lumbung menyimpan hasilnya sebagai berkas di repositori setiap kali API berubah. Perubahan kontrak jadi terlihat sebagai _diff_ di _pull request_. Peninjau bisa bertanya "apakah ini merusak klien?" sebelum kode digabung.

CI menjalankan dua pengecekan pada berkas itu. Pertama, alat pembanding OpenAPI seperti oasdiff menandai perubahan yang merusak, misalnya _field_ yang hilang atau tipe yang berubah. Kedua, klien TypeScript untuk web dan Kotlin untuk Android dibuat ulang dari dokumen yang sama. Kesalahan tipe muncul saat kompilasi, bukan di tangan pengguna.

OpenAPI hanya menjelaskan apa yang ditawarkan penyedia. Ia tidak tahu bagian mana yang benar-benar dipakai klien. _Contract testing_ mengisi celah itu. Pada _consumer-driven contract_, setiap klien menuliskan harapannya sebagai tes, misalnya "saya memanggil `GET /v1/pesanan/{id}` dan butuh _field_ `status` serta `total`".#footnote[Ian Robinson, "Consumer-Driven Contracts: A Service Evolution Pattern", martinfowler.com, 2006.] Tes itu dijalankan di _pipeline_ milik penyedia. Jika tim Pengiriman mengubah sesuatu yang diandalkan aplikasi _mobile_, _pipeline_ Pengiriman gagal sebelum rilis. Salah satu alat untuk pola ini adalah Pact.

Seandainya Lumbung sudah punya tes kontrak pada Agustus 2024, insiden status pengiriman tidak akan lolos. Tes milik tim Mobile akan menyatakan "nilai `status` harus salah satu dari lima nilai ini". _Pipeline_ Pengiriman gagal, dan kedua tim berbicara sebelum perubahan dirilis, bukan sesudahnya.

#ai-corner(judul: [Mengalirkan jawaban LLM ke _browser_])[
  Jawaban LLM keluar sedikit demi sedikit. Jawaban lengkap Tanya Lumbung bisa butuh 8 detik, padahal token pertamanya sudah siap dalam 0,8 detik. Karena itu jawaban dikirim sebagai aliran. Server-Sent Events (SSE) adalah cara yang paling sederhana. Server menjaga satu respons HTTP tetap terbuka dan terus menulis baris `data: ...` yang diakhiri baris kosong. SSE hanya berjalan satu arah, dari server ke _browser_, dan itu cukup untuk jawaban LLM.

  Empat hal perlu diatur supaya aliran itu benar-benar sampai ke pengguna. Pertama, setiap lapisan di antara server dan _browser_ harus meneruskan data tanpa menahannya. Nginx, misalnya, menampung respons di _buffer_ kecuali fitur itu dimatikan, sehingga pengguna melihat jawaban muncul sekaligus di akhir. Kedua, _load balancer_ punya _idle timeout_. Jawaban yang lama berpikir sebelum token pertama bisa diputus di tengah jalan, kecuali server mengirim baris komentar SSE secara berkala. Ketiga, API `EventSource` di _browser_ hanya mendukung `GET` tanpa _header_ tambahan. Tanya Lumbung memakai `fetch` dengan pembaca aliran supaya bisa mengirim pertanyaan lewat `POST` dan token autentikasi lewat _header_. Keempat, akhir aliran harus jelas. Tanya Lumbung menutup aliran dengan _event_ `selesai`, sehingga klien bisa membedakan jawaban yang tuntas dari koneksi yang putus. Kode _endpoint_ SSE di FastAPI ada di #bab(18).
]

#ai-corner(judul: [Skema tool adalah API dengan klien yang tidak biasa])[
  Saat LLM memanggil _tool_, skema _tool_ berfungsi sebagai kontrak API. Kliennya adalah model. Lumbung mendefinisikan argumen setiap _tool_ dengan model Pydantic, lalu membuat JSON Schema darinya dengan `model_json_schema()`. Skema itu masuk ke `ToolSpec` (#bab(18)).

  Aturan kompatibilitas mundur tetap berlaku. Mengganti nama argumen `nomor_pesanan` menjadi `id_pesanan` merusak contoh di _prompt_, data evaluasi, dan riwayat percakapan yang masih menyimpan panggilan lama. Deskripsi _tool_ juga bagian dari kontrak, karena model memilih _tool_ berdasarkan teks itu. Mengubah satu kalimat deskripsi bisa mengubah kapan _tool_ dipanggil. Lumbung memperlakukan perubahan skema dan deskripsi _tool_ seperti perubahan API: lewat review, dengan versi, dan diuji dengan himpunan evaluasi sebelum dirilis (#bab(21)).
]

#daftar-periksa(
  [Untuk setiap panggilan antar-_service_, apakah pemanggil benar-benar butuh jawaban saat itu juga? Jika tidak, bisakah diganti _event_?],
  [Apakah semua _error_ memakai satu format, misalnya _Problem Details_, dengan `kode` yang stabil untuk dibaca mesin?],
  [Apakah setiap `POST` yang mengubah data bisa diulang dengan aman lewat `Idempotency-Key`?],
  [Apakah daftar yang bisa tumbuh besar memakai paginasi kursor dengan urutan yang unik?],
  [Apakah klien siap menerima _field_ dan nilai _enum_ yang belum ia kenal?],
  [Apakah perubahan kontrak terlihat di _pull request_ dan dicek otomatis oleh CI?],
  [Apakah _webhook_ ditandatangani, membawa id _event_, dan punya jadwal kirim ulang yang terdokumentasi?],
  [Apakah gateway dan BFF bebas dari aturan bisnis?],
)

#latihan(
  [Ambil satu API yang Anda kelola. Cari tiga perilaku yang tidak tertulis di dokumentasi tetapi mungkin diandalkan klien, misalnya urutan hasil atau format tanggal. Apa yang terjadi jika masing-masing berubah?],
  [Ubah @kode-11-kursor agar bisa mengurutkan berdasarkan total belanja, bukan waktu. Apa yang harus berubah di kursor dan di indeks basis data?],
  [Gambar _sequence diagram_ untuk kasus _webhook_ `pesanan.dibatalkan` yang tiba sebelum `pesanan.dibuat`. Bagaimana penerima harus bersikap pada setiap pesan?],
  [Tulis ADR singkat untuk memilih antara REST dan gRPC pada satu panggilan antar-_service_ di sistem Anda. Sertakan dampaknya pada _load balancing_ dan _debugging_.],
  [Rancang skema _tool_ `cek_status_pesanan` sebagai model Pydantic. Tulis dua perubahan yang aman dan dua perubahan yang merusak untuk skema itu.],
)

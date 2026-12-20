#import "../template.typ": *
#import "../components.typ": *
#import "../diagrams.typ": *

= Microservices <bab-07>

Pada akhir 2023, aplikasi Lumbung sudah berbentuk _modular monolith_ dengan sembilan modul (#bab(6)). Batas kodenya diperiksa mesin, dan batas datanya dijaga hak akses basis data. Namun ada tiga masalah yang tidak bisa diselesaikan dengan batas modul.

Masalah pertama adalah antrean rilis. Semua tim berbagi satu _pipeline_ dan satu jadwal rilis, dua kali seminggu. Satu tes yang gagal di modul Promo menahan perubahan milik empat tim lain. Rata-rata waktu dari _merge_ sampai produksi untuk tim Pembayaran mencapai empat hari.

Masalah kedua adalah kegagalan yang menular. Pada Desember 2023, sebuah perubahan di modul Promo membocorkan memori. Setiap proses aplikasi kehabisan memori kira-kira setiap 40 menit, lalu dijalankan ulang. Checkout yang sedang berjalan di proses itu ikut gagal. Malam itu sekitar 900 checkout gagal karena kode yang tidak ada hubungannya dengan checkout.

Masalah ketiga datang dari luar. Penyedia pembayaran mewajibkan audit keamanan untuk semua kode yang bisa menyentuh data pembayaran. Karena kode Pembayaran berjalan di proses yang sama dengan modul lain, auditor meminta seluruh aplikasi diperiksa.

Ketiga masalah ini punya akar yang sama: semua modul berbagi satu unit _deployment_. Bab ini membahas apa yang terjadi saat unit itu dipecah. Setelah membaca bab ini, Anda akan bisa menilai apakah organisasi Anda siap untuk _microservices_ dan memecah sistem menurut kemampuan bisnis. Anda juga akan bisa menjaga kepemilikan data dan menulis kerangka _service_ yang menyala dan berhenti dengan rapi.

== Apa yang dimaksud dengan microservices

Istilah _microservices_ dipopulerkan oleh James Lewis dan Martin Fowler pada 2014.#footnote[James Lewis dan Martin Fowler, "Microservices", martinfowler.com, 2014.] Mereka menggambarkannya sebagai cara membangun satu aplikasi dari sekumpulan _service_ kecil. Setiap _service_ berjalan di prosesnya sendiri dan berkomunikasi lewat mekanisme ringan, biasanya HTTP. Setiap _service_ dibangun di sekitar satu kemampuan bisnis dan bisa dirilis sendiri lewat proses otomatis.

Lewis dan Fowler juga mencatat sembilan ciri yang sering muncul bersama gaya ini.

1. Komponen berupa _service_ yang dirilis sendiri, bukan pustaka yang digabung saat _build_.
2. Tim dan _service_ disusun menurut kemampuan bisnis, bukan menurut lapisan teknis.
3. Tim memegang produknya seumur hidup, bukan menyerahkannya setelah proyek selesai.
4. Logika ada di _service_, sedangkan jalur pengirimnya sederhana (_smart endpoints and dumb pipes_).
5. Tata kelola tersebar. Setiap tim boleh memilih alat yang paling cocok.
6. Data tersebar. Setiap _service_ mengelola datanya sendiri.
7. Infrastruktur diotomasi, terutama pengujian dan _deployment_.
8. Kegagalan dianggap pasti terjadi, sehingga setiap _service_ dirancang untuk menghadapinya.
9. Desainnya terus berubah. _Service_ boleh dipecah, digabung, atau dibuang.

Dari kesembilan ciri itu, yang paling menentukan adalah kemampuan dirilis sendiri (_independent deployability_). Sam Newman menjadikannya inti definisi: _microservices_ adalah _service_ yang bisa dirilis secara mandiri dan dimodelkan di sekitar satu domain bisnis.#footnote[Sam Newman, _Building Microservices_, edisi ke-2, O'Reilly, 2021.] Jika mengubah satu _service_ berarti ikut merilis tiga _service_ lain, Anda belum mendapat manfaat utamanya. Biayanya sudah Anda bayar.

Kata "micro" sering menyesatkan. Ukuran _service_ tidak diukur dari jumlah baris kode. Di Lumbung, Pengiriman berisi sekitar 40.000 baris kode, sedangkan Notifikasi hanya 3.000 baris. Keduanya berukuran tepat, karena masing-masing dimiliki satu tim dan bisa dirilis sendiri. Ukuran yang lebih berguna dibahas nanti di bab ini. @tbl-07-gaya membandingkan tiga bentuk yang sudah dilalui Lumbung.

#figure(
  table(
    columns: (1fr, 1fr, 1.15fr, 1.15fr),
    [Aspek], [_Monolith_], [_Modular monolith_], [_Microservices_],
    [Unit rilis], [Satu aplikasi], [Satu aplikasi], [Satu per _service_],
    [Batas antarbagian], [Konvensi, sering bocor], [API publik modul, diperiksa mesin], [Jaringan dan kontrak API],
    [Data], [Satu skema bersama], [Skema per modul], [Basis data per _service_],
    [Panggilan antarbagian], [Fungsi, mikrodetik], [Fungsi, mikrodetik], [Jaringan, milidetik, bisa gagal],
    [Transaksi lintas bagian], [Mudah], [Bisa, tetapi dihindari], [Tidak ada; pakai Saga (#bab(12))],
    [Kegagalan satu bagian], [Menjatuhkan semuanya], [Menjatuhkan semuanya], [Bisa diisolasi],
    [Skala], [Semua bersama], [Semua bersama], [Per _service_],
    [Kebutuhan platform], [Rendah], [Rendah], [Tinggi: CI/CD, observabilitas, orkestrasi],
    [Cocok untuk], [Satu tim, produk baru], [Beberapa tim, domain mulai jelas], [Banyak tim dengan kebutuhan rilis dan skala berbeda],
  ),
  caption: [Tiga bentuk arsitektur yang dilalui Lumbung dari 2021 sampai 2024.],
) <tbl-07-gaya>

== Prasyarat dan harga yang harus dibayar

Fowler menulis bahwa ada tiga kemampuan yang harus dimiliki sebelum memakai _microservices_.#footnote[Martin Fowler, "MicroservicePrerequisites", martinfowler.com, 2014.]

- Menyediakan server atau kontainer baru dalam hitungan jam, bukan minggu.
- Pemantauan dasar yang cepat mendeteksi masalah, termasuk metrik bisnis seperti jumlah pesanan per menit.
- Merilis _service_ dengan cepat dan otomatis lewat _pipeline_.

Lumbung baru memenuhi ketiganya pada awal 2024. Tim platform yang dipimpin Bagas memindahkan aplikasi ke Kubernetes, memasang _pipeline_ otomatis, dan membuat dasbor untuk alur checkout. Tanpa itu, memecah aplikasi hanya akan memperbanyak pekerjaan manual.

Biaya setelah pemecahan juga nyata.

- Panggilan antarbagian melewati jaringan. Panggilan itu bisa lambat, gagal, atau terkirim dua kali (#bab(10)).
- Transaksi basis data tidak bisa lagi mencakup dua _service_. Laporan yang dulu cukup satu kueri kini butuh data dari beberapa tempat.
- Tes yang melibatkan beberapa _service_ lambat dan rapuh.
- Pengembangan lokal butuh beberapa proses dan basis data yang menyala bersamaan.
- Mencari penyebab masalah butuh log terpusat dan _tracing_ (#bab(15)).
- Setiap _service_ butuh _pipeline_, dasbor, _alert_, dan jadwal _on-call_.

Fowler menyebut biaya tambahan ini _microservice premium_.#footnote[Martin Fowler, "MicroservicePremium", martinfowler.com, 2015.] Menurutnya, premi itu baru sepadan jika kompleksitas sistem sudah tinggi. Untuk sistem yang lebih sederhana, _monolith_ yang tertata lebih produktif. @gbr-07-produktivitas menggambarkan gagasan yang sama, dengan jumlah engineer sebagai sumbu mendatar.

#gambar(
  grafik(
    xlabel: [Jumlah engineer],
    ylabel: [Produktivitas per engineer],
    legend: (position: top + right),
    ylim: (0, 1.1),
    lq.plot((5, 10, 20, 30, 40, 60, 80), (1.0, 0.93, 0.74, 0.56, 0.43, 0.29, 0.21), mark: "o", label: [_Monolith_ tanpa batas]),
    lq.plot((5, 10, 20, 30, 40, 60, 80), (0.96, 0.93, 0.86, 0.77, 0.67, 0.5, 0.38), mark: "s", label: [_Modular monolith_]),
    lq.plot((5, 10, 20, 30, 40, 60, 80), (0.55, 0.59, 0.63, 0.65, 0.65, 0.62, 0.58), mark: "d", label: [_Microservices_]),
  ),
  [Produktivitas per engineer menurut jumlah engineer. _Microservices_ melewati _monolith_ tanpa batas sekitar 25 engineer, dan melewati _modular monolith_ sekitar 45 engineer. #ilustratif],
  label: <gbr-07-produktivitas>,
)

Yang penting dari grafik itu adalah bentuknya. _Microservices_ mulai dengan produktivitas lebih rendah, karena sebagian tenaga habis untuk platform dan koordinasi lewat jaringan. Keuntungannya baru muncul saat jumlah tim cukup besar, sehingga biaya saling menunggu lebih mahal daripada biaya jaringan. _Modular monolith_ menggeser titik temu itu lebih jauh ke kanan.

Lumbung memutuskan memecah aplikasinya pada akhir 2023, saat jumlah engineer sudah melewati 30 orang dalam lima tim produk. Menurut grafik itu, angka ini masih di wilayah _modular monolith_, sehingga Lumbung hanya memisahkan modul yang punya alasan khusus. Keputusan yang sama pada 2021 akan menjadi beban, seperti dibahas di #bab(1).

#tradeoff(judul: [Kapan menunda pemisahan])[
  Jika ketiga prasyarat di awal subbab ini belum ada, tunda pemisahan. Pakai waktunya untuk membangun _pipeline_, pemantauan, dan _tracing_ di atas _modular monolith_. Hasilnya berguna apa pun keputusan Anda nanti. Sebaliknya, _service_ yang dipisah tanpa platform memperlambat setiap tim, persis kebalikan dari tujuan pemisahan.
]

== Memecah menurut kemampuan bisnis

Pertanyaan terpenting saat memecah sistem adalah di mana garis potongnya. Garis yang baik membuat sebagian besar perubahan cukup menyentuh satu _service_. Garis yang buruk membuat setiap fitur menyentuh tiga _service_ milik tiga tim.

Lewis dan Fowler menyarankan memotong menurut kemampuan bisnis (_business capability_), yaitu hal yang dilakukan bisnis untuk menghasilkan nilai. Contohnya menerima pembayaran, mengirim barang, dan mengabari pembeli. Kemampuan bisnis jarang berubah, walaupun cara mengerjakannya berubah. Lumbung sudah menemukan garis-garis ini sebagai _bounded context_ di #bab(6). Setiap _bounded context_ adalah calon _service_, walaupun tidak semuanya perlu dipisah.

Ada dua cara memotong yang terlihat wajar tetapi berakhir buruk.

- Memotong menurut lapisan teknis, misalnya _service_ antarmuka, _service_ logika, dan _service_ data. Setiap fitur baru pasti menyentuh ketiganya.
- Memotong menurut kata benda, misalnya `ProdukService` dan `PesananService` yang hanya berisi operasi baca dan tulis. Aturan bisnisnya tidak punya rumah, lalu tersebar di _service_ pemanggil. Pola ini sering disebut _entity service_.

=== Seberapa besar satu service

Ukuran yang paling berguna adalah kepemilikan: satu _service_ dimiliki penuh oleh satu tim. Tim itu yang merancang, merilis, memantau, dan bangun tengah malam saat _service_-nya bermasalah. Satu tim boleh memiliki beberapa _service_. Namun satu _service_ tidak boleh dimiliki beberapa tim.

Matthew Skelton dan Manuel Pais menambahkan sudut pandang beban kognitif (_cognitive load_).#footnote[Matthew Skelton dan Manuel Pais, _Team Topologies_, IT Revolution Press, 2019.] Satu tim hanya sanggup memahami sejumlah hal sekaligus. _Service_ yang terlalu besar melebihi kapasitas itu. _Service_ yang terlalu kecil memindahkan kerumitan ke hubungan antar-_service_, yang justru lebih sulit dilihat.

Lumbung memakai empat tanda dari #bab(6) untuk memilih modul yang dipisah pada 2024.

- Pembayaran butuh isolasi untuk audit, dan timnya ingin merilis lebih sering.
- Katalog & Pencarian punya pola beban yang berbeda. Halaman produk dibaca ratusan kali lebih sering daripada checkout, terutama saat Panen Raya.
- Pengiriman bergantung pada API mitra kurir yang sering lambat. Kegagalannya tidak boleh menjatuhkan checkout.
- Notifikasi tidak boleh menahan checkout saat penyedia SMS atau email bermasalah (#bab(2)).

Lumbung juga memeriksa riwayat Git sebelum memutuskan. Modul yang sering berubah bersama sebaiknya tidak dipisah, karena setiap perubahan akan menjadi rilis dua _service_. Pada paruh kedua 2023, 38% _pull request_ yang mengubah Pesanan juga mengubah Promo. Untuk Pembayaran, angkanya hanya 4%. Angka pertama menjelaskan mengapa Promo tetap bersama Pesanan. Angka kedua memberi keyakinan bahwa Pembayaran bisa berdiri sendiri.

Modul lainnya, yaitu Pesanan, Promo, Pemasok, Akun, dan Dukungan Pelanggan, tetap tinggal di _modular monolith_ yang kini disebut aplikasi inti. Karena tugas utamanya checkout, bab-bab lain sering menyebutnya _service_ Pesanan. @gbr-07-topologi menunjukkan hasilnya. Permintaan dari luar masuk lewat API _gateway_, lalu lewat BFF (_backend for frontend_) yang menyiapkan data untuk satu jenis klien (#bab(11)).

#gambar(
  arsitektur(
    spacing: (11mm, 6mm),
    aktor((0, 1), [Pembeli dan\ pemasok]),
    svc((1, 1), [API _gateway_], ket: [dan BFF]),
    svc((2, 0), [Katalog & Pencarian], ket: [indeks cari, Redis]),
    svc((2, 1), [Aplikasi inti], ket: [Pesanan, Promo, Pemasok,\ Akun, Dukungan]),
    svc((2, 2), [Pembayaran], ket: [PostgreSQL sendiri]),
    ext((1, 2), [Penyedia\ pembayaran]),
    antrean((3, 1), [Kafka]),
    svc((3, 0), [Pengiriman], ket: [API mitra kurir]),
    svc((3, 2), [Notifikasi], ket: [SMS, email, _push_]),
    edge((0, 1), (1, 1), "-|>"),
    edge((1, 1), (2, 0), "-|>"),
    edge((1, 1), (2, 1), "-|>"),
    edge((2, 1), (2, 0), "-|>", [gRPC], label-side: right),
    edge((2, 1), (2, 2), "-|>", [HTTP], label-side: left),
    edge((2, 2), (1, 2), "<|-|>"),
    edge((2, 1), (3, 1), "--|>"),
    edge((2, 2), (3, 1), "--|>"),
    edge((3, 1), (3, 0), "--|>"),
    edge((3, 1), (3, 2), "--|>"),
  ),
  [Topologi Lumbung pada akhir 2024 (disederhanakan). Garis tegas adalah panggilan sinkron. Garis putus-putus adalah _event_ lewat Kafka. Setiap _service_ punya basis data sendiri.],
  label: <gbr-07-topologi>,
)

Gambar itu hanya menunjukkan _service_ utama. Jika BFF, _worker_, dan konsumen _event_ ikut dihitung, Lumbung menjalankan sekitar 25 _service_ pada akhir 2024 (#bab(16)).

#ai-corner(judul: [Di mana batas service untuk fitur AI?])[
  Tanya Lumbung versi pertama tumbuh sepanjang 2025 di dalam kode Dukungan Pelanggan, bersama _helpdesk_ yang dipakai petugas. Cara ini cepat untuk memulai. Harganya, setiap perubahan _prompt_ atau pengaturan pengambilan dokumen (_retrieval_) ikut merilis ulang _helpdesk_. Saat merancang versi kedua pada akhir 2025, tim memutuskan menjadikan Tanya Lumbung _service_ sendiri (#bab(25)).

  Tanda-tanda dari #bab(6) terpenuhi sekaligus. Pola bebannya berbeda, karena satu jawaban yang dialirkan sepotong demi sepotong (_streaming_) menahan koneksi selama 10 sampai 30 detik. Ritme rilisnya juga berbeda, karena _prompt_ dan pengaturan _retrieval_ berubah hampir setiap hari. Kegagalannya harus terisolasi: saat penyedia model bermasalah, _helpdesk_ dan checkout tidak boleh ikut melambat.

  Satu bagian lagi dijadikan _service_ bersama milik tim platform, yaitu model _gateway_ (#bab(18)). Semua fitur AI memanggil model lewat _gateway_ itu, bukan langsung ke vendor.

  Ada dua kesalahan yang perlu dihindari. Pertama, memecah satu alur AI menjadi _service_ per langkah, misalnya satu untuk _router_ yang memilih model, satu untuk _guardrail_ yang menyaring masukan dan keluaran, dan satu untuk pemanggil _tool_. Langkah-langkah itu berubah bersama dan dipanggil di setiap pertanyaan, sehingga pemecahan hanya menambah lompatan jaringan (#bab(25)). Kedua, memanggil penyedia model di _readiness probe_, pemeriksaan berkala yang dibahas di akhir bab ini. Setiap pemeriksaan menghabiskan token. Gangguan di penyedia juga akan mengeluarkan semua pod dari daftar tujuan sekaligus, padahal _service_ masih bisa menjawab dengan rencana cadangan (#bab(13)).
]

== Setiap service memiliki datanya

Ciri yang paling sering dilanggar adalah kepemilikan data. Aturannya: setiap _service_ memiliki datanya sendiri. _Service_ lain hanya boleh mengaksesnya lewat API atau _event_ dari pemiliknya. Pola ini disebut _database per service_.

Pola ini tidak berarti setiap _service_ butuh server basis data sendiri. Yang wajib adalah tidak ada _service_ lain yang bisa membaca atau menulis tabelnya. Di Lumbung, Pembayaran memakai instans PostgreSQL sendiri karena tuntutan audit. Katalog & Pencarian dan Pengiriman memakai basis data terpisah di klaster PostgreSQL bersama, masing-masing dengan pengguna basis data sendiri.

@gbr-07-data menunjukkan cara Pengiriman mendapat alamat kirim. Aplikasi inti menerbitkan _event_ `PesananDibayar` yang membawa alamat dan daftar barang. Pengiriman menyimpan salinan yang ia butuhkan di basis datanya sendiri. Salinan itu bisa tertinggal beberapa detik, dan Pengiriman harus dirancang dengan asumsi itu (#bab(10)).

#gambar(
  arsitektur(
    spacing: (24mm, 8mm),
    svc((0, 0), [Aplikasi inti], ket: [pemilik data pesanan]),
    antrean((1, 0), [Kafka]),
    svc((2, 0), [Pengiriman]),
    store((0, 1), [DB inti], ket: [tabel pesanan]),
    store((2, 1), [DB Pengiriman], ket: [salinan alamat]),
    edge((0, 0), (0, 1), "-|>"),
    edge((0, 0), (1, 0), "--|>", [PesananDibayar], label-side: left),
    edge((1, 0), (2, 0), "--|>"),
    edge((2, 0), (2, 1), "-|>"),
    edge((2, 0), (0, 1), "-|>", stroke: (paint: rgb("#b42318"), dash: "dashed"), text(fill: rgb("#b42318"))[dilarang], label-pos: 0.3, label-side: left),
  ),
  [Pengiriman mendapat alamat kirim dari _event_ yang diterbitkan pemilik data, lalu menyimpan salinannya sendiri. Membaca tabel pesanan secara langsung dilarang.],
  label: <gbr-07-data>,
)

Godaan terbesarnya adalah basis data bersama. Dua _service_ membaca tabel yang sama karena itu cara tercepat untuk mendapat data. Akibatnya mirip insiden QRIS di #bab(1), hanya lebih sulit ditemukan. Perubahan skema di satu _service_ merusak _service_ lain yang tidak tercatat sebagai pembaca. Kedua _service_ juga tidak bisa lagi dirilis sendiri-sendiri, karena terikat pada skema yang sama.

=== Distributed monolith

Sistem yang sudah dipecah menjadi banyak _service_ tetapi tetap harus diubah dan dirilis bersama disebut _distributed monolith_. Sistem ini mewarisi biaya _microservices_ dan kelemahan _monolith_ sekaligus. Gejalanya mudah dikenali.

- Satu fitur selalu butuh rilis beberapa _service_ dalam urutan tertentu.
- Beberapa _service_ membaca atau menulis tabel yang sama.
- Ada pustaka bersama berisi model domain, dan setiap versi barunya memaksa semua _service_ ikut diperbarui.
- Satu permintaan pengguna melewati rantai panggilan sinkron yang panjang. Satu _service_ yang mati menjatuhkan semuanya.
- Tes _end-to-end_ yang melibatkan semua _service_ menjadi satu-satunya cara untuk merasa aman sebelum rilis.

Lumbung hampir membuatnya. Saat merencanakan 2024, ada usulan memecah modul Pesanan menjadi tiga _service_: Keranjang, Checkout, dan Riwayat Pesanan. @gbr-07-distmono menunjukkan rancangan itu. Ketiganya akan membaca tabel pesanan yang sama dan memakai pustaka model yang sama. Setiap perubahan bentuk pesanan berarti merilis ketiganya bersamaan. Usulan itu ditolak, dan Pesanan tetap menjadi satu modul di aplikasi inti.

#gambar(
  arsitektur(
    spacing: (12mm, 10mm),
    kotak((1, 0), [Pustaka bersama], ket: [model Pesanan v3.2]),
    svc((0, 1), [Keranjang]),
    svc((1, 1), [Checkout]),
    svc((2, 1), [Riwayat Pesanan]),
    bahaya((1, 2), [Tabel pesanan bersama], ket: [satu skema, tiga penulis]),
    edge((1, 0), (0, 1), "--"),
    edge((1, 0), (1, 1), "--"),
    edge((1, 0), (2, 1), "--"),
    edge((0, 1), (1, 1), "-|>", [sinkron]),
    edge((1, 1), (2, 1), "-|>", [sinkron]),
    edge((0, 1), (1, 2), "-|>"),
    edge((1, 1), (1, 2), "-|>"),
    edge((2, 1), (1, 2), "-|>"),
  ),
  [Rancangan yang ditolak: tiga _service_ yang terlihat terpisah, tetapi berbagi tabel, berbagi pustaka model, dan saling memanggil secara sinkron. Ini _distributed monolith_.],
  label: <gbr-07-distmono>,
)

== Cerita Lumbung 2024: memisahkan Pembayaran

Pembayaran dipisah lebih dulu karena audit dan antrean rilis. Persiapannya ternyata sudah dimulai sejak pertengahan 2023. Sejak insiden QRIS, modul Pembayaran punya `api.py`, skema sendiri, dan pengguna basis data sendiri (#bab(6)). Modul lain tidak tahu apa pun tentang Pembayaran selain fungsi-fungsi di `api.py`.

Karena itu pemisahannya bisa memakai Branch by Abstraction (#bab(17)): implementasi di balik sebuah antarmuka diganti bertahap, sementara pemanggilnya tidak berubah. Fungsi di `pembayaran/api.py` tetap ada di aplikasi inti, tetapi isinya diganti. @kode-07-peralihan menunjukkan isinya selama masa peralihan. Pilihan implementasinya diatur _feature flag_, yaitu saklar konfigurasi yang bisa dinyalakan untuk sebagian pengguna tanpa rilis ulang.

#figure(
  ```python
  # lumbung/pembayaran/api.py di aplikasi inti, selama masa peralihan
  from lumbung.flag import FLAGS, flag_menyala
  from lumbung.pembayaran import _klien_http, _lokal
  from lumbung.pembayaran.model import PermintaanTagihan, Tagihan


  async def buat_tagihan(permintaan: PermintaanTagihan) -> Tagihan:
      """Tanda tangan fungsi tidak berubah. Pemanggil tidak tahu
      apakah tagihan dibuat di proses ini atau di service lain."""
      flag = FLAGS["pembayaran-service"]
      if flag_menyala(flag, permintaan.id_pembeli):
          return await _klien_http.buat_tagihan(permintaan)
      return await _lokal.buat_tagihan(permintaan)
  ```,
  caption: [API publik modul Pembayaran selama peralihan. _Feature flag_ memilih implementasi lokal atau panggilan ke _service_ baru.],
) <kode-07-peralihan>

Pekerjaannya berjalan sekitar tiga bulan, dari Januari sampai April 2024.

1. Kode modul Pembayaran disalin menjadi _service_ FastAPI baru. API HTTP-nya mengikuti fungsi-fungsi di `api.py`.
2. _Service_ baru memakai skema `pembayaran` yang sama di basis data lama, lewat pengguna basis data milik Pembayaran. Karena itu kedua implementasi bisa berjalan bersamaan tanpa data yang terbelah.
3. _Flag_ `pembayaran-service` dinyalakan bertahap: 1%, 10%, 50%, lalu 100% dalam tiga minggu. Setiap kenaikan menunggu minimal tiga hari tanpa masalah (#bab(16)).
4. _Webhook_ dari penyedia pembayaran dipindah ke _service_ baru. Pembayaran menerbitkan `PembayaranDiterima` ke Kafka, dan aplikasi inti mendengarkannya untuk menandai pesanan lunas.
5. Data dipindah ke instans PostgreSQL baru dengan replikasi logis. Saat pemindahan akhir, penulisan dihentikan sekitar empat menit pada pukul 02.00.
6. Implementasi lokal dihapus dari aplikasi inti dua minggu kemudian.

Langkah kedua adalah buah dari kerja di #bab(6). Tanpa skema dan pengguna basis data yang sudah terpisah, data harus dipindah lebih dulu, dan selama masa peralihan dua implementasi akan menulis ke dua basis data yang berbeda.

Enam bulan kemudian, waktu dari _merge_ sampai produksi untuk tim Pembayaran turun dari empat hari menjadi enam jam (#bab(1)). Tim merilis rata-rata tiga kali sehari. Cakupan audit menyempit menjadi satu _service_ dan satu basis data.

Bagian yang sulit juga banyak. Pembayaran dan pesanan tidak lagi bisa disimpan dalam satu transaksi, sehingga alur checkout harus dirancang ulang sebagai Saga (#bab(12)). Panggilan yang dulu berupa fungsi biasa kini bisa kena _timeout_. Dua bulan setelah pemisahan, nilai _timeout_ yang keliru membuat 212 pelanggan terdebit dua kali (#bab(10)). Pengembangan lokal juga berubah. Engineer aplikasi inti kini menjalankan Pembayaran palsu, dan selama berbulan-bulan tidak ada yang menjamin versi palsu itu sama dengan aslinya. Celah ini baru ditutup oleh tes kontrak (#bab(11)).

== Kerangka sebuah service

Setiap kontainer yang dijalankan Kubernetes harus menjawab tiga pertanyaan: dari mana konfigurasinya, apakah prosesnya hidup dan siap menerima permintaan, dan bagaimana berhenti tanpa memutus permintaan yang sedang berjalan. Kerangka _service_ di Lumbung menjawab ketiganya. @kode-07-kerangka menunjukkan jawaban untuk pertanyaan pertama dan ketiga.

#figure(
  ```python
  # pembayaran/main.py
  from collections.abc import AsyncIterator
  from contextlib import asynccontextmanager

  import httpx
  from fastapi import FastAPI
  from pydantic import PostgresDsn, SecretStr
  from pydantic_settings import BaseSettings, SettingsConfigDict
  from sqlalchemy.ext.asyncio import create_async_engine


  class Pengaturan(BaseSettings):
      model_config = SettingsConfigDict(env_prefix="LUMBUNG_")

      database_url: PostgresDsn
      url_penyedia: str
      kunci_penyedia: SecretStr


  @asynccontextmanager
  async def lifespan(app: FastAPI) -> AsyncIterator[None]:
      cfg = Pengaturan()  # gagal menyala jika nilai wajib hilang
      app.state.db = create_async_engine(str(cfg.database_url))
      token = cfg.kunci_penyedia.get_secret_value()
      app.state.penyedia = httpx.AsyncClient(
          base_url=cfg.url_penyedia,
          headers={"Authorization": f"Bearer {token}"},
          timeout=httpx.Timeout(3.0, connect=1.0),
      )
      yield
      # sampai di sini setelah Uvicorn selesai menunggu
      # permintaan yang masih berjalan
      await app.state.penyedia.aclose()
      await app.state.db.dispose()


  app = FastAPI(lifespan=lifespan)
  ```,
  caption: [Konfigurasi dan siklus hidup _service_ Pembayaran. Sumber daya dibuat sekali saat menyala dan ditutup saat berhenti.],
) <kode-07-kerangka>

Konfigurasi dibaca dari variabel _environment_ berawalan `LUMBUNG_`, lalu divalidasi saat aplikasi menyala (#bab(16)). Fungsi `lifespan` membuat _pool_ koneksi basis data dan klien HTTP sekali untuk seluruh umur proses. Kode sebelum `yield` berjalan saat aplikasi menyala, dan kode sesudahnya saat aplikasi berhenti.

=== Hidup dan siap adalah dua pertanyaan berbeda

@kode-07-sehat menjawab pertanyaan kedua dengan dua _endpoint_ terpisah.

#figure(
  ```python
  import asyncio

  from fastapi import Request
  from fastapi.responses import JSONResponse
  from sqlalchemy import text


  @app.get("/healthz")
  async def hidup() -> dict[str, str]:
      # liveness: proses ini tidak macet. Tidak memeriksa dependensi.
      return {"status": "hidup"}


  @app.get("/readyz")
  async def siap(request: Request) -> JSONResponse:
      # readiness: hanya dependensi milik sendiri, dengan batas waktu
      try:
          async with asyncio.timeout(1.0):
              async with request.app.state.db.connect() as koneksi:
                  await koneksi.execute(text("SELECT 1"))
      except Exception:
          return JSONResponse({"status": "belum siap"}, status_code=503)
      return JSONResponse({"status": "siap"})
  ```,
  caption: [_Endpoint_ _liveness_ dan _readiness_ di _service_ Pembayaran.],
) <kode-07-sehat>

Kubernetes memanggil kedua _endpoint_ ini secara berkala (#bab(16)). _Endpoint_ `/healthz` menjawab pertanyaan _liveness_: apakah proses ini macet? Jika jawabannya gagal beberapa kali, kontainer dijalankan ulang. Karena itu ia tidak memeriksa apa pun di luar proses. _Endpoint_ `/readyz` menjawab pertanyaan _readiness_: apakah pod ini boleh menerima lalu lintas sekarang? Jika gagal, pod dikeluarkan sementara dari daftar tujuan, tetapi tidak dimatikan.

_Readiness_ Pembayaran memeriksa basis datanya sendiri dengan batas waktu satu detik. Tanpa basis data, Pembayaran memang tidak bisa melayani apa pun. Ia tidak memeriksa _service_ lain atau penyedia pembayaran. Insiden berikut menunjukkan alasannya.

#insiden(judul: [Dua service yang saling menunggu siap])[
  Pada Mei 2024, tim Pembayaran menambahkan pengecekan `/readyz` milik aplikasi inti ke _readiness_ mereka. Alasannya, Pembayaran butuh rincian pesanan dari aplikasi inti saat membuat tagihan. Beberapa minggu sebelumnya, tim Pesanan sudah melakukan hal yang sama ke arah sebaliknya.

  Selama kedua _service_ berjalan, tidak ada masalah. Lalu klaster dipindahkan ke kelompok node baru, dan semua pod kedua _service_ dijalankan ulang hampir bersamaan. Pod baru Pembayaran menunggu aplikasi inti siap. Pod baru aplikasi inti menunggu Pembayaran siap. Tidak ada yang pernah siap. Checkout mati selama 23 menit, sampai Bagas menghapus pengecekan itu secara manual.

  Sejak itu, aturan Lumbung melarang _readiness_ memanggil _service_ lain. Ketergantungan pada _service_ lain ditangani di jalur permintaan dengan _timeout_ dan Circuit Breaker (#bab(13)).
]

=== Berhenti dengan rapi

Pod dimatikan jauh lebih sering daripada yang dibayangkan: setiap rilis, setiap kali _autoscaling_ mengurangi pod, dan setiap pembaruan node. Jika pod berhenti sembarangan, permintaan yang sedang berjalan terputus. Untuk Pembayaran, permintaan yang terputus bisa berarti pembeli tidak tahu apakah uangnya sudah terdebit.

Urutan berhenti yang rapi di Lumbung seperti ini.

1. Kubernetes menandai pod sebagai berhenti. Pod dikeluarkan dari daftar tujuan Service, dan pada saat yang sama _hook_ `preStop` dijalankan.
2. _Hook_ `preStop` hanya menunggu lima detik. Kabar bahwa pod sudah dikeluarkan butuh waktu untuk sampai ke semua node dan ke _gateway_. Selama jeda itu, permintaan baru masih mungkin datang, dan pod tetap melayaninya.
3. Kubernetes mengirim sinyal SIGTERM. Uvicorn berhenti menerima koneksi baru dan menunggu permintaan yang sedang berjalan selesai. Lama tunggunya dibatasi opsi `--timeout-graceful-shutdown`, dan Lumbung memakai 15 detik.
4. Kode setelah `yield` di `lifespan` berjalan. Klien HTTP dan _pool_ koneksi ditutup.
5. Jika proses belum selesai setelah `terminationGracePeriodSeconds`, yang bawaannya 30 detik, Kubernetes mengirim SIGKILL.

Hitungannya harus pas. Jeda `preStop` ditambah batas tunggu Uvicorn harus lebih kecil daripada `terminationGracePeriodSeconds`. Di Lumbung, 5 ditambah 15 detik masih menyisakan ruang dari 30 detik. _Worker_ dan konsumen Kafka punya langkah tambahan. Mereka berhenti mengambil pesan baru, menyelesaikan pesan yang sedang diproses, lalu menyimpan posisi bacanya (_offset_, #bab(8)).

== Yang harus disediakan platform

_Microservices_ memindahkan sebagian kerumitan dari kode ke platform. Sebelum memisahkan _service_ pertama, Lumbung menyiapkan tiga hal. Dua di antaranya ternyata belum lengkap.

- _Pipeline_ CI/CD per _service_. Setiap _service_ punya tes sendiri dan jalur rilis sendiri, termasuk rilis _canary_ ke sebagian kecil pod lebih dulu (#bab(16)). Tes kontrak, yang menggantikan sebagian besar tes _end-to-end_ lintas _service_, baru menyusul setelah insiden pada Agustus 2024 (#bab(11)).
- Observabilitas. Log terpusat dan metrik untuk setiap _service_ sudah ada. _Tracing_ terdistribusi belum, dan baru dipasang pada 2025. Harganya dibayar pada Oktober 2024, saat mencari satu API kurir yang lambat butuh 40 menit (#bab(15)).
- Penemuan _service_ (_service discovery_). _Service_ saling menemukan lewat nama DNS dari objek Service di Kubernetes, misalnya `http://pembayaran.pembayaran.svc`. Alamat IP tidak pernah ditulis di konfigurasi.

Hal keempat juga datang terlambat, yaitu templat _service_. Sampai akhir 2024, setiap tim menulis Dockerfile, _manifest_, dan dasbornya sendiri. Hasilnya 25 variasi dari hal yang sama, dan membuat _service_ baru butuh dua minggu. Setelah tim platform membuat templat berisi kerangka seperti @kode-07-kerangka, _manifest_ dengan _probe_ dan `preStop` yang benar, serta dasbor bawaan, waktunya turun menjadi satu jam (#bab(16)). Jika Lumbung bisa mengulang, templat itu akan dibuat bersama _service_ kedua, bukan setelah _service_ kedua puluh lima.

#daftar-periksa(
  [Apakah masalah yang ingin diselesaikan memang berasal dari unit _deployment_ bersama, bukan dari batas modul yang kusut?],
  [Apakah tiga prasyarat sudah terpenuhi: penyediaan cepat, pemantauan dasar, dan rilis otomatis?],
  [Apakah setiap _service_ dipotong menurut kemampuan bisnis dan dimiliki tepat satu tim?],
  [Apakah ada _service_ yang membaca atau menulis tabel milik _service_ lain?],
  [Apakah setiap _service_ bisa dirilis tanpa ikut merilis _service_ lain?],
  [Apakah _liveness_ hanya memeriksa proses itu sendiri, dan _readiness_ tidak memanggil _service_ lain?],
  [Apakah jeda `preStop` ditambah batas tunggu Uvicorn lebih kecil daripada `terminationGracePeriodSeconds`?],
  [Apakah satu permintaan bisa diikuti lewat _tracing_ saat melewati semua _service_?],
)

#latihan(
  [Tulis tiga masalah terbesar tim Anda saat ini. Berapa banyak yang benar-benar selesai jika sistem dipecah menjadi _microservices_? Berapa banyak yang cukup diselesaikan dengan _modular monolith_?],
  [Periksa gejala _distributed monolith_ di sistem Anda. Dalam tiga bulan terakhir, berapa kali satu fitur butuh rilis lebih dari satu _service_?],
  [Ubah @kode-07-sehat agar `/readyz` menjawab 503 selama _cache_ belum selesai dipanaskan. Di mana tanda "sudah hangat" sebaiknya disimpan?],
  [Permintaan terlama di _service_ Anda butuh 40 detik, misalnya ekspor laporan. Nilai apa saja di urutan berhenti yang harus diubah? Adakah cara yang lebih baik daripada menaikkan semua batas waktu?],
  [Rancang langkah memisahkan Notifikasi dari aplikasi inti dengan cara yang sama seperti Pembayaran. Bagian mana yang lebih mudah, dan bagian mana yang lebih sulit?],
)

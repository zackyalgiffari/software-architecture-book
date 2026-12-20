#import "../template.typ": *
#import "../components.typ": *
#import "../diagrams.typ": *

= Architecture Characteristics <bab-02>

Panen Raya 2023 adalah promo besar pertama setelah Lumbung pindah ke _modular monolith_, yaitu satu aplikasi yang dibagi menjadi modul-modul dengan batas tegas. Selama tiga jam, lalu lintas naik 20 kali lipat. Dasbor tim Pesanan menunjukkan rata-rata waktu checkout 650 ms, masih di bawah batas _alert_ 1 detik. Tidak ada _alert_ yang berbunyi.

Di saat yang sama, tim Dukungan Pelanggan menerima lebih dari 1.100 keluhan. Isinya mirip: tombol "Bayar" berputar lama, lalu muncul pesan gagal. Setelah promo selesai, Rina, _tech lead_ tim Pesanan, membuka data mentah latensi. Separuh checkout memang selesai di bawah 300 ms. Namun satu dari dua puluh checkout butuh lebih dari 3 detik, dan satu dari seratus butuh lebih dari 8 detik. Angka rata-rata menyembunyikan semuanya.

Sebelum promo, dokumen produk hanya menulis satu kalimat tentang hal ini: "Checkout harus cepat dan tidak boleh mati saat promo." Kalimat itu terdengar jelas, tetapi tidak bisa dites. Cepat menurut siapa, dan diukur dengan apa? Karena tidak ada yang menjawab, tim memakai ukuran yang paling mudah dibuat, yaitu rata-rata.

Sifat seperti cepat, selalu bisa dipakai, dan mudah diubah disebut karakteristik arsitektur. Setelah membaca bab ini, Anda akan bisa memilih beberapa karakteristik yang paling penting untuk sebuah sistem, menuliskannya sebagai skenario yang bisa diukur, membaca persentil latensi dengan benar, dan menjaga satu karakteristik dengan tes otomatis.

== Sifat sistem di luar fiturnya

Setiap sistem punya dua jenis kebutuhan. Jenis pertama menjawab pertanyaan "apa yang dikerjakan sistem". Pembeli bisa memesan beras, pemasok bisa mengubah stok, dan kurir mendapat label pengiriman. Jenis kedua menjawab pertanyaan "seberapa baik sistem mengerjakannya": seberapa cepat, seberapa sering bisa dipakai, seberapa aman, dan seberapa mudah diubah.

Jenis kedua ini punya banyak nama. Dokumen kebutuhan sering menyebutnya kebutuhan nonfungsional. Len Bass dan rekan-rekannya memakai istilah _quality attributes_ (atribut kualitas). Mark Richards dan Neal Ford memilih istilah karakteristik arsitektur (_architecture characteristics_).#footnote[Mark Richards dan Neal Ford, _Fundamentals of Software Architecture_, O'Reilly, 2020.] Alasan mereka masuk akal. Kata "nonfungsional" membuat hal ini terdengar seperti pelengkap, padahal sering justru inilah yang menentukan bentuk arsitektur. Buku ini memakai istilah mereka.

Richards dan Ford memberi tiga syarat. Sebuah sifat layak disebut karakteristik arsitektur jika sifat itu bukan bagian dari fungsi bisnis, memengaruhi struktur sistem, dan penting bagi keberhasilan sistem. Syarat kedua paling sering terlupa. "Laporan harus bisa diekspor ke Excel" bukan karakteristik arsitektur, karena memenuhinya tidak mengubah bentuk sistem. "Checkout harus tetap berjalan saat lalu lintas naik 20 kali lipat" adalah karakteristik arsitektur. Untuk memenuhinya, Lumbung harus mengubah cara memecah, menyimpan, dan menjalankan kode.

#definisi([Karakteristik arsitektur])[
  Sifat sistem yang tidak berhubungan langsung dengan fungsi bisnis, tetapi memengaruhi struktur sistem dan menentukan keberhasilannya. Contoh: ketersediaan, latensi, skalabilitas, keamanan, dan kemudahan dirilis.
]

=== Tiga kelompok karakteristik

Daftar karakteristik bisa sangat panjang. Standar ISO/IEC 25010 saja membagi kualitas perangkat lunak menjadi delapan karakteristik dengan puluhan subkarakteristik.#footnote[ISO/IEC 25010:2011, model kualitas sistem dan perangkat lunak dalam seri standar SQuaRE.] Supaya mudah dipakai sehari-hari, buku ini memakai pengelompokan Richards dan Ford yang lebih sederhana: tiga kelompok, seperti pada @gbr-02-taksonomi.

#let rincian(pos, ..butir) = node(
  pos,
  {
    set par(justify: false, leading: 0.5em)
    align(left, butir.pos().map(b => [• #b]).join(linebreak()))
  },
  stroke: 0.6pt + rgb("#98a2b3"), fill: white, corner-radius: 3pt, inset: 7pt,
  ..butir.named(),
)

#gambar(
  arsitektur(
    spacing: (8mm, 7mm),
    kotak((1, 0), [Karakteristik arsitektur], ket: [sifat yang membentuk struktur], name: <akar>),
    svc((0, 1), [Operasional], ket: [perilaku saat berjalan], name: <op>),
    svc((1, 1), [Struktural], ket: [kemudahan mengubah kode], name: <st>),
    svc((2, 1), [Lintas bidang], ket: [menyentuh semua bagian], name: <lb>),
    rincian((0, 2), [Ketersediaan], [Performa], [Skalabilitas], [Elastisitas], [Keandalan], name: <r-op>),
    rincian((1, 2), [Kemudahan pemeliharaan], [Kemudahan diuji], [Kemudahan dirilis], [Kemudahan diperluas], name: <r-st>),
    rincian((2, 2), [Keamanan], [Privasi], [Observabilitas], [Biaya], name: <r-lb>),
    edge(<akar>, <op>, "-|>"),
    edge(<akar>, <st>, "-|>"),
    edge(<akar>, <lb>, "-|>"),
    edge(<op>, <r-op>, "-"),
    edge(<st>, <r-st>, "-"),
    edge(<lb>, <r-lb>, "-"),
  ),
  [Tiga kelompok karakteristik arsitektur. Daftar ini bukan daftar lengkap; setiap sistem bisa punya karakteristik khusus, misalnya kemampuan diaudit.],
  label: <gbr-02-taksonomi>,
)

Karakteristik operasional menggambarkan perilaku sistem saat berjalan. Ketersediaan adalah persentase waktu sistem bisa dipakai. Performa mencakup latensi, yaitu waktu tunggu satu permintaan, dan _throughput_, yaitu jumlah pekerjaan yang selesai per detik. Keandalan berarti sistem memberi hasil yang benar dan tidak kehilangan data, termasuk saat sebagian komponennya gagal.

Skalabilitas dan elastisitas sering tertukar, padahal akibatnya ke arsitektur berbeda. Skalabilitas adalah kemampuan menangani beban yang terus tumbuh dengan menambah sumber daya. Lumbung butuh ini karena pesanan tumbuh dari 2.000 per hari pada 2021 menjadi 120.000 per hari pada 2026. Pertumbuhan itu berlangsung lima tahun, sehingga tim punya waktu menambah kapasitas.

Elastisitas adalah kemampuan menambah dan melepas sumber daya dengan cepat untuk lonjakan singkat. Lumbung butuh ini karena Panen Raya: beban naik 20 kali lipat dalam hitungan menit, lalu turun lagi tiga jam kemudian. Basis data yang bisa diperbesar dalam satu hari itu skalabel, tetapi tidak membantu lonjakan yang datang dalam lima menit.

Karakteristik struktural menggambarkan kode dan cara tim mengubahnya. Kemudahan pemeliharaan diukur dari seberapa cepat engineer memahami dan mengubah kode. Kemudahan diuji berarti perilaku sistem bisa dites secara otomatis tanpa persiapan rumit. Kemudahan dirilis menyangkut seberapa sering dan seberapa aman perubahan sampai ke produksi. Kemudahan diperluas berarti kemampuan baru, misalnya metode pembayaran atau jenis promo, bisa ditambah tanpa membongkar kode lama. Pelanggan tidak melihat karakteristik struktural secara langsung. Mereka merasakannya sebagai kecepatan datangnya fitur baru dan jumlah _bug_ yang muncul.

Karakteristik lintas bidang menyentuh hampir semua komponen. Keamanan dan privasi menentukan siapa boleh melihat dan mengubah apa. Observabilitas menentukan seberapa mudah tim mengetahui apa yang terjadi di dalam sistem dari data yang dikeluarkannya. Biaya jarang masuk daftar, padahal setiap karakteristik lain punya harga dalam rupiah per bulan. Sejak Lumbung memakai LLM (model bahasa besar), biaya bahkan menjadi karakteristik utama untuk beberapa fitur.

== Eksplisit, implisit, dan memilih sedikit

Sebagian karakteristik tertulis di dokumen kebutuhan. Ini disebut karakteristik eksplisit, misalnya "API publik harus melayani 1.800 permintaan per detik". Sebagian lain tidak pernah ditulis, karena semua orang menganggapnya sudah jelas. Tidak ada yang menulis "data pesanan tidak boleh hilang" atau "pembeli tidak boleh melihat alamat pembeli lain". Ini karakteristik implisit. Jika salah satunya dilanggar, tidak ada yang mau menerima alasan "itu tidak ada di dokumen kebutuhan".

Pemangku kepentingan jarang memakai bahasa teknis. Mereka bicara tentang bisnis, dan tugas arsitek adalah menerjemahkannya. Beberapa contoh dari rapat perencanaan Lumbung:

- "Kami ingin meluncurkan promo baru setiap minggu." Artinya kemudahan diperluas di modul Promo dan kemudahan dirilis.
- "Banyak pemasok memakai ponsel lama dengan sinyal lemah." Artinya performa di jaringan lambat: _payload_ kecil dan halaman yang tetap berguna saat sebagian data gagal dimuat.
- "Mitra pembayaran akan mengaudit kita tahun depan." Artinya keamanan dan kemampuan menelusuri siapa mengubah apa.
- "Kalau checkout mati saat Panen Raya, penjualannya tidak bisa dikejar lagi." Artinya ketersediaan dan elastisitas checkout, khusus pada tiga jam itu.

=== Mengapa memilih sedikit

Godaan berikutnya adalah memilih semuanya. Sistem yang baik tentu cepat, selalu tersedia, aman, mudah diubah, dan murah. Masalahnya, setiap karakteristik menuntut sesuatu dari struktur sistem, dan tuntutan itu sering bertabrakan. Ketersediaan tinggi butuh replika dan jalur cadangan, yang menambah biaya dan kerumitan. Elastisitas butuh komponen tanpa _state_, yang tidak menyimpan data sesi di memorinya sendiri, supaya salinannya bisa ditambah dalam hitungan detik. Data sesi itu pindah ke penyimpanan terpisah yang juga harus dijaga. Mendukung semua karakteristik berarti membayar semua harganya.

Kendaraan memberi gambaran yang mudah. Truk pengangkut beras dirancang untuk muatan berat. Motor kurir dirancang untuk lincah di gang sempit. Kendaraan yang mencoba unggul di keduanya akan kalah di keduanya. Analogi ini berhenti berlaku di satu titik penting: sebuah sistem perangkat lunak boleh punya karakteristik berbeda di bagian yang berbeda. Checkout Lumbung boleh dirancang seperti motor kurir, sementara laporan bulanan pemasok dirancang seperti truk.

Richards dan Ford menyarankan pemangku kepentingan memilih tiga karakteristik teratas dari daftar kandidat. Mereka juga mengingatkan bahwa arsitek sebaiknya mengejar arsitektur yang "paling tidak buruk", bukan arsitektur terbaik. Saya memakai batas tiga sampai lima. Lebih dari lima biasanya tanda bahwa tim belum berani memilih.

Pada 2024, Lumbung menetapkan karakteristik utama per area, bukan untuk seluruh sistem:

- Checkout: ketersediaan, elastisitas, latensi, dan keamanan. Keandalan data dianggap syarat dasar yang tidak bisa ditawar.
- Katalog dan pencarian: latensi, skalabilitas baca, dan kemudahan diperluas, karena atribut produk baru muncul hampir setiap bulan.
- Laporan pemasok: biaya dan kemudahan pemeliharaan. Laporan boleh selesai dalam satu jam asalkan angkanya benar.

Daftar seperti ini langsung berguna. Saat tim Katalog mengusulkan _cache_ (salinan data di memori) yang membuat angka stok di halaman produk telat sampai satu menit, mereka cukup mengecek daftar itu. Angka stok yang selalu terbaru tidak ada di daftar Katalog, sehingga usulan itu diterima. Pengecekan stok yang presisi tetap terjadi saat checkout.

== Skenario kualitas: dari kata sifat ke angka

Kata "cepat" atau "tersedia" tidak bisa dites. Len Bass, Paul Clements, dan Rick Kazman memberi cara untuk mengubahnya menjadi kalimat yang bisa dites. Mereka menyebutnya skenario kualitas (_quality attribute scenario_).#footnote[Len Bass, Paul Clements, dan Rick Kazman, _Software Architecture in Practice_, edisi ke-4, Addison-Wesley, 2021.] Satu skenario punya enam bagian:

1. Sumber: siapa atau apa yang memicu kejadian.
2. Stimulus: kejadian yang datang ke sistem.
3. Artefak: bagian sistem yang terkena.
4. Lingkungan: kondisi sistem saat itu, misalnya operasi normal, beban puncak, atau saat satu komponen mati.
5. Respons: apa yang dilakukan sistem.
6. Ukuran respons: angka yang menentukan apakah respons itu cukup baik.

@gbr-02-skenario menunjukkan keenam bagian itu untuk checkout Lumbung saat Panen Raya.

#gambar(
  arsitektur(
    spacing: (7mm, 4mm),
    aktor((0, 0), [Sumber], ket: [pembeli di\ web & mobile], name: <sumber>),
    kotak((1, 0), [Stimulus], ket: [lalu lintas\ naik 20×], name: <stimulus>),
    svc((2, 0), [Artefak], ket: [alur checkout], name: <artefak>),
    node((2, -1), text(size: 0.9em, fill: rgb("#b8661a"))[#text(weight: "semibold")[Lingkungan:] \ puncak Panen Raya], name: <ling>),
    kotak((3, 0), [Respons], ket: [proses, atau\ tolak cepat], name: <respons>),
    kotak((4, 0), [Ukuran respons], ket: [p95 \< 800 ms\ gagal \< 0,5%], name: <ukuran>),
    edge(<sumber>, <stimulus>, "-|>"),
    edge(<stimulus>, <artefak>, "-|>"),
    edge(<artefak>, <respons>, "-|>"),
    edge(<respons>, <ukuran>, "-|>"),
    zona((<artefak>, <ling>), [], warna-garis: rgb("#b8661a")),
  ),
  [Enam bagian skenario kualitas, diisi dengan checkout Lumbung saat Panen Raya. Lingkungan digambar sebagai kotak putus-putus di sekeliling artefak.],
  label: <gbr-02-skenario>,
)

Versi tertulisnya lebih lengkap. Sumbernya pembeli di aplikasi web dan mobile. Stimulusnya kenaikan permintaan checkout 20 kali lipat dalam 10 menit pertama Panen Raya. Artefaknya alur checkout: API Pesanan, _service_ Pembayaran, dan pencadangan stok. Lingkungannya beban puncak promo yang sudah diumumkan dua minggu sebelumnya, dengan semua komponen berjalan normal.

Responsnya, sistem memproses checkout. Jika kapasitas habis, sistem menolak permintaan baru dengan pesan "coba lagi dalam beberapa detik", bukan membiarkannya menggantung. Ukuran responsnya: latensi p95 checkout di bawah 800 ms, permintaan gagal di bawah 0,5%, dan tidak ada pesanan yang hilang setelah pembayaran berhasil. Semuanya diukur per jendela 5 menit selama tiga jam promo.

Bandingkan skenario itu dengan kalimat "checkout harus cepat dan tidak boleh mati". Skenario memaksa tim memutuskan hal-hal yang sebelumnya kabur. Angka 800 ms dipilih setelah tim produk melihat data: di atas 1 detik, persentase checkout yang dibatalkan naik tajam. Respons "tolak cepat" ternyata keputusan desain tersendiri. Sistem harus tahu kapan kapasitasnya habis dan berani menolak; #bab(13) membahas tekniknya. Skenario juga langsung memberi tahu apa yang harus dites: uji beban dengan pola lalu lintas Panen Raya sebelum promo dimulai.

Skenario tidak hanya untuk karakteristik operasional. Berikut skenario untuk kemudahan diperluas, yang lahir dari insiden QRIS di #bab(1). Sumbernya engineer tim Pembayaran. Stimulusnya permintaan untuk menambah metode pembayaran baru. Artefaknya modul Pembayaran, dalam lingkungan pengembangan biasa. Responsnya, metode baru ditambahkan tanpa mengubah modul lain. Ukurannya: selesai dalam tiga hari kerja, hanya menyentuh satu modul, dan tidak butuh rilis bersama tim lain.

#catatan[
  Skenario yang baik ditulis bersama pemangku kepentingan, bukan oleh engineer sendirian. Angka di ukuran respons adalah keputusan bisnis. Engineer bisa menjelaskan berapa biaya untuk mencapai p95 800 ms dibanding 300 ms, tetapi tim produk yang tahu berapa nilai selisihnya bagi pelanggan.
]

== Mengukur karakteristik operasional

Skenario butuh angka, dan angka butuh cara ukur yang benar. Tiga ukuran paling sering muncul: ketersediaan, latensi, dan _throughput_. Ketiganya mudah diukur dengan cara yang salah.

=== Ketersediaan dan angka sembilan

Ketersediaan ditulis sebagai persentase waktu sistem bisa dipakai dalam satu periode. Orang sering menyebutnya dengan jumlah angka sembilan; "tiga sembilan" berarti 99,9%. Tambahan satu angka sembilan terlihat kecil di atas kertas, tetapi memangkas waktu mati yang diizinkan menjadi sepersepuluhnya. @tbl-02-sembilan menunjukkan berapa lama sistem boleh mati pada setiap tingkat, beserta apa yang biasanya dibutuhkan untuk mencapainya.

Lumbung mengukur ketersediaan checkout per 30 hari, bukan per bulan kalender. Dengan 43.200 menit dalam 30 hari, target 99,9% berarti checkout boleh gagal total paling lama 43,2 menit. Angka ini jadi pegangan saat tim memutuskan apakah sebuah rilis berisiko boleh dijalankan minggu ini. #bab(15) membahas cara memakai sisa waktu itu sebagai anggaran.

Ada satu hitungan yang sering mengejutkan. Ketersediaan komponen yang dipanggil berurutan harus dikalikan. Checkout Lumbung melewati API Pesanan, basis data, _service_ Pembayaran, dan penyedia pembayaran di luar Lumbung. Jika masing-masing tersedia 99,9%, checkout sebagai satu alur hanya tersedia sekitar 0,999#super[4], atau 99,6%. Itu berarti sekitar 2,9 jam per bulan, empat kali lipat dari target.

#figure(
  table(
    columns: (0.8fr, 0.9fr, 0.9fr, 2.4fr),
    [Ketersediaan], [Boleh mati per bulan], [Boleh mati per tahun], [Yang biasanya dibutuhkan],
    [99%], [7,3 jam], [3,65 hari], [Satu server, perbaikan manual pada jam kerja.],
    [99,5%], [3,65 jam], [1,8 hari], [Pemantauan dan jadwal _on-call_.],
    [99,9%], [43,8 menit], [8,8 jam], [Replika, rilis tanpa henti, _on-call_ yang bisa bertindak dalam menit. Target checkout Lumbung.],
    [99,95%], [21,9 menit], [4,4 jam], [Beberapa zona ketersediaan (pusat data terpisah dalam satu wilayah) dan _failover_ otomatis, yaitu pindah ke cadangan tanpa menunggu manusia.],
    [99,99%], [4,4 menit], [52,6 menit], [Pemulihan tanpa campur tangan manusia, sering lintas _region_ (wilayah geografis yang berbeda).],
    [99,999%], [26 detik], [5,3 menit], [Hampir semua kegagalan ditangani otomatis. Jarang masuk akal di luar infrastruktur inti.],
  ),
  caption: [Angka sembilan dan waktu mati yang diizinkan. Satu bulan dihitung rata-rata 730 jam.],
) <tbl-02-sembilan>

Hitungan ini menjelaskan banyak keputusan arsitektur. Untuk mencapai 99,9% di checkout, setiap komponen di jalur sinkronnya harus lebih tinggi dari 99,9%, atau jalurnya harus dipendekkan. Lumbung memilih cara kedua untuk notifikasi. Dulu checkout menunggu SMS konfirmasi terkirim. Sejak 2024, checkout hanya menerbitkan _event_ `PesananDibuat`, pesan bahwa pesanan sudah dibuat. _Service_ Notifikasi membaca pesan itu lalu mengirim SMS. Saat penyedia SMS bermasalah, checkout tetap berjalan.

#insiden(judul: [Dasbor hijau, pembeli tidak bisa membayar])[
  Pada pertengahan 2024, dasbor ketersediaan _service_ Pembayaran menunjukkan 100% sepanjang hari. Dasbor itu mengukur _health check_: apakah proses berjalan dan menjawab `GET /health`. Proses memang berjalan. Masalahnya ada di sertifikat TLS untuk koneksi ke salah satu penyedia pembayaran, yang kedaluwarsa pukul 10.12. Penyedia itu menangani 38% pembayaran, dan selama 47 menit semua pembayaran lewat jalurnya gagal.

  Bagas dari tim Platform baru tahu dari keluhan pelanggan, bukan dari _alert_. Setelah insiden itu, Lumbung mengganti cara mengukur ketersediaan. Ukurannya sekarang persentase checkout yang berhasil dari sisi pembeli, dihitung dari log permintaan di API _gateway_, pintu masuk semua permintaan dari luar. Tanggal kedaluwarsa sertifikat juga dipantau dan memicu _alert_ 21 hari sebelumnya.
]

=== Latensi dan ekor yang panjang

Latensi adalah waktu dari permintaan dikirim sampai respons diterima. Distribusinya hampir tidak pernah simetris. Sebagian besar permintaan selesai cepat, tetapi selalu ada ekor panjang (_long tail_) berisi permintaan lambat. Penyebabnya beragam: jeda _garbage collection_, _cache_ yang kosong, antrean koneksi basis data, atau _retry_ ke _service_ lain.

Karena itu latensi diukur dengan persentil. Latensi p95 sebesar 640 ms berarti 95% permintaan selesai dalam 640 ms atau kurang, dan 5% sisanya lebih lambat. Latensi p50 adalah median, yaitu waktu yang dialami permintaan "tengah". Latensi p99 adalah batas yang hanya dilewati satu dari seratus permintaan.

@gbr-02-latensi menunjukkan distribusi latensi checkout Lumbung pada hari biasa. Rata-ratanya 255 ms dan terlihat sehat. Namun rata-rata tidak menggambarkan pengalaman siapa pun. Setengah pembeli mendapat respons lebih cepat dari 200 ms. Satu dari dua puluh pembeli menunggu lebih dari 640 ms. Satu dari seratus menunggu lebih dari 1,28 detik. Dengan 120.000 pesanan per hari, satu persen itu berarti 1.200 pembeli setiap hari.

Ekor ini makin penting saat satu halaman memanggil banyak komponen. Jeffrey Dean dan Luiz André Barroso dari Google memberi contoh yang terkenal.#footnote[Jeffrey Dean dan Luiz André Barroso, "The Tail at Scale", _Communications of the ACM_, Februari 2013.] Misalkan satu server punya p99 sebesar 1 detik. Jika satu permintaan pengguna harus menunggu jawaban dari 100 server seperti itu, 63% permintaan pengguna akan lebih lambat dari 1 detik. Peluang semua 100 server menjawab cepat hanya 0,99#super[100], sekitar 37%.

Halaman beranda Lumbung memanggil 12 sumber data: profil, keranjang, rekomendasi, promo aktif, dan seterusnya. Dengan hitungan yang sama, sekitar 11% pemuatan beranda terkena setidaknya satu panggilan yang lebih lambat dari p99-nya. Ekor yang jarang di satu komponen menjadi pengalaman yang sering di tingkat halaman.

#gambar(
  grafik(
    xlabel: [Latensi checkout (ms)],
    ylabel: [Persentase permintaan],
    width: 10.5cm,
    height: 4.8cm,
    xlim: (0, 2000),
    ylim: (0, 33),
    xaxis: (ticks: ((0, [0]), (400, [400]), (800, [800]), (1200, [1.200]), (1600, [1.600]), (2000, [2.000]))),
    lq.bar(
      range(40).map(i => i * 50 + 25),
      (0.0, 2.21, 18.8, 29.35, 21.57, 11.17, 5.26, 2.5, 1.34, 0.92, 0.79, 0.66, 0.58, 0.53, 0.49, 0.45, 0.4, 0.36, 0.32, 0.28, 0.24, 0.22, 0.18, 0.15, 0.15, 0.13, 0.12, 0.11, 0.08, 0.08, 0.08, 0.06, 0.05, 0.03, 0.04, 0.04, 0.03, 0.03, 0.02, 0.02),
      width: 85%,
      fill: rgb("#c9dcf2"),
      stroke: 0.4pt + rgb("#2f6db3"),
    ),
    lq.vlines(200, stroke: (paint: rgb("#16806f"), thickness: 1pt)),
    lq.vlines(255, stroke: (paint: rgb("#667085"), thickness: 0.8pt, dash: "dashed")),
    lq.vlines(640, stroke: (paint: rgb("#b8661a"), thickness: 1pt)),
    lq.vlines(1280, stroke: (paint: rgb("#b42318"), thickness: 1pt)),
    lq.place(200, 30.5, align: left, pad(left: 3pt, box(fill: white, inset: 1pt, text(fill: rgb("#16806f"))[p50 = 200]))),
    lq.place(255, 25, align: left, pad(left: 3pt, box(fill: white, inset: 1pt, text(fill: rgb("#667085"))[rata-rata = 255]))),
    lq.place(640, 20, align: left, pad(left: 3pt, box(fill: white, inset: 1pt, text(fill: rgb("#b8661a"))[p95 = 640]))),
    lq.place(1280, 20, align: left, pad(left: 3pt, box(fill: white, inset: 1pt, text(fill: rgb("#b42318"))[p99 = 1.280]))),
  ),
  [Distribusi latensi checkout pada hari biasa, dikelompokkan per 50 ms. Ekor di kanan terlihat tipis, tetapi berisi ribuan pembeli setiap hari. Sekitar 0,2% permintaan lebih lambat dari 2 detik dan tidak tampak di grafik. #ilustratif],
  label: <gbr-02-latensi>,
)

#catatan[
  Persentil tidak bisa dirata-ratakan. Jika server A punya p95 300 ms dan server B punya p95 900 ms, p95 gabungan bukan 600 ms. Begitu pula p95 harian bukan rata-rata dari 24 nilai p95 per jam. Simpan data dalam bentuk histogram, lalu hitung persentil dari histogram gabungan. Prometheus dan OpenTelemetry menyediakan tipe metrik histogram untuk keperluan ini.
]

=== Throughput

_Throughput_ adalah jumlah pekerjaan yang selesai per satuan waktu, biasanya permintaan per detik (RPS). Angka _throughput_ tanpa latensi tidak bermakna. Sistem yang menyelesaikan 1.800 RPS tetapi membuat setiap pembeli menunggu 30 detik tidak berguna bagi siapa pun. Tulis keduanya bersama: "1.800 RPS dengan p95 di bawah 800 ms dan kegagalan di bawah 0,5%".

Hubungan keduanya juga tidak linear. Saat beban masih jauh dari kapasitas, menambah beban hampir tidak menambah latensi. Saat beban mendekati kapasitas, permintaan mulai antre, dan latensi naik tajam. Karena itu kapasitas sebuah sistem diukur pada latensi tertentu, bukan pada titik sistem berhenti menjawab. #bab(13) membahas hitungannya dengan Hukum Little.

== Karakteristik yang saling bertabrakan

Memilih tiga sampai lima karakteristik tidak membuat konflik hilang. Karakteristik yang terpilih pun sering saling tarik. Yang bisa Anda lakukan adalah mengenali konfliknya, lalu memutuskannya secara sadar untuk setiap bagian sistem. Konflik yang paling mahal di Lumbung adalah biaya melawan ketersediaan.

#tradeoff(judul: [Harga satu angka sembilan tambahan])[
  Pada 2025, tim produk mengusulkan target checkout naik ke 99,99%. Bagas menghitung kebutuhannya. Checkout harus berjalan aktif di dua _region_, basis data pesanan harus direplikasi lintas _region_, dan prosedur _failover_ harus otomatis penuh. Biaya infrastruktur jalur checkout naik sekitar 2,5 kali, ditambah kira-kira tiga bulan kerja satu tim.

  Manfaatnya paling banyak 39 menit lebih sedikit waktu mati per bulan. Pada rata-rata 83 pesanan per menit, itu sekitar 3.200 pesanan yang tertunda dalam bulan terburuk, dan sebagian besar pembelinya akan mencoba lagi. Lumbung memilih tetap di 99,9%. Uangnya dipakai untuk mempercepat pemulihan: _rollback_ otomatis dalam lima menit dan latihan insiden setiap bulan. Keputusan ini akan dinilai ulang jika checkout mati lebih dari dua kali dalam satu kuartal.
]

@tbl-02-konflik berisi konflik lain yang sering muncul, beserta keputusan Lumbung untuk masing-masing.

#figure(
  table(
    columns: (1fr, 2fr, 1.8fr),
    [Konflik], [Contoh di Lumbung], [Keputusan],
    [Keamanan dan performa], [Setiap permintaan ke API publik diperiksa tokennya, dan setiap panggilan antar-_service_ memakai TLS. Keduanya menambah beberapa milidetik per lompatan.], [Token diverifikasi sekali di _gateway_. _Service_ internal saling mengenali lewat mTLS, yaitu TLS yang memeriksa sertifikat kedua pihak (#bab(14)).],
    [Konsistensi dan ketersediaan], [Saat koneksi ke data stok terputus, checkout bisa menolak pesanan atau menerima pesanan tanpa cek stok.], [Produk segar dengan stok sedikit: tolak. Beras dan bumbu dengan stok besar: terima, lalu cocokkan belakangan (#bab(10)).],
    [Biaya dan ketersediaan], [Naik dari 99,9% ke 99,99% butuh lebih dari satu _region_ yang aktif bersamaan.], [Tetap 99,9%, dengan pemulihan yang lebih cepat.],
    [Performa dan kemudahan pemeliharaan], [_Cache_ dan data salinan mempercepat halaman produk, tetapi menambah tempat yang harus diperbarui saat harga berubah.], [_Cache_ hanya di Katalog, dengan satu jalur invalidasi yang dipicu _event_.],
    [Observabilitas dan privasi], [Log yang mencatat seluruh _payload_ memudahkan _debugging_, tetapi ikut mencatat alamat dan nomor telepon pembeli.], [Log mencatat ID, bukan isi. Data pribadi disamarkan sebelum ditulis.],
  ),
  caption: [Konflik antarkarakteristik yang sering muncul dan keputusan Lumbung.],
) <tbl-02-konflik>

Perhatikan kolom terakhir. Hampir tidak ada keputusan yang berlaku untuk seluruh sistem. Konflik konsistensi dan ketersediaan diputuskan berbeda untuk produk segar dan beras. Pertanyaan "mana yang lebih penting?" jarang punya satu jawaban. Pertanyaan yang lebih berguna adalah "untuk bagian ini, dalam kondisi ini, mana yang kita korbankan?".

== Fitness function untuk karakteristik

#bab(1) memperkenalkan _fitness function_, yaitu pengecekan otomatis yang mengukur apakah sistem masih punya sifat yang diinginkan. Contoh di sana menjaga batas modul. Karakteristik operasional juga bisa dijaga dengan cara yang sama.

Setelah Panen Raya 2023, Lumbung menjalankan uji beban setiap malam di lingkungan _staging_. Uji beban itu mengirim lalu lintas tiga kali lipat dari beban normal selama 10 menit, lalu menyimpan durasi setiap permintaan ke berkas JSON. Sesudahnya, sebuah tes membaca berkas itu dan membandingkannya dengan anggaran latensi per _endpoint_. @kode-02-anggaran menunjukkan tes tersebut.

#figure(
  ```python
  import json
  import statistics
  from pathlib import Path

  # Anggaran latensi per endpoint, dalam milidetik
  ANGGARAN_MS: dict[str, dict[str, float]] = {
      "POST /checkout": {"p95": 800, "p99": 1500},
      "GET /produk/{id}": {"p95": 250, "p99": 600},
      "GET /cari": {"p95": 400, "p99": 900},
  }
  BATAS_GAGAL = 0.005  # 0,5% permintaan


  def persentil(sampel: list[float], p: int) -> float:
      # quantiles(n=100) mengembalikan 99 titik potong: p1 sampai p99
      return statistics.quantiles(sampel, n=100, method="inclusive")[p - 1]


  def test_anggaran_latensi_uji_beban_malam() -> None:
      hasil = json.loads(Path("hasil/uji_beban_malam.json").read_text())
      pelanggaran: list[str] = []
      for endpoint, batas in ANGGARAN_MS.items():
          durasi: list[float] = hasil[endpoint]["durasi_ms"]
          jumlah_gagal: int = hasil[endpoint]["gagal"]
          for nama, maks in batas.items():
              nilai = persentil(durasi, int(nama.removeprefix("p")))
              if nilai > maks:
                  pelanggaran.append(f"{endpoint} {nama}={nilai:.0f} ms")
          rasio_gagal = jumlah_gagal / (jumlah_gagal + len(durasi))
          if rasio_gagal > BATAS_GAGAL:
              pelanggaran.append(f"{endpoint} gagal {rasio_gagal:.2%}")
      assert not pelanggaran, "Melewati anggaran: " + ", ".join(pelanggaran)
  ```,
  caption: [_Fitness function_ untuk latensi. Tes ini gagal jika persentil latensi atau persentase kegagalan dari uji beban malam melewati anggaran.],
) <kode-02-anggaran>

Ada beberapa keputusan kecil di balik tes ini. Tes tidak berjalan di setiap _pull request_, karena uji beban butuh lebih dari 10 menit dan lingkungan yang stabil. Hasil yang naik-turun karena mesin CI (_continuous integration_) yang sibuk akan membuat engineer berhenti percaya pada tes. Tes juga memeriksa p99, bukan hanya p95, karena pengalaman Panen Raya 2023 menunjukkan masalah besar justru muncul di ekor. Saat tes gagal, pesan kesalahannya menyebut _endpoint_ dan angkanya, sehingga engineer _on-call_ tahu harus mulai dari mana.

Dalam tiga bulan pertama, tes ini gagal empat kali. Tiga di antaranya karena perubahan kueri yang lupa memakai indeks. Ketiganya tertangkap sebelum sampai ke produksi, padahal tidak ada satu pun yang terlihat di tes unit.

=== Anggaran dependensi

Karakteristik struktural juga bisa dijaga dengan angka. Setiap dependensi pihak ketiga menambah risiko keamanan, ukuran _image_ kontainer, dan pekerjaan pembaruan. Lumbung menetapkan bahwa setiap _service_ boleh punya paling banyak 25 dependensi langsung. Setiap dependensi baru harus tercatat di daftar yang disetujui, dan daftar itu hanya bisa diubah lewat ADR (_Architecture Decision Record_), catatan pendek tentang satu keputusan arsitektur (#bab(4)). @kode-02-dependensi menunjukkan pengecekannya.

#figure(
  ```python
  import re
  import tomllib
  from pathlib import Path

  BATAS_DEPENDENSI = 25
  DAFTAR_DISETUJUI = Path("docs/dependensi-disetujui.txt")


  def nama_paket(spesifikasi: str) -> str:
      # "httpx[http2]>=0.27" -> "httpx"
      return re.split(r"[\[<>=~!; ]", spesifikasi, maxsplit=1)[0].lower()


  def test_dependensi_langsung_terkendali() -> None:
      konfigurasi = tomllib.loads(Path("pyproject.toml").read_text())
      spesifikasi = konfigurasi["project"]["dependencies"]
      paket = {nama_paket(s) for s in spesifikasi}
      disetujui = set(DAFTAR_DISETUJUI.read_text().split())

      assert len(paket) <= BATAS_DEPENDENSI, f"{len(paket)} dependensi"
      belum = sorted(paket - disetujui)
      assert not belum, f"Butuh ADR sebelum menambah: {belum}"
  ```,
  caption: [_Fitness function_ untuk jumlah dependensi langsung. Dependensi baru harus lewat daftar yang disetujui.],
) <kode-02-dependensi>

Tes ini tidak menilai apakah sebuah dependensi baik atau buruk. Tes ini hanya memaksa percakapan terjadi sebelum dependensi masuk, bukan setelah dependensi itu dipakai di tiga puluh berkas. Banyak _fitness function_ yang baik bekerja seperti ini: tes itu tidak menggantikan penilaian manusia, tetapi memastikan penilaian itu terjadi. #bab(17) membahas jenis-jenis _fitness function_ yang lain.

#ai-corner(judul: [Karakteristik baru untuk fitur AI])[
  Saat Lumbung membangun Tanya Lumbung, asisten AI yang menjawab pertanyaan pembeli, daftar karakteristiknya bertambah. Empat karakteristik muncul, dan sebagian tidak punya padanan di sistem biasa.

  Kualitas jawaban adalah yang paling sulit. Jawaban LLM bisa lancar dan meyakinkan tetapi salah. Kualitas tidak bisa dites dengan satu kasus uji, sehingga Lumbung mengukurnya sebagai persentase jawaban yang benar pada himpunan evaluasi berisi ratusan pertanyaan nyata. Biaya per permintaan menjadi karakteristik operasional, karena penyedia model menagih per token, yaitu potongan kata yang dibaca dan ditulis model. Satu pertanyaan dengan riwayat percakapan panjang bisa dua puluh kali lebih mahal dari pertanyaan pendek.

  Waktu token pertama (_time to first token_) menggantikan latensi biasa untuk jawaban yang dialirkan sedikit demi sedikit; pengguna mulai membaca sebelum jawaban selesai. Kepatuhan format mengukur seberapa sering keluaran model lolos validasi skema, misalnya JSON untuk kartu produk.

  Keempatnya sering saling tarik. Model yang lebih besar biasanya memberi jawaban lebih baik, tetapi lebih mahal dan lebih lambat memulai jawaban. Karena itu skenario kualitas sama bergunanya di sini. @tbl-02-ai menunjukkan target yang Lumbung tetapkan untuk Tanya Lumbung pada 2025.
]

#figure(
  table(
    columns: (1fr, 2fr, 1.3fr),
    [Karakteristik], [Cara mengukur], [Target Tanya Lumbung],
    [Kualitas jawaban], [Persentase jawaban yang benar dan didukung sumber pada himpunan evaluasi 300 pertanyaan (#bab(21))], [Minimal 85%],
    [Waktu token pertama], [p95 waktu dari pertanyaan dikirim sampai token pertama tampil di layar], [Di bawah 1,5 detik],
    [Biaya per permintaan], [Rata-rata biaya token per pertanyaan, termasuk penulisan ulang kueri dan pencarian (#bab(23))], [Paling banyak Rp80],
    [Kepatuhan format], [Persentase keluaran yang lolos validasi skema Pydantic pada percobaan pertama], [Minimal 99,5%],
  ),
  caption: [Karakteristik khas fitur AI dan target Tanya Lumbung.],
) <tbl-02-ai>

Target pada @tbl-02-ai diperlakukan sama seperti anggaran latensi checkout. Setiap perubahan _prompt_ atau model harus lolos keempatnya sebelum dirilis. Perubahan yang menaikkan kualitas dua poin tetapi menggandakan biaya tidak otomatis diterima. Perubahan seperti itu dibawa ke rapat dan diputuskan dengan data, seperti _trade-off_ lain di bab ini.

#daftar-periksa(
  [Apa tiga sampai lima karakteristik terpenting untuk bagian sistem ini, dan apakah pemangku kepentingan setuju?],
  [Karakteristik implisit apa yang belum tertulis, misalnya data tidak boleh hilang atau data pribadi tidak boleh bocor?],
  [Apakah setiap karakteristik utama ditulis sebagai skenario dengan ukuran respons berupa angka?],
  [Apakah latensi diukur dengan persentil (p95, p99), bukan rata-rata?],
  [Apakah ketersediaan diukur dari sisi pengguna, bukan dari _health check_ proses?],
  [Berapa ketersediaan gabungan semua komponen di jalur sinkron, dan apakah masih memenuhi target?],
  [Konflik antarkarakteristik mana yang sudah diputuskan, dan di mana keputusan itu dicatat?],
  [Karakteristik mana yang sudah dijaga dengan _fitness function_?],
)

#latihan(
  [Pilih satu fitur di sistem Anda. Tulis skenario kualitas lengkap dengan enam bagian untuk karakteristik terpentingnya. Tunjukkan ke rekan dari tim produk dan catat angka mana yang mereka ubah.],
  [Halaman checkout Anda memanggil lima komponen secara berurutan, masing-masing dengan ketersediaan 99,95%. Hitung ketersediaan gabungannya dan waktu mati per bulan. Komponen mana yang akan Anda keluarkan dari jalur sinkron, dan apa akibatnya bagi pengguna?],
  [Ambil data latensi nyata dari satu _endpoint_ di sistem Anda selama satu hari. Hitung rata-rata, p50, p95, dan p99. Seberapa jauh rata-rata dari p99?],
  [Ubah @kode-02-anggaran agar anggaran dibaca dari berkas YAML yang dimiliki tim produk, bukan ditulis di kode. Apa keuntungan dan risikonya?],
)

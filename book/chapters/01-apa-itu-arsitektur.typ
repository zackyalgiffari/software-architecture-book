#import "../template.typ": *
#import "../components.typ": *
#import "../diagrams.typ": *

= Apa Itu Software Architecture <bab-01>

Pada awal 2021, Lumbung hanya punya empat engineer dan satu aplikasi FastAPI yang terhubung ke satu basis data PostgreSQL. Menambah metode pembayaran baru, misalnya dompet digital, butuh dua hari. Satu orang menulis kodenya, satu orang lain mengecek, lalu fitur itu dirilis sore harinya.

Dua tahun kemudian, pekerjaan yang sama butuh tiga minggu. Tim sudah tiga puluh orang, tetapi masalahnya bukan jumlah orang. Kode pembayaran sudah tersebar di sebelas modul. Modul promo membaca tabel pembayaran secara langsung. Modul notifikasi menebak status pembayaran dari kolom yang namanya sudah tidak sesuai isinya. Setiap perubahan kecil memicu kerusakan di tempat yang tidak terduga.

Tidak ada satu keputusan buruk yang membuat Lumbung sampai di titik ini. Yang terjadi adalah ratusan keputusan kecil yang masuk akal pada harinya, tetapi tidak pernah dilihat sebagai satu kesatuan. Buku ini membahas cara melihat kesatuan itu. Nama yang biasa dipakai untuk kesatuan itu adalah arsitektur perangkat lunak.

Setelah membaca bab ini, Anda akan bisa membedakan keputusan arsitektur dari keputusan desain biasa, menjelaskan mengapa setiap pilihan arsitektur selalu punya harga, dan mulai melihat hubungan antara bentuk tim dan bentuk sistem.

== Arsitektur adalah keputusan yang mahal diubah

Banyak definisi arsitektur perangkat lunak. Standar ISO/IEC/IEEE 42010 mendefinisikannya sebagai konsep atau sifat dasar sebuah sistem dalam lingkungannya, yang terwujud dalam elemen-elemennya, hubungan antarelemen, serta prinsip desain dan evolusinya.#footnote[ISO/IEC/IEEE 42010:2011, _Systems and software engineering — Architecture description_.] Definisi ini benar, tetapi sulit dipakai saat Anda sedang memutuskan sesuatu di rapat hari Selasa.

Definisi yang lebih praktis datang dari Ralph Johnson, yang dikutip Martin Fowler dalam esai "Who Needs an Architect?". Menurut Johnson, arsitektur adalah keputusan yang Anda harap bisa Anda ambil dengan benar sejak awal, karena keputusan itu sulit diubah belakangan.#footnote[Martin Fowler, "Who Needs an Architect?", _IEEE Software_, Juli/Agustus 2003.] Fowler kemudian meringkasnya menjadi: arsitektur adalah hal-hal penting, apa pun itu.

Definisi kedua ini memberi Anda alat ukur. Untuk setiap keputusan, tanyakan: kalau ternyata salah, berapa biaya mengubahnya enam bulan lagi? Jika jawabannya "cukup ganti satu fungsi", itu keputusan desain biasa. Jika jawabannya "harus memindahkan data jutaan pesanan dan mengubah empat tim", itu keputusan arsitektur.

Contoh di Lumbung membuat perbedaannya terasa:

- Memilih nama variabel `harga_total` atau `total_harga` mudah diubah. Satu kali _refactor_, selesai.
- Memilih format uang sebagai `float` atau sebagai bilangan bulat dalam satuan rupiah sudah lebih mahal. Begitu jutaan baris data tersimpan sebagai `float`, Anda harus memigrasi data dan mengaudit semua perhitungan.
- Memilih apakah modul Promo boleh membaca tabel milik modul Pembayaran adalah keputusan arsitektur. Jika dibolehkan, setiap perubahan skema pembayaran harus dikoordinasikan dengan tim Promo selamanya.

Perhatikan bahwa ukuran kode tidak menentukan. Keputusan tentang format uang mungkin hanya mengubah dua baris kode. Yang menentukan adalah seberapa jauh akibatnya menyebar dan seberapa sulit ditarik kembali.

#definisi([Keputusan arsitektur])[
  Keputusan yang akibatnya menyebar ke banyak bagian sistem atau banyak tim, sehingga mahal atau lambat untuk diubah. Contoh: cara sistem dipecah menjadi bagian-bagian, cara bagian-bagian itu berkomunikasi, siapa pemilik data, dan teknologi dasar yang dipakai bersama.
]

=== Empat hal yang hampir selalu arsitektural

Dari pengalaman, ada empat jenis keputusan yang hampir selalu masuk kategori mahal diubah.

Pertama, cara sistem dipecah. Apakah Lumbung satu aplikasi besar, beberapa modul dalam satu aplikasi, atau puluhan _service_ terpisah? Pecahan ini menentukan siapa bisa merilis apa, dan kapan.

Kedua, cara bagian-bagian berkomunikasi. Panggilan fungsi biasa, permintaan HTTP sinkron, atau pesan lewat antrean memberi sifat yang sangat berbeda saat terjadi gangguan. #bab(10) dan #bab(11) membahas ini secara rinci.

Ketiga, kepemilikan data. Jika dua bagian sistem menulis ke tabel yang sama, keduanya terikat erat walaupun kodenya terpisah. Di Lumbung, inilah sumber masalah pembayaran tadi.

Keempat, teknologi dasar yang dipakai bersama. Bahasa pemrograman, basis data utama, dan platform tempat aplikasi berjalan sulit diganti karena semua kode bergantung padanya.

== Arsitektur dan desain ada di satu garis

Orang sering bertanya di mana batas antara arsitektur dan desain. Jawaban jujurnya: tidak ada batas yang tegas. Keduanya ada di satu garis yang sama, dari keputusan yang paling mahal diubah sampai yang paling murah.

@gbr-01-spektrum menunjukkan garis ini dengan contoh dari Lumbung. Di ujung kiri ada keputusan yang memengaruhi seluruh perusahaan. Di ujung kanan ada keputusan di dalam satu fungsi. Di tengah ada wilayah abu-abu, misalnya pola yang dipakai di dalam satu modul.

#gambar(
  arsitektur(
    spacing: (6mm, 6mm),
    kotak((0, 0), [Basis data utama], ket: [PostgreSQL]),
    kotak((1, 0), [Batas modul], ket: [Pesanan vs Pembayaran]),
    kotak((2, 0), [Pola di dalam modul], ket: [Repository]),
    kotak((3, 0), [Struktur kelas], ket: [`KeranjangBelanja`]),
    kotak((4, 0), [Nama variabel], ket: [`total_harga`]),
    edge((0, 1), (4, 1), "<|-|>", stroke: 1pt + warna.aksen),
    node((0, 1.5), text(fill: warna.aksen, weight: "semibold")[Mahal diubah]),
    node((2, 1.5), text(fill: warna.abu)[wilayah abu-abu]),
    node((4, 1.5), text(fill: warna.aksen, weight: "semibold")[Murah diubah]),
  ),
  [Arsitektur dan desain berada di satu garis. Posisi sebuah keputusan ditentukan oleh biaya mengubahnya, bukan oleh ukuran kodenya.],
  label: <gbr-01-spektrum>,
)

Garis ini punya akibat praktis. Anda tidak perlu menunggu jabatan "arsitek" untuk mengambil keputusan arsitektur. Setiap engineer yang membuat tabel baru, menambah dependensi ke pustaka baru, atau memutuskan bahwa modul A boleh memanggil modul B sedang bergerak ke kiri garis itu. Yang membedakan engineer berpengalaman adalah kesadaran bahwa ia sedang bergerak ke kiri, sehingga ia berhenti sejenak untuk berpikir.

@tbl-01-contoh memberi beberapa contoh keputusan nyata dari Lumbung beserta alasan mengapa keputusan itu masuk kategori arsitektur atau tidak.

#figure(
  table(
    columns: (1.5fr, 0.7fr, 2fr),
    [Keputusan], [Kategori], [Alasan],
    [Menyimpan harga dalam rupiah sebagai bilangan bulat], [Arsitektur], [Semua modul dan laporan keuangan bergantung pada format ini. Mengubahnya butuh migrasi data.],
    [Modul Pesanan memanggil Pembayaran lewat antarmuka, bukan membaca tabelnya], [Arsitektur], [Menentukan apakah dua tim bisa bekerja tanpa saling menunggu.],
    [Memakai Redis sebagai _cache_ katalog], [Abu-abu], [Mudah dilepas jika aksesnya lewat satu lapisan. Mahal jika kode Redis tersebar di mana-mana.],
    [Memakai pola Repository di modul Katalog], [Desain], [Hanya berdampak di dalam satu modul dan bisa diubah oleh satu tim.],
    [Nama fungsi `hitung_ongkir()`], [Desain], [Satu kali _refactor_ dengan bantuan IDE.],
  ),
  caption: [Contoh keputusan di Lumbung dan kategorinya.],
) <tbl-01-contoh>

Baris tentang Redis menarik. Keputusan yang sama bisa menjadi murah atau mahal tergantung cara Anda menerapkannya. Jika semua akses ke Redis lewat satu kelas kecil, mengganti Redis dengan yang lain cukup mengubah kelas itu. Jika ratusan baris kode memanggil perintah Redis secara langsung, keputusan tadi berubah menjadi keputusan arsitektur tanpa pernah dibahas. Banyak keputusan arsitektur yang buruk lahir dengan cara ini: diambil diam-diam sebagai keputusan desain.

== Semua pilihan punya harga

Mark Richards dan Neal Ford menulis dua "hukum" arsitektur perangkat lunak dalam buku _Fundamentals of Software Architecture_.#footnote[Mark Richards dan Neal Ford, _Fundamentals of Software Architecture_, O'Reilly, 2020.] Hukum pertama: semua hal dalam arsitektur perangkat lunak adalah _trade-off_. Hukum kedua: alasan (_mengapa_) lebih penting daripada caranya (_bagaimana_).

_Trade-off_ berarti setiap pilihan memberi sesuatu dan mengambil sesuatu. Tidak ada pilihan yang hanya memberi. Jika ada yang menawarkan arsitektur yang "cepat, murah, aman, dan mudah diubah" sekaligus tanpa biaya, kemungkinan besar biayanya belum terlihat.

Ambil contoh keputusan Lumbung pada 2024 untuk memisahkan Pembayaran menjadi _service_ tersendiri. Keuntungannya nyata:

- Tim Pembayaran bisa merilis kapan saja tanpa menunggu tim lain.
- Data kartu dan dompet digital terisolasi, sehingga audit keamanan lebih sempit.
- Lonjakan lalu lintas di Katalog tidak lagi memperlambat Pembayaran.

Biayanya juga nyata:

- Panggilan yang dulu berupa fungsi biasa sekarang melewati jaringan. Panggilan itu bisa lambat, gagal, atau terkirim dua kali.
- Transaksi basis data tidak lagi bisa mencakup pesanan dan pembayaran sekaligus. Lumbung harus belajar pola Saga (#bab(12)).
- Butuh orang yang mengurus _deployment_, pemantauan, dan _on-call_ untuk satu _service_ lagi.

Keputusan itu tetap tepat untuk Lumbung pada 2024, karena masalah terbesar saat itu adalah tim yang saling menunggu. Keputusan yang sama akan salah untuk Lumbung pada 2021, saat empat engineer belum punya masalah koordinasi dan belum punya tenaga untuk mengurus sistem terdistribusi.

#tradeoff(judul: [Pertanyaan yang lebih berguna])[
  Jangan bertanya "arsitektur mana yang terbaik?". Pertanyaan itu tidak punya jawaban. Tanyakan "untuk masalah kita saat ini, kita rela membayar apa, dan apa yang kita dapat sebagai gantinya?". Tulis kedua sisi secara eksplisit. Jika Anda tidak bisa menyebut satu pun kerugian dari pilihan Anda, Anda belum cukup memahami pilihan itu.
]

Hukum kedua juga penting. Kode menunjukkan _bagaimana_ sistem dibangun. Kode tidak menunjukkan _mengapa_. Dua tahun lagi, engineer baru di Lumbung akan melihat bahwa Pembayaran adalah _service_ terpisah. Ia tidak akan tahu bahwa keputusan itu diambil karena masalah koordinasi tim, bukan karena performa. Tanpa tahu alasannya, ia bisa saja menggabungkannya kembali saat masalah koordinasi sudah hilang, atau justru memecah lebih banyak _service_ dengan alasan yang salah. Karena itu, #bab(4) membahas cara mencatat alasan keputusan dalam dokumen pendek yang disebut _Architecture Decision Record_ (ADR).

== Biaya perubahan naik diam-diam

Masalah Lumbung pada 2023 tidak muncul dalam satu hari. Biaya perubahan naik sedikit demi sedikit, dan setiap kenaikan terlalu kecil untuk diperhatikan.

@gbr-01-biaya menggambarkan pola yang sering terjadi. Pada bulan-bulan awal, tim yang tidak memikirkan struktur justru bergerak lebih cepat. Mereka tidak membuang waktu untuk batas modul atau antarmuka. Setelah beberapa waktu, garisnya berbalik. Setiap fitur baru harus melewati kode yang makin kusut, sehingga waktu per fitur terus naik.

#gambar(
  grafik(
    xlabel: [Bulan sejak proyek dimulai],
    ylabel: [Hari kerja per fitur],
    legend: (position: top + left),
    lq.plot((0, 3, 6, 9, 12, 18, 24, 30), (3, 3.2, 3.8, 4.8, 6.2, 9.5, 14, 19), mark: "o", label: [Tanpa perhatian pada struktur]),
    lq.plot((0, 3, 6, 9, 12, 18, 24, 30), (4.5, 4.4, 4.3, 4.3, 4.4, 4.6, 4.9, 5.2), mark: "s", label: [Dengan batas modul yang dijaga]),
  ),
  [Waktu rata-rata untuk menyelesaikan satu fitur berukuran sedang. Garis bertemu sekitar bulan ke-5; setelah itu jaraknya terus melebar. #ilustratif],
  label: <gbr-01-biaya>,
)

Martin Fowler menyebut pola ini sebagai _Design Stamina Hypothesis_: desain yang baik tidak membuat Anda cepat di awal, tetapi membuat Anda tetap cepat dalam jangka panjang.#footnote[Martin Fowler, "Design Stamina Hypothesis", martinfowler.com, 2007.] Fowler sengaja menyebutnya hipotesis, karena produktivitas engineer sulit diukur secara objektif. Walaupun begitu, hampir semua engineer yang pernah bekerja di kode berumur tiga tahun mengenali bentuk kurva ini.

Ada dua pelajaran dari grafik ini.

Pelajaran pertama: untuk prototipe yang umurnya beberapa minggu, tidak memikirkan struktur adalah pilihan yang sah. Jika Lumbung hanya ingin menguji apakah orang mau membeli sayur lewat aplikasi, struktur yang rapi adalah pemborosan. Yang penting adalah jujur bahwa itu prototipe, dan siap membuangnya.

Pelajaran kedua: titik balik datang lebih cepat daripada yang biasanya diperkirakan tim. Dalam contoh di atas titik itu ada di bulan kelima. Banyak tim baru sadar di bulan kedua puluh, saat jaraknya sudah besar.

#insiden(judul: [Tiga minggu untuk satu metode pembayaran])[
  Pada pertengahan 2023, tim Pembayaran Lumbung diminta menambahkan pembayaran lewat QRIS. Estimasi awal: tiga hari. Setelah dua hari, Rina, _tech lead_ tim Pesanan, menemukan bahwa modul Promo menghitung diskon dengan membaca kolom `payment_method` langsung dari tabel `payments`. Modul Notifikasi juga membaca kolom yang sama untuk memilih isi pesan. Laporan keuangan harian menebak biaya transaksi dari kolom itu.

  Tidak ada satu pun pembaca ini yang tercatat. Tim baru menemukannya setelah fitur QRIS di lingkungan uji membuat diskon dihitung ganda. Pekerjaan akhirnya selesai dalam tiga minggu, dua di antaranya dipakai untuk mencari dan memperbaiki pembaca tersembunyi.

  Pelajarannya bukan "jangan membaca tabel tim lain" secara mutlak. Pelajarannya: setiap ketergantungan pada data milik pihak lain adalah keputusan arsitektur, dan harus terlihat.
]

== Apa yang sebenarnya dikerjakan arsitek

Kata "arsitek" sering membuat orang membayangkan seseorang yang menggambar diagram besar lalu menyerahkannya ke tim. Gambaran ini menyesatkan. Di perusahaan seukuran Lumbung, pekerjaan arsitektur biasanya dikerjakan oleh _tech lead_, _staff engineer_, atau engineer senior yang juga menulis kode.

Richards dan Ford mendaftar beberapa harapan terhadap seorang arsitek. Berikut versi yang disesuaikan dengan pengalaman di tim produk:

1. Mengambil keputusan arsitektur dan menuliskan alasannya. Bukan memutuskan semua hal, tetapi memastikan keputusan penting diambil dengan sadar.
2. Terus menilai arsitektur yang sudah berjalan. Arsitektur yang tepat pada 2021 bisa salah pada 2024. Seseorang harus memperhatikan kapan asumsinya sudah tidak berlaku.
3. Mengikuti perkembangan teknologi secukupnya untuk tahu pilihan apa yang tersedia, tanpa harus mencoba semuanya.
4. Memastikan keputusan benar-benar dijalankan. Keputusan yang hanya ada di dokumen tidak berarti apa-apa jika kode bergerak ke arah lain.
5. Memahami bisnis. Pilihan teknis hanya bisa dinilai jika Anda tahu apa yang penting bagi bisnis. Bagi Lumbung, checkout yang lambat saat Panen Raya jauh lebih mahal daripada halaman profil yang lambat.
6. Berkomunikasi dan bernegosiasi. Sebagian besar keputusan arsitektur melibatkan lebih dari satu tim. Keputusan yang benar secara teknis tetapi tidak diterima tim tidak akan berjalan.

Ada juga hal yang sebaiknya tidak dikerjakan arsitek. Arsitek tidak perlu memilih nama kelas atau struktur folder di dalam modul tim lain. Semakin banyak keputusan kecil yang diambil oleh satu orang, semakin lambat tim bergerak, dan semakin sedikit tim belajar mengambil keputusan sendiri.

=== Fullstack AI engineer juga mengambil keputusan arsitektur

Peran fullstack AI engineer berada di persimpangan aplikasi web biasa dan komponen AI. Dimas, _AI engineer_ di Lumbung, setiap minggu mengambil keputusan yang dampaknya menyebar: model mana yang dipakai, apakah memanggil API vendor secara langsung atau lewat lapisan perantara, di mana riwayat percakapan disimpan, dan bagaimana kualitas jawaban diukur.

Keputusan seperti ini sering diambil cepat karena ekosistem AI bergerak cepat. Justru karena itu keputusan tersebut perlu dilihat sebagai keputusan arsitektur. Model berganti setiap beberapa bulan. Kode yang memanggil satu vendor secara langsung di dua puluh tempat akan mahal saat Lumbung ingin pindah ke model lain. Bagian V buku ini membahas keputusan-keputusan ini secara khusus.

== Bentuk tim menjadi bentuk sistem

Pada 1968, Melvin Conway menulis makalah berjudul "How Do Committees Invent?". Salah satu kalimatnya kemudian dikenal sebagai Hukum Conway: organisasi yang merancang sebuah sistem akan menghasilkan desain yang strukturnya meniru struktur komunikasi organisasi itu.#footnote[Melvin E. Conway, "How Do Committees Invent?", _Datamation_, April 1968.]

Kedengarannya seperti teori manajemen, tetapi akibatnya sangat teknis. Jika tim Pesanan dan tim Pembayaran jarang berkomunikasi, antarmuka antara kode Pesanan dan Pembayaran cenderung jelas dan formal. Jika kedua tim duduk bersama dan saling mengubah kode satu sama lain setiap hari, batas antara kedua bagian kode cenderung kabur.

@gbr-01-conway menunjukkan apa yang terjadi di Lumbung pada 2022. Ada tiga tim: tim Web, tim Mobile, dan tim Backend. Sistemnya pun terbentuk menjadi tiga lapisan besar: aplikasi web, aplikasi mobile, dan satu _backend_ raksasa. Masalahnya, fitur bisnis seperti promo melintasi ketiga lapisan. Setiap fitur promo membutuhkan tiga tim bekerja bersama, sehingga setiap fitur menunggu jadwal tiga tim.

#gambar(
  arsitektur(
    spacing: (12mm, 8mm),
    kotak((0, 0), [Tim Web]),
    kotak((1, 0), [Tim Mobile]),
    kotak((2, 0), [Tim Backend]),
    svc((0, 2), [Aplikasi Web]),
    svc((1, 2), [Aplikasi Mobile]),
    svc((2, 2), [Backend tunggal], ket: [promo, pesanan, katalog, …]),
    edge((0, 0), (0, 2), "-|>"),
    edge((1, 0), (1, 2), "-|>", [membentuk]),
    edge((2, 0), (2, 2), "-|>"),
    node((3.25, 0), align(left, text(fill: warna.abu)[Struktur tim\ (2022)])),
    node((3.25, 2), align(left, text(fill: warna.abu)[Struktur sistem\ yang terbentuk])),
    zona(((0, 2), (2, 2)), [Fitur promo menyentuh ketiganya], warna-garis: rgb("#b42318")),
  ),
  [Hukum Conway di Lumbung pada 2022. Tim dibagi berdasarkan lapisan teknis, sehingga sistem ikut terbagi per lapisan. Fitur bisnis seperti promo selalu melintasi tiga tim.],
  label: <gbr-01-conway>,
)

Pada 2023, Lumbung mengubah susunan tim berdasarkan area bisnis: tim Katalog, Pesanan, Pembayaran, Pengiriman, dan Promo. Setiap tim berisi engineer web, mobile, dan _backend_. Langkah ini sering disebut _Inverse Conway Maneuver_: Anda menyusun tim sesuai arsitektur yang Anda inginkan, lalu membiarkan Hukum Conway bekerja ke arah yang benar.

Manuver ini tidak gratis. Engineer _backend_ yang dulu duduk bersama kini tersebar di lima tim, sehingga praktik bersama seperti cara menulis migrasi basis data mulai berbeda-beda. Lumbung menjawabnya dengan forum mingguan antartim dan tim platform kecil yang dipimpin Bagas. Ini contoh lain bahwa setiap pilihan punya harga.

#catatan[
  Hukum Conway berlaku dua arah. Jika Anda merancang arsitektur dengan sepuluh _service_ tetapi hanya punya dua tim, sepuluh _service_ itu akan pelan-pelan saling terikat sampai bentuknya mengikuti dua tim tersebut. Saat merancang arsitektur, selalu tanyakan siapa yang akan memiliki setiap bagian.
]

== Arsitektur bisa dicek dengan kode

Keputusan arsitektur yang hanya ditulis di dokumen mudah dilanggar. Engineer baru tidak membacanya, dan engineer lama lupa. Cara yang lebih andal adalah mengubah keputusan itu menjadi tes otomatis yang berjalan setiap kali ada perubahan kode.

Setelah insiden QRIS, Lumbung memutuskan bahwa modul lain tidak boleh mengimpor isi internal modul Pembayaran. Modul lain hanya boleh memakai `lumbung.pembayaran.api`, sebuah berkas kecil yang berisi fungsi-fungsi publik. Keputusan ini mereka tulis sebagai tes seperti pada @kode-01-batas.

#figure(
  ```python
  import ast
  from pathlib import Path

  AKAR = Path("src/lumbung")
  MODUL_TERLINDUNG = "lumbung.pembayaran"
  PINTU_RESMI = "lumbung.pembayaran.api"


  def impor_dalam_berkas(berkas: Path) -> list[str]:
      pohon = ast.parse(berkas.read_text(encoding="utf-8"))
      hasil: list[str] = []
      for simpul in ast.walk(pohon):
          if isinstance(simpul, ast.ImportFrom) and simpul.module:
              hasil.append(simpul.module)
          elif isinstance(simpul, ast.Import):
              hasil.extend(alias.name for alias in simpul.names)
      return hasil


  def test_modul_lain_hanya_memakai_api_pembayaran() -> None:
      pelanggaran: list[str] = []
      for berkas in AKAR.rglob("*.py"):
          if "pembayaran" in berkas.parts:
              continue  # modul Pembayaran boleh mengimpor isinya sendiri
          for nama in impor_dalam_berkas(berkas):
              if nama.startswith(MODUL_TERLINDUNG) and nama != PINTU_RESMI:
                  pelanggaran.append(f"{berkas}: {nama}")
      assert not pelanggaran, "Impor terlarang:\n" + "\n".join(pelanggaran)
  ```,
  caption: [Tes yang menjaga batas modul Pembayaran. Tes ini gagal jika ada modul lain yang mengimpor isi internal Pembayaran.],
) <kode-01-batas>

Tes ini sederhana. Ia membaca semua berkas Python, mencari pernyataan `import`, lalu gagal jika ada modul lain yang mengimpor bagian internal Pembayaran. Ada pustaka yang melakukan hal serupa dengan lebih lengkap, misalnya import-linter, tetapi idenya sama.

Tes ini juga tidak sempurna. Ia tidak bisa mendeteksi modul yang membaca tabel `payments` lewat SQL mentah. Untuk itu Lumbung menambahkan aturan lain: setiap modul memakai pengguna basis data sendiri yang hanya punya akses ke tabelnya sendiri. Aturan di tingkat basis data lebih sulit dilanggar daripada aturan di tingkat kode.

Tes seperti ini disebut _fitness function_, istilah dari buku _Building Evolutionary Architectures_.#footnote[Neal Ford, Rebecca Parsons, dan Patrick Kua, _Building Evolutionary Architectures_, O'Reilly, 2017.] _Fitness function_ adalah pengecekan otomatis yang mengukur seberapa jauh sistem masih sesuai dengan sifat yang diinginkan. #bab(2) dan #bab(17) membahasnya lebih jauh.

== Arsitektur sebagai siklus, bukan dokumen

Karena kebutuhan bisnis dan ukuran tim berubah, arsitektur juga harus berubah. Arsitektur yang tepat untuk 2.000 pesanan per hari tidak sama dengan arsitektur untuk 120.000 pesanan per hari. Yang perlu dijaga adalah kemampuan untuk berubah dengan aman, bukan bentuk arsitektur pada satu titik waktu.

@gbr-01-siklus menunjukkan siklus yang dipakai Lumbung sejak 2023. Siklus dimulai dari kebutuhan dan batasan. Tim mengambil keputusan dan mencatat alasannya. Keputusan diterapkan di kode dan dijaga dengan _fitness function_. Data dari produksi, seperti latensi, insiden, dan waktu per fitur, memberi tahu apakah asumsi awal masih benar. Jika tidak, siklus berputar lagi.

#gambar(
  arsitektur(
    spacing: (16mm, 10mm),
    kotak((0, 0), [Kebutuhan & batasan], ket: [bisnis, tim, biaya], name: <keb>),
    kotak((2, 0), [Keputusan], ket: [dicatat sebagai ADR], name: <kep>),
    kotak((2, 2), [Penerapan], ket: [kode + _fitness function_], name: <pen>),
    kotak((0, 2), [Umpan balik produksi], ket: [metrik, insiden, kecepatan tim], name: <umpan>),
    edge(<keb>, <kep>, "-|>", [pilih opsi]),
    edge(<kep>, <pen>, "-|>", [bangun]),
    edge(<pen>, <umpan>, "-|>", [amati]),
    edge(<umpan>, <keb>, "-|>", [asumsi masih benar?]),
  ),
  [Siklus keputusan arsitektur. Setiap putaran bisa singkat, misalnya satu minggu untuk keputusan kecil, atau beberapa bulan untuk perubahan besar.],
  label: <gbr-01-siklus>,
)

Satu hal yang sering terlewat adalah anak panah dari produksi kembali ke kebutuhan. Banyak tim mengambil keputusan, menerapkannya, lalu tidak pernah mengecek apakah keputusan itu memberi hasil yang diharapkan. Lumbung memisahkan Pembayaran dengan harapan waktu rilis tim Pembayaran turun. Enam bulan kemudian mereka mengecek: rata-rata waktu dari _merge_ sampai produksi turun dari empat hari menjadi enam jam. Angka seperti ini membuat diskusi arsitektur berikutnya lebih mudah, karena tim berdebat dengan data, bukan dengan selera.

#ai-corner(judul: [Komponen yang jawabannya tidak selalu sama])[
  Hampir semua komponen yang Anda kenal bersifat deterministik: masukan yang sama menghasilkan keluaran yang sama. Model bahasa besar (_large language model_, LLM) tidak begitu. Pertanyaan yang sama bisa menghasilkan jawaban yang sedikit berbeda, dan sesekali jawaban yang salah dengan nada yakin.

  Sifat ini mengubah beberapa keputusan arsitektur. Pertama, Anda butuh cara mengukur kualitas yang bukan sekadar tes lulus atau gagal; #bab(21) membahas evaluasi. Kedua, Anda butuh pengaman di sekitar model, misalnya memvalidasi keluaran sebelum dipakai; #bab(22) membahasnya. Ketiga, model adalah dependensi yang mahal dan sering berganti, sehingga cara Anda memanggilnya termasuk keputusan arsitektur. Di Lumbung, semua panggilan ke LLM melewati satu antarmuka bernama `LLMClient`, sehingga mengganti model atau vendor cukup dilakukan di satu tempat.
]

== Cara berpikir yang dibangun buku ini

Bab-bab berikutnya membahas banyak pola dan gaya arsitektur. Pola itu berguna, tetapi pola bukan tujuan. Tujuan buku ini adalah membangun cara berpikir yang bisa Anda pakai untuk masalah yang belum dibahas di buku mana pun.

Cara berpikir itu bisa diringkas menjadi lima kebiasaan:

1. Untuk setiap keputusan, tanyakan berapa biaya mengubahnya nanti. Semakin mahal, semakin layak dipikirkan dan dicatat.
2. Sebutkan biaya dari setiap pilihan, bukan hanya keuntungannya.
3. Tulis alasannya, karena kode hanya menunjukkan hasilnya.
4. Lihat bentuk tim sebelum menggambar bentuk sistem.
5. Ubah keputusan penting menjadi pengecekan otomatis, lalu ukur apakah keputusan itu memberi hasil yang diharapkan.

#bab(2) memulai dari pertanyaan yang muncul di kebiasaan pertama: jika arsitektur adalah soal _trade-off_, apa saja sifat sistem yang bisa kita tukar? Jawabannya adalah karakteristik arsitektur, seperti ketersediaan, skalabilitas, dan kemudahan pemeliharaan, beserta cara mengukurnya.

#daftar-periksa(
  [Apakah keputusan ini mahal diubah dalam enam bulan? Jika ya, apakah sudah dibahas dengan tim yang terdampak?],
  [Apakah kerugian dari pilihan ini sudah ditulis, bukan hanya keuntungannya?],
  [Apakah alasan keputusan dicatat di tempat yang akan ditemukan engineer baru?],
  [Apakah ada modul yang membaca atau menulis data milik modul lain tanpa tercatat?],
  [Siapa tim yang akan memiliki setiap bagian sistem? Apakah jumlah bagiannya masuk akal untuk jumlah tim?],
  [Apakah ada keputusan penting yang bisa dijaga dengan tes otomatis?],
  [Kapan dan dengan data apa keputusan ini akan dinilai ulang?],
)

#latihan(
  [Pilih satu sistem yang sedang Anda kerjakan. Tulis lima keputusan yang menurut Anda paling mahal untuk diubah. Untuk masing-masing, perkirakan berapa hari kerja yang dibutuhkan untuk mengubahnya.],
  [Dari lima keputusan itu, pilih satu. Tulis dua keuntungan dan dua kerugiannya. Jika Anda kesulitan menemukan kerugian, tanyakan ke rekan yang dulu tidak setuju dengan keputusan itu.],
  [Gambar struktur tim di tempat Anda bekerja, lalu gambar struktur sistemnya. Di mana keduanya mirip? Di mana keduanya berbeda, dan masalah apa yang muncul di bagian yang berbeda itu?],
  [Modifikasi @kode-01-batas agar bisa menjaga lebih dari satu modul. Gunakan sebuah _dictionary_ yang memetakan nama modul ke pintu resminya.],
)

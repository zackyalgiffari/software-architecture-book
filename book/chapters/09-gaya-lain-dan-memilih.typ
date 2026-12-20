#import "../template.typ": *
#import "../components.typ": *
#import "../diagrams.typ": *

// Bingkai putus-putus tanpa label, untuk kelompok node yang tingginya lebih dari satu baris.
#let bingkai(enclose, warna-garis) = node(
  enclose: enclose,
  stroke: (paint: warna-garis, thickness: 0.7pt, dash: "dashed"),
  fill: none, corner-radius: 5pt, inset: 9pt, snap: false, layer: -1,
)
#let label-bingkai(pos, warna-garis, isi) = node(pos, text(size: 0.92em, weight: "semibold", fill: warna-garis, isi))

// Gambar besar yang boleh mengapung ke atas atau bawah halaman.
#let gambar-apung(isi, caption, label: none) = {
  let f = figure(muat(isi), caption: caption, kind: image, placement: auto)
  if label == none { f } else [#f #label]
}

// Bintang penilaian: n bintang penuh dari 5.
#let bintang(n) = text(fill: rgb("#b4610f"), tracking: -0.5pt)[#("★" * n)#text(fill: rgb("#d0d5dd"))[#("★" * (5 - n))]]

= Gaya Lain dan Cara Memilih Gaya <bab-09>

Awal 2024, tim Pemasok yang baru dibentuk butuh fitur impor katalog. Pemasok mengunggah berkas CSV berisi ratusan sampai puluhan ribu produk, lalu sistem memasukkannya ke Katalog. Bagas, Rina, dan dua engineer lain membahasnya di rapat tinjauan arsitektur.

Tiga usulan muncul. Satu engineer ingin membuat _service_ baru bernama Impor. Bagas mengusulkan fungsi _serverless_ yang berjalan setiap kali berkas diunggah. Rina ingin modul biasa di dalam aplikasi inti. Masing-masing membawa pengalaman dari tempat kerja sebelumnya. Setelah 90 menit, rapat selesai tanpa keputusan.

Masalahnya bukan kekurangan pilihan. Masalahnya, tim tidak punya cara bersama untuk menilai pilihan. Setiap orang membandingkan gaya yang ia kenal dengan gaya yang tidak ia sukai.

Bab 5 sampai 8 membahas gaya yang paling sering dipakai. Bab ini melengkapinya dengan lima gaya lain: _service-based_, _serverless_, _microkernel_, _pipeline_, dan _space-based_, lalu memberi satu cara memilih yang bisa diulang. Setelah membaca bab ini, Anda akan bisa mengenali kapan setiap gaya cocok, menyebut biaya utamanya, dan memilih gaya berdasarkan karakteristik, ukuran tim, dan kematangan operasional.

== Service-based architecture sebagai jalan tengah

Mark Richards dan Neal Ford menggambarkan _service-based architecture_ sebagai gaya di antara _monolith_ dan _microservices_.#footnote[Mark Richards dan Neal Ford, _Fundamentals of Software Architecture_, O'Reilly, 2020.] Sistem dipecah menjadi sedikit _service_ yang besar, biasanya 4 sampai 12. Setiap _service_ mencakup satu domain penuh, bukan satu fungsi kecil.

Ciri-cirinya:

- Setiap _service_ dirilis sendiri, tetapi jumlahnya cukup sedikit untuk diurus tanpa platform yang rumit.
- Di dalam satu _service_, kode boleh tersusun sebagai _modular monolith_ (#bab(6)).
- Basis data sering dipakai bersama, dengan skema terpisah per _service_. Transaksi biasa masih bisa dipakai di dalam satu domain.
- Panggilan antar-_service_ lebih jarang, karena satu alur bisnis biasanya selesai di dalam satu _service_.

Jika dilihat dari ukuran _service_-nya, topologi Lumbung pada 2024 lebih dekat ke gaya ini. Ada satu aplikasi inti berisi Pesanan, Akun, Promo, Pemasok, dan Dukungan Pelanggan. Di sampingnya ada empat _service_ besar: Pembayaran, Katalog & Pencarian, Pengiriman, dan Notifikasi. Bedanya dengan bentuk murni, Pembayaran punya basis data sendiri karena tuntutan audit keamanan (#bab(7)).

Gaya ini cocok untuk organisasi berukuran 15 sampai 60 engineer dengan domain yang batasnya sudah cukup jelas. Risiko utamanya adalah basis data bersama. Tanpa disiplin, _service_ mulai membaca tabel milik _service_ lain, dan kita kembali ke masalah seperti insiden QRIS di #bab(1). Lumbung mencegahnya dengan memberi setiap _service_ pengguna basis data sendiri yang hanya bisa mengakses skemanya.

_Service-based_ juga berguna sebagai titik antara. Lumbung tidak memecah Katalog & Pencarian menjadi enam _service_ kecil sejak awal. Mereka memulai dengan satu _service_ besar, lalu mengamati bagian mana yang benar-benar butuh rilis atau skala sendiri. Jika suatu saat bagian pencarian bebannya naik 20 kali lipat saat Panen Raya sementara bagian lain hampir tidak berubah, barulah bagian itu layak dipisah. Memecah berdasarkan data seperti ini lebih murah daripada memecah berdasarkan tebakan.

== Serverless dan FaaS

_Function as a Service_ (FaaS) adalah bentuk _serverless_ yang paling umum. Anda menulis fungsi. Platform menjalankan fungsi itu saat ada pemicu, misalnya permintaan HTTP, berkas yang diunggah, pesan di antrean, atau jadwal. Platform menyalakan sebanyak mungkin salinan fungsi saat ramai dan mematikannya saat sepi. Anda membayar per eksekusi dan per durasi dikali memori, bukan per server yang menyala. Tim peneliti UC Berkeley menulis tinjauan yang baik tentang kelebihan dan batasan model ini.#footnote[Eric Jonas dkk., "Cloud Programming Simplified: A Berkeley View on Serverless Computing", Technical Report UCB/EECS-2019-3, UC Berkeley, 2019.]

=== Model biaya

Biaya _serverless_ naik lurus mengikuti jumlah permintaan. Saat tidak ada permintaan, biayanya hampir nol. Biaya kontainer berbentuk tangga. Anda membayar jumlah replika minimum walaupun sepi, lalu menambah replika saat beban naik. @gbr-09-biaya membandingkan keduanya.

#gambar(
  grafik(
    xlabel: [Juta permintaan per bulan],
    ylabel: [Biaya (juta rupiah per bulan)],
    legend: (position: top + left),
    ylim: (0, 10),
    xlim: (0, 200),
    lq.plot((0, 200), (0, 9), mark: none, label: [_Serverless_ (FaaS)]),
    lq.plot((0, 80, 80, 120, 120, 160, 160, 200), (1.5, 1.5, 2.25, 2.25, 3.0, 3.0, 3.75, 3.75), mark: none, label: [Kontainer, minimum 2 replika]),
    lq.vlines(33, stroke: (paint: rgb("#98a2b3"), thickness: 0.6pt, dash: "dashed")),
    lq.place(36, 6.2, align: left, text(fill: warna.abu)[titik impas\ sekitar 33 juta]),
  ),
  [Biaya bulanan satu _endpoint_ dengan durasi eksekusi tetap. Di kiri garis putus-putus, _serverless_ lebih murah. Di kanannya, kontainer lebih murah. #ilustratif],
  label: <gbr-09-biaya>,
)

Titik impas pada grafik ini sekitar 33 juta permintaan per bulan, atau rata-rata 13 permintaan per detik. Angka sebenarnya bergantung pada durasi eksekusi, memori, dan harga penyedia Anda. Hitung untuk kasus Anda sendiri, jangan memakai angka dari grafik ini. Yang perlu diingat adalah bentuknya: _serverless_ murah untuk beban kecil dan tidak rata, kontainer murah untuk beban besar yang stabil.

=== Cold start dan batas waktu

_Cold start_ adalah jeda saat platform menyiapkan salinan fungsi yang baru. Platform harus mengunduh kode, menyalakan _runtime_ Python, mengimpor pustaka, dan membuka koneksi. Untuk fungsi kecil, jedanya ratusan milidetik. Untuk fungsi yang mengimpor pustaka besar seperti pandas, jedanya bisa beberapa detik. Sebagian platform menawarkan salinan yang selalu hangat, tetapi Anda kembali membayar untuk kapasitas yang menganggur.

Batas berikutnya adalah waktu eksekusi. AWS Lambda, misalnya, menghentikan fungsi yang berjalan lebih dari 15 menit. Pekerjaan panjang harus dipecah menjadi potongan kecil.

Ada satu jebakan yang sering terlewat: koneksi basis data. Saat beban naik, platform bisa menyalakan 500 salinan fungsi. Jika setiap salinan membuka satu koneksi ke PostgreSQL, basis data yang batas bawaannya 100 koneksi akan menolak sebagian besar permintaan. Anda butuh _connection pooler_ di depan basis data, atau basis data yang memang dirancang untuk koneksi singkat.

#tradeoff(judul: [Yang tidak hilang saat memakai serverless])[
  _Serverless_ menghapus pekerjaan mengurus server, tetapi tidak menghapus pekerjaan operasional. Anda tetap harus mengatur batas jumlah salinan yang berjalan bersamaan, _timeout_, ukuran memori, dan perilaku coba ulang otomatis. Menjalankan fungsi di laptop untuk dites lebih sulit, karena pemicunya milik platform. Kode yang memakai format _event_ khas satu penyedia juga sulit dipindahkan. Lumbung membatasi dampaknya dengan menaruh logika bisnis di fungsi Python biasa, lalu membungkusnya dengan lapisan tipis yang membaca _event_ dari platform, mirip _adapter_ di #bab(5).
]

Di Lumbung, fungsi _serverless_ dipakai untuk mengolah foto produk. Pemasok mengunggah sekitar 25.000 foto per hari, 70% di antaranya antara pukul 05.00 dan 09.00. Setiap foto diubah menjadi empat ukuran. Beban seperti ini sangat tidak rata, tidak ditunggu pengguna secara langsung, dan setiap tugas selesai dalam beberapa detik. API checkout tetap berjalan di kontainer. Bebannya stabil sepanjang hari, dan targetnya p95 di bawah 800 ms tidak memberi ruang untuk _cold start_.

#insiden(judul: [Impor katalog yang terhenti di menit ke-15])[
  Versi pertama impor katalog dibuat sebagai fungsi _serverless_, mengikuti usulan Bagas. Fungsi itu bekerja baik untuk berkas berisi beberapa ratus baris. Tiga minggu kemudian, sebuah koperasi di Sumatra Utara mengunggah 80.000 baris. Fungsi membutuhkan sekitar 40 menit, sehingga platform menghentikannya di menit ke-15.

  Platform lalu mencoba ulang secara otomatis, dari baris pertama. Karena penyimpanan memakai `INSERT` biasa, setiap percobaan menambah produk yang sama sekali lagi. Pemasok itu mendapati 24.000 produk ganda di halaman tokonya.

  Perbaikannya mengubah bentuk fitur ini. Berkas dipecah menjadi kelompok 500 baris, setiap kelompok diproses sebagai tugas terpisah, dan penyimpanan memakai _upsert_ dengan kunci `(id_pemasok, sku)`. Bentuk ini adalah gaya _pipeline_, yang dibahas dua subbab lagi.
]

== Microkernel: inti kecil dan plugin

Pada 2023, perhitungan promo Lumbung ada di satu fungsi `hitung_diskon()` dengan lebih dari 40 cabang `if`. Setiap jenis promo baru, seperti gratis ongkir, beli dua gratis satu, atau _cashback_ dompet digital, menambah cabang baru. Setiap perubahan berisiko merusak checkout, sehingga tim Promo hanya berani merilis seminggu sekali.

_Microkernel_, atau arsitektur _plugin_, memisahkan sistem menjadi inti kecil yang stabil dan _plugin_ yang menambah kemampuan. Inti dan _plugin_ berhubungan lewat kontrak yang jelas. Contoh yang Anda kenal adalah _browser_ dengan ekstensinya, VS Code, dan pytest dengan _plugin_-nya.

@gbr-09-mikrokernel menunjukkan Mesin Promo Lumbung setelah diubah menjadi _microkernel_.

#gambar(
  arsitektur(
    spacing: (14mm, 5mm),
    aktor((0, 1.5), [Checkout], name: <co>),
    svc((1, 1.5), [Mesin Promo], ket: [inti: urutan, batas, catatan], name: <inti>),
    store((1, 3.2), [Konfigurasi promo], ket: [persen, kuota, tanggal], name: <konf>),
    llm((2.4, 0), [Gratis ongkir], name: <p1>),
    llm((2.4, 1), [Beli 2 gratis 1], name: <p2>),
    llm((2.4, 2), [_Cashback_ dompet], name: <p3>),
    llm((2.4, 3), [Promo pemasok], name: <p4>),
    bingkai((<p1>, <p4>), rgb("#6b3fc4")),
    label-bingkai((2.4, 4.0), rgb("#6b3fc4"), [Plugin, paket terpisah]),
    edge(<co>, <inti>, "-|>", [keranjang]),
    edge(<inti>, <konf>, "-|>", [baca]),
    edge(<inti>, <p1>, "-|>"),
    edge(<inti>, <p2>, "-|>"),
    edge(<inti>, <p3>, "-|>"),
    edge(<inti>, <p4>, "-|>"),
  ),
  [Mesin Promo sebagai _microkernel_. Inti memegang aturan yang berlaku untuk semua promo. Setiap jenis promo adalah _plugin_ yang memenuhi kontrak `AturanPromo`.],
  label: <gbr-09-mikrokernel>,
)

Inti Mesin Promo hanya mengerjakan hal yang sama untuk semua promo. Ia memilih _plugin_ yang aktif, menjalankannya, menjaga agar total potongan tidak melebihi nilai belanja, dan mencatat hasilnya. Setiap jenis promo menjadi paket Python terpisah. Paket itu mendaftarkan dirinya lewat mekanisme _entry points_, yaitu metadata paket yang bisa dibaca program lain untuk menemukan _plugin_ yang terpasang.#footnote[Python Packaging Authority, "Creating and discovering plugins", _Python Packaging User Guide_.] @kode-09-pyproject menunjukkan pendaftarannya.

#figure(
  ```toml
  # pyproject.toml milik paket plugin gratis ongkir
  [project]
  name = "lumbung-promo-ongkir"
  version = "1.3.0"
  dependencies = ["lumbung-promo-inti==2.*"]

  [project.entry-points."lumbung.promo"]
  gratis_ongkir = "promo_ongkir.aturan:GratisOngkir"
  ```,
  caption: [_Plugin_ mendaftarkan kelasnya di grup _entry points_ `lumbung.promo`.],
) <kode-09-pyproject>

Inti menemukan semua _plugin_ yang terpasang dengan membaca grup yang sama, seperti pada @kode-09-mikrokernel.

#figure(
  placement: auto,
  ```python
  import logging
  from importlib.metadata import entry_points
  from typing import Protocol

  from pydantic import BaseModel

  log = logging.getLogger(__name__)


  class Keranjang(BaseModel):
      subtotal: int  # rupiah
      ongkir: int
      kode_promo: list[str]


  class AturanPromo(Protocol):
      kode: str

      def berlaku(self, keranjang: Keranjang) -> bool: ...

      def potongan(self, keranjang: Keranjang) -> int: ...


  def muat_plugin() -> dict[str, AturanPromo]:
      aturan: dict[str, AturanPromo] = {}
      for ep in entry_points(group="lumbung.promo"):
          plugin = ep.load()()  # muat kelasnya, lalu buat objeknya
          aturan[plugin.kode] = plugin
      return aturan


  def hitung_potongan(
      keranjang: Keranjang, aturan: dict[str, AturanPromo]
  ) -> int:
      total = 0
      for kode in keranjang.kode_promo:
          plugin = aturan.get(kode)
          if plugin is None:
              continue
          try:
              if plugin.berlaku(keranjang):
                  total += plugin.potongan(keranjang)
          except Exception:
              log.exception("plugin promo %s gagal, dilewati", kode)
      # Aturan inti yang tidak bisa diubah plugin mana pun.
      return min(total, keranjang.subtotal + keranjang.ongkir)
  ```,
  caption: [Inti Mesin Promo. _Plugin_ yang gagal dilewati dan dicatat, sehingga checkout tetap berjalan.],
) <kode-09-mikrokernel>

Ada dua keputusan penting di kode ini. Pertama, _plugin_ hanya menerima `Keranjang`, bukan sesi basis data atau objek lain dari inti. Makin sedikit yang dilihat _plugin_, makin mudah inti berubah tanpa merusak _plugin_. Kedua, _plugin_ yang melempar _exception_ dilewati, bukan menghentikan checkout. Pelanggan kehilangan satu potongan, tetapi tetap bisa membayar.

Kontrak `AturanPromo` sekarang menjadi API publik. Mengubahnya berarti mengubah semua _plugin_. Karena itu paket inti memakai nomor versi yang jelas, dan _plugin_ menyatakan rentang versi inti yang ia dukung, seperti `==2.*` (semua versi 2.x) di @kode-09-pyproject.

Inti juga harus menjaga waktu. Satu _plugin_ yang memanggil layanan luar dan menunggu 3 detik akan membuat seluruh checkout menunggu 3 detik. Lumbung mencatat latensi setiap _plugin_ sebagai metrik terpisah dan melarang _plugin_ melakukan panggilan jaringan. Data yang dibutuhkan _plugin_, misalnya saldo dompet untuk _cashback_, disiapkan inti sebelum _plugin_ dijalankan. Aturan tentang promo mana yang boleh digabung juga milik inti. Jika setiap _plugin_ memutuskan sendiri, dua _plugin_ bisa sama-sama merasa boleh digabung, dan Lumbung membayar dua potongan.

=== Plugin untuk jenis, data untuk isi

Analogi _browser_ dan ekstensinya berhenti di satu titik. Memasang _plugin_ baru di Lumbung tetap butuh rilis aplikasi. Padahal tim pemasaran membuat promo baru hampir setiap hari, misalnya "diskon 15% untuk sayur di Bandung sampai Minggu".

Lumbung memisahkan dua hal. Jenis promo, seperti "diskon persentase per kategori dan kota", adalah _plugin_ dan berubah beberapa kali setahun. Isi promo, seperti angka 15%, kategori sayur, kota Bandung, dan tanggal berakhir, adalah data di tabel konfigurasi yang bisa diubah lewat halaman admin. Sejak pemisahan ini, tim Promo merilis kode dua kali sebulan, sedangkan tim pemasaran membuat puluhan promo per minggu tanpa menunggu siapa pun.

== Pipeline: pipes and filters

Gaya _pipeline_ memecah pekerjaan menjadi urutan langkah. Setiap langkah disebut _filter_. Sebuah _filter_ menerima data, mengubahnya, lalu meneruskannya ke langkah berikutnya lewat _pipe_. _Filter_ tidak tahu siapa yang ada sebelum atau sesudahnya. Pola ini sudah lama dikenal; perintah `cat berkas | grep beras | sort` di Unix adalah contoh paling sederhana. Frank Buschmann dan rekan-rekannya mencatatnya sebagai pola _Pipes and Filters_.#footnote[Frank Buschmann, Regine Meunier, Hans Rohnert, Peter Sommerlad, dan Michael Stal, _Pattern-Oriented Software Architecture, Volume 1: A System of Patterns_, Wiley, 1996.]

Impor katalog Lumbung versi kedua memakai gaya ini. @gbr-09-pipeline menunjukkan langkah-langkahnya.

#gambar(
  arsitektur(
    spacing: (10mm, 10mm),
    ext((0, 0), [Berkas CSV], ket: [dari pemasok], name: <csv>),
    svc((1, 0), [Validasi], ket: [kolom, angka], name: <val>),
    svc((2, 0), [Normalisasi], ket: [satuan, nama], name: <nor>),
    svc((3, 0), [Kelompokkan], ket: [500 baris], name: <kel>),
    store((3, 1.3), [Katalog], ket: [_upsert_ per kelompok], name: <kat>),
    kotak((1.5, 1.3), [Laporan baris gagal], ket: [dikirim ke pemasok], name: <lap>),
    edge(<csv>, <val>, "-|>"),
    edge(<val>, <nor>, "-|>"),
    edge(<nor>, <kel>, "-|>"),
    edge(<kel>, <kat>, "-|>", [simpan], label-side: left),
    edge(<val>, <lap>, "--|>"),
    edge(<nor>, <lap>, "--|>", [gagal], label-side: left),
  ),
  [_Pipeline_ impor katalog. Setiap _filter_ hanya mengerjakan satu hal. Baris yang gagal keluar ke laporan tanpa menghentikan baris lain.],
  label: <gbr-09-pipeline>,
)

@kode-09-pipeline menunjukkan versi yang berjalan di satu proses. Setiap _filter_ adalah _generator_ Python, sehingga baris mengalir satu per satu tanpa memuat seluruh berkas ke memori.

#figure(
  placement: auto,
  ```python
  import csv
  from collections.abc import Iterable, Iterator
  from dataclasses import dataclass
  from itertools import batched

  SATUAN = {"kg": "kg", "kilo": "kg", "gr": "gram", "ikat": "ikat"}


  @dataclass
  class Produk:
      baris: int
      sku: str
      nama: str
      satuan: str
      harga: int


  def validasi(
      data: Iterable[dict[str, str]], gagal: list[str]
  ) -> Iterator[Produk]:
      for i, b in enumerate(data, start=2):  # baris 1: judul kolom
          try:
              sku, harga = b["sku"].strip(), int(b["harga"])
              yield Produk(i, sku, b["nama"], b["satuan"], harga)
          except (KeyError, ValueError) as e:
              gagal.append(f"baris {i}: format salah ({e})")


  def normalisasi(
      produk: Iterable[Produk], gagal: list[str]
  ) -> Iterator[Produk]:
      for p in produk:
          satuan = SATUAN.get(p.satuan.strip().lower())
          if satuan is None:
              gagal.append(f"baris {p.baris}: satuan tidak dikenal")
              continue
          p.satuan, p.nama = satuan, " ".join(p.nama.split()).title()
          yield p


  def impor(path: str, id_pemasok: str) -> list[str]:
      gagal: list[str] = []
      with open(path, newline="", encoding="utf-8") as f:
          alur = normalisasi(validasi(csv.DictReader(f), gagal), gagal)
          for kelompok in batched(alur, 500):
              # upsert berkunci (id_pemasok, sku), aman diulang
              simpan_upsert(id_pemasok, kelompok)
      return gagal
  ```,
  caption: [_Pipeline_ impor katalog dengan _generator_. Menambah langkah baru cukup dengan menyisipkan satu fungsi di rangkaian `alur`.],
) <kode-09-pipeline>

Kelebihan gaya ini terlihat saat ada perubahan. Saat Lumbung menambah langkah "cocokkan kategori", mereka cukup menulis satu fungsi baru dan menyisipkannya di rangkaian. Setiap _filter_ juga mudah dites sendiri, karena masukan dan keluarannya jelas.

_Generator_ punya satu sifat yang berguna di sini. Setiap _filter_ hanya meminta baris berikutnya saat ia siap, sehingga langkah yang cepat otomatis menunggu langkah yang lambat. Memori tetap kecil walaupun berkasnya berukuran ratusan MB. Mekanisme saat langkah lambat menahan laju langkah sebelumnya ini disebut _backpressure_. #bab(13) membahasnya untuk sistem terdistribusi.

Versi satu proses ini cukup untuk berkas sampai sekitar 100.000 baris. Untuk volume yang lebih besar, _pipe_ diganti antrean dan setiap _filter_ menjadi _worker_ terpisah. Setiap langkah lalu bisa diskalakan sendiri. Langkah yang paling lambat mendapat _worker_ paling banyak.

_Pipeline_ punya batas yang jelas. Gaya ini cocok untuk data yang mengalir satu arah dan diproses per item. Gaya ini tidak cocok untuk alur interaktif yang butuh jawaban langsung, atau untuk proses yang semua langkahnya harus berhasil atau batal bersama dalam satu transaksi. Format data di antara _filter_ juga menjadi kontrak. Jika satu _filter_ mengubah bentuk `Produk`, semua _filter_ sesudahnya ikut terdampak.

== Space-based architecture

Gaya terakhir lahir dari satu masalah: basis data yang menjadi leher botol saat lalu lintas melonjak tajam. Contohnya promo kilat "beras Rp1" di Panen Raya: 5.000 karung, dibuka pukul 20.00, diperebutkan puluhan ribu pengguna dalam beberapa detik. Semua transaksi ingin mengubah baris stok yang sama. Basis data mengunci baris itu untuk setiap transaksi, sehingga transaksi mengantre satu per satu.

_Space-based architecture_ menghapus basis data dari jalur permintaan. Data disimpan di memori unit-unit pemroses yang saling mereplikasi. Penulisan ke basis data dilakukan belakangan secara asinkron oleh komponen yang disebut _data pump_. Karena tidak ada basis data di jalur permintaan, kapasitas bisa ditambah hampir lurus dengan menambah unit pemroses.

Biayanya tinggi. Dua unit bisa menjual karung terakhir yang sama sebelum replikasi selesai. Data di memori bisa hilang jika unit mati sebelum _data pump_ menulisnya. Sistem seperti ini juga sulit dites, karena perilakunya bergantung pada waktu replikasi.

Lumbung tidak memakai gaya ini secara penuh. Mereka meminjam satu potongan idenya. Stok untuk promo kilat dipindahkan ke Redis dan dikurangi dengan perintah atomik `DECRBY`. Jika hasilnya negatif, stok dikembalikan dan pembeli mendapat pesan "habis". Pesanan yang berhasil ditulis ke antrean, lalu diproses ke PostgreSQL dalam beberapa detik. Untuk 5.000 karung, potongan ide ini sudah cukup.

== Cara memilih gaya

Gaya yang tepat bergantung pada masalah, tim, dan kemampuan operasional Anda saat ini. Untuk memilihnya, saya memakai tiga pertanyaan secara berurutan.

Pertama, karakteristik apa yang paling penting? Pilih tiga, seperti dibahas di #bab(2). Untuk checkout Lumbung, tiga itu adalah ketersediaan, latensi, dan kemudahan dirilis. Untuk impor katalog, tiga itu adalah keandalan pemrosesan, kemudahan diuji, dan biaya.

Kedua, berapa engineer dan berapa tim yang akan memelihara sistem ini? Hukum Conway (#bab(1)) berlaku. Sepuluh _service_ untuk dua tim akan pelan-pelan menyatu kembali, atau membuat dua tim itu tenggelam dalam pekerjaan operasional.

Ketiga, seberapa matang kemampuan operasional Anda? Gaya terdistribusi butuh CI/CD per unit, observabilitas, _on-call_, dan orang yang mengurus platform. Jika semua itu belum ada, gaya terdistribusi akan memindahkan waktu tim dari fitur ke infrastruktur.

@tbl-09-penilaian membantu menjawab pertanyaan pertama. Tabel ini adalah penilaian saya sendiri. Bentuknya terinspirasi tabel serupa di buku Richards dan Ford, tetapi angkanya tidak disalin dari sana. Lebih banyak bintang berarti lebih baik untuk karakteristik itu.

#figure(
  table(
    columns: (1.35fr, 1fr, 1fr, 1fr, 1fr, 1fr, 1fr),
    align: (left + horizon, center + horizon, center + horizon, center + horizon, center + horizon, center + horizon, center + horizon),
    [Gaya], [Sederhana], [Murah], [Mudah dirilis], [Skala], [Elastis], [Tahan gagal],
    [Layered], bintang(5), bintang(5), bintang(1), bintang(1), bintang(1), bintang(1),
    [Modular monolith], bintang(4), bintang(5), bintang(2), bintang(1), bintang(1), bintang(1),
    [Microkernel], bintang(4), bintang(5), bintang(3), bintang(1), bintang(1), bintang(1),
    [Pipeline (satu proses)], bintang(5), bintang(5), bintang(2), bintang(2), bintang(1), bintang(1),
    [Service-based], bintang(3), bintang(4), bintang(4), bintang(3), bintang(2), bintang(4),
    [Event-driven], bintang(2), bintang(3), bintang(3), bintang(5), bintang(3), bintang(5),
    [Serverless], bintang(3), bintang(3), bintang(4), bintang(4), bintang(5), bintang(3),
    [Microservices], bintang(1), bintang(1), bintang(5), bintang(5), bintang(4), bintang(4),
    [Space-based], bintang(1), bintang(1), bintang(3), bintang(5), bintang(5), bintang(3),
  ),
  caption: [Penilaian gaya arsitektur terhadap enam karakteristik, skala satu sampai lima bintang. Penilaian penulis, bukan ukuran mutlak.],
) <tbl-09-penilaian>

Cara memakai tabel ini: tandai kolom yang sesuai dengan tiga karakteristik utama Anda, lalu abaikan kolom lain. Karakteristik yang tidak punya kolom sendiri perlu dipetakan dulu. Untuk impor katalog, kemudahan diuji paling dekat dengan kolom "Sederhana", dan biaya ada di kolom "Murah".

@gbr-09-pohon menjawab pertanyaan kedua dan ketiga. Pohon ini memilih gaya utama sistem. Pohon ini tidak menggantikan diskusi, tetapi membuat diskusi dimulai dari pertanyaan yang sama.

#gambar(
  arsitektur(
    spacing: (16mm, 7mm),
    keputusan((0, 0), [Lebih dari 15 engineer\ dan 3 tim?], name: <q1>),
    keputusan((0, 1), [Rilis atau skala per domain\ sangat berbeda?], name: <q2>),
    keputusan((0, 2), [CI/CD per unit, observabilitas,\ dan _on-call_ sudah ada?], name: <q3>),
    kotak((0, 3), [_Microservices_], ket: [#bab(7)], name: <ms>),
    kotak((1, 0), [_Modular monolith_], ket: [#bab(6)], name: <mm>),
    kotak((1, 1), [_Modular monolith_ atau\ _service-based_], name: <mmsb>),
    kotak((1, 2), [_Service-based_ dulu], ket: [sambil membangun platform], name: <sb>),
    edge(<q1>, <mm>, "-|>", [tidak]),
    edge(<q1>, <q2>, "-|>", [ya], label-side: left),
    edge(<q2>, <mmsb>, "-|>", [tidak]),
    edge(<q2>, <q3>, "-|>", [ya], label-side: left),
    edge(<q3>, <sb>, "-|>", [belum]),
    edge(<q3>, <ms>, "-|>", [sudah], label-side: left),
  ),
  [Pohon keputusan untuk gaya utama sistem. Bagian tertentu boleh memakai gaya lain, misalnya _pipeline_ atau _serverless_, jika ada alasan yang tercatat.],
  label: <gbr-09-pohon>,
)

Mari terapkan ketiga pertanyaan itu pada impor katalog. Karakteristik utamanya adalah keandalan pemrosesan, kemudahan diuji, dan biaya. Di kolom "Sederhana" dan "Murah" pada @tbl-09-penilaian, _pipeline_ dan _modular monolith_ unggul, sedangkan _microservices_ paling lemah. Keandalan pemrosesan lebih ditentukan oleh _upsert_ dan pemecahan per kelompok daripada oleh gaya.

Tim Pemasok berisi lima engineer. _Service_ baru berarti satu sistem lagi yang harus dijaga lima orang yang juga harus merilis fitur. Platform Lumbung sudah cukup untuk merilis _service_ baru, tetapi kemampuan mengoperasikannya ada di tim platform, bukan di tim Pemasok. Ketiga jawaban mengarah ke tempat yang sama: _pipeline_ di dalam aplikasi inti. Usulan _serverless_ tetap dipakai, tetapi hanya untuk bagian yang sifatnya cocok, yaitu foto produk.

=== Kesalahan yang sering terjadi

Ada empat kesalahan yang sering saya lihat saat tim memilih gaya.

- Memilih untuk skala yang belum ada. Rencana "nanti kita akan sebesar marketplace terbesar" bukan alasan memakai _microservices_ untuk empat engineer. Biayanya dibayar sekarang, manfaatnya mungkin tidak pernah datang.
- Meniru perusahaan besar. Arsitektur perusahaan dengan ribuan engineer dirancang untuk masalah koordinasi ribuan engineer. Masalah Anda kemungkinan besar berbeda.
- Memilih berdasarkan satu karakteristik. Gaya yang paling elastis biasanya juga paling rumit. Jika kesederhanaan termasuk tiga karakteristik utama Anda, elastisitas tertinggi tidak banyak menolong.
- Memilih gaya yang ingin dipelajari tim. Keinginan belajar itu wajar, tetapi sistem produksi adalah tempat yang mahal untuk belajar. Prototipe atau alat internal yang tidak kritis jauh lebih murah.

=== Arsitektur campuran

Hampir tidak ada sistem nyata yang memakai satu gaya. Lumbung pada 2026 punya aplikasi inti berbentuk _modular monolith_, beberapa _service_ besar, dan _event_ lewat Kafka di antara keduanya. Mesin Promo memakai _microkernel_. Impor katalog dan _ingestion_ dokumen memakai _pipeline_. Pengolahan foto memakai _serverless_.

Richards dan Ford memakai istilah _architecture quantum_ untuk bagian sistem yang bisa dirilis sendiri dan punya karakteristik sendiri. Setiap _quantum_ boleh memakai gaya yang berbeda. Pengolahan foto butuh elastisitas, sehingga memakai _serverless_. Checkout butuh latensi yang stabil, sehingga tetap di kontainer.

Campuran juga punya harga. Setiap gaya tambahan menambah alat dan cara gagal yang harus dipahami orang yang sedang _on-call_. Aturan yang saya pakai: gaya baru harus menyelesaikan masalah nyata yang bisa diukur, dan alasannya harus tercatat. Rapat impor katalog di awal bab akhirnya selesai dengan ADR berikut.

#adr(
  nomor: "0024",
  judul: "Impor katalog sebagai pipeline di worker aplikasi inti",
  konteks: [Pemasok mengunggah berkas 100 sampai 80.000 baris. Versi _serverless_ gagal untuk berkas besar karena batas waktu 15 menit dan menghasilkan produk ganda saat dicoba ulang. Tim Pemasok terdiri atas lima engineer dan belum punya pengalaman mengoperasikan _service_ sendiri.],
  keputusan: [Impor dibuat sebagai _pipeline_ berbasis _generator_ yang berjalan di _worker_ latar belakang milik aplikasi inti. Berkas diproses per kelompok 500 baris, dengan _upsert_ berkunci `(id_pemasok, sku)` sehingga setiap kelompok aman diulang. Pengolahan foto produk tetap memakai _serverless_.],
  konsekuensi: [Tidak ada _service_ baru untuk dioperasikan. Impor berbagi sumber daya dengan _worker_ lain, sehingga berkas besar dibatasi satu impor per pemasok dalam satu waktu. Keputusan ditinjau ulang jika waktu impor p95 melewati 10 menit atau _worker_ Pemasok memakai lebih dari 30% CPU klaster _worker_.],
)

Keputusan gaya juga perlu ditinjau ulang. Tanda bahwa gaya sudah tidak cocok biasanya terlihat di angka, bukan di diagram. Waktu dari _merge_ sampai produksi terus naik. Satu tim sering menunggu rilis tim lain. Satu bagian kecil memaksa seluruh sistem ikut diskalakan. Saat angka seperti ini muncul, kembali ke tiga pertanyaan di awal subbab ini.

#ai-corner(judul: [Pipeline untuk ingestion, hati-hati dengan serverless untuk inferensi])[
  _Pipeline_ _ingestion_ untuk RAG (#bab(19)) menyiapkan dokumen agar bisa dicari saat model menjawab pertanyaan. Ini contoh gaya _pipeline_ yang sangat jelas: ambil, ubah ke teks, potong, buat _embedding_ (vektor angka yang mewakili makna sepotong teks), simpan. Setiap langkah punya leher botol yang berbeda. Mengurai PDF memakan CPU. Membuat _embedding_ dibatasi kuota penyedia, misalnya jumlah token per menit. Menyimpan ke pgvector dibatasi basis data. Saat Lumbung mengganti model _embedding_ dan harus memproses ulang 220.000 potongan, antrean di antara langkah membuat mereka bisa memperlambat langkah _embedding_ saja tanpa menghentikan langkah lain.

  _Serverless_ untuk inferensi perlu dipikirkan lebih hati-hati. Jika fungsi hanya memanggil API LLM milik penyedia, fungsi itu menghabiskan sebagian besar waktunya menunggu jawaban. Jawaban yang butuh 8 detik berarti Anda membayar 8 detik waktu fungsi untuk menunggu. Jika Anda ingin menjalankan model sendiri, masalahnya lebih besar. Banyak platform FaaS tidak menyediakan GPU sama sekali. Platform yang menyediakannya pun harus memuat bobot model berukuran beberapa GB saat _cold start_, yang bisa memakan puluhan detik. Angka itu tidak cocok dengan target token pertama Tanya Lumbung, yaitu 1,5 detik. Karena itu orkestrasi Tanya Lumbung berjalan di kontainer. _Serverless_ hanya dipakai untuk tugas AI berkala yang tidak ditunggu pengguna, misalnya memberi label kategori pada tiket yang sudah ditutup. #bab(24) membahas _serving_ model sendiri.
]

#daftar-periksa(
  [Apakah tiga karakteristik utama sudah ditulis sebelum gaya dipilih?],
  [Berapa engineer dan berapa tim yang akan memelihara sistem ini dua tahun lagi?],
  [Apakah tim sanggup mengoperasikan gaya yang dipilih: CI/CD per unit, observabilitas, dan _on-call_?],
  [Untuk _serverless_: berapa lama tugas terpanjang, dan apakah _cold start_ bisa diterima di jalur itu?],
  [Untuk _plugin_: apa kontrak antara inti dan _plugin_, dan apa yang terjadi jika satu _plugin_ gagal?],
  [Untuk _pipeline_: ke mana item yang gagal pergi, dan apakah setiap langkah aman diulang?],
  [Apakah ada bagian sistem yang memakai gaya berbeda tanpa alasan yang tercatat?],
  [Kapan keputusan gaya ini ditinjau ulang, dan angka apa yang memicunya?],
)

#block(breakable: false)[#latihan(
  [Isi ulang @tbl-09-penilaian untuk sistem di tempat kerja Anda. Pilih tiga karakteristik utama. Gaya mana yang unggul, dan apakah gaya itu yang sekarang dipakai?],
  [Hitung titik impas _serverless_ dan kontainer untuk satu _endpoint_ Anda. Pakai durasi rata-rata, memori, jumlah permintaan per bulan, dan harga dari penyedia Anda.],
  [Tambahkan _filter_ `cocokkan_kategori` ke @kode-09-pipeline yang menolak produk tanpa kategori yang dikenal. Di posisi mana _filter_ itu sebaiknya disisipkan, dan mengapa?],
  [Gambar pohon keputusan untuk organisasi Anda sendiri. Pertanyaan apa yang Anda tambahkan atau buang dibanding @gbr-09-pohon?],
  [Pilih satu keputusan gaya yang pernah diambil tim Anda tanpa dicatat. Tulis ADR-nya sekarang, lengkap dengan syarat peninjauan ulang.],
)]

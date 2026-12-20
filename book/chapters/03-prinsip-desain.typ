#import "../template.typ": *
#import "../components.typ": *
#import "../diagrams.typ": *

= Prinsip Desain: Modularity, Coupling, Cohesion <bab-03>

Pada 2023, kode Lumbung punya satu fungsi yang ditakuti semua tim: `hitung_total()` di berkas `common/harga.py`. Fungsi itu dipakai oleh checkout, modul Promo, pembuat faktur, dan laporan keuangan harian. Setiap tim yang butuh perilaku sedikit berbeda menambahkan satu parameter. Menjelang akhir tahun, fungsi itu punya tujuh parameter _boolean_, seperti `pakai_promo`, `untuk_laporan`, dan `bulatkan_ke_ratusan`.

Suatu hari tim Promo mengubah cara pembulatan diskon untuk jenis promo baru. Perubahan itu lolos semua tes Promo. Tiga hari kemudian, tim Keuangan menemukan bahwa total di faktur berbeda satu sampai sembilan rupiah dari jumlah yang dibayar pelanggan. Selisih itu muncul di sekitar 14.000 pesanan. Tidak ada tes yang gagal, karena tidak ada tes yang memeriksa faktur dan pembayaran bersama-sama.

Masalahnya bukan kurang tes. Empat kebutuhan yang berbeda dipaksa lewat satu pintu, sehingga perubahan untuk satu kebutuhan bocor ke tiga kebutuhan lain. Bab ini membahas alat untuk melihat masalah seperti itu sebelum terjadi.

Setelah membaca bab ini, Anda akan bisa menilai apakah sebuah modul cukup dalam dan mengenali jenis _coupling_ di kode Python. Anda juga akan bisa menerapkan tiga prinsip SOLID dengan `typing.Protocol`, memakai _connascence_ untuk memilih bagian yang perlu diperbaiki lebih dulu, dan memutuskan kapan duplikasi lebih murah daripada abstraksi bersama.

== Modul dan information hiding

Modul adalah bagian kode yang punya antarmuka dan isi. Antarmuka adalah apa yang perlu diketahui pemakainya. Isi adalah cara modul itu bekerja. Dalam arti ini, modul bisa berupa satu fungsi, satu kelas, satu berkas Python, atau satu paket. Prinsip di bab ini berlaku di semua tingkat itu, dan juga di tingkat _service_.

Pertanyaan pentingnya adalah cara memecah sistem menjadi modul. Pada 1972, David Parnas menulis makalah pendek tentang pertanyaan ini.#footnote[David L. Parnas, "On the Criteria To Be Used in Decomposing Systems into Modules", _Communications of the ACM_, Desember 1972.] Ia membandingkan dua cara memecah program yang sama. Cara pertama mengikuti langkah pemrosesan, seperti diagram alir: baca masukan, olah, urutkan, cetak. Cara kedua mengikuti keputusan desain yang kemungkinan besar akan berubah. Setiap modul menyembunyikan satu keputusan itu dari modul lain.

Kedua cara sama-sama menghasilkan program yang berjalan. Perbedaannya baru terasa saat ada perubahan. Pada cara pertama, mengubah format penyimpanan data memaksa semua modul berubah, karena semuanya membaca format itu. Pada cara kedua, hanya satu modul yang berubah. Parnas menyebut prinsip ini _information hiding_: modul dibentuk di sekitar rahasia, bukan di sekitar langkah kerja.

Modul Pengiriman Lumbung pada 2022 memberi contoh nyata. Kodenya dipecah per langkah: `ambil_pesanan.py`, `hitung_ongkir.py`, `panggil_kurir.py`, dan `simpan_resi.py`. Keempatnya membaca _dictionary_ respons dari API mitra kurir. Saat Lumbung menambah mitra kurir kedua, keempat berkas harus diubah. Setelah ditulis ulang, modul itu dipecah per rahasia. `TarifKurir` menyembunyikan tabel tarif dan pembagian zona. `KlienKurir` menyembunyikan format API setiap mitra. `Resi` menyembunyikan cara nomor resi disimpan. Mitra kurir ketiga cukup ditambahkan sebagai satu `KlienKurir` baru.

John Ousterhout menyebut kebalikan prinsip ini sebagai kebocoran informasi (_information leakage_): satu keputusan desain tercermin di beberapa modul.#footnote[John Ousterhout, _A Philosophy of Software Design_, Yaknyam Press, 2018.] Kebocoran tidak selalu terlihat sebagai impor. Modul impor katalog pemasok dan modul ekspor laporan stok di Lumbung tidak saling mengimpor. Namun keduanya tahu format berkas CSV dari pemasok. Saat format itu berubah, keduanya harus berubah bersama. Kebocoran seperti ini adalah ketergantungan tersembunyi yang tidak tercatat di graf dependensi mana pun.

Dari sini muncul satu pertanyaan yang berguna saat review kode: keputusan apa yang disembunyikan modul ini? Jika jawabannya "tidak ada", modul itu mungkin tidak perlu ada.

=== Modul dalam dan modul dangkal

Ousterhout memberi cara lain untuk menilai modul. Ia menggambarkan modul sebagai persegi panjang. Sisi atasnya adalah antarmuka, yaitu biaya yang dibayar pemakai untuk memahami modul. Luasnya adalah kemampuan yang diberikan modul. Modul dalam (_deep module_) punya antarmuka kecil tetapi kemampuan besar. Modul dangkal (_shallow module_) punya antarmuka yang hampir serumit isinya.

@gbr-03-dalam membandingkan dua versi kode ongkir di Lumbung. Versi dangkal punya empat metode: `zona_kota()`, `tarif_zona()`, `kurir_aktif()`, dan `faktor_berat()`. Setiap pemanggil harus tahu urutan memanggilnya dan aturan menggabungkan hasilnya. Ada tiga pemanggil (checkout, halaman produk, dan aplikasi pemasok), sehingga aturan itu ditulis tiga kali. Versi dalam hanya punya satu metode, `hitung(kota_tujuan, berat_gram)`. Pemilihan kurir, zona, pembulatan berat, dan _cache_ tarif ada di dalamnya.

#let modul-gambar(lebar, tinggi, antarmuka, isi, judul, ket) = {
  set text(font: font-sans, size: 7.6pt)
  set par(justify: false, leading: 0.5em)
  stack(
    spacing: 0pt,
    rect(width: lebar, inset: 4pt, fill: rgb("#2f6db3"), radius: (top: 3pt),
      align(center, text(font: font-mono, size: 7pt, fill: white, antarmuka))),
    rect(width: lebar, height: tinggi, inset: 5pt, fill: rgb("#e8f1fb"),
      stroke: (paint: rgb("#2f6db3"), thickness: 0.8pt), radius: (bottom: 3pt),
      align(center + horizon, text(fill: warna.abu, isi))),
    v(2.5mm),
    block(width: lebar, align(center)[#text(weight: "semibold", judul) \ #text(fill: warna.abu, ket)]),
  )
}

#gambar(
  grid(
    columns: (auto, auto),
    column-gutter: 14mm,
    align: bottom,
    modul-gambar(34mm, 34mm, [hitung(kota, berat)],
      [memilih kurir\ menentukan zona\ membulatkan berat\ menyimpan _cache_ tarif\ menangani tarif promo],
      [Modul dalam], [antarmuka kecil, isi besar]),
    modul-gambar(80mm, 7mm, [zona_kota() · tarif_zona() \ kurir_aktif() · faktor_berat()],
      [isi tipis: setiap metode hanya membaca tabel],
      [Modul dangkal], [antarmuka lebar, isi sedikit]),
  ),
  [Modul dalam dan modul dangkal untuk perhitungan ongkir. Lebar sisi atas adalah antarmuka yang harus dipahami pemanggil. Luas kotak adalah pekerjaan yang diambil alih modul.],
  label: <gbr-03-dalam>,
)

Ousterhout juga memperingatkan kebiasaan yang ia sebut _classitis_: memecah kode menjadi banyak kelas kecil karena "kelas harus kecil". Setiap kelas kecil menambah satu antarmuka yang harus dipahami. Jika isinya tipis, sistem justru menjadi lebih rumit. Kelas `RepositoriKeranjang` yang hanya meneruskan setiap panggilan ke SQLAlchemy adalah contoh yang sering muncul. Kelas itu menambah satu lapisan tanpa menyembunyikan keputusan apa pun.

== Kohesi dan coupling

Dua ukuran paling tua untuk menilai pemecahan modul adalah kohesi dan _coupling_. Keduanya berasal dari Larry Constantine dan rekan-rekannya pada era _structured design_.#footnote[W. P. Stevens, G. J. Myers, dan L. L. Constantine, "Structured Design", _IBM Systems Journal_, vol. 13, no. 2, 1974.]

Kohesi adalah seberapa erat isi satu modul saling berhubungan. Modul yang kohesif berisi hal-hal yang berubah bersama karena alasan yang sama. Kebalikannya adalah berkas `utils.py` yang berisi fungsi format tanggal, validasi nomor telepon, dan perhitungan pajak. Fungsi-fungsi itu hanya berkumpul karena tidak ada tempat lain. Edward Yourdon dan Constantine membedakan tujuh tingkat kohesi, dari kohesi kebetulan seperti `utils.py` sampai kohesi fungsional, saat semua isi modul bekerja untuk satu tugas.#footnote[Edward Yourdon dan Larry L. Constantine, _Structured Design_, Prentice Hall, 1979.] Untuk kerja sehari-hari, cukup tanyakan: apakah isi modul ini berubah karena alasan yang sama?

_Coupling_ adalah seberapa besar satu modul bergantung pada modul lain. Ukuran praktisnya sederhana: jika modul A berubah, seberapa besar kemungkinan modul B juga harus berubah? Semakin besar kemungkinannya, semakin kuat _coupling_ antara keduanya.

Tujuannya adalah kohesi tinggi dan _coupling_ rendah. Keduanya saling terkait. Jika satu konsep tersebar di banyak modul (kohesi rendah), modul-modul itu pasti saling bergantung (_coupling_ tinggi). @gbr-03-kuadran menempatkan beberapa bagian kode Lumbung pada empat kuadran.

#gambar(
  arsitektur(
    spacing: (4mm, 4mm),
    node((0, 0), align(right, text(weight: "semibold")[Kohesi\ tinggi])),
    node((0, 1), align(right, text(weight: "semibold")[Kohesi\ rendah])),
    node((1, 2), text(weight: "semibold")[_Coupling_ rendah]),
    node((2, 2), text(weight: "semibold")[_Coupling_ tinggi]),
    svc((1, 0), [Modul yang sehat], ket: [Pengiriman 2024:\ API publik kecil, data sendiri], width: 46mm, height: 17mm),
    kotak((2, 0), [Rapi di dalam, kusut di luar], ket: [Promo 2023: isinya fokus,\ tetapi membaca tabel Pembayaran], width: 46mm, height: 17mm),
    kotak((1, 1), [Laci serba ada], ket: [folder `skrip/`: tugas terjadwal\ yang tidak saling berhubungan], width: 46mm, height: 17mm),
    bahaya((2, 1), [Bola lumpur], ket: [`common/harga.py`: dipakai semua\ modul, melayani semua kebutuhan], width: 46mm, height: 17mm),
  ),
  [Kohesi dan _coupling_ pada beberapa bagian kode Lumbung. Kuadran kanan bawah paling mahal diubah; kuadran kiri atas adalah tujuan.],
  label: <gbr-03-kuadran>,
)

Kuadran kiri bawah jarang berbahaya, tetapi membingungkan. Engineer baru tidak tahu harus mencari di mana. Kuadran kanan atas lebih licik. Setiap modulnya terlihat rapi saat dibaca sendiri, sehingga masalahnya baru muncul saat ada perubahan lintas modul. Insiden QRIS di #bab(1) terjadi di kuadran ini.

=== Jenis-jenis coupling

Tidak semua _coupling_ sama buruknya. @tbl-03-coupling mengurutkan lima jenis klasik dari yang paling lemah ke yang paling kuat, dengan contoh dari kode Lumbung.

#figure(
  table(
    columns: (0.8fr, 1.6fr, 2fr),
    [Jenis], [Ciri], [Contoh di Lumbung],
    [_Data_], [Modul bertukar data sederhana yang memang dibutuhkan.], [`hitung_ongkir(kota_tujuan, berat_gram)`],
    [_Stamp_], [Modul menerima struktur utuh, padahal hanya memakai sebagian kecil isinya.], [`hitung_ongkir(pesanan)` yang hanya membaca kota dan berat. Perubahan apa pun di `Pesanan` bisa merusaknya.],
    [_Control_], [Pemanggil mengirim penanda yang mengatur jalannya logika di dalam modul lain.], [`hitung_total(pesanan, untuk_laporan=True)`. Pemanggil harus tahu isi fungsi untuk memilih nilai penanda.],
    [_Common_ (global)], [Beberapa modul membaca dan menulis data bersama yang sama.], [_Dictionary_ global `PENGATURAN_PROMO` yang diubah lewat _endpoint_ admin dan dibaca lima modul.],
    [_Content_], [Satu modul masuk ke bagian dalam modul lain.], [Modul Promo memanggil `pembayaran._biaya_admin()` atau membaca tabel `payments` secara langsung.],
  ),
  caption: [Lima jenis _coupling_, dari yang paling lemah sampai yang paling kuat.],
) <tbl-03-coupling>

#catatan[
  _Stamp coupling_ tidak selalu buruk. Di dalam satu modul, mengirim objek utuh sering lebih praktis. Yang perlu dihindari adalah _stamp coupling_ yang melintasi batas modul atau _service_, karena di sana perubahan struktur objek harus dikoordinasikan antartim.
]

Fungsi `hitung_total()` dari pembuka bab ini mengandung dua jenis sekaligus. Fungsi itu menerima seluruh objek `Pesanan` (_stamp_), dan perilakunya diatur oleh tujuh penanda (_control_). @kode-03-total menunjukkan versi lama dan versi barunya.

#figure(
  ```python
  # Sebelum: penanda mengatur isi fungsi (control coupling)
  def hitung_total(
      pesanan: Pesanan,
      pakai_promo: bool = True,
      untuk_laporan: bool = False,
      bulatkan_ke_ratusan: bool = False,
  ) -> int:
      total = sum(i.harga * i.jumlah for i in pesanan.daftar_item)
      if pakai_promo and not untuk_laporan:
          total -= hitung_diskon(pesanan)
      if bulatkan_ke_ratusan:
          total = round(total, -2)
      ...  # empat penanda lain
      return total


  # Sesudah: fungsi kecil, masing-masing dengan data yang dibutuhkan saja
  def subtotal(daftar_item: list[ItemPesanan]) -> int:
      return sum(i.harga * i.jumlah for i in daftar_item)


  def total_belanja(daftar_item: list[ItemPesanan], diskon: int) -> int:
      return subtotal(daftar_item) - diskon


  def total_tagihan(
      daftar_item: list[ItemPesanan], diskon: int, ongkir: int
  ) -> int:
      # Dipakai pembayaran dan faktur sekaligus, tanpa pembulatan
      return total_belanja(daftar_item, diskon) + ongkir
  ```,
  placement: auto,
  caption: [Memecah fungsi yang diatur penanda menjadi beberapa fungsi kecil. Setiap pemanggil memilih fungsi yang sesuai, bukan memilih kombinasi penanda.],
) <kode-03-total>

Versi baru sedikit lebih panjang, tetapi setiap fungsi hanya punya satu alasan untuk berubah. Hubungan antara faktur dan pembayaran juga tertulis di kode: keduanya mengambil angka dari `total_tagihan()`. Selisih seperti di awal bab tidak mungkin terjadi lagi, karena keduanya memakai perhitungan yang sama. Laporan keuangan yang butuh pembulatan ke ratusan melakukannya sendiri, di modul laporan.

=== Mengukur coupling dengan angka

_Coupling_ antarmodul bisa dihitung secara kasar dari graf impor. Robert C. Martin memakai dua angka. _Afferent coupling_ (Ca) adalah jumlah modul lain yang bergantung pada sebuah modul. _Efferent coupling_ (Ce) adalah jumlah modul lain yang dipakai modul itu. Dari keduanya ia menghitung ketidakstabilan: I = Ce / (Ca + Ce). Nilai mendekati 0 berarti modul itu dipakai banyak pihak, sehingga sulit diubah. Nilai mendekati 1 berarti modul itu bergantung pada banyak pihak tetapi tidak ada yang bergantung padanya, sehingga bebas diubah.

Saat Lumbung menghitungnya pada 2023, `common/harga.py` punya Ca sebesar 46 dan Ce sebesar 9. Ketidakstabilannya 0,16. Dalam istilah Martin, modul itu sangat stabil, yaitu sangat sulit diubah. Masalahnya, isi modul itu berubah hampir setiap minggu. Modul yang sering berubah seharusnya punya sedikit pemakai. Angka sederhana ini membuat masalah yang selama ini hanya dirasakan menjadi terlihat di rapat.

== SOLID dengan Python

SOLID adalah lima prinsip desain berorientasi objek yang dikumpulkan Robert C. Martin pada awal 2000-an. Akronimnya diperkenalkan oleh Michael Feathers. Bab ini fokus pada tiga prinsip yang paling sering berdampak ke arsitektur: _Single Responsibility_, _Open-Closed_, dan _Dependency Inversion_. Dua lainnya dibahas singkat di akhir subbab.

=== Single Responsibility Principle

Prinsip ini sering diartikan "satu kelas hanya melakukan satu hal". Arti itu terlalu kabur untuk dipakai. Martin sendiri kemudian merumuskannya ulang: sebuah modul seharusnya hanya bertanggung jawab kepada satu aktor.#footnote[Robert C. Martin, _Clean Architecture_, Prentice Hall, 2017.] Aktor adalah kelompok orang yang meminta perubahan.

Kelas `LaporanPemasok` di Lumbung dulu punya tiga metode: `hitung_komisi()`, `susun_email()`, dan `simpan_arsip()`. Ketiganya terlihat berhubungan, karena sama-sama tentang laporan pemasok. Namun permintaan perubahannya datang dari tiga pihak. Tim keuangan mengubah rumus komisi. Tim kemitraan pemasok mengubah isi email. Tim platform mengubah aturan berapa lama arsip disimpan. Setiap perubahan dari satu pihak berisiko merusak kebutuhan pihak lain, persis seperti `hitung_total()`. Setelah dipecah menjadi tiga kelas, setiap tim mengubah kelasnya sendiri.

=== Open-Closed Principle

Bertrand Meyer merumuskan prinsip ini pada 1988: modul seharusnya terbuka untuk diperluas, tetapi tertutup untuk diubah.#footnote[Bertrand Meyer, _Object-Oriented Software Construction_, Prentice Hall, 1988.] Artinya, perilaku baru ditambahkan dengan menulis kode baru, bukan dengan mengedit kode lama yang sudah teruji.

Aturan promo Lumbung adalah tempat yang tepat untuk prinsip ini. Tim Promo meluncurkan aturan baru hampir setiap minggu: diskon untuk warung, potongan ongkir Panen Raya, beli dua gratis satu. Dulu semua aturan ada di satu fungsi berisi rantai `if` dan `elif` sepanjang 400 baris. Setiap minggu fungsi itu diedit, dan setiap edit berisiko mengubah promo lain. @kode-03-promo menunjukkan bentuk barunya.

#figure(
  ```python
  from dataclasses import dataclass
  from typing import Protocol


  @dataclass(frozen=True)
  class Keranjang:
      id_pembeli: str
      jenis_pembeli: str  # "rumah_tangga", "warung", "restoran"
      subtotal: int


  class AturanPromo(Protocol):
      def berlaku(self, keranjang: Keranjang) -> bool: ...
      def diskon(self, keranjang: Keranjang) -> int: ...


  @dataclass(frozen=True)
  class DiskonWarung:
      persen: int = 10
      minimal_belanja: int = 500_000

      def berlaku(self, keranjang: Keranjang) -> bool:
          cukup = keranjang.subtotal >= self.minimal_belanja
          return keranjang.jenis_pembeli == "warung" and cukup

      def diskon(self, keranjang: Keranjang) -> int:
          return keranjang.subtotal * self.persen // 100


  def diskon_terbaik(keranjang: Keranjang, aturan: list[AturanPromo]) -> int:
      # Hanya satu promo yang dipakai: yang paling menguntungkan pembeli
      nilai = [a.diskon(keranjang) for a in aturan if a.berlaku(keranjang)]
      return max(nilai, default=0)
  ```,
  placement: auto,
  caption: [Aturan promo sebagai kelas-kelas kecil yang memenuhi `AturanPromo`. Promo baru berarti kelas baru; `diskon_terbaik()` tidak perlu diubah.],
) <kode-03-promo>

`AturanPromo` adalah `Protocol`, sehingga `DiskonWarung` tidak perlu mewarisi apa pun. Kelas mana saja yang punya metode `berlaku()` dan `diskon()` dengan parameter dan tipe kembalian yang sama akan diterima oleh pemeriksa tipe seperti mypy. Setiap aturan bisa dites sendiri dengan satu keranjang contoh.

Prinsip ini punya harga. Setiap titik perluasan menambah satu abstraksi yang harus dipahami. Terapkan hanya di sumbu yang memang sering berubah. Aturan promo berubah setiap minggu, sehingga layak. Rumus pajak berubah beberapa tahun sekali, sehingga fungsi biasa sudah cukup. #bab(9) membawa ide ini lebih jauh, dengan aturan promo sebagai _plugin_ yang dipasang terpisah.

=== Dependency Inversion Principle

Prinsip ketiga mengatur arah dependensi. Modul yang berisi kebijakan bisnis tidak boleh bergantung pada modul yang berisi detail teknis. Keduanya bergantung pada abstraksi, dan abstraksi itu dimiliki oleh sisi kebijakan.

Pada 2022, `LayananCheckout` di Lumbung mengimpor `KlienPembayaranHttp` secara langsung. Akibatnya terasa di tiga tempat. Tes checkout butuh server palsu yang meniru API penyedia pembayaran. Format respons penyedia bocor ke kode checkout. Saat Lumbung menambah penyedia kedua, kode checkout ikut diubah. @gbr-03-dip menunjukkan susunan sebelum dan sesudah prinsip ini diterapkan.

#let label-zona(pos, isi, warna-teks) = node(pos, text(size: 0.9em, weight: "semibold", fill: warna-teks, isi))

#gambar(
  arsitektur(
    spacing: (17mm, 8mm),
    node((0, -1), text(size: 1.1em, weight: "bold")[Sebelum]),
    node((1.5, -1), text(size: 1.1em, weight: "bold")[Sesudah]),
    label-zona((0, -0.4), [modul Checkout], rgb("#b42318")),
    svc((0, 0), [Layanan Checkout], name: <c1>),
    svc((0, 1), [Klien HTTP], ket: [penyedia pembayaran], name: <k1>),
    ext((0, 2), [API penyedia], name: <api1>),
    edge(<c1>, <k1>, "-|>", [mengimpor], label-side: left),
    edge(<k1>, <api1>, "-|>", [HTTP], label-side: left, label-pos: 0.75),
    zona(((0, -0.4), <c1>, <k1>), [], warna-garis: rgb("#b42318")),
    label-zona((1, -0.4), [modul Checkout], rgb("#16806f")),
    svc((1, 0), [Layanan Checkout], name: <c2>),
    kotak((1, 1), [GerbangPembayaran], ket: [`Protocol`], name: <port>),
    zona(((1, -0.4), <c2>, <port>), [], warna-garis: rgb("#16806f")),
    label-zona((2, 0.45), [infrastruktur], rgb("#667085")),
    svc((2, 1), [Gerbang HTTP], ket: [adapter penyedia], name: <adapter>),
    ext((2, 2), [API penyedia], name: <api2>),
    zona(((2, 0.45), <adapter>), [], warna-garis: rgb("#667085")),
    edge(<c2>, <port>, "-|>", [bergantung pada], label-side: right),
    edge(<adapter>, <port>, "--|>", [memenuhi], label-side: right, label-pos: 0.62),
    edge(<adapter>, <api2>, "-|>", [HTTP], label-side: left, label-pos: 0.75),
  ),
  [Sebelum dan sesudah _Dependency Inversion_. Di sebelah kanan, satu-satunya panah yang melintasi batas modul mengarah ke modul Checkout, bukan keluar darinya.],
  label: <gbr-03-dip>,
)

Perhatikan bahwa `GerbangPembayaran` berada di dalam modul Checkout. Antarmuka itu ditulis dengan bahasa checkout, misalnya "tagih pesanan ini", bukan dengan istilah API penyedia. Yang menyesuaikan diri adalah adapter di modul infrastruktur: ia menerjemahkan bahasa checkout ke format penyedia. @kode-03-dip menunjukkan kodenya.

#figure(
  ```python
  from dataclasses import dataclass
  from typing import Protocol


  @dataclass(frozen=True)
  class HasilBayar:
      berhasil: bool
      id_transaksi: str | None
      alasan_gagal: str | None = None


  class GerbangPembayaran(Protocol):
      """Dimiliki modul Checkout dan ditulis dengan istilah checkout."""

      async def tagih(self, id_pesanan: str, jumlah: int) -> HasilBayar: ...


  class LayananCheckout:
      def __init__(self, pembayaran: GerbangPembayaran) -> None:
          self._pembayaran = pembayaran

      async def bayar(self, id_pesanan: str, total: int) -> HasilBayar:
          hasil = await self._pembayaran.tagih(id_pesanan, total)
          ...  # ubah status pesanan, terbitkan event
          return hasil


  class GerbangPembayaranPalsu:
      """Untuk tes: tanpa jaringan, hasilnya bisa diatur."""

      def __init__(self, berhasil: bool = True) -> None:
          self.berhasil = berhasil
          self.tagihan: list[tuple[str, int]] = []

      async def tagih(self, id_pesanan: str, jumlah: int) -> HasilBayar:
          self.tagihan.append((id_pesanan, jumlah))
          id_tx = "TX-UJI" if self.berhasil else None
          return HasilBayar(self.berhasil, id_tx)
  ```,
  placement: auto,
  caption: [`LayananCheckout` hanya mengenal `GerbangPembayaran`. Adapter HTTP yang asli dan adapter palsu untuk tes sama-sama memenuhi `Protocol` itu.],
) <kode-03-dip>

Modul Checkout sekarang tidak mengimpor httpx sama sekali. Tes checkout berjalan dalam milidetik dengan `GerbangPembayaranPalsu`. Penyedia kedua cukup ditambahkan sebagai adapter baru di modul infrastruktur. #bab(5) mengembangkan ide ini menjadi Hexagonal Architecture, dengan port dan adapter di seluruh tepi aplikasi.

Tidak setiap dependensi perlu dibalik. Pustaka standar Python dan pustaka yang stabil seperti Pydantic boleh diimpor langsung oleh kode domain. Balik hanya dependensi ke hal yang mahal diganti atau sulit dites: jaringan, basis data, penyedia pihak ketiga, dan jam sistem. Membalik semuanya hanya menghasilkan banyak `Protocol` dangkal.

=== Dua prinsip lainnya

_Liskov Substitution Principle_, dari Barbara Liskov pada 1987, menuntut agar setiap implementasi bisa menggantikan implementasi lain tanpa mengejutkan pemanggil. Adapter palsu di @kode-03-dip harus mengembalikan `HasilBayar` saat gagal, sama seperti adapter asli. Jika adapter palsu malah melempar _exception_, tes checkout lulus untuk perilaku yang tidak pernah terjadi di produksi.

_Interface Segregation Principle_ menyatakan bahwa pemakai tidak boleh dipaksa bergantung pada metode yang tidak ia pakai. Di Python, `Protocol` membuat prinsip ini murah. Modul Notifikasi hanya butuh `ambil_kontak(id_pembeli)`. Modul itu cukup mendefinisikan `Protocol` kecil berisi satu metode, bukan bergantung pada `RepositoriAkun` yang punya dua puluh metode.

== Connascence: kosakata yang lebih tajam

Kata _coupling_ sering terlalu kabur untuk diskusi. Dua engineer bisa sepakat bahwa dua modul "terlalu terikat", tetapi tidak sepakat tentang ikatan mana yang harus diputus lebih dulu. Meilir Page-Jones memberi kosakata yang lebih tajam, yaitu _connascence_.#footnote[Meilir Page-Jones, _What Every Programmer Should Know About Object-Oriented Design_, Dorset House, 1995.] Jim Weirich kemudian mempopulerkannya lewat ceramah-ceramahnya di komunitas Ruby.

Dua bagian kode disebut _connascent_ jika perubahan pada satu bagian mengharuskan perubahan pada bagian lain supaya program tetap benar. Bentuknya bermacam-macam. @gbr-03-connascence mengurutkannya dari yang paling lemah sampai yang paling kuat.

#let tingkat(pos, judul, ket, n) = node(
  pos,
  {
    set par(justify: false, leading: 0.45em)
    align(center)[#text(weight: "semibold", fill: if n > 3 { white } else { warna.tinta })[#judul] \ #text(size: 0.82em, fill: if n > 3 { rgb("#e8f1fb") } else { warna.abu })[#ket]]
  },
  fill: color.mix((rgb("#e8f1fb"), 9 - n), (rgb("#1f4f8a"), n)),
  stroke: 0.8pt + rgb("#2f6db3"), corner-radius: 3pt, inset: 5pt, width: 21mm, height: 14mm,
)

#gambar(
  arsitektur(
    spacing: (2.5mm, 5mm),
    node((0, 0), align(right, text(weight: "semibold")[Statis\ #text(weight: "regular", fill: warna.abu)[terlihat di kode]])),
    tingkat((1, 0), [Nama], [nama fungsi], 0),
    tingkat((2, 0), [Tipe], [tipe argumen], 1),
    tingkat((3, 0), [Makna], [`3` = dibayar], 2),
    tingkat((4, 0), [Posisi], [urutan argumen], 3),
    tingkat((5, 0), [Algoritma], [cara hitung HMAC], 4),
    node((0, 1), align(right, text(weight: "semibold")[Dinamis\ #text(weight: "regular", fill: warna.abu)[saat berjalan]])),
    tingkat((1, 1), [Eksekusi], [urutan panggilan], 5),
    tingkat((2, 1), [Waktu], [batas waktu], 6),
    tingkat((3, 1), [Nilai], [stok di dua tempat], 7),
    tingkat((4, 1), [Identitas], [objek yang sama], 8),
    edge((1, 2), (5, 2), "-|>", stroke: 1pt + warna.aksen),
    node((3, 2.6), box(width: 60mm, align(center, text(fill: warna.aksen, weight: "semibold")[makin kuat, makin sulit dilihat])), width: 20mm),
  ),
  [Jenis _connascence_ dari yang paling lemah (kiri atas) sampai yang paling kuat (kanan bawah). Jenis dinamis lebih kuat daripada jenis statis, karena hanya terlihat saat program berjalan.],
  label: <gbr-03-connascence>,
)

Jenis statis bisa dilihat dengan membaca kode. _Connascence_ nama berarti pemanggil harus tahu nama fungsi. Ini bentuk paling lemah, dan editor bisa mengganti nama secara otomatis. _Connascence_ makna berarti dua bagian harus sepakat tentang arti sebuah nilai, misalnya angka `3` berarti "sudah dibayar". _Connascence_ posisi berarti keduanya harus sepakat tentang urutan, misalnya urutan argumen.

_Connascence_ algoritma berarti keduanya harus memakai algoritma yang sama. Contohnya, _service_ Pembayaran menandatangani _webhook_ dengan HMAC, yaitu tanda tangan yang dihitung dari isi pesan dan kunci rahasia bersama. _Service_ Pesanan memverifikasinya dengan cara yang persis sama.

Jenis dinamis hanya terlihat saat program berjalan. Contohnya, `buka_koneksi()` harus dipanggil sebelum `kirim()` (eksekusi), atau stok di Katalog dan di Pesanan harus selalu cocok (nilai). Karena tidak terlihat di kode, jenis ini paling sering menjadi sumber _bug_ yang sulit dilacak.

=== Kekuatan, lokalitas, dan derajat

_Connascence_ dinilai dari tiga sisi. Kekuatan adalah posisinya di @gbr-03-connascence. Lokalitas adalah seberapa jauh jarak dua bagian yang terikat: satu fungsi, satu modul, dua modul, atau dua _service_ milik tim berbeda. Derajat adalah berapa banyak bagian yang terikat. Satu fungsi yang dipanggil di tiga tempat berbeda jauh dengan fungsi yang dipanggil di tiga ratus tempat.

Dari ketiganya lahir satu aturan praktis: makin jauh jaraknya, makin lemah seharusnya _connascence_-nya. _Connascence_ posisi di dalam satu fungsi kecil tidak masalah. _Connascence_ posisi antara dua _service_ adalah bom waktu. Aturan ini juga memberi urutan kerja saat memperbaiki kode. Ubah bentuk yang kuat menjadi bentuk yang lebih lemah, mulai dari ikatan yang jaraknya paling jauh. @kode-03-connascence menunjukkan dua perbaikan yang paling sering.

#figure(
  ```python
  from enum import StrEnum

  # Sebelum: connascence makna dan posisi
  buat_pesanan("PLG-1042", "SKU-BRS-5KG", 3, 1, True)  # 1 = warung? True = ?
  if pesanan.status == 3:  # 3 = dibayar, menurut siapa?
      kirim_ke_gudang(pesanan)


  # Sesudah: connascence nama
  class JenisPembeli(StrEnum):
      RUMAH_TANGGA = "rumah_tangga"
      WARUNG = "warung"
      RESTORAN = "restoran"


  class StatusPesanan(StrEnum):
      MENUNGGU_BAYAR = "menunggu_bayar"
      DIBAYAR = "dibayar"
      DIKIRIM = "dikirim"


  def buat_pesanan(
      *, id_pembeli: str, sku: str, jumlah: int,
      jenis_pembeli: JenisPembeli, kirim_hari_ini: bool,
  ) -> Pesanan: ...


  pesanan = buat_pesanan(
      id_pembeli="PLG-1042", sku="SKU-BRS-5KG", jumlah=3,
      jenis_pembeli=JenisPembeli.WARUNG, kirim_hari_ini=True,
  )
  if pesanan.status is StatusPesanan.DIBAYAR:
      kirim_ke_gudang(pesanan)
  ```,
  placement: auto,
  caption: [Mengubah _connascence_ makna menjadi _connascence_ nama dengan `StrEnum`, dan _connascence_ posisi menjadi _connascence_ nama dengan argumen _keyword-only_ (tanda `*`).],
) <kode-03-connascence>

Nilai `StrEnum` disimpan di basis data sebagai teks seperti `"dibayar"`, bukan angka `3`. Tabel itu masih bisa dibaca oleh modul lain, sehingga _connascence_ makna belum hilang sepenuhnya. Namun nilainya kini menjelaskan dirinya sendiri, dan salah baca jauh lebih kecil kemungkinannya.

Tidak semua _connascence_ bisa dilemahkan. Tanda tangan HMAC pada _webhook_ tetap butuh algoritma yang sama di dua _service_. Untuk ikatan seperti ini, tujuannya adalah membuat pelanggaran cepat ketahuan. Lumbung menyimpan beberapa contoh _payload_ beserta tanda tangan yang benar di satu berkas uji bersama. Tes di kedua _service_ memakai berkas yang sama. Jika satu sisi mengubah cara menandatangani, tes di sisi lain langsung gagal.

== DRY dan coupling

Prinsip DRY (_Don't Repeat Yourself_) berasal dari Andy Hunt dan Dave Thomas.#footnote[Andrew Hunt dan David Thomas, _The Pragmatic Programmer_, Addison-Wesley, 1999.] Rumusan aslinya sering terlupa: setiap potong pengetahuan harus punya satu representasi yang jelas dan berwenang di dalam sistem. Yang dilarang adalah pengetahuan yang diulang, bukan teks kode yang mirip.

Perbedaan itu penting. Modul Pengiriman punya batas berat 20 kg untuk kurir motor. Modul Promo punya batas berat 20 kg untuk gratis ongkir. Angkanya sama, tetapi pengetahuannya berbeda. Batas pertama ditentukan oleh kapasitas kendaraan. Batas kedua ditentukan oleh anggaran promo. Jika keduanya digabung menjadi satu konstanta `BATAS_BERAT`, kedua modul jadi terikat. Begitu tim Promo menaikkan batas ke 25 kg untuk Panen Raya, kurir motor akan menerima paket yang terlalu berat.

Sandi Metz merumuskan pelajaran ini dengan tajam: duplikasi jauh lebih murah daripada abstraksi yang salah.#footnote[Sandi Metz, "The Wrong Abstraction", sandimetz.com, Januari 2016.] Gejala abstraksi yang salah mudah dikenali. Abstraksi itu terus menerima parameter baru, setiap pemanggil memakai kombinasi parameter yang berbeda, dan tidak ada yang berani mengubahnya. `hitung_total()` di awal bab ini menunjukkan semua gejala itu.

Saran Metz terdengar seperti langkah mundur. Kembalikan kode abstraksi ke setiap pemanggil, hapus bagian yang tidak dipakai masing-masing, lalu biarkan setiap versi berkembang sendiri. Jika pola yang sama muncul lagi setelah itu, barulah buat abstraksi baru.

Martin Fowler menuliskan aturan tiga, yang ia dapat dari Don Roberts.#footnote[Martin Fowler, _Refactoring: Improving the Design of Existing Code_, Addison-Wesley, 1999.] Tulis kode yang mirip dua kali tanpa rasa bersalah, lalu buat abstraksi saat contoh ketiga muncul. Pada contoh ketiga, bagian yang benar-benar sama dan bagian yang berbeda biasanya sudah terlihat.

=== Pustaka bersama lintas tim

Di dalam satu modul, abstraksi bersama murah dibuat dan murah dibongkar, karena pemiliknya satu tim. Duplikasi antar-_service_ milik tim berbeda lain ceritanya. Di sini abstraksi bersama berarti pustaka bersama, dan pustaka bersama berarti jadwal rilis yang saling terikat.

#insiden(judul: [Satu kolom baru, dua jam tanpa notifikasi])[
  Pada 2024, aplikasi inti Lumbung dan empat _service_ yang sudah dipisah, termasuk Notifikasi, memakai pustaka `lumbung-common`. Pustaka itu berisi pengaturan log, klien HTTP dengan _retry_, dan model Pydantic untuk semua _event_, termasuk `PesananDibuat`. Tim Pesanan menambahkan kolom wajib `kanal_penjualan` ke model itu dan merilis versi 3.2. Aplikasi inti, tempat modul Pesanan menerbitkan `PesananDibuat`, baru akan memakai versi itu pada jadwal rilis berikutnya.

  _Service_ Notifikasi memperbarui pustakanya hari itu juga. Sejak saat itu, Notifikasi menolak setiap `PesananDibuat` dari aplikasi inti karena kolom wajib tidak ada. Selama dua jam, sekitar 9.000 pembeli tidak menerima SMS konfirmasi.

  Perbaikannya bukan menambah koordinasi rilis. Model _event_ dikeluarkan dari `lumbung-common`. Setiap konsumen sekarang mendefinisikan model sendiri yang hanya berisi kolom yang ia pakai, dan mengabaikan kolom yang tidak ia kenal. Kontrak _event_ dijaga lewat skema yang diperiksa di CI (#bab(8)).
]

Setelah insiden itu, Lumbung memakai aturan sederhana untuk pustaka bersama. Kode yang generik dan jarang berubah boleh dibagi, misalnya pengaturan log, _tracing_, dan klien HTTP. Model domain dan model _event_ tidak dibagi lewat pustaka; yang dibagi adalah kontraknya.

#tradeoff(judul: [Kapan menyatukan, kapan membiarkan duplikat])[
  Satukan jika kode yang mirip mewakili pengetahuan yang sama, sehingga harus berubah bersama, dan pemiliknya satu tim. Biarkan duplikat jika kode yang mirip mewakili pengetahuan berbeda, jika pemakainya tim berbeda dengan jadwal rilis berbeda, atau jika baru ada dua contoh dan polanya belum jelas. Biaya duplikasi adalah memperbaiki _bug_ di dua tempat. Biaya abstraksi yang salah adalah setiap perubahan harus dirundingkan dengan semua pemakainya.
]

#ai-corner(judul: [Prompt yang disalin dan skema tool sebagai kontrak])[
  Pada 2025, instruksi "jawab dengan bahasa Indonesia yang sopan dan jangan menyebut harga yang tidak ada di konteks" muncul di empat _prompt_ berbeda. _Prompt_ adalah instruksi teks yang dikirim ke model bahasa. Keempatnya milik Tanya Lumbung (asisten AI untuk pembeli), ringkasan ulasan, balasan email otomatis, dan _agent_ yang membantu pemasok mengatur stok. Saat tim Legal meminta tambahan larangan membuat klaim kesehatan untuk produk jamu, tiga _prompt_ diperbarui. Satu terlewat, dan ringkasan ulasan sempat menulis "jamu ini menyembuhkan diabetes".

  Ini _connascence_ makna dengan derajat empat dan jarak antartim. Perbaikannya sama seperti kode biasa. Potongan instruksi bersama disimpan sebagai berkas _prompt_ berversi dengan satu pemilik, lalu dirujuk dengan nama oleh setiap fitur. #bab(18) membahas _prompt_ sebagai artefak.

  _Tool_, yaitu fungsi yang boleh dipanggil LLM (model bahasa besar), juga merupakan kontrak. Nama _tool_, deskripsi, dan skema argumennya dibaca oleh model. Fungsi Python yang menjalankannya harus sepakat dengan skema itu. Jika skema ditulis tangan terpisah dari validasinya, keduanya akan menyimpang. @kode-03-tool membuat keduanya dari satu model Pydantic.
]

#figure(
  ```python
  from pydantic import BaseModel, Field, ValidationError


  class ArgumenCekPengiriman(BaseModel):
      """Cek status pengiriman satu pesanan milik pengguna yang login."""

      nomor_pesanan: str = Field(
          pattern=r"^PSN-\d{8}$", description="Contoh: PSN-20250412"
      )


  def spesifikasi_tool(nama: str, model: type[BaseModel]) -> ToolSpec:
      return ToolSpec(
          name=nama,
          description=model.__doc__ or "",
          parameters=model.model_json_schema(),
      )


  def baca_argumen(panggilan: ToolCall) -> ArgumenCekPengiriman | None:
      try:
          return ArgumenCekPengiriman.model_validate(panggilan.arguments)
      except ValidationError:
          return None  # kembalikan pesan kesalahan ke LLM, jangan dijalankan
  ```,
  caption: [Skema _tool_ (`ToolSpec`) dan validasi argumennya berasal dari satu model Pydantic. `ToolSpec` dan `ToolCall` adalah bagian dari kontrak AI Lumbung (#bab(18)).],
) <kode-03-tool>

Dengan cara ini, _connascence_ antara skema dan validasi berubah menjadi _connascence_ nama: keduanya merujuk ke `ArgumenCekPengiriman`. Menambah atau mengganti nama argumen cukup dilakukan di satu tempat. Skema yang dibaca model dan aturan yang dipakai validasi tidak bisa lagi berbeda.

#daftar-periksa(
  [Keputusan apa yang disembunyikan setiap modul baru? Apakah ada modul yang tidak menyembunyikan apa pun?],
  [Apakah antarmuka modul lebih kecil daripada pekerjaan yang dikerjakannya?],
  [Apakah ada fungsi yang menerima penanda _boolean_ untuk mengatur logikanya (_control coupling_)?],
  [Apakah ada modul yang membaca data atau memanggil bagian internal modul lain?],
  [Untuk sumbu perubahan yang sering terjadi, apakah perilaku baru bisa ditambah tanpa mengedit kode lama?],
  [Apakah modul kebijakan bisnis bergantung pada abstraksi yang ia miliki sendiri, bukan pada pustaka teknis?],
  [_Connascence_ terkuat apa yang melintasi batas modul atau _service_, dan bisakah dilemahkan?],
  [Apakah pustaka bersama lintas tim hanya berisi kode generik yang jarang berubah?],
)

#latihan(
  [Pilih satu modul di kode Anda. Tulis keputusan yang disembunyikannya dalam satu kalimat. Jika Anda tidak bisa, gambar ulang batas modulnya.],
  [Cari satu fungsi di kode Anda yang punya parameter _boolean_. Tulis ulang fungsi itu sebagai beberapa fungsi tanpa penanda, seperti pada @kode-03-total. Berapa pemanggil yang harus berubah?],
  [Tambahkan aturan "beli dua karung beras 5 kg, gratis satu kg gula" ke @kode-03-promo. Data apa yang kurang di `Keranjang`, dan apa akibat menambahkannya bagi aturan lain?],
  [Gambar graf dependensi antara modul-modul di sistem Anda. Tandai panah yang mengarah dari kebijakan bisnis ke detail teknis. Pilih satu panah dan tulis `Protocol` yang akan membaliknya.],
  [Cari satu contoh _connascence_ algoritma antara dua _service_ di sistem Anda. Bagaimana Anda akan mendeteksi jika salah satunya berubah?],
)

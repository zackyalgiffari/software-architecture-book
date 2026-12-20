#import "../template.typ": *
#import "../components.typ": *
#import "../diagrams.typ": *

// Helper lokal untuk gambar di bab ini.
#let judul-zona(pos, isi, warna-teks: warna.tinta) = node(pos, text(size: 8pt, weight: "bold", fill: warna-teks, isi))
#let pola(isi) = text(size: 7pt, style: "italic", isi)

= Domain-Driven Design dan Modular Monolith <bab-06>

Pada awal 2023, Lumbung punya 30 engineer dalam lima tim dan sekitar 40.000 pesanan per hari. Kodenya masih satu aplikasi FastAPI dengan satu skema basis data. Tabel `products` sudah punya 63 kolom. Tim Katalog, Promo, dan Pesanan sama-sama membaca dan menulis ke tabel itu. Tim Katalog juga memegang kode pengelolaan pemasok.

Kolom yang paling sering membuat masalah bernama `is_active`. Di pencarian, kolom ini berarti produk tampil di hasil pencarian. Di pengelolaan pemasok, artinya pemasok masih menjual produk itu. Di promo, artinya produk boleh ikut promo. Ketiga arti itu kebetulan selalu sejalan selama dua tahun, sampai suatu hari tidak lagi.

Pada Januari 2023, sebuah koperasi beras menutup gudangnya selama lima hari untuk perbaikan atap. Tim Katalog mengubah `is_active` menjadi `false` untuk 140 produk koperasi itu. Produknya hilang dari pencarian, sesuai harapan. Promo awal tahun untuk produk yang sama ikut berhenti, padahal sudah diiklankan. Sekitar 2.100 pesanan yang sudah dibayar juga tertahan, karena modul Pesanan menolak memproses produk yang tidak aktif.

Masalahnya bukan nama kolom. Satu kata dipakai untuk tiga konsep, dan beberapa tim berbagi satu model data untuk tiga kebutuhan. Domain-Driven Design (DDD) memberi alat untuk melihat masalah seperti ini. _Modular monolith_ memberi cara menerapkan hasilnya di kode tanpa memecah aplikasi menjadi banyak _service_. Setelah membaca bab ini, Anda akan bisa menemukan batas konteks di domain Anda dan menggambar hubungan antarkonteks. Anda juga akan bisa menulis _aggregate_ yang menjaga aturannya sendiri, lalu menyusun _modular monolith_ yang batasnya diperiksa mesin.

== Bahasa yang sama dengan bisnis

Eric Evans memperkenalkan Domain-Driven Design dalam bukunya pada 2003.#footnote[Eric Evans, _Domain-Driven Design: Tackling Complexity in the Heart of Software_, Addison-Wesley, 2003.] Ide dasarnya: bagian tersulit dari perangkat lunak bisnis jarang berupa teknologinya. Bagian tersulitnya adalah memahami bisnis itu sendiri, lalu menuangkan pemahaman itu ke kode dengan setia. Evans membagi DDD menjadi dua bagian. Bagian strategis membahas cara membagi domain besar menjadi bagian-bagian. Bagian taktis membahas cara menulis model di dalam setiap bagian.

Alat strategis pertama adalah bahasa bersama (_ubiquitous language_). Engineer dan orang bisnis memakai kata yang sama untuk konsep yang sama, dan kata itu juga yang muncul di kode. Jika tim operasional berkata "pesanan dibatalkan pemasok" tetapi kode menulis `order.status = "void"`, setiap rapat butuh penerjemahan. Setiap penerjemahan membuka peluang salah paham.

Berikut sebagian bahasa bersama di Lumbung. Daftar lengkapnya disimpan di repositori dan ditinjau setiap kali ada istilah baru.

- Keranjang: daftar belanja sebelum checkout. Harganya belum mengikat.
- Pesanan: keranjang yang sudah di-checkout. Harga setiap item dikunci saat itu.
- Penawaran: satu produk dari satu pemasok, dengan harga beli dan stok miliknya.
- Stok dicadangkan: stok yang sudah dipegang untuk pesanan yang belum dikirim.
- Slot kirim: jendela waktu pengantaran, misalnya pukul 06.00 sampai 09.00. Wajib untuk sayur dan daging.

Kata-kata ini dipakai apa adanya di kode: kelas `Penawaran`, metode `cadangkan_stok()`, dan _event_ `PesananDibayar`. Istilah teknis seperti repositori dan _router_ tetap memakai istilah teknis.

Satu hal yang sering terlewat: bahasa bersama hanya berlaku di dalam satu batas. Kata "produk" di Katalog dan di pengelolaan pemasok tidak harus berarti sama. Memaksakan satu arti untuk seluruh perusahaan justru melahirkan kolom `is_active` tadi.

== Subdomain: tidak semua bagian sama

Domain Lumbung adalah jual beli bahan pangan. Domain sebesar ini terdiri atas beberapa subdomain. Buku-buku DDD, sejak Evans, membaginya menjadi tiga jenis. Subdomain inti (_core_) membuat bisnis Anda berbeda dari pesaing. Subdomain pendukung (_supporting_) dibutuhkan bisnis, tetapi tidak membedakan. Subdomain generik (_generic_) adalah masalah yang sama di banyak perusahaan, sehingga solusinya bisa dibeli. @tbl-06-subdomain menunjukkan pembagian di Lumbung.

#figure(
  table(
    columns: (1.1fr, 0.7fr, 1.6fr, 1.3fr),
    [Subdomain], [Jenis], [Alasan], [Strategi],
    [Alokasi pesanan ke pemasok], [Inti], [Memecah satu pesanan ke beberapa pemasok kecil berdasarkan stok dan jarak. Pembeda utama Lumbung.], [Dibangun sendiri oleh tim paling berpengalaman.],
    [Pengiriman produk segar], [Inti], [Sayur dan daging harus tiba di dalam slot kirim.], [Dibangun sendiri; kurir dari mitra.],
    [Katalog dan pencarian], [Pendukung], [Wajib ada, tetapi tidak membedakan.], [Dibangun sendiri, sesederhana mungkin.],
    [Promo], [Pendukung], [Aturannya khas Lumbung, polanya umum.], [Dibangun sendiri.],
    [Dukungan pelanggan], [Pendukung], [Menjaga kepercayaan pembeli.], [Dibangun sendiri, dibantu Tanya Lumbung.],
    [Pembayaran], [Generik], [Masalahnya sama di semua toko daring.], [Penyedia pembayaran, dibungkus lapisan penerjemah.],
    [Notifikasi], [Generik], [Mengirim SMS, email, dan pesan singkat.], [Penyedia pihak ketiga.],
    [Akun dan autentikasi], [Generik], [Masalah yang sudah lama terpecahkan.], [Penyedia identitas.],
  ),
  caption: [Subdomain Lumbung dan strategi untuk setiap jenisnya.],
) <tbl-06-subdomain>

Pembagian ini menentukan ke mana tenaga terbaik diarahkan. Lumbung menang karena bisa memecah satu pesanan ke beberapa pemasok kecil dan mengantarnya dalam slot kirim yang tepat. Di dua subdomain inti itu, model domain ditulis paling hati-hati dan dites paling ketat. Di subdomain generik, Lumbung tidak menulis sistem pembayaran sendiri. Mereka memakai penyedia pembayaran dan membungkusnya dengan lapisan penerjemah.

Jenis subdomain tidak sama dengan tingkat kepentingan. Pembayaran adalah subdomain generik, tetapi jika pembayaran mati, tidak ada pesanan yang masuk. "Generik" berarti Anda tidak perlu menemukan cara baru untuk menyelesaikannya. Artinya bukan boleh dikerjakan asal-asalan.

== Bounded context dan context map

Kembali ke kata "produk". Di Lumbung, kata ini punya setidaknya tiga arti.

- Di Katalog, produk adalah sesuatu yang dicari dan dilihat pembeli: nama, foto, deskripsi, kategori, dan harga jual.
- Di Pemasok, yang dikelola adalah penawaran: produk tertentu dari pemasok tertentu, dengan harga beli, stok fisik, dan jadwal panen.
- Di Pesanan, produk adalah salinan nama dan harga saat checkout. Salinan ini tidak boleh berubah walaupun Katalog mengubah harganya besok.

_Bounded context_ adalah batas tempat satu model dan satu bahasa berlaku secara konsisten. Di luar batas itu, kata yang sama boleh berarti lain. DDD tidak berusaha membuat satu model "produk" yang memuaskan semua pihak. DDD justru membiarkan setiap konteks punya modelnya sendiri, lalu mengatur hubungan antarmodel dengan sadar.

Dengan cara pandang ini, kolom `is_active` dipecah menjadi tiga konsep milik tiga konteks. Katalog punya `tampil_di_pencarian`. Pemasok punya status penawaran `DIJUAL` atau `LIBUR`. Promo punya daftar produk yang ikut kampanye. Saat koperasi beras libur, hanya status penawarannya yang berubah. Katalog dan Promo mendengar perubahan itu, lalu memutuskan sendiri apa artinya bagi mereka.

#catatan[
  _Bounded context_ adalah batas model, bukan batas _deployment_. Satu konteks tidak harus menjadi satu _service_. Pada 2023, sembilan konteks Lumbung hidup dalam satu aplikasi. Pada 2024, empat di antaranya dipisah menjadi _service_ (#bab(7)). Batas konteksnya sendiri tidak berubah.
]

=== Hubungan antarkonteks

Konteks tidak hidup sendiri. Pesanan butuh harga dari Katalog, dan Pengiriman butuh alamat dari Pesanan. Evans memberi nama untuk beberapa pola hubungan. Kumpulan hubungan itu digambar sebagai _context map_, seperti @gbr-06-context-map untuk Lumbung.

#gambar(
  arsitektur(
    spacing: (17mm, 12mm),
    ext((0, 0), [Sistem stok\ koperasi]),
    svc((1, 0), [Pemasok]),
    svc((2, 0), [Katalog]),
    svc((3, 0), [Promo]),
    svc((1, 1), [Pengiriman]),
    svc((2, 1), [Pesanan]),
    svc((3, 1), [Notifikasi]),
    ext((1, 2), [Penyedia\ pembayaran]),
    svc((2, 2), [Pembayaran]),
    edge((0, 0), (1, 0), "-|>", pola[ACL]),
    edge((1, 0), (2, 0), "-|>", pola[published\ language]),
    edge((2, 0), (3, 0), "-|>", pola[conformist]),
    edge((2, 0), (2, 1), "-|>", pola[customer-\ supplier], label-side: left),
    edge((1, 1), (2, 1), "--", pola[shared\ kernel], stroke: (dash: "dashed")),
    edge((2, 1), (3, 1), "-|>", pola[published\ language]),
    edge((1, 2), (2, 2), "-|>", pola[ACL]),
    edge((2, 2), (2, 1), "-|>", pola[customer-\ supplier], label-side: left),
  ),
  [_Context map_ Lumbung (sebagian). Panah mengarah dari konteks hulu ke konteks hilir. Garis putus-putus tanpa panah berarti dua konteks berbagi sebagian model.],
  label: <gbr-06-context-map>,
)

Setiap pola menjawab pertanyaan yang sama dengan cara berbeda: siapa yang menyesuaikan diri dengan siapa?

- _Customer-supplier_. Konteks hulu mempertimbangkan kebutuhan konteks hilir saat merencanakan perubahan. Katalog adalah hulu bagi Pesanan. Sebelum mengubah format harga, tim Katalog membahasnya dengan tim Pesanan.
- _Conformist_. Konteks hilir memakai model hulu apa adanya, tanpa penerjemahan. Promo memakai struktur kategori milik Katalog persis seperti adanya, karena membuat versi sendiri tidak sepadan.
- _Anticorruption layer_ (ACL). Konteks hilir membuat lapisan penerjemah supaya model hulu tidak merembes ke modelnya. Pembayaran menerjemahkan istilah dan kode status milik penyedia pembayaran. _Adapter_ di #bab(5) adalah bentuk paling umum dari lapisan ini.
- _Shared kernel_. Dua konteks berbagi sebagian kecil model, dan perubahannya butuh persetujuan keduanya. Pesanan dan Pengiriman berbagi `Uang` dan `Alamat`.
- _Published language_. Konteks hulu menerbitkan format pertukaran yang terdokumentasi dan berversi. Pemasok menerbitkan _event_ `StatusPenawaranBerubah`, dan Pesanan menerbitkan `PesananDibayar`. Siapa pun yang butuh boleh berlangganan.

Pilihan pola punya akibat jangka panjang. _Conformist_ murah di awal, tetapi setiap perubahan di hulu langsung terasa di hilir. ACL mahal di awal, tetapi melindungi model Anda. Aturan Lumbung: konteks inti tidak boleh _conformist_ terhadap siapa pun, termasuk terhadap sistem pihak ketiga.

== Event Storming: menemukan batas bersama-sama

Batas konteks jarang terlihat dari kode yang sudah kusut. Batas itu lebih mudah ditemukan dengan bertanya kepada orang yang menjalankan bisnisnya. Alberto Brandolini merancang lokakarya untuk tujuan ini, yang ia namai Event Storming.#footnote[Alberto Brandolini, "Introducing Event Storming", ziobrando.blogspot.com, 2013.]

Caranya sederhana. Orang bisnis dan engineer berkumpul di depan dinding panjang yang dilapisi kertas. Setiap orang menulis kejadian penting di domain pada catatan tempel oranye, dalam bentuk lampau: "Pesanan Dibayar", "Stok Dicadangkan", "Kurir Ditugaskan". Catatan disusun dari kiri ke kanan sesuai urutan waktu. Setelah alurnya terbentuk, peserta menambahkan perintah yang memicu setiap kejadian, siapa pemberi perintahnya, dan sistem luar yang terlibat.

Lumbung menjalankan lokakarya ini selama dua hari pada Februari 2023. Pesertanya 16 orang: engineer dari lima tim, dua staf gudang mitra, staf layanan pelanggan, dan bagian keuangan. Hasilnya sekitar 240 kejadian di dinding sepanjang sembilan meter.

Batas konteks muncul di dua jenis tempat. Pertama, di tempat bahasa berubah. Saat alur berpindah dari pembeli ke pemasok, peserta berhenti menyebut "produk" dan mulai menyebut "penawaran". Kedua, di tempat tanggung jawab berpindah tangan. Setelah "Pesanan Dibayar", urusan berpindah dari Pesanan ke Pemasok dan Pengiriman.

Hasil lokakarya adalah hipotesis, bukan keputusan akhir. Lumbung sempat menggabungkan Promo dan Katalog dalam satu konteks. Tiga bulan kemudian keduanya dipisah lagi, karena aturan promo tumbuh jauh lebih cepat daripada aturan katalog.

== Model di dalam konteks

Bagian taktis DDD membahas cara menulis model di dalam satu konteks. Ada beberapa istilah yang perlu dikenal, dan semuanya paling mudah dipahami lewat modul Pesanan.

_Entity_ adalah objek yang punya identitas yang bertahan sepanjang waktu. Dua pesanan dengan isi yang persis sama tetap dua pesanan berbeda, karena nomornya berbeda. Isi pesanan boleh berubah, tetapi identitasnya tetap.

_Value object_ adalah objek yang ditentukan oleh nilainya, bukan identitasnya. Uang Rp74.000 sama dengan Rp74.000 yang lain. _Value object_ tidak diubah; jika nilainya berbeda, Anda membuat objek baru. @kode-06-nilai menunjukkan `Uang` sebagai _value object_. Aturan "uang tidak pernah negatif dan tidak pernah `float`" cukup ditulis sekali di sini, tidak tersebar di seratus tempat.

#figure(
  ```python
  from dataclasses import dataclass
  from uuid import UUID


  @dataclass(frozen=True)
  class Uang:
      """Jumlah rupiah. Tidak pernah negatif, tidak pernah float."""

      rupiah: int

      def __post_init__(self) -> None:
          if not isinstance(self.rupiah, int) or self.rupiah < 0:
              raise ValueError("Uang harus bilangan bulat, tidak negatif")

      def __add__(self, lain: "Uang") -> "Uang":
          return Uang(self.rupiah + lain.rupiah)

      def kali(self, n: int) -> "Uang":
          return Uang(self.rupiah * n)


  NOL = Uang(0)


  @dataclass(frozen=True)
  class ItemPesanan:  # value object di dalam aggregate Pesanan
      id_penawaran: UUID  # aggregate lain dirujuk lewat ID
      jumlah: int
      harga: Uang

      @property
      def subtotal(self) -> Uang:
          return self.harga.kali(self.jumlah)


  @dataclass(frozen=True)
  class PesananDibayar:  # domain event: nama dalam bentuk lampau
      id_pesanan: UUID
      total: Uang
  ```,
  caption: [_Value object_ `Uang` dan `ItemPesanan`, serta _domain event_ `PesananDibayar`. Ketiganya tidak bisa diubah setelah dibuat.],
) <kode-06-nilai>

_Aggregate_ adalah sekelompok objek yang diperlakukan sebagai satu kesatuan saat data berubah. Satu objek di dalamnya menjadi akar (_aggregate root_). Kode dari luar hanya boleh berbicara dengan akar. Akar bertugas menjaga invarian, yaitu aturan yang harus selalu benar setelah setiap perubahan.

Pesanan punya tiga invarian utama. Item hanya bisa ditambah sebelum checkout. Pesanan kosong tidak bisa di-checkout. Pesanan hanya bisa ditandai lunas jika jumlah bayarnya sama persis dengan total. @gbr-06-aggregate menunjukkan isi _aggregate_ ini dan hubungannya dengan _aggregate_ lain.

#gambar(
  arsitektur(
    spacing: (12mm, 9mm),
    judul-zona((1, -0.95), [_Aggregate_ Pesanan: dijaga dalam satu transaksi], warna-teks: rgb("#2f6db3")),
    svc((1, 0), [Pesanan], ket: [akar _aggregate_]),
    kotak((0, 1), [ItemPesanan], ket: [hanya diubah lewat akar]),
    kotak((1, 1), [Uang], ket: [_value object_]),
    kotak((2, 1), [AlamatKirim], ket: [_value object_]),
    edge((1, 0), (0, 1), "-|>"),
    edge((1, 0), (1, 1), "-|>"),
    edge((1, 0), (2, 1), "-|>"),
    zona(((1, 0), (0, 1), (2, 1)), [], warna-garis: rgb("#2f6db3")),
    ext((0, 2.5), [Penawaran], ket: [_aggregate_ milik Pemasok]),
    ext((2, 2.5), [Pembeli], ket: [_aggregate_ milik Akun]),
    edge((0, 1), (0, 2.5), "--|>"),
    edge((2, 1), (2, 2.5), "--|>"),
    node((1, 2.5), text(size: 7.5pt, fill: warna.abu)[dirujuk lewat ID saja]),
  ),
  [_Aggregate_ Pesanan. Kode dari luar, misalnya _use case_ `BayarPesanan`, hanya memanggil metode akar. _Aggregate_ lain dirujuk lewat ID, bukan dimuat sebagai objek.],
  label: <gbr-06-aggregate>,
)

@kode-06-pesanan menunjukkan akarnya. Tidak ada cara mengubah status secara langsung dari luar. Status hanya berubah lewat metode yang namanya diambil dari bahasa bersama: `checkout()` dan `tandai_dibayar()`.

#figure(
  ```python
  from enum import StrEnum, auto
  from uuid import UUID, uuid4


  class Status(StrEnum):
      DRAF = auto()
      MENUNGGU_PEMBAYARAN = auto()
      DIBAYAR = auto()


  class AturanDilanggar(Exception):
      pass


  class Pesanan:  # akar aggregate
      def __init__(self, id_pembeli: UUID) -> None:
          self.id = uuid4()
          self.id_pembeli = id_pembeli
          self.status = Status.DRAF
          self._item: list[ItemPesanan] = []
          self.event: list[PesananDibayar] = []

      @property
      def total(self) -> Uang:
          return sum((i.subtotal for i in self._item), start=NOL)

      def tambah(self, penawaran: UUID, jumlah: int, harga: Uang) -> None:
          if self.status is not Status.DRAF:
              raise AturanDilanggar("Item hanya bisa ditambah saat draf")
          if jumlah <= 0:
              raise AturanDilanggar("Jumlah harus lebih dari nol")
          self._item.append(ItemPesanan(penawaran, jumlah, harga))

      def checkout(self) -> None:
          if self.status is not Status.DRAF or not self._item:
              raise AturanDilanggar("Hanya draf berisi item")
          self.status = Status.MENUNGGU_PEMBAYARAN

      def tandai_dibayar(self, dibayar: Uang) -> None:
          if self.status is not Status.MENUNGGU_PEMBAYARAN:
              raise AturanDilanggar("Belum checkout atau sudah dibayar")
          if dibayar != self.total:
              raise AturanDilanggar("Jumlah bayar beda dengan total")
          self.status = Status.DIBAYAR
          self.event.append(PesananDibayar(self.id, self.total))
  ```,
  caption: [Akar _aggregate_ `Pesanan`. Setiap metode mengecek invarian sebelum mengubah state.],
) <kode-06-pesanan>

Dua istilah terakhir adalah _domain event_ dan repositori. _Domain event_ adalah catatan tentang sesuatu yang sudah terjadi dan penting bagi orang bisnis, seperti `PesananDibayar` di @kode-06-nilai. _Aggregate_ mencatatnya di daftar `event`, lalu _event_ itu diterbitkan setelah _aggregate_ tersimpan. Repositori, yang sudah dibahas di #bab(5), menyimpan dan mengambil satu _aggregate_ utuh. Karena itu Lumbung membuat satu repositori per _aggregate_, bukan satu per tabel.

=== Ukuran aggregate dan batas transaksi

Vaughn Vernon merangkum beberapa aturan praktis untuk merancang _aggregate_.#footnote[Vaughn Vernon, "Effective Aggregate Design", bagian I–III, dddcommunity.org, 2011.] Dua aturan paling berpengaruh di Lumbung adalah membuat _aggregate_ sekecil mungkin dan mengubah hanya satu _aggregate_ dalam satu transaksi. _Aggregate_ lain dirujuk lewat ID, bukan lewat objek. Konsistensi antar-_aggregate_ dicapai belakangan lewat _event_. Sifat ini disebut konsistensi akhir (_eventual consistency_).

_Aggregate_ yang terlalu besar jarang terlihat salah di awal. Masalahnya baru muncul saat banyak orang mengubah _aggregate_ yang sama pada waktu yang sama.

#insiden(judul: [Satu koperasi, 1.800 penawaran, satu nomor versi])[
  Model pertama modul Pemasok menjadikan `Pemasok` sebagai akar yang memuat semua penawarannya. Alasannya masuk akal: total stok tidak boleh melebihi kapasitas gudang pemasok. Supaya dua perubahan tidak saling menimpa, _aggregate_ disimpan dengan nomor versi (_optimistic locking_). Penyimpanan ditolak jika versinya sudah berubah sejak data dibaca.

  Untuk pemasok kecil, model ini berjalan baik. Masalah muncul pada Oktober 2023 di koperasi sayur terbesar Lumbung, yang punya 1.800 penawaran. Setiap pagi pukul 05.00 sampai 07.00, petugas gudang memperbarui stok hasil panen. Pada jam yang sama, checkout pembeli mencadangkan stok. Setiap perubahan pada penawaran mana pun menaikkan versi _aggregate_ yang sama. Sekitar 35% pembaruan stok koperasi itu ditolak dengan pesan "data sudah berubah". Pada satu pagi, 640 pesanan gagal mencadangkan stok dan dibatalkan otomatis.

  Perbaikannya, `Penawaran` menjadi _aggregate_ sendiri dengan nomor versinya sendiri. Ia merujuk pemasoknya lewat `id_pemasok`. Aturan kapasitas gudang dicek saat stok ditambah, dan pelanggaran yang lolos muncul di laporan harian. Pemilik bisnis setuju, karena kapasitas gudang memang angka perkiraan, bukan batas yang kaku.
]

Aturan kedua, satu transaksi untuk satu _aggregate_, berangkat dari alasan yang sama. Transaksi yang mengubah pesanan dan stok sekaligus mengunci keduanya bersama. Jika sebuah alur harus mengubah dua _aggregate_, Lumbung memakai dua transaksi yang dihubungkan _event_. Pesanan disimpan lebih dulu, lalu _event_ membuat Pemasok mencadangkan stok. Di antara keduanya ada jeda singkat, dan kode harus siap jika langkah kedua gagal. #bab(8) dan #bab(12) membahas teknik untuk alur seperti ini.

== Modular monolith

DDD memberi batas. _Modular monolith_ adalah cara menegakkan batas itu di dalam satu aplikasi. Aplikasinya tetap satu proses dan dirilis sebagai satu kesatuan. Di dalamnya, kode dibagi menjadi modul, satu modul untuk satu _bounded context_. Batas antarmodul dijaga seketat batas antar-_service_.

Lumbung memakai empat aturan.

1. Satu modul untuk satu _bounded context_. Satu modul dimiliki satu tim, tetapi satu tim boleh memiliki beberapa modul. Tim Katalog, misalnya, memegang modul Katalog dan Pemasok sampai tim Pemasok dibentuk pada awal 2024.
2. Setiap modul punya API publik di berkas `api.py` dan `event.py`. Modul lain hanya boleh mengimpor dua berkas itu.
3. Setiap modul punya skema basis data sendiri di PostgreSQL. Tidak ada _join_ atau _foreign key_ lintas skema. Setiap modul memakai pengguna basis data sendiri yang hanya punya hak ke skemanya.
4. Modul berkomunikasi lewat dua cara. Panggilan fungsi ke `api.py` dipakai jika pemanggil butuh jawaban saat itu juga. _Event_ dalam proses dipakai untuk mengabarkan sesuatu yang sudah terjadi.

@gbr-06-modular menunjukkan susunan ini untuk empat modul.

#gambar(
  arsitektur(
    spacing: (9mm, 9mm),
    judul-zona((1.5, -2.3), [Satu proses, satu _deployment_], warna-teks: rgb("#2f6db3")),
    svc((0, 0), [Pesanan], ket: [api.py]),
    svc((1, 0), [Katalog], ket: [api.py]),
    svc((2, 0), [Pemasok], ket: [api.py]),
    svc((3, 0), [Promo], ket: [api.py]),
    store((0, 1), [skema\ pesanan]),
    store((1, 1), [skema\ katalog]),
    store((2, 1), [skema\ pemasok]),
    store((3, 1), [skema\ promo]),
    edge((0, 0), (1, 0), "-|>", [panggil], label-side: right),
    edge((0, 0), (0, 1), "-|>"),
    edge((1, 0), (1, 1), "-|>"),
    edge((2, 0), (2, 1), "-|>"),
    edge((3, 0), (3, 1), "-|>"),
    edge((0, 0), (2, 0), "--|>", bend: 24deg, stroke: rgb("#16806f")),
    edge((0, 0), (3, 0), "--|>", bend: 24deg, stroke: rgb("#16806f"), text(fill: rgb("#16806f"))[_event_ PesananDibayar], label-side: right, label-sep: 6pt),
    zona(((0, 0), (3, 0), (1.5, -1.45)), [], warna-garis: rgb("#2f6db3"), inset: 7pt),
    zona(((0, 1), (3, 1)), [], warna-garis: rgb("#b8661a"), inset: 7pt),
    judul-zona((1.5, 1.75), [Satu klaster PostgreSQL, satu pengguna DB per modul], warna-teks: rgb("#b8661a")),
  ),
  [_Modular monolith_ Lumbung (empat dari sembilan modul). Garis tegas adalah panggilan fungsi lewat `api.py`; garis putus-putus adalah _event_ dalam proses. Tidak ada modul yang menyentuh skema milik modul lain.],
  label: <gbr-06-modular>,
)

Struktur foldernya mengikuti aturan yang sama, seperti di @gbr-06-folder. Setiap modul memakai susunan hexagonal dari #bab(5) di dalamnya, tetapi hanya `api.py` dan `event.py` yang terlihat dari luar.

#gambar(
  ```text
  src/lumbung/
  ├── pesanan/
  │   ├── api.py          # fungsi dan objek data publik
  │   ├── event.py        # event publik: PesananDibuat, PesananDibayar
  │   ├── domain/         # aggregate Pesanan dan aturannya
  │   ├── aplikasi/       # use case
  │   └── adapter/        # repositori SQL, router HTTP
  ├── katalog/            # susunan sama: api.py, event.py, domain/, ...
  ├── pemasok/
  ├── promo/
  ├── ...                 # Pembayaran, Pengiriman, Akun, dan lainnya
  ├── bersama/            # shared kernel: Uang, Alamat
  ├── infrastruktur/      # bus event, koneksi basis data, konfigurasi
  └── main.py             # merakit modul, router, dan penangan event
  migrasi/
  ├── pesanan/            # migrasi untuk skema "pesanan" saja
  └── katalog/
  ```,
  [Struktur folder _modular monolith_ Lumbung. Folder `bersama` adalah _shared kernel_ dan hanya boleh diubah atas persetujuan tim yang memakainya.],
  label: <gbr-06-folder>,
)

Aturan kedua dan ketiga paling sering dilanggar, karena melanggarnya terasa praktis. Mengimpor model SQLAlchemy milik modul lain menghemat lima menit. Lima menit itu dibayar berbulan-bulan kemudian, saat tim pemilik ingin mengubah tabelnya. Karena itu aturan kedua dijaga tes impor seperti di #bab(1), dan aturan ketiga dijaga hak akses basis data.

=== API publik sebuah modul

API publik modul sebaiknya mengembalikan objek data sederhana, bukan entitas internal atau baris tabel. @kode-06-api menunjukkan sebagian `api.py` milik Katalog.

#figure(
  ```python
  # lumbung/katalog/api.py
  from dataclasses import dataclass
  from uuid import UUID

  from lumbung.katalog._repositori import ambil_produk_tampil


  @dataclass(frozen=True)
  class InfoHarga:  # objek data publik, bukan entitas atau baris tabel
      id_penawaran: UUID
      nama: str
      harga_rupiah: int
      bisa_dibeli: bool


  async def harga_saat_ini(ids: list[UUID]) -> dict[UUID, InfoHarga]:
      """Harga jual terkini. Dipakai Pesanan saat checkout."""
      produk = await ambil_produk_tampil(ids)
      return {
          p.id_penawaran: InfoHarga(
              id_penawaran=p.id_penawaran,
              nama=p.nama,
              harga_rupiah=p.harga_jual,
              bisa_dibeli=p.tampil and p.stok > 0,
          )
          for p in produk
      }
  ```,
  caption: [Sebagian API publik modul Katalog. Pemanggil menerima salinan data, bukan objek internal Katalog.],
) <kode-06-api>

`InfoHarga` adalah salinan yang tidak bisa diubah. Pesanan tidak bisa mengubah harga Katalog lewat objek ini. Katalog juga bebas mengubah model internalnya, selama bentuk `InfoHarga` tetap.

=== Event dalam proses

Sampai pertengahan 2023, Pesanan memanggil API modul lain satu per satu setelah pesanan dibuat. #bab(8) menceritakan masalah yang ditimbulkan cara ini sejak Panen Raya 2022. Salah satunya, setiap tim yang ingin bereaksi terhadap pesanan baru harus mengubah kode milik tim Pesanan. Langkah pertama Lumbung untuk memutus ketergantungan itu adalah bus _event_ sederhana di dalam proses, seperti @kode-06-bus. Pada 2024, sebagian _event_ pindah ke Kafka.

#figure(
  ```python
  import logging
  from collections import defaultdict
  from collections.abc import Awaitable, Callable

  log = logging.getLogger(__name__)
  Penangan = Callable[[object], Awaitable[None]]


  class BusEvent:
      """Bus event dalam proses. Dipanggil setelah transaksi di-commit."""

      def __init__(self) -> None:
          self._penangan: dict[type, list[Penangan]] = defaultdict(list)

      def daftarkan(self, jenis: type, penangan: Penangan) -> None:
          self._penangan[jenis].append(penangan)

      async def terbitkan(self, event: object) -> None:
          for penangan in self._penangan[type(event)]:
              try:
                  await penangan(event)
              except Exception:
                  # satu penangan gagal tidak boleh menggagalkan yang lain
                  log.exception("penangan gagal: %r", penangan)


  # main.py: perakitan
  bus = BusEvent()
  bus.daftarkan(PesananDibayar, promo.api.tambah_poin_pembeli)
  bus.daftarkan(PesananDibayar, notifikasi.api.kirim_bukti_bayar)
  ```,
  caption: [Bus _event_ dalam proses. Modul penerbit tidak tahu siapa saja yang mendengar.],
) <kode-06-bus>

_Use case_ `BayarPesanan` menyimpan _aggregate_ Pesanan, lalu menerbitkan setiap _event_ di `pesanan.event` lewat bus. Promo menambah poin pembeli, dan Notifikasi mengirim bukti bayar. Pesanan tidak tahu siapa yang mendengar. Jika kelak ada modul baru yang peduli pada pembayaran, Pesanan tidak perlu diubah.

Bus seperti ini punya tiga kelemahan. Pertama, jika proses mati setelah _commit_ tetapi sebelum _event_ diterbitkan, _event_ itu hilang. Kedua, penangan yang gagal hanya dicatat di log, tidak dicoba ulang. Ketiga, penangan berjalan berurutan di dalam permintaan yang sama, sehingga penangan yang lambat tetap memperlambat checkout. Karena itu `kirim_bukti_bayar()` hanya menaruh tugas di antrean latar belakang, bukan mengirim email sendiri.

Untuk poin pembeli, Lumbung menerima dua risiko pertama dan menambah pekerjaan rekonsiliasi harian yang mencocokkan pesanan lunas dengan poin yang sudah tercatat. Untuk reaksi yang tidak boleh hilang, seperti pengurangan stok, Lumbung memakai pola Transactional Outbox yang dibahas di #bab(12).

=== Cerita migrasi Lumbung 2023

Lumbung tidak menulis ulang aplikasinya. Mereka memindahkan kode sedikit demi sedikit selama sekitar sepuluh bulan, dari Februari sampai November 2023, sambil terus merilis fitur.

1. Event Storming selama dua hari menghasilkan daftar awal _bounded context_. Setelah Promo dipisah lagi dari Katalog, jumlahnya menjadi sembilan.
2. Kode dipindahkan ke paket per konteks tanpa mengubah perilaku. Langkah ini butuh enam minggu, kebanyakan untuk merapikan impor. Sejak itu Lumbung menyebut aplikasinya _modular monolith_, walaupun batasnya belum dijaga.
3. Setiap modul mendapat `api.py`. Pembayaran dikunci lebih dulu setelah insiden QRIS di #bab(1), lalu modul lain menyusul. Kontrak import-linter dipasang dengan daftar pengecualian berisi 412 impor lintas modul yang sudah ada. Setiap _sprint_, setiap tim mengurangi daftar milik modulnya. Impor baru yang melanggar langsung ditolak CI.
4. Tabel dipindahkan ke skema per modul. Ada 57 kueri yang melakukan _join_ lintas modul. Sebagian diganti panggilan ke `api.py`, sebagian diganti salinan data lokal yang diperbarui lewat _event_. Laporan keuangan yang butuh _join_ besar dipindah ke replika analitik (#bab(12)).
5. Setiap modul mendapat pengguna basis data sendiri. Hak akses lintas skema dicabut satu per satu.

Hasilnya terukur. Konflik _merge_ antartim turun dari sekitar 30 per minggu menjadi 4. Insiden akibat pembaca data tersembunyi, seperti insiden QRIS di #bab(1), tidak terulang sejak langkah kelima selesai.

Ada juga harga yang dibayar. Halaman detail pesanan yang dulu memakai satu _join_ kini butuh dua kueri, dan latensinya naik sekitar 8 ms. Pemecahan tabel `products` sendiri memakan tiga bulan, lebih lama dari langkah lain mana pun.

== Kapan modular monolith lebih baik daripada microservices

Martin Fowler menyarankan untuk memulai dengan _monolith_, karena batas yang tepat jarang terlihat di awal.#footnote[Martin Fowler, "MonolithFirst", martinfowler.com, 2015.] Memindahkan batas di dalam satu aplikasi cukup dengan memindahkan kode. Memindahkan batas antar-_service_ berarti mengubah API, memindahkan data, dan mengatur rilis beberapa tim sekaligus.

Saya menyarankan _modular monolith_ sebagai bentuk awal untuk organisasi dengan kurang dari lima atau enam tim produk. Alasannya tiga. Panggilan antarmodul hanyalah panggilan fungsi: ongkosnya mikrodetik, dan panggilan itu tidak pernah gagal karena jaringan. Satu _pipeline_ rilis dan satu sistem untuk dipantau masih bisa diurus tanpa tim platform khusus. Batas konteks juga masih bisa digeser dengan murah saat pemahaman tentang domain berubah.

#tradeoff(judul: [Yang Anda dapat dan yang Anda bayar])[
  _Modular monolith_ memberi batas yang jelas, panggilan yang murah, satu _deployment_, dan pilihan memakai transaksi basis data jika benar-benar perlu. Harganya: semua modul dirilis bersama, berbagi satu proses, dan diskalakan bersama. Kebocoran memori di modul Promo bisa menjatuhkan checkout. Lonjakan pencarian di Katalog memakan CPU yang sama dengan Pembayaran.
]

Harga itulah yang menjadi tanda kapan sebuah modul layak dipisah. Lumbung memakai empat tanda: modul butuh skala yang sangat berbeda, modul butuh isolasi keamanan, modul terhambat jadwal rilis bersama, atau kegagalannya tidak boleh menjatuhkan alur utama. Pada 2024, empat modul memenuhi tanda-tanda itu. Karena batas modulnya sudah bersih, memisahkan mereka menjadi _service_ jauh lebih mudah daripada melompat langsung dari _monolith_ yang kusut. #bab(7) menceritakan prosesnya.

#ai-corner(judul: [LLM sebagai konteks hulu yang tidak bisa diajak berunding])[
  Di _context map_, model bahasa besar (LLM) paling tepat dilihat sebagai sistem luar di hulu. Model punya "bahasanya" sendiri dan tidak akan menyesuaikan diri dengan model domain Anda. Jadi pola yang cocok adalah _anticorruption layer_. Keluaran model tidak pernah langsung mengubah state domain. Keluaran itu divalidasi, diterjemahkan menjadi perintah domain, lalu dijalankan lewat API publik modul yang bersangkutan.

  Di Lumbung, Asisten Stok membantu pemasok mengelola stok. Ia adalah _agent_: LLM yang boleh memilih sendiri _tool_, yaitu fungsi aplikasi, yang akan dipanggil. Asisten Stok bisa mengusulkan "ubah stok beras pandan menjadi 120 karung". Usulan itu menjadi panggilan `pemasok.api.ubah_stok()`, yang memuat _aggregate_ `Penawaran` dan menjalankan invariannya. Stok tidak boleh negatif dan tidak boleh melebihi kapasitas gudang yang terdaftar. Jika model salah membaca angka, _aggregate_ yang menolak. Invarian _aggregate_ menjadi pertahanan terakhir terhadap panggilan _tool_ yang keliru. #bab(20) dan #bab(22) membahas lapisan pertahanan lainnya.

  Bahasa bersama juga berguna di _prompt_. Tanya Lumbung, asisten AI untuk pembeli, menyertakan daftar istilah domain di instruksi sistemnya, sehingga model menyebut "slot kirim" seperti yang tertulis di aplikasi, bukan "jadwal pengantaran". Daftar yang sama membantu model memetakan istilah pelanggan, misalnya _refund_ menjadi "pengembalian dana".
]

#daftar-periksa(
  [Apakah ada daftar bahasa bersama yang dipakai di percakapan dan di kode?],
  [Untuk setiap kata penting seperti "produk", apakah artinya sudah jelas di setiap konteks?],
  [Apakah subdomain inti sudah ditentukan, dan apakah tim terbaik bekerja di sana?],
  [Apakah hubungan antarkonteks sudah digambar, lengkap dengan hulu, hilir, dan polanya?],
  [Apakah setiap _aggregate_ menjaga invariannya sendiri, dan apakah satu transaksi hanya mengubah satu _aggregate_?],
  [Apakah modul lain hanya mengakses modul ini lewat API publiknya, dan apakah aturan itu diperiksa mesin?],
  [Apakah setiap modul punya skema dan pengguna basis data sendiri?],
  [Apa yang terjadi pada _event_ dalam proses jika proses mati tepat setelah _commit_?],
)

#latihan(
  [Pilih satu kata yang sering dipakai di tempat kerja Anda, misalnya "pengguna", "akun", atau "transaksi". Tanyakan artinya kepada tiga tim berbeda. Tulis setiap arti beserta konteksnya.],
  [Gambar _context map_ untuk sistem Anda. Untuk setiap hubungan, tulis polanya dan alasannya. Hubungan mana yang sebaiknya diubah?],
  [Tambahkan metode `batalkan(alasan: str)` ke @kode-06-pesanan. Dari status apa saja pesanan boleh dibatalkan? _Event_ apa yang harus dicatat?],
  [Ubah @kode-06-bus agar penangan yang gagal dicoba ulang tiga kali dengan jeda. Masalah baru apa yang muncul jika penangannya tidak idempoten?],
  [Jalankan Event Storming kecil selama satu jam untuk satu alur di sistem Anda, misalnya pendaftaran pengguna. Di mana bahasanya berubah? Di mana tanggung jawab berpindah tangan?],
)

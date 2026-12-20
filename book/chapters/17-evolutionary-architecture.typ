#import "../template.typ": *
#import "../components.typ": *
#import "../diagrams.typ": *

// Kode panjang boleh terpotong di batas halaman, agar tidak meninggalkan halaman kosong.
#show figure.where(kind: raw): set block(breakable: true)

= Evolutionary Architecture <bab-17>

Pada pertengahan 2022, tiga engineer Lumbung mendapat tugas menulis ulang modul Pesanan dari nol. Kode lamanya sudah sulit diubah, dan tim yakin versi baru bisa selesai dalam empat bulan. Proyek itu diberi nama Pesanan v2.

Empat bulan berlalu, lalu enam. Selama itu modul Pesanan yang lama tetap berubah. Ada aturan promo baru, perhitungan ongkir baru, dan dua metode pembayaran baru. Setiap perubahan harus ditulis dua kali: sekali di kode lama yang melayani pelanggan, sekali lagi di Pesanan v2. Pada bulan ketujuh, Lumbung menghentikan proyek itu. Tidak satu baris pun kode Pesanan v2 pernah melayani pelanggan.

Pada 2024, Lumbung memindahkan perhitungan ongkir dan pelacakan paket dari _monolith_ ke _service_ Pengiriman. Ukuran pekerjaannya mirip, tetapi caranya berbeda. Tidak ada hari peluncuran besar. Setiap minggu sebagian kecil lalu lintas pindah ke jalur baru, dan setiap langkah bisa dibatalkan dalam hitungan menit. Lima bulan kemudian, kode pengiriman di _monolith_ dihapus. Pelanggan tidak menyadari apa pun.

Bab ini membahas cara mengubah arsitektur yang sedang berjalan tanpa menghentikan bisnis. Setelah membacanya, Anda akan bisa menulis _fitness function_ yang menjaga arah perubahan dan memindahkan fitur dengan Strangler Fig dan Branch by Abstraction. Anda juga akan bisa mencatat utang teknis beserta bunganya, dan menilai kapan menulis ulang memang layak.

== Arsitektur yang dirancang untuk berubah

Rencana arsitektur yang dibuat pada 2021 tidak mungkin meramalkan Lumbung 2026. Saat itu belum ada yang membayangkan asisten berbasis LLM, 9.000 pemasok, atau promo yang menaikkan lalu lintas 20 kali lipat dalam tiga jam. Arsitektur yang hanya benar untuk kebutuhan hari ini akan salah besok. Jadi pertanyaan yang lebih berguna adalah: bagaimana membuat arsitektur yang murah untuk diubah?

Neal Ford, Rebecca Parsons, dan Patrick Kua menyebut jawabannya arsitektur evolusioner. Mereka mendefinisikannya sebagai arsitektur yang mendukung perubahan terarah dan bertahap di berbagai dimensi.#footnote[Neal Ford, Rebecca Parsons, dan Patrick Kua, _Building Evolutionary Architectures_, O'Reilly, 2017.] Dua kata dalam definisi itu membawa sebagian besar isinya.

Bertahap berarti perubahan dipecah menjadi langkah kecil. Setiap langkah bisa dirilis dan dibatalkan sendiri. Syarat ini menuntut hal teknis yang konkret: _deployment_ yang sering dan aman (#bab(16)), batas modul yang jelas (#bab(6)), dan data yang tidak dibagi sembarangan. Pesanan v2 gagal di sini. Proyek itu satu langkah raksasa yang baru memberi nilai di akhir.

Terarah berarti ada cara objektif untuk tahu apakah sebuah langkah membawa sistem ke arah yang benar. Tanpa arah, perubahan bertahap hanya menjadi kumpulan tambalan. Alat untuk memberi arah itu disebut _fitness function_.

== Fitness function sebagai kompas

_Fitness function_ sudah muncul di #bab(1) sebagai tes batas impor dan di #bab(2) sebagai pengecekan anggaran latensi. Istilah ini dipinjam dari algoritma genetika. Di sana, _fitness function_ menilai seberapa dekat sebuah solusi dengan tujuannya.

#definisi([_Fitness function_])[
  Pengecekan otomatis yang menilai secara objektif apakah sistem masih memenuhi satu atau beberapa karakteristik arsitektur yang dipilih. Bentuknya bisa tes unit, kueri metrik di produksi, uji beban, atau pemindaian kode.
]

Ford dan rekan-rekannya mengelompokkan _fitness function_ menurut beberapa dimensi. Dua dimensi yang paling berguna dalam praktik:

- Cakupan. _Fitness function_ atomik memeriksa satu karakteristik dalam satu konteks. _Fitness function_ gabungan (Ford dan rekan-rekannya menyebutnya _holistic_) memeriksa beberapa karakteristik sekaligus, karena karakteristik itu saling memengaruhi. Menambah _cache_ menurunkan latensi, tetapi bisa membuat angka stok yang tampil sudah basi. Hanya pengecekan yang melihat keduanya bersama yang bisa menangkap tabrakan itu.
- Pemicu. _Fitness function_ yang dipicu berjalan saat ada kejadian tertentu: setiap _pull request_, setiap rilis, atau seminggu sebelum Panen Raya. _Fitness function_ berkelanjutan berjalan terus di produksi.

@tbl-17-fitness memetakan kedua dimensi itu dengan contoh dari Lumbung.

#figure(
  table(
    columns: (0.6fr, 1.6fr, 1.6fr),
    [], [Dipicu], [Berkelanjutan],
    [Atomik], [Tes batas impor di CI (#bab(1)). Pemeriksa migrasi basis data di @kode-17-migrasi.], [_Alert burn rate_ untuk SLO latensi pencarian produk (#bab(15)). Pemindaian harian dependensi yang punya celah keamanan.],
    [Gabungan], [Uji beban skala Panen Raya: latensi checkout, tingkat _error_, dan ketepatan stok diukur dalam satu skenario.], [Checkout sintetis setiap menit (#bab(15)): membuat pesanan uji, membayar, lalu memastikan _event_ sampai di Notifikasi dalam 30 detik.],
  ),
  caption: [Jenis _fitness function_ menurut cakupan dan pemicunya, dengan contoh di Lumbung.],
) <tbl-17-fitness>

_Fitness function_ yang baik berjalan otomatis, karena pengecekan manual akan dilewati saat tim terburu-buru. Umpan baliknya juga harus cepat. Tes di CI yang butuh 40 menit biasanya akan dimatikan diam-diam. Pesan gagalnya pun harus menjelaskan cara memperbaiki, bukan hanya menyatakan bahwa sesuatu gagal.

Jangan hanya mengandalkan _fitness function_ yang dipicu di CI. Banyak pelanggaran baru terlihat di produksi: konfigurasi yang berbeda dari lingkungan uji, data yang jauh lebih besar, atau _service_ lain yang berubah tanpa kabar. Checkout sintetis di @tbl-17-fitness pernah menangkap _event_ `PesananDibuat` yang tertahan 4 menit di Kafka setelah perubahan konfigurasi konsumen. Tidak ada tes di CI yang bisa melihat masalah itu.

=== Contoh: menjaga aturan migrasi

Sejak 2024, Lumbung punya satu aturan untuk skema basis data. Kolom dan tabel hanya boleh diubah dengan pola _expand and contract_ (#bab(16)). Kolom tidak boleh dihapus atau diganti nama dalam rilis yang sama dengan kode yang berhenti memakainya. Alasannya, selama _rolling update_ berlangsung, versi lama aplikasi masih berjalan dan masih membaca kolom itu.

Aturan ini dulu hanya tertulis di wiki, dan dua kali dilanggar dalam setahun. @kode-17-migrasi mengubahnya menjadi tes. Tes ini mengurai setiap berkas migrasi Alembic dengan modul `ast` Python, yang mengubah kode menjadi pohon sintaks (_abstract syntax tree_, AST). Tes gagal jika fungsi `upgrade()` berisi operasi yang merusak, kecuali berkas itu ditandai sebagai fase kontrak.

#figure(
  ```python
  import ast
  from pathlib import Path

  FOLDER_MIGRASI = Path("migrations/versions")
  OPERASI_MERUSAK = {"drop_column", "drop_table"}


  def fase_migrasi(pohon: ast.Module) -> str | None:
      for s in pohon.body:
          if not isinstance(s, ast.Assign):
              continue
          nama = [t.id for t in s.targets if isinstance(t, ast.Name)]
          if "fase" in nama and isinstance(s.value, ast.Constant):
              return str(s.value.value)
      return None


  def operasi_merusak(fungsi: ast.FunctionDef) -> list[str]:
      hasil: list[str] = []
      for s in ast.walk(fungsi):
          if not isinstance(s, ast.Call):
              continue
          if not isinstance(s.func, ast.Attribute):
              continue
          nama = s.func.attr
          kw = {k.arg for k in s.keywords}
          if nama == "alter_column" and "new_column_name" in kw:
              hasil.append(f"baris {s.lineno}: ganti nama kolom")
          elif nama in OPERASI_MERUSAK:
              hasil.append(f"baris {s.lineno}: op.{nama}")
      return hasil


  def test_operasi_merusak_hanya_di_fase_kontrak() -> None:
      pelanggaran: list[str] = []
      for berkas in sorted(FOLDER_MIGRASI.glob("*.py")):
          pohon = ast.parse(berkas.read_text(encoding="utf-8"))
          if fase_migrasi(pohon) == "kontrak":
              continue  # peninjau mengecek fase expand-nya
          for f in pohon.body:
              if isinstance(f, ast.FunctionDef) and f.name == "upgrade":
                  for x in operasi_merusak(f):
                      pelanggaran.append(f"{berkas.name} {x}")
      pesan = "Ubah skema lewat expand and contract (Bab 16):\n"
      assert not pelanggaran, pesan + "\n".join(pelanggaran)
  ```,
  caption: [_Fitness function_ atomik yang dipicu di setiap _pull request_. Operasi yang merusak skema hanya boleh muncul di migrasi yang ditandai `fase = "kontrak"`.],
) <kode-17-migrasi>

Penanda `fase = "kontrak"` sengaja dibuat eksplisit. Engineer tetap boleh menghapus kolom, tetapi ia harus menyatakannya. Peninjau lalu tahu bahwa ia perlu mengecek satu hal: apakah fase _expand_ sudah berjalan di produksi minimal satu rilis. Tes ini tidak menggantikan peninjau. Tes ini memastikan peninjau diajak bicara pada saat yang tepat.

Saran saya, mulailah dengan tiga sampai lima _fitness function_ untuk keputusan yang paling sering dilanggar. Jangan mencoba menjaga semua karakteristik sekaligus. Setiap kali ada insiden karena keputusan arsitektur dilanggar, tanyakan apakah pelanggaran itu bisa ditangkap otomatis. Di Lumbung, sebagian besar _fitness function_ lahir dari laporan pascainsiden (_post-mortem_).

== Strangler Fig: mengganti sistem sedikit demi sedikit

Martin Fowler memberi nama pola ini setelah melihat pohon ara pencekik di hutan hujan Queensland, Australia.#footnote[Martin Fowler, "StranglerFigApplication", martinfowler.com, 2004.] Biji ara tumbuh di dahan pohon lain, lalu menjulurkan akar ke tanah. Selama bertahun-tahun akarnya membungkus batang pohon inang. Akhirnya pohon inang mati dan lapuk, dan ara itu berdiri sendiri.

Dalam perangkat lunak, sistem baru tumbuh di sekitar sistem lama. Fitur demi fitur dipindahkan, sampai sistem lama tidak lagi melayani apa pun dan bisa dimatikan. Bedanya dengan pohon: sistem lama tidak mati sendiri. Seseorang harus menjadwalkan penghapusannya, dan langkah inilah yang paling sering terlupa.

@gbr-17-strangler menunjukkan tiga fase pemindahan Pengiriman di Lumbung.

Fase pertama adalah memasang fasad. Fasad adalah lapisan perutean di depan sistem lama. Di Lumbung, fasad berupa aturan rute di API _gateway_. Pada fase ini semua permintaan masih diteruskan ke _monolith_, sehingga perilaku sistem belum berubah. Yang berubah hanya satu hal: kini ada satu titik tempat lalu lintas bisa dibelokkan.

Fase kedua memindahkan fitur satu per satu. Tim Pengiriman mulai dari cek ongkir, karena fitur ini hanya membaca data. Rute `/ongkir` dibelokkan ke _service_ baru secara bertahap: 1% lalu lintas, lalu 10%, 50%, dan 100% dalam tiga minggu. Membatalkan satu langkah cukup dengan menurunkan persentase di fasad, tanpa merilis kode. Fitur yang menulis data, seperti pembuatan resi, dipindahkan belakangan.

Fase ketiga menghapus kode lama. Semua rute pengiriman sudah mengarah ke _service_ baru selama dua minggu tanpa masalah. Setelah itu modul pengiriman di _monolith_ dihapus. Fasad tetap ada sebagai bagian biasa dari API _gateway_.

#gambar(
  arsitektur(
    spacing: (24mm, 3.5mm),
    node((0, 0), align(left)[#text(weight: "semibold")[Fase 1]\ #text(fill: warna.abu)[pasang fasad]]),
    svc((1, 0), [Fasad], ket: [API gateway]),
    kotak((2, 0), [_Monolith_], ket: [termasuk modul pengiriman]),
    edge((1, 0), (2, 0), "-|>", [semua rute]),

    node((0, 2.5), align(left)[#text(weight: "semibold")[Fase 2]\ #text(fill: warna.abu)[pindah per fitur]]),
    svc((1, 2.5), [Fasad]),
    kotak((2, 2), [_Monolith_], ket: [lacak dan resi masih di sini]),
    svc((2, 3), [_Service_ Pengiriman], ket: [cek ongkir]),
    edge((1, 2.5), (2, 2), "-|>", [rute lain], label-pos: 0.45),
    edge((1, 2.5), (2, 3), "-|>", [`/ongkir`], label-side: right, label-pos: 0.45),
    edge((2, 2), (2, 3), "--|>"),

    node((0, 5.5), align(left)[#text(weight: "semibold")[Fase 3]\ #text(fill: warna.abu)[hapus kode lama]]),
    svc((1, 5.5), [Fasad]),
    kotak((2, 5), [_Monolith_], ket: [modul pengiriman dihapus]),
    svc((2, 6), [_Service_ Pengiriman], ket: [ongkir, lacak, resi]),
    edge((1, 5.5), (2, 5), "-|>", [rute lain], label-pos: 0.45),
    edge((1, 5.5), (2, 6), "-|>", [rute pengiriman], label-side: right, label-pos: 0.55),
  ),
  [Tiga fase Strangler Fig saat Lumbung memindahkan Pengiriman pada 2024. Fasad memberi satu titik tempat lalu lintas bisa dibelokkan, per fitur dan per persentase. Garis putus-putus di fase 2 adalah penyalinan data dengan CDC.],
  label: <gbr-17-strangler>,
)

Bagian tersulit Strangler Fig biasanya data, bukan kode. Selama fase kedua, data pengiriman hidup di dua tempat. _Monolith_ masih menulis tabel `pengiriman` untuk fitur yang belum pindah, sedangkan _service_ baru punya basis datanya sendiri. Lumbung memakai _Change Data Capture_ (CDC) untuk menyalin perubahan dari tabel lama ke basis data baru (#bab(12)). Aturannya satu: setiap tabel hanya punya satu penulis pada satu waktu. Saat penulisnya berpindah, arah penyalinan dibalik.

Ada satu peringatan dari pengalaman. Sembilan puluh persen pertama pemindahan sering berjalan cepat, lalu sepuluh persen terakhir macet. Fitur yang tersisa biasanya yang paling jarang dipakai dan paling aneh, misalnya laporan pengiriman khusus untuk satu pemasok besar. Tim pindah ke prioritas lain, dan perusahaan akhirnya memelihara dua sistem tanpa batas waktu. Cara mencegahnya: tetapkan tanggal penghapusan kode lama sejak awal, lalu catat sebagai bagian dari keputusan, bukan sebagai harapan.

== Branch by Abstraction, parallel run, dan dark launch

Strangler Fig bekerja baik jika fitur bisa dibelokkan di tingkat permintaan HTTP. Tidak semua bagian sistem bisa dipisahkan dengan cara itu. Rute `/ongkir` memang sudah dibelokkan di fasad, tetapi proses checkout, keranjang, dan halaman produk di dalam _monolith_ juga memanggil fungsi `hitung_ongkir()` secara langsung. Panggilan itu tidak pernah lewat fasad, sehingga tidak ada yang bisa dibelokkan di sana.

Untuk kasus seperti ini ada pola bernama Branch by Abstraction. Namanya menyindir cara yang lebih sering dipakai: membuat _branch_ Git yang hidup berbulan-bulan, lalu menggabungkannya dalam satu _merge_ besar yang menyakitkan. Branch by Abstraction membuat "cabang" di dalam kode, di balik sebuah antarmuka. Semua orang tetap bekerja di _branch_ utama. @gbr-17-bba menunjukkan empat langkahnya.

#gambar(
  arsitektur(
    spacing: (6mm, 6mm),
    node((0, -0.7), text(weight: "semibold", fill: warna.aksen)[1. Awal]),
    node((1, -0.7), text(weight: "semibold", fill: warna.aksen)[2. Buat abstraksi]),
    node((2, -0.7), text(weight: "semibold", fill: warna.aksen)[3. Dua implementasi]),
    node((3, -0.7), text(weight: "semibold", fill: warna.aksen)[4. Bersihkan]),
    kotak((0, 0), [Pemanggil], ket: [checkout, keranjang]),
    kotak((0, 2), [Kode lama], ket: [di _monolith_]),
    edge((0, 0), (0, 2), "-|>"),
    kotak((1, 0), [Pemanggil]),
    svc((1, 1), [`PenghitungOngkir`]),
    kotak((1, 2), [Kode lama]),
    edge((1, 0), (1, 1), "-|>"),
    edge((1, 1), (1, 2), "-|>"),
    kotak((2, 0), [Pemanggil]),
    svc((2, 1), [`PenghitungOngkir`]),
    kotak((2, 2), [Kode lama]),
    svc((2, 3), [Klien Pengiriman], ket: [ke _service_ baru]),
    edge((2, 0), (2, 1), "-|>"),
    edge((2, 1), (2, 2), "-|>"),
    edge((2, 1), (2, 3), "-|>", [_flag_], bend: 55deg, label-side: left),
    kotak((3, 0), [Pemanggil]),
    svc((3, 1), [`PenghitungOngkir`]),
    svc((3, 3), [Klien Pengiriman]),
    edge((3, 0), (3, 1), "-|>"),
    edge((3, 1), (3, 3), "-|>"),
  ),
  [Empat langkah Branch by Abstraction untuk perhitungan ongkir. Setiap langkah adalah rilis biasa di _branch_ utama dan bisa dibatalkan sendiri.],
  label: <gbr-17-bba>,
)

Langkah pertama adalah keadaan awal: pemanggil memakai kode lama secara langsung. Langkah kedua membuat antarmuka `PenghitungOngkir`, lalu memindahkan semua pemanggil ke antarmuka itu. Perilaku belum berubah, dan setiap pemindahan bisa dirilis sendiri. Langkah ketiga menambah implementasi baru yang memanggil _service_ Pengiriman. Sebuah _feature flag_ menentukan implementasi mana yang dipakai, misalnya per kota. Langkah keempat menghapus implementasi lama beserta _flag_-nya.

Selama langkah ketiga, dua implementasi hidup berdampingan. Ada dua teknik yang berguna pada masa ini.

=== Parallel run

_Parallel run_ menjalankan implementasi lama dan baru untuk permintaan yang sama, membandingkan hasilnya, lalu tetap memakai hasil implementasi lama. Pengguna tidak terdampak. Tim mendapat data nyata tentang seberapa sering implementasi baru memberi hasil berbeda. GitHub membangun pustaka Scientist di atas ide yang sama. @kode-17-paralel menunjukkan versi sederhananya untuk ongkir.

#figure(
  ```python
  import asyncio
  import logging
  import random
  from dataclasses import dataclass, field
  from typing import Protocol

  log = logging.getLogger("ongkir.paralel")


  class PenghitungOngkir(Protocol):
      async def hitung(self, asal: str, tujuan: str, gram: int) -> int:
          ...


  @dataclass
  class OngkirParalel:
      """Jawab dengan hasil lama; bandingkan dengan yang baru."""

      lama: PenghitungOngkir
      baru: PenghitungOngkir
      porsi: float  # bagian permintaan yang dibandingkan, 0 sampai 1
      _tugas: set[asyncio.Task[None]] = field(default_factory=set)

      async def hitung(self, asal: str, tujuan: str, gram: int) -> int:
          lama = await self.lama.hitung(asal, tujuan, gram)
          if random.random() < self.porsi:
              banding = self._banding(lama, asal, tujuan, gram)
              t = asyncio.create_task(banding)
              self._tugas.add(t)  # jaga referensi sampai selesai
              t.add_done_callback(self._tugas.discard)
          return lama

      async def _banding(
          self, lama: int, asal: str, tujuan: str, gram: int
      ) -> None:
          try:
              baru = await asyncio.wait_for(
                  self.baru.hitung(asal, tujuan, gram), timeout=2.0
              )
          except Exception:
              log.warning("ongkir baru gagal", exc_info=True)
              return
          if baru != lama:
              log.info("ongkir beda: lama=%s baru=%s", lama, baru)
  ```,
  caption: [_Parallel run_ untuk perhitungan ongkir. Pengguna selalu menerima hasil lama; implementasi baru hanya dibandingkan.],
) <kode-17-paralel>

Ada tiga detail yang penting di kode itu. Implementasi baru berjalan di latar belakang, sehingga latensinya tidak menambah waktu tunggu pengguna. Ada _timeout_ 2 detik dan penanganan _error_, sehingga _service_ baru yang bermasalah tidak merusak apa pun. Porsi permintaan yang dibandingkan bisa diatur, karena menjalankan dua implementasi berarti menggandakan beban.

Dalam dua minggu pertama, perbandingan ini menemukan selisih di 3,1% permintaan. Penyebab terbesarnya pembulatan. Kode lama membulatkan berat ke atas per kilogram, sedangkan _service_ baru per 100 gram. Tim Pengiriman memutuskan mengikuti perilaku lama dulu. Perubahan aturan pembulatan menjadi keputusan bisnis terpisah. Selisih turun ke 0,02% sebelum _flag_ dinyalakan untuk pelanggan pertama.

=== Dark launch

_Dark launch_ mirip dengan _parallel run_, tetapi tujuannya lain. Tim menjalankan jalur baru di produksi dengan lalu lintas nyata, tetapi tidak menampilkan hasilnya ke pengguna. Yang diuji adalah perilaku di bawah beban nyata: latensi, pemakaian memori, dan jumlah koneksi ke basis data. Kebenaran hasil tidak selalu dibandingkan.

Kedua teknik ini punya jebakan yang sama, dan Lumbung belajar dari kejadian berikut.

#insiden(judul: [_Dark launch_ yang menggandakan panggilan ke mitra kurir])[
  Pada bulan kedua pemindahan, tim Pengiriman menjalankan _dark launch_ untuk fitur lacak paket. Setiap kali pelanggan membuka halaman lacak, _monolith_ menjawab seperti biasa, dan _service_ baru ikut dipanggil di latar belakang. _Service_ baru itu juga memanggil API mitra kurir untuk mengambil posisi paket.

  Mitra kurir membatasi 50 permintaan per detik untuk akun Lumbung. Pada malam hari, saat banyak pelanggan mengecek paket, jumlah panggilan ke mitra menjadi dua kali lipat dan melewati batas itu. Selama 25 menit mitra mengembalikan HTTP 429. Halaman lacak di _monolith_, jalur yang seharusnya tidak tersentuh, ikut gagal.

  Pelajarannya: _dark launch_ dan _parallel run_ menggandakan semua efek samping, termasuk panggilan ke sistem di luar kendali Anda. Sejak itu, jalur bayangan di Lumbung memakai _cache_ jawaban mitra dari jalur utama. Setiap rencana _dark launch_ juga wajib mencantumkan sistem eksternal yang ikut terpanggil.
]

#ai-corner(judul: [Mengganti model adalah migrasi])[
  Bagi Dimas, _AI engineer_ di Lumbung, situasi paling mirip Strangler Fig muncul setiap kali vendor merilis model baru. Memindahkan alias `lumbung-sedang` ke model lain terlihat seperti mengubah satu baris konfigurasi di model _gateway_ (#bab(18)). Dampaknya menyebar ke semua fitur: gaya jawaban berubah, format JSON sesekali rusak, latensi dan biaya bergeser.

  Lumbung memperlakukan pergantian model sebagai migrasi yang dijaga _fitness function_ gabungan. Sebelum alias dipindahkan, model baru harus lolos himpunan evaluasi jawaban (#bab(21)) dengan empat syarat sekaligus. Skor kualitas rata-rata tidak boleh lebih rendah dari model lama. Kepatuhan format JSON minimal 99,5%. Waktu token pertama p95 di bawah 1,5 detik. Biaya per jawaban tidak naik lebih dari 10%. Setelah lolos, model baru menjalani _parallel run_: ia ikut menjawab 5% pertanyaan di latar belakang, lalu jawabannya dinilai tanpa ditampilkan. Baru setelah itu lalu lintas dipindahkan bertahap.
]

== Utang teknis

Ward Cunningham memperkenalkan metafora utang teknis pada 1992, dalam laporan pengalamannya membangun sistem WyCash.#footnote[Ward Cunningham, "The WyCash Portfolio Management System", _OOPSLA '92 Experience Report_, 1992.] Menurutnya, merilis kode yang belum matang itu seperti berutang. Sedikit utang mempercepat pekerjaan, asalkan segera dibayar dengan memperbaiki kode itu. Bahayanya muncul saat utang tidak dibayar. Setiap menit yang dihabiskan untuk kode yang belum benar dihitung sebagai bunga.

Metafora ini berguna karena memisahkan dua angka yang sering tercampur. Pokok utang adalah biaya untuk memperbaikinya sekali. Bunga adalah biaya tambahan yang Anda bayar setiap kali menyentuh kode itu selama belum diperbaiki. Modul jelek yang tidak pernah diubah punya bunga hampir nol, sehingga boleh dibiarkan. Utang dengan bunga besar harus dibayar lebih dulu, walaupun pokoknya juga besar.

Kolom `payment_method` di #bab(1), yang dibaca diam-diam oleh tiga modul lain, adalah contoh utang berbunga tinggi. Setiap perubahan pembayaran butuh sekitar tiga hari tambahan untuk mencari pembaca tersembunyi. Dengan enam perubahan per tahun, bunganya 18 hari kerja per tahun. Pokoknya, yaitu memindahkan semua pembaca ke API modul Pembayaran, diperkirakan 8 hari. Dengan angka seperti ini, keputusan membayar utang tidak perlu diperdebatkan lama.

=== Kuadran utang teknis

Tidak semua utang lahir dengan cara yang sama. Martin Fowler memilahnya dengan dua pertanyaan: apakah utang itu diambil dengan sengaja, dan apakah diambil dengan bijak atau ceroboh.#footnote[Martin Fowler, "TechnicalDebtQuadrant", martinfowler.com, 2009.] @gbr-17-kuadran menunjukkan keempat kuadrannya beserta contoh di Lumbung.

#gambar(
  arsitektur(
    spacing: (5mm, 5mm),
    node((1, 0), text(weight: "semibold", size: 8.2pt)[Ceroboh]),
    node((2, 0), text(weight: "semibold", size: 8.2pt)[Bijak]),
    node((0, 1), align(right, text(weight: "semibold", size: 8.2pt)[Sengaja])),
    node((0, 2), align(right, text(weight: "semibold", size: 8.2pt)[Tidak\ sengaja])),
    bahaya((1, 1), ["Tak sempat mendesain"], ket: [aturan promo disalin ke tiga\ modul menjelang Panen Raya], width: 48mm),
    svc((2, 1), ["Rilis dulu, lunasi nanti"], ket: [tarif ongkir Sumatra ditulis di\ kode, dicatat dengan tenggat], width: 48mm),
    bahaya((1, 2), ["Lapisan itu apa?"], ket: [kueri SQL ditulis langsung\ di dalam _handler_ HTTP], width: 48mm),
    svc((2, 2), ["Sekarang kami tahu"], ket: [batas modul Promo dan Pesanan\ ternyata keliru setelah 2023], width: 48mm),
  ),
  [Kuadran utang teknis Martin Fowler dengan contoh di Lumbung. Kuadran kanan bisa menjadi pilihan yang sah; kuadran kiri hampir selalu tanda masalah proses atau pengetahuan.],
  label: <gbr-17-kuadran>,
)

Kuadran ini dipakai untuk memilih tindakan, bukan untuk menyalahkan orang. Utang yang bijak dan sengaja harus dicatat saat diambil, lengkap dengan rencana pelunasan. Utang yang ceroboh dan sengaja menandakan tekanan jadwal yang perlu dibicarakan dengan pemangku kepentingan. Utang yang bijak dan tidak sengaja tidak bisa dihindari, karena tim baru tahu desain yang tepat setelah membangun versi pertama. Utang yang ceroboh dan tidak sengaja adalah soal pengetahuan. Jawabannya review kode dan pendampingan, bukan register utang.

=== Mencatat dan menganggarkan

Utang yang tidak tercatat tidak akan dibayar. Lumbung menyimpan register utang teknis sebagai _issue_ berlabel `utang-teknis` di pelacak setiap tim. Setiap _issue_ wajib berisi lima hal:

1. Apa dan di mana: modul, berkas, atau keputusan yang bermasalah.
2. Bunga: perkiraan jam tambahan per bulan, atau insiden yang pernah ditimbulkannya.
3. Pokok: perkiraan hari kerja untuk memperbaikinya.
4. Pemicu: rencana yang akan menaikkan bunganya, misalnya fitur yang akan menyentuh bagian itu.
5. Pemilik: tim yang bertanggung jawab.

Setiap tim di Lumbung menyisihkan sekitar 20% kapasitas per _sprint_ untuk membayar utang. Isinya dipilih dari register berdasarkan rasio bunga terhadap pokok. Angka 20% bukan aturan alam. Yang penting, anggarannya tetap dan terlihat, sehingga pembayaran utang tidak perlu dinegosiasikan ulang setiap dua minggu. Tim yang harus meminta izin untuk setiap perbaikan biasanya lama-lama berhenti meminta.

== Strategi testing untuk arsitektur

Arsitektur yang bisa berubah butuh tes yang memberi keyakinan dengan cepat. Jika satu-satunya cara memastikan checkout masih berjalan adalah menjalankan 300 skenario _end-to-end_ selama dua jam, setiap perubahan arsitektur akan terasa berisiko. Tim lalu menghindari perubahan itu.

Mike Cohn memperkenalkan piramida tes dalam _Succeeding with Agile_.#footnote[Mike Cohn, _Succeeding with Agile: Software Development Using Scrum_, Addison-Wesley, 2009.] Bentuknya sederhana. Di dasar ada banyak tes unit yang cepat. Di tengah ada lebih sedikit tes integrasi. Di puncak ada sedikit tes _end-to-end_. @gbr-17-piramida menunjukkan versi Lumbung pada 2025, dengan satu lapisan tambahan di samping: tes arsitektur.

#gambar(
  arsitektur(
    spacing: (8mm, 1.6mm),
    bahaya((0, 0), [_End-to-end_], ket: [40 skenario · 25 menit], width: 30mm),
    ext((0, 1), [Integrasi dan kontrak], ket: [650 tes · 6 menit], width: 56mm),
    svc((0, 2), [Unit], ket: [5.200 tes · 90 detik], width: 82mm),
    llm((1, 1), [Tes arsitektur], ket: [34 aturan · 20 detik\ setiap _commit_], width: 32mm),
  ),
  [Piramida tes Lumbung pada 2025. Tes arsitektur memeriksa struktur, bukan perilaku, sehingga ditaruh terpisah dan dijalankan paling awal.],
  label: <gbr-17-piramida>,
)

Lapisan tengah paling banyak berubah saat Lumbung pindah ke _microservices_. Di _monolith_, tes integrasi cukup memanggil beberapa modul dalam satu proses. Setelah ada _service_ terpisah, godaan pertamanya adalah menulis tes _end-to-end_ yang menyalakan enam _service_ sekaligus. Tes seperti itu lambat dan sering gagal karena hal yang tidak berhubungan dengan perubahan. Penyebab kegagalannya juga sulit dicari.

=== Tes kontrak

Penggantinya adalah tes kontrak (#bab(11)). Alih-alih menguji dua _service_ bersama-sama, setiap sisi menguji dirinya sendiri terhadap kontrak yang disepakati. Dalam pola _consumer-driven contract_, pemakai _service_ menuliskan apa yang ia butuhkan, lalu tes itu berjalan di _pipeline_ penyedia.

Checkout memakai _endpoint_ `/ongkir`. Tim Pesanan, pemilik checkout, menulis kontrak bahwa mereka butuh _field_ `biaya` berupa bilangan bulat dan `estimasi_hari` berupa angka. Kontrak itu berjalan di CI tim Pengiriman. Jika tim Pengiriman mengganti nama `biaya`, CI mereka gagal sebelum perubahan itu sampai ke checkout.

=== Tes arsitektur

Tes arsitektur memeriksa struktur, bukan perilaku. Contohnya tes batas impor di #bab(1) dan pemeriksa migrasi di @kode-17-migrasi. Pustaka seperti import-linter membantu menulis aturan impor tanpa harus menulis kode AST sendiri. Tes jenis ini murah dan berjalan dalam hitungan detik. Tes ini menangkap kesalahan yang tidak pernah ditangkap tes perilaku: kode yang benar, tetapi berada di tempat yang salah.

Di Lumbung, setiap _pull request_ menjalankan tes arsitektur, tes unit, dan tes kontrak. Totalnya di bawah 10 menit. Skenario _end-to-end_ hanya dijalankan sebelum rilis ke produksi dan setiap malam. Pembagian ini membuat engineer mendapat umpan balik cepat untuk hampir semua kesalahan, dan hanya menunggu lama untuk sedikit hal yang memang butuh seluruh sistem.

== Kapan menulis ulang

Kegagalan Pesanan v2 bukan kasus langka. Pada 2000, Joel Spolsky menyebut keputusan menulis ulang kode dari nol sebagai kesalahan strategis terburuk yang bisa dibuat perusahaan perangkat lunak.#footnote[Joel Spolsky, "Things You Should Never Do, Part I", _Joel on Software_, April 2000.] Contohnya Netscape, yang hampir tiga tahun tidak merilis versi besar karena sibuk menulis ulang _browser_-nya.

Ada tiga alasan penulisan ulang besar sering gagal:

- Kode lama menyimpan pengetahuan yang tidak tertulis di tempat lain. Kondisi `if` yang tampak aneh sering merupakan perbaikan _bug_ dari tiga tahun lalu. Penulisan ulang membuang pengetahuan itu, lalu menemukannya kembali satu per satu lewat insiden.
- Sasarannya bergerak. Bisnis tidak berhenti menunggu versi baru, sehingga sistem baru terus mengejar sistem lama.
- Nilainya baru muncul di akhir. Selama berbulan-bulan tidak ada hasil nyata yang bisa diukur, sehingga proyek sulit diarahkan ulang atau dihentikan lebih awal.

Fred Brooks menambahkan peringatan lain, yang ia sebut _second-system effect_.#footnote[Frederick P. Brooks Jr., _The Mythical Man-Month_, Addison-Wesley, 1975.] Sistem kedua yang dirancang sebuah tim cenderung kelebihan fitur. Semua ide yang dulu ditunda kini dimasukkan sekaligus.

Menulis ulang tetap layak dalam beberapa kondisi. Bagian yang ditulis ulang cukup kecil untuk selesai dan dirilis dalam beberapa minggu. Platform di bawahnya sudah mati, misalnya _framework_ yang tidak lagi mendapat tambalan keamanan. Atau perilaku lama memang tidak diinginkan lagi, sehingga tidak ada pengetahuan berharga yang hilang.

Pendapat saya: jangan memilih antara menulis ulang semuanya dan tidak menulis ulang sama sekali. Pilih bagian sekecil mungkin, tulis ulang bagian itu di balik fasad atau abstraksi, lalu pindahkan lalu lintas sedikit demi sedikit. Pemindahan Pengiriman sebenarnya juga penulisan ulang. Bedanya, pekerjaan itu dipotong menjadi sekitar dua puluh langkah yang masing-masing bisa dibatalkan.

#tradeoff(judul: [Bertahap itu lebih mahal di atas kertas])[
  Selama pemindahan bertahap, tim memelihara dua implementasi, fasad, penyalinan data, dan _feature flag_. Lumbung menghitung bahwa pemindahan Pengiriman memakan sekitar 30% lebih banyak hari kerja daripada rencana tulis ulang sekaligus yang diusulkan di awal. Imbalannya, setiap minggu ada hasil nyata di produksi. Risiko terbesar dalam penulisan ulang, yaitu hari peluncuran yang gagal, tidak pernah ada. Bagi Lumbung, 30% itu harga asuransi yang masuk akal.
]

#daftar-periksa(
  [Apakah perubahan ini bisa dipecah menjadi langkah yang masing-masing bisa dirilis dan dibatalkan sendiri?],
  [Keputusan arsitektur mana yang dijaga _fitness function_ otomatis, dan mana yang hanya dijaga dokumen?],
  [Di mana titik untuk membelokkan lalu lintas ke implementasi baru: fasad, abstraksi, atau _feature flag_?],
  [Selama dua implementasi hidup bersama, siapa satu-satunya penulis untuk setiap tabel?],
  [Apakah _parallel run_ atau _dark launch_ ikut menggandakan panggilan ke sistem eksternal?],
  [Kapan tanggal penghapusan kode lama, dan siapa yang bertanggung jawab atasnya?],
  [Apakah utang teknis yang diambil dicatat lengkap dengan bunga, pokok, dan pemiliknya?],
  [Apakah setiap panggilan penting antar-_service_ punya tes kontrak?],
)

#latihan(
  [Pilih satu keputusan arsitektur di tim Anda yang pernah dilanggar. Tulis _fitness function_ untuknya, lalu tentukan apakah ia atomik atau gabungan, dan dipicu atau berkelanjutan.],
  [Gambar rencana Strangler Fig untuk satu fitur di sistem lama yang Anda kenal. Di mana fasadnya? Fitur mana yang dipindahkan pertama, dan mengapa fitur itu?],
  [Ubah @kode-17-paralel agar mencatat selisih sebagai metrik, bukan hanya log. Label apa yang Anda pakai, dan bagaimana menjaga kardinalitasnya tetap rendah?],
  [Ambil tiga utang teknis di sistem Anda. Perkirakan bunga per bulan dan pokoknya, lalu urutkan berdasarkan rasio keduanya. Apakah urutannya sama dengan yang Anda rasakan sebelumnya?],
  [Tulis ADR singkat yang membandingkan "menulis ulang modul X sekaligus" dengan "memindahkannya bertahap". Sertakan syarat yang membuat keputusan itu perlu ditinjau ulang.],
)

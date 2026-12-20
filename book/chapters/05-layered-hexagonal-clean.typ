#import "../template.typ": *
#import "../components.typ": *
#import "../diagrams.typ": *

// Helper lokal untuk gambar di bab ini.
#let judul-kolom(pos, isi, warna-teks: warna.tinta) = node(pos, text(size: 8pt, weight: "bold", fill: warna-teks, isi))
#let cincin-clean(lebar, tinggi, garis, isi) = place(center + horizon, ellipse(width: lebar, height: tinggi, fill: isi, stroke: 0.8pt + garis))
#let label-cincin(dy, garis, judul, contoh) = place(top + center, dy: dy, align(center)[#text(weight: "bold", fill: garis)[#judul]\ #text(fill: warna.abu, size: 7pt)[#contoh]])
#let garis-panah(dx, dy) = place(top + left, dx: dx, dy: dy + 1.4mm, line(length: 37mm, stroke: 0.9pt + warna.tinta))
#let kepala-kanan(dx, dy) = place(top + left, dx: dx, dy: dy, polygon(fill: warna.tinta, (0mm, 0mm), (2.8mm, 1.4mm), (0mm, 2.8mm)))
#let kepala-kiri(dx, dy) = place(top + left, dx: dx, dy: dy, polygon(fill: warna.tinta, (2.8mm, 0mm), (0mm, 1.4mm), (2.8mm, 2.8mm)))

= Layered, Hexagonal, dan Clean Architecture <bab-05>

Pada akhir 2022, seluruh alur checkout Lumbung tinggal di satu fungsi _endpoint_ FastAPI sepanjang 180 baris. Fungsi itu membaca harga dari basis data, menghitung total, mengecek minimal belanja, menyimpan pesanan, lalu memanggil API penyedia pembayaran. Semuanya ada di satu tempat. Untuk tim yang masih kecil, cara ini sempat terasa praktis.

Masalah pertama muncul saat tim ingin menerima pesanan borongan dari restoran lewat berkas CSV. Logika checkout tidak bisa dipakai ulang, karena fungsinya menerima objek permintaan HTTP dan melempar `HTTPException`. Seorang engineer akhirnya menyalin 120 baris ke skrip impor. Dua bulan kemudian aturan minimal belanja berubah, dan hanya satu salinan yang ikut diubah.

Masalah kedua ada di tes. Untuk mengetes aturan minimal belanja, tes harus menyalakan PostgreSQL dan memanggil _sandbox_ milik penyedia pembayaran. Satu putaran tes butuh 25 menit. Saat _sandbox_ itu gangguan, tes gagal walaupun kodenya benar, dan tim mulai terbiasa menekan tombol "jalankan ulang".

Kedua masalah ini berakar sama: aturan bisnis bercampur dengan teknologi yang dipakai untuk menjalankannya. Bab ini membahas tiga gaya yang memisahkan keduanya dengan cara berbeda. Setelah membaca bab ini, Anda akan bisa menyusun aplikasi dalam lapisan dan tahu kapan susunan itu cukup. Anda juga akan bisa menerapkan Hexagonal Architecture di Python, membedakannya dari Clean Architecture, dan menilai kapan keduanya justru berlebihan.

== Layered architecture sebagai titik awal

Layered Architecture adalah gaya yang paling sering dipakai, kadang tanpa disadari. Kode dibagi menjadi lapisan mendatar. Setiap lapisan memegang satu jenis tanggung jawab teknis. Mark Richards dan Neal Ford menggambarkan empat lapisan yang paling umum: presentasi, bisnis, persistensi, dan basis data.#footnote[Mark Richards dan Neal Ford, _Fundamentals of Software Architecture_, O'Reilly, 2020.]

@gbr-05-lapisan menunjukkan susunan itu di Lumbung. Lapisan presentasi menerima permintaan HTTP dan memeriksa bentuk datanya. Lapisan bisnis menjalankan aturan, misalnya minimal belanja dan ongkos kirim. Lapisan persistensi menerjemahkan objek menjadi baris tabel. Lapisan basis data adalah PostgreSQL itu sendiri.

#gambar(
  arsitektur(
    spacing: (8mm, 5mm),
    kotak((0, 0), [Lapisan presentasi], ket: [_router_ FastAPI, skema Pydantic], width: 50mm),
    kotak((0, 1), [Lapisan bisnis], ket: [aturan pesanan, ongkir, promo], width: 50mm),
    kotak((0, 2), [Layanan bersama], ket: [lapisan terbuka: audit, format tanggal], width: 50mm, stroke: (paint: rgb("#98a2b3"), dash: "dashed", thickness: 0.8pt)),
    kotak((0, 3), [Lapisan persistensi], ket: [repositori, kueri SQL], width: 50mm),
    store((0, 4), [Basis data], ket: [PostgreSQL]),
    edge((0, 0), (0, 1), "-|>"),
    edge((0, 1), (0, 2), "-|>"),
    edge((0, 2), (0, 3), "-|>"),
    edge((0, 3), (0, 4), "-|>"),
    edge((0, 1), (0.62, 1), (0.62, 3), (0, 3), "-|>"),
    node((1, 0.5), align(left, text(fill: warna.abu)[Lapisan tertutup: permintaan\ turun satu lapis demi satu lapis])),
    node((1, 2), align(left, text(fill: warna.abu)[Lapisan terbuka\ boleh dilompati])),
  ),
  [Layered architecture di Lumbung. Panah menunjukkan arah panggilan dan arah dependensi, keduanya menuju basis data.],
  label: <gbr-05-lapisan>,
)

Aturan utamanya sederhana: setiap lapisan hanya boleh memanggil lapisan tepat di bawahnya. Lapisan seperti ini disebut lapisan tertutup (_closed layer_). Permintaan dari presentasi harus lewat lapisan bisnis sebelum sampai ke persistensi, walaupun lapisan bisnis tidak mengerjakan apa pun. Richards dan Ford menyebut manfaatnya _layers of isolation_. Perubahan di satu lapisan tidak merembet ke lapisan lain, selama antarmukanya tetap.

Ada juga lapisan yang boleh dilompati, disebut lapisan terbuka (_open layer_). Di Lumbung, lapisan layanan bersama berisi fungsi audit dan format tanggal. Lapisan bisnis boleh memakainya, tetapi juga boleh langsung ke persistensi. Lapisan terbuka berguna asal ditandai dengan jelas. Tanpa tanda, setiap engineer memutuskan sendiri lapisan mana yang boleh dilompati, dan susunan lapisan pelan-pelan kehilangan arti.

=== Anti-pola architecture sinkhole

Lapisan tertutup punya harga. Ambil contoh halaman "daftar kota tujuan kirim". _Router_ memanggil fungsi di lapisan bisnis, fungsi itu memanggil repositori, dan repositori menjalankan satu `SELECT`. Lapisan bisnis tidak menambah apa pun. Ia hanya meneruskan. Pola ini disebut _architecture sinkhole_: permintaan lewat begitu saja seperti air ke lubang pembuangan.

Satu atau dua jalur seperti ini wajar. Yang perlu diperhatikan adalah proporsinya. Mark Richards menyarankan aturan 80-20.#footnote[Mark Richards, _Software Architecture Patterns_, O'Reilly, 2015.] Jika sekitar 20% permintaan hanya lewat, susunan lapisan masih sehat. Jika 80% permintaan hanya lewat, aplikasi Anda sebagian besar CRUD. Lapisan tertutup di aplikasi seperti itu lebih banyak menambah berkas daripada menambah nilai.

=== Kapan layered sudah cukup

Untuk aplikasi dengan aturan bisnis yang tipis, layered architecture adalah pilihan yang baik. Hampir semua engineer mengenalnya. _Framework_ seperti FastAPI dan Django sudah mengarahkan kode ke susunan ini. Engineer baru bisa langsung produktif tanpa belajar istilah baru.

Kelemahannya baru terasa saat aplikasi tumbuh. Pertama, lapisan dibagi menurut jenis teknis, bukan menurut fitur bisnis. Fitur seperti "pesanan borongan" menyentuh semua lapisan sekaligus, sehingga mudah bertabrakan dengan Hukum Conway yang dibahas di #bab(1). Kedua, dan ini lebih penting, arah dependensinya menuju basis data.

Ada jalan tengah yang sering terlupa. Kode bisa dibagi menurut fitur bisnis dulu, lalu memakai lapisan di dalam setiap fitur. Folder `pesanan/`, `katalog/`, dan `promo/` masing-masing punya `router.py`, `layanan.py`, dan `repositori.py` sendiri. Susunan ini sering disebut _package by feature_. Perubahan satu fitur tetap berada di satu folder, dan tim yang berbeda jarang menyentuh berkas yang sama. #bab(6) membahas cara menentukan batas fitur-fitur itu.

== Masalahnya ada di arah panah

Di layered architecture, lapisan bisnis mengimpor lapisan persistensi, dan lapisan persistensi mengimpor SQLAlchemy. Jadi aturan minimal belanja, secara tidak langsung, bergantung pada SQLAlchemy dan PostgreSQL. Untuk menjalankan aturan itu di tes, Anda butuh basis data.

@kode-05-kusut menunjukkan bentuk paling ekstrem dari masalah ini. Ini versi checkout Lumbung pada 2022 setelah dipangkas. Lapisan-lapisannya bahkan sudah melebur menjadi satu fungsi.

#figure(
  ```python
  @app.post("/pesanan", status_code=201)
  async def buat_pesanan(body: PesananBody, sesi: Sesi) -> dict[str, str]:
      jumlah = {i.produk_id: i.jumlah for i in body.item}
      kueri = select(ProdukRow).where(ProdukRow.id.in_(jumlah))
      produk = (await sesi.scalars(kueri)).all()
      total = sum(p.harga * jumlah[p.id] for p in produk)
      if total < 10_000:  # minimal belanja
          raise HTTPException(422, "Minimal belanja Rp10.000")
      baris = PesananRow(id_pembeli=body.id_pembeli, total=total)
      sesi.add(baris)
      await sesi.flush()
      r = await klien_bayar.post("/v1/tagihan", json={"jumlah": total})
      if r.status_code != 201:
          raise HTTPException(502, "Penyedia pembayaran gagal")
      baris.id_tagihan = r.json()["id_tagihan"]
      await sesi.commit()
      return {"id": str(baris.id), "url": r.json()["url_pembayaran"]}
  ```,
  caption: [Checkout Lumbung pada 2022, setelah dipangkas. HTTP, aturan bisnis, SQL, dan panggilan ke penyedia pembayaran bercampur di satu fungsi.],
) <kode-05-kusut>

Fungsi ini mengurus empat hal: menerjemahkan HTTP, menjalankan aturan bisnis, menyimpan ke basis data, dan memanggil sistem luar. Aturan bisnisnya hanya dua baris, yaitu menghitung total dan mengecek minimal belanja. Dua baris itu tidak bisa dites tanpa tiga urusan lainnya.

Jalan keluarnya adalah membalik arah dependensi. #bab(3) membahas prinsip ini sebagai _Dependency Inversion Principle_. Logika bisnis tidak lagi mengimpor kode basis data. Logika bisnis justru mendefinisikan antarmuka yang ia butuhkan, misalnya "sesuatu yang bisa menyimpan dan mengambil pesanan". Kode basis data lalu memenuhi antarmuka itu. @gbr-05-arah menunjukkan perbedaannya.

#gambar(
  arsitektur(
    spacing: (14mm, 9mm),
    judul-kolom((0, -0.75), [Layered biasa]),
    judul-kolom((2, -0.75), [Setelah dependensi dibalik], warna-teks: rgb("#16806f")),
    svc((0, 0), [Logika bisnis], ket: [BuatPesanan]),
    svc((0, 1), [Repositori SQL]),
    store((0, 2), [PostgreSQL], ket: [lewat SQLAlchemy]),
    edge((0, 0), (0, 1), "-|>", [mengimpor], label-side: right),
    edge((0, 1), (0, 2), "-|>", [mengimpor], label-side: right),
    svc((2, 0), [Logika bisnis + _port_], ket: [BuatPesanan,\ RepositoriPesanan]),
    svc((2, 1), [_Adapter_ SQL], ket: [RepositoriPesananSql]),
    store((2, 2), [PostgreSQL], ket: [lewat SQLAlchemy]),
    edge((2, 1), (2, 0), "-|>", [memenuhi _port_], label-side: left),
    edge((2, 1), (2, 2), "-|>", [mengimpor], label-side: left),
  ),
  [Arah dependensi sebelum dan sesudah dibalik. Di kanan, logika bisnis tidak mengimpor apa pun yang berhubungan dengan basis data.],
  label: <gbr-05-arah>,
)

Perhatikan panah di sisi kanan. _Adapter_ SQL masih mengimpor SQLAlchemy, dan itu wajar. Yang berubah adalah hubungan antara logika bisnis dan _adapter_. Sekarang _adapter_ yang bergantung pada logika bisnis, bukan sebaliknya. Logika bisnis berada di pusat dan tidak mengenal teknologi apa pun. Hexagonal dan Clean Architecture sama-sama dibangun dari ide ini.

== Hexagonal Architecture: port dan adapter

Alistair Cockburn menulis tentang Hexagonal Architecture pada 2005. Nama lainnya adalah _Ports and Adapters_.#footnote[Alistair Cockburn, "Hexagonal Architecture", alistair.cockburn.us, 2005.] Tujuannya kira-kira begini: aplikasi harus bisa digerakkan sama baiknya oleh pengguna, program lain, tes otomatis, atau skrip _batch_. Aplikasi juga harus bisa dikembangkan dan dites tanpa perangkat dan basis data yang nanti dipakai saat berjalan.

Bentuk segi enam tidak punya arti khusus. Cockburn memilihnya supaya ada cukup sisi untuk menggambar beberapa _port_, dan supaya orang berhenti menggambar aplikasi sebagai tumpukan atas-bawah. Di gaya ini tidak ada "atas" dan "bawah". Yang ada hanya "di dalam" dan "di luar".

#definisi([_Port_ dan _adapter_])[
  _Port_ adalah antarmuka yang didefinisikan aplikasi dalam bahasanya sendiri, misalnya `RepositoriPesanan` atau `GerbangPembayaran`. _Adapter_ adalah kode yang menghubungkan _port_ dengan teknologi tertentu, misalnya PostgreSQL, API penyedia pembayaran, atau FastAPI. Satu _port_ bisa punya banyak _adapter_.
]

Cockburn membedakan dua sisi. Sisi penggerak (_driving side_) berisi pihak yang memulai interaksi: pengguna lewat HTTP, skrip impor CSV, atau tes. Sisi yang digerakkan (_driven side_) berisi pihak yang dipanggil aplikasi: basis data, penyedia pembayaran, dan modul Katalog. @gbr-05-heksagon menunjukkan modul Pesanan Lumbung dalam bentuk ini.

#gambar(
  arsitektur(
    spacing: (10mm, 6mm),
    judul-kolom((0, -0.8), [Sisi penggerak (_driving_)], warna-teks: rgb("#2f6db3")),
    judul-kolom((3, -0.8), [Sisi yang digerakkan (_driven_)], warna-teks: rgb("#b8661a")),
    svc((0, 0), [_Router_ FastAPI], ket: [checkout web & mobile]),
    svc((0, 1), [Perintah CLI], ket: [impor pesanan borongan]),
    kotak((0, 2), [Tes otomatis], ket: [memakai _adapter_ palsu]),
    node((1.5, 1), align(center)[#text(weight: "bold", size: 9pt)[Inti aplikasi]\ #text(fill: warna.abu)[domain Pesanan\ _use case_ BuatPesanan]], shape: "hexagon", fill: rgb("#e8f1fb"), stroke: 1pt + rgb("#2f6db3"), width: 36mm, height: 28mm),
    svc((3, 0), [_Adapter_ SQL], ket: [_port_ RepositoriPesanan]),
    svc((3, 1), [_Adapter_ HTTP], ket: [_port_ GerbangPembayaran]),
    svc((3, 2), [_Adapter_ Katalog], ket: [_port_ KatalogHarga]),
    edge((0, 0), (1.5, 1), "-|>"),
    edge((0, 1), (1.5, 1), "-|>"),
    edge((0, 2), (1.5, 1), "-|>"),
    edge((1.5, 1), (3, 0), "-|>"),
    edge((1.5, 1), (3, 1), "-|>"),
    edge((1.5, 1), (3, 2), "-|>"),
  ),
  [Modul Pesanan sebagai segi enam. Panah menunjukkan siapa memanggil siapa. Kode di dalam segi enam tidak mengimpor satu pun _adapter_.],
  label: <gbr-05-heksagon>,
)

Perbedaan kedua sisi ada di siapa yang memegang kendali. Di sisi penggerak, _adapter_ memanggil aplikasi. _Router_ FastAPI menerima permintaan, menerjemahkannya, lalu memanggil _use case_ `BuatPesanan`. Di sisi yang digerakkan, aplikasi memanggil _adapter_ lewat _port_. `BuatPesanan` memanggil `buat_tagihan()` tanpa tahu bahwa di baliknya ada permintaan HTTP.

=== Inti aplikasi dan port

Kita mulai dari dalam. @kode-05-domain berisi objek domain `Pesanan` beserta dua objek kecil yang menyertainya. Semuanya Python biasa, tanpa impor SQLAlchemy, FastAPI, atau httpx.

#figure(
  ```python
  from dataclasses import dataclass, field
  from uuid import UUID, uuid4


  @dataclass
  class ItemPesanan:
      produk_id: str
      jumlah: int
      harga_satuan: int  # rupiah, dari Katalog saat pesanan dibuat


  @dataclass
  class Pesanan:
      id_pembeli: str
      item: list[ItemPesanan]
      id: UUID = field(default_factory=uuid4)
      status: str = "MENUNGGU_TAGIHAN"
      id_tagihan: str | None = None

      @property
      def total(self) -> int:
          return sum(i.jumlah * i.harga_satuan for i in self.item)


  @dataclass(frozen=True)
  class Tagihan:
      id: str
      url_bayar: str
  ```,
  caption: [Objek domain modul Pesanan. Uang disimpan sebagai bilangan bulat rupiah.],
) <kode-05-domain>

Objek-objek ini sengaja dibuat sederhana. #bab(6) membahas cara memberi objek domain aturan yang lebih kaya, misalnya status yang hanya boleh berubah ke arah tertentu. Untuk bab ini, yang penting adalah letaknya: di pusat, tanpa dependensi ke luar.

_Port_ ditulis di sebelahnya, seperti di @kode-05-port. Ketiganya mewakili tiga hal yang dibutuhkan `BuatPesanan` dari luar: tempat menyimpan pesanan, cara menagih, dan sumber harga.

#figure(
  ```python
  from typing import Protocol


  class PembayaranTidakTersedia(Exception):
      """Penyedia pembayaran tidak bisa dipakai untuk sementara."""


  class RepositoriPesanan(Protocol):
      async def simpan(self, pesanan: Pesanan) -> None: ...
      async def ambil(self, id_pesanan: UUID) -> Pesanan | None: ...


  class GerbangPembayaran(Protocol):
      async def buat_tagihan(self, pesanan: Pesanan) -> Tagihan: ...


  class KatalogHarga(Protocol):
      async def harga_saat_ini(
          self, ids: list[str]
      ) -> dict[str, int]: ...
  ```,
  caption: [Tiga _port_ modul Pesanan dan satu kesalahan milik aplikasi. Tidak ada impor pustaka teknologi.],
) <kode-05-port>

`typing.Protocol` cocok untuk _port_ karena memakai _structural typing_. Sebuah kelas memenuhi `RepositoriPesanan` cukup dengan punya metode yang bentuknya sama, tanpa mewarisi apa pun. Pemeriksa tipe seperti mypy yang mengecek kecocokannya.

Perhatikan bahwa modul ini mendefinisikan kesalahannya sendiri, yaitu `PembayaranTidakTersedia`. _Port_ berbicara dalam bahasa aplikasi. Aplikasi tidak perlu tahu apa itu `httpx.ConnectTimeout`. Ia cukup tahu bahwa pembayaran sedang tidak bisa dipakai.

@kode-05-usecase berisi _use case_-nya. Isinya adalah alur bisnis yang tadinya terselip di antara kode HTTP dan SQL.

#figure(
  ```python
  MINIMAL_BELANJA = 10_000  # rupiah


  @dataclass(frozen=True)
  class PerintahBuatPesanan:
      id_pembeli: str
      item: dict[str, int]  # produk_id -> jumlah


  class PesananDitolak(Exception):
      """Melanggar aturan bisnis; pesannya aman ditampilkan ke pembeli."""


  @dataclass
  class BuatPesanan:
      repo: RepositoriPesanan
      katalog: KatalogHarga
      pembayaran: GerbangPembayaran

      async def jalankan(
          self, perintah: PerintahBuatPesanan
      ) -> tuple[Pesanan, Tagihan]:
          harga = await self.katalog.harga_saat_ini(list(perintah.item))
          if hilang := set(perintah.item) - set(harga):
              raise PesananDitolak(f"Produk tidak ada: {sorted(hilang)}")
          isi = perintah.item.items()
          item = [ItemPesanan(p, n, harga[p]) for p, n in isi]
          pesanan = Pesanan(id_pembeli=perintah.id_pembeli, item=item)
          if pesanan.total < MINIMAL_BELANJA:
              raise PesananDitolak("Total belanja di bawah Rp10.000")
          await self.repo.simpan(pesanan)  # tercatat dulu
          tagihan = await self.pembayaran.buat_tagihan(pesanan)
          pesanan.id_tagihan = tagihan.id
          pesanan.status = "MENUNGGU_PEMBAYARAN"
          await self.repo.simpan(pesanan)
          return pesanan, tagihan
  ```,
  caption: [_Use case_ `BuatPesanan`. Kelas ini hanya mengenal _port_, bukan _adapter_.],
) <kode-05-usecase>

Urutan simpan, tagih, lalu simpan lagi disengaja. Jika penyedia pembayaran gangguan, pesanan sudah tercatat dengan status `MENUNGGU_TAGIHAN` dan bisa ditagih ulang nanti. Menjaga konsistensi antara dua sistem seperti ini adalah topik besar yang dibahas di #bab(12).

Berapa banyak _port_ yang perlu dibuat? Aturan yang saya pakai: satu _port_ untuk setiap lawan bicara di luar aplikasi, dinamai menurut kebutuhan aplikasi. Karena modul Pesanan berbicara dengan tiga pihak, ada tiga _port_. Jangan membuat _port_ untuk hal yang tidak pernah diganti dan tidak menyulitkan tes, misalnya fungsi format tanggal. _Port_ tanpa alasan hanya menambah satu lompatan saat orang membaca kode.

=== Adapter di sisi yang digerakkan

_Adapter_ pertama memenuhi `RepositoriPesanan` dengan PostgreSQL. Tugasnya menerjemahkan dua arah: dari objek domain ke baris tabel, dan sebaliknya. @kode-05-sql menunjukkannya. Supaya contoh tetap pendek, item pesanan disimpan sebagai kolom JSONB.

#figure(
  ```python
  from dataclasses import asdict
  from typing import Any

  from sqlalchemy import String
  from sqlalchemy.dialects.postgresql import JSONB
  from sqlalchemy.ext.asyncio import AsyncSession
  from sqlalchemy.orm import Mapped, mapped_column


  class PesananRow(Base):  # Base: DeclarativeBase milik modul Pesanan
      __tablename__ = "pesanan"
      id: Mapped[UUID] = mapped_column(primary_key=True)
      id_pembeli: Mapped[str] = mapped_column(String(36), index=True)
      status: Mapped[str] = mapped_column(String(32))
      id_tagihan: Mapped[str | None] = mapped_column(String(64))
      item: Mapped[list[dict[str, Any]]] = mapped_column(JSONB)


  class RepositoriPesananSql:
      def __init__(self, sesi: AsyncSession) -> None:
          self._sesi = sesi

      async def simpan(self, p: Pesanan) -> None:
          baris = PesananRow(
              id=p.id, id_pembeli=p.id_pembeli, status=p.status,
              id_tagihan=p.id_tagihan, item=[asdict(i) for i in p.item],
          )
          await self._sesi.merge(baris)
          await self._sesi.commit()  # satu simpan() = satu transaksi

      async def ambil(self, id_pesanan: UUID) -> Pesanan | None:
          ...  # sesi.get(PesananRow, id), lalu ubah kembali ke Pesanan
  ```,
  caption: [_Adapter_ SQLAlchemy untuk _port_ `RepositoriPesanan`. Model tabel `PesananRow` terpisah dari objek domain `Pesanan`.],
) <kode-05-sql>

Model tabel dan objek domain sengaja dipisah. Ini terasa seperti kerja dua kali, dan memang begitu. Imbalannya, skema tabel bisa berubah tanpa menyentuh aturan bisnis, dan aturan bisnis bisa berubah tanpa migrasi. Setiap pemanggilan `simpan()` juga menjadi satu transaksi. Aturan "satu transaksi untuk satu kelompok objek" ini dibahas lebih jauh di #bab(6).

_Adapter_ kedua memenuhi `GerbangPembayaran` dengan memanggil API penyedia pembayaran. @kode-05-bayar menunjukkan bagian terpenting dari _adapter_ ini, yaitu menerjemahkan kesalahan.

#figure(
  ```python
  import httpx


  class GerbangPembayaranHttp:
      def __init__(self, klien: httpx.AsyncClient) -> None:
          self._klien = klien  # base_url, kunci API, timeout sudah diatur

      async def buat_tagihan(self, pesanan: Pesanan) -> Tagihan:
          try:
              r = await self._klien.post(
                  "/v1/tagihan",
                  json={"referensi": str(pesanan.id),
                        "jumlah": pesanan.total},
                  headers={"Idempotency-Key": f"tagihan-{pesanan.id}"},
              )
              r.raise_for_status()
          except (httpx.TimeoutException, httpx.ConnectError) as e:
              raise PembayaranTidakTersedia("tidak merespons") from e
          except httpx.HTTPStatusError as e:
              kode = e.response.status_code
              if kode >= 500:
                  raise PembayaranTidakTersedia(f"penyedia {kode}") from e
              raise  # 4xx: permintaan kita yang salah; biarkan jadi bug
          data = r.json()
          return Tagihan(data["id_tagihan"], data["url_pembayaran"])
  ```,
  caption: [_Adapter_ HTTP untuk _port_ `GerbangPembayaran`. Nama kolom dan kesalahan milik penyedia diterjemahkan ke bahasa aplikasi.],
) <kode-05-bayar>

Ada dua keputusan di sini. Kesalahan jaringan dan status 5xx menjadi `PembayaranTidakTersedia`, karena aplikasi bisa menanganinya, misalnya dengan meminta pelanggan mencoba lagi. Status 4xx dibiarkan lewat, karena artinya permintaan kita sendiri yang salah. Kesalahan seperti itu harus muncul sebagai _bug_ di log, bukan disamarkan menjadi "pembayaran sedang gangguan". Kunci idempotensi di _header_ mencegah tagihan ganda saat permintaan dicoba ulang. #bab(10) membahas mekanismenya.

=== Adapter penggerak dan perakitan

Di sisi penggerak, _router_ FastAPI menerjemahkan HTTP menjadi perintah aplikasi. Hasil dan kesalahannya lalu diterjemahkan kembali menjadi respons HTTP. Semua kode yang tahu tentang kode status ada di sini, seperti terlihat di @kode-05-router.

#figure(
  ```python
  # --- wiring.py: satu-satunya tempat yang memilih adapter ---
  def rakit_buat_pesanan(
      sesi: Annotated[AsyncSession, Depends(sesi_per_permintaan)],
      klien: Annotated[httpx.AsyncClient, Depends(klien_pembayaran)],
  ) -> BuatPesanan:
      return BuatPesanan(
          repo=RepositoriPesananSql(sesi),
          katalog=KatalogHargaLokal(),
          pembayaran=GerbangPembayaranHttp(klien),
      )


  # --- adapter/masuk/http.py (PesananBody: model Pydantic biasa) ---
  @router.post("/pesanan", status_code=201)
  async def buat_pesanan(
      body: PesananBody,
      pembeli: Annotated[str, Depends(pembeli_saat_ini)],
      use_case: Annotated[BuatPesanan, Depends(rakit_buat_pesanan)],
  ) -> dict[str, str]:
      isi = {i.produk_id: i.jumlah for i in body.item}
      try:
          perintah = PerintahBuatPesanan(pembeli, isi)
          p, t = await use_case.jalankan(perintah)
      except PesananDitolak as e:
          raise HTTPException(422, str(e)) from None
      except PembayaranTidakTersedia:
          raise HTTPException(503, "Pembayaran sedang gangguan") from None
      return {"id": str(p.id), "url_bayar": t.url_bayar}
  ```,
  caption: [_Adapter_ penggerak berupa _router_ FastAPI, ditambah fungsi yang merakit _adapter_ ke _port_.],
) <kode-05-router>

Fungsi `rakit_buat_pesanan` adalah satu-satunya tempat yang tahu _adapter_ mana dipasang ke _port_ mana. Tempat seperti ini sering disebut _composition root_. Mengganti _adapter_, misalnya untuk penyedia pembayaran kedua, cukup dilakukan di fungsi ini. Perhatikan juga bahwa `id_pembeli` kini diambil dari identitas pengguna yang sedang masuk, bukan dari isi permintaan seperti di @kode-05-kusut.

Sesi basis data datang dari dependensi FastAPI, tetapi _commit_ terjadi di dalam `simpan()`. Cara ini cukup untuk `BuatPesanan`, karena setiap langkahnya hanya mengubah satu pesanan. Ada _use case_ lain yang perlu mengubah beberapa objek secara atomik, misalnya memecah satu pesanan menjadi dua pengiriman.

Untuk kasus seperti itu, transaksi sebaiknya dikendalikan _use case_ lewat _port_ tersendiri. Pola ini disebut Unit of Work, dari buku Martin Fowler _Patterns of Enterprise Application Architecture_.#footnote[Martin Fowler, _Patterns of Enterprise Application Architecture_, Addison-Wesley, 2002.] _Use case_ membuka unit kerja, memanggil beberapa repositori, lalu meminta unit kerja itu menyimpan semuanya. _Adapter_-nya membungkus `AsyncSession` milik SQLAlchemy.

#catatan[
  Jika transaksi di-_commit_ di dependensi FastAPI yang memakai `yield`, perhatikan kapan kode sesudah `yield` berjalan. Dengan _scope_ bawaan (`"request"`), kode itu berjalan setelah respons terkirim. Klien bisa menerima status 201 untuk pesanan yang _commit_-nya gagal. Sejak versi 0.121, FastAPI menyediakan `Depends(..., scope="function")` yang menjalankan kode penutup sebelum respons dikirim.
]

Skrip impor pesanan borongan sekarang hanya _adapter_ penggerak lain. Skrip itu membaca CSV, membuat `PerintahBuatPesanan` untuk setiap baris, lalu memanggil _use case_ yang sama. Tidak ada lagi salinan aturan minimal belanja.

=== Adapter palsu untuk tes

Manfaat terbesar gaya ini terasa di tes. Karena _use case_ hanya mengenal _port_, tes bisa memasang _adapter_ palsu yang berjalan di memori. @kode-05-tes mengetes perilaku yang dulu paling sulit dites: apa yang terjadi saat penyedia pembayaran gangguan.

#figure(
  ```python
  class RepositoriPesananPalsu:
      def __init__(self) -> None:
          self.data: dict[UUID, Pesanan] = {}

      async def simpan(self, pesanan: Pesanan) -> None:
          self.data[pesanan.id] = copy.deepcopy(pesanan)  # salinan

      async def ambil(self, id_pesanan: UUID) -> Pesanan | None:
          return copy.deepcopy(self.data.get(id_pesanan))


  class KatalogPalsu:
      async def harga_saat_ini(self, ids: list[str]) -> dict[str, int]:
          return {"beras-5kg": 74_000}


  class PembayaranMati:
      async def buat_tagihan(self, pesanan: Pesanan) -> Tagihan:
          raise PembayaranTidakTersedia("simulasi gangguan")


  def test_pesanan_tetap_tercatat_saat_pembayaran_gangguan() -> None:
      repo = RepositoriPesananPalsu()
      use_case = BuatPesanan(repo, KatalogPalsu(), PembayaranMati())
      perintah = PerintahBuatPesanan("pembeli-1", {"beras-5kg": 2})

      with pytest.raises(PembayaranTidakTersedia):
          asyncio.run(use_case.jalankan(perintah))

      [pesanan] = repo.data.values()
      assert pesanan.status == "MENUNGGU_TAGIHAN"
      assert pesanan.total == 148_000
  ```,
  caption: [_Adapter_ palsu dan tes untuk skenario penyedia pembayaran gangguan. Tes ini tidak butuh basis data maupun jaringan.],
) <kode-05-tes>

Tes ini selesai dalam hitungan milidetik dan tidak pernah gagal karena _sandbox_ sedang mati. Setelah modul Pesanan dipindah ke susunan ini, sebagian besar tes aturan bisnis Lumbung berubah menjadi tes semacam ini. Tes yang memakai PostgreSQL sungguhan tetap ada, tetapi tugasnya sempit: mengecek bahwa `RepositoriPesananSql` menyimpan dan membaca data dengan benar. Waktu satu putaran tes modul Pesanan turun dari 25 menit menjadi sekitar 4 menit.

#insiden(judul: [Tes hijau, data tidak tersimpan])[
  Pada awal 2024, tim Pesanan menambah _use case_ `KonfirmasiPembayaran`. Kodenya mengambil pesanan, memanggil `simpan()`, lalu mengubah `pesanan.status` menjadi `DIBAYAR`. Urutannya terbalik, tetapi semua tes lulus.

  Penyebabnya ada di _adapter_ palsu versi lama. _Adapter_ itu menyimpan objek ke `dict` apa adanya, bukan salinannya. Perubahan status sesudah `simpan()` ikut "tersimpan" karena objeknya sama. Di PostgreSQL, perubahan itu tidak pernah ditulis. Selama 40 menit, sekitar 1.300 pesanan yang sudah dibayar tetap berstatus `MENUNGGU_PEMBAYARAN` dan tidak diteruskan ke Pengiriman.

  Tim memperbaiki dua hal. _Adapter_ palsu kini menyimpan salinan dengan `copy.deepcopy`, seperti di @kode-05-tes. Tim juga menulis satu set tes kontrak untuk `RepositoriPesanan` yang dijalankan terhadap _adapter_ palsu dan _adapter_ SQL sekaligus. Jika perilaku keduanya berbeda, tes kontrak gagal.
]

== Struktur folder dan penjaganya

Gaya arsitektur yang tidak terlihat di struktur folder biasanya cepat terlupakan. @gbr-05-folder menunjukkan susunan modul Pesanan di repositori Lumbung.

#gambar(
  ```text
  src/lumbung/pesanan/
  ├── domain/
  │   └── pesanan.py           # Pesanan, ItemPesanan
  ├── aplikasi/
  │   ├── port.py              # RepositoriPesanan, GerbangPembayaran, ...
  │   └── buat_pesanan.py      # use case BuatPesanan
  ├── adapter/
  │   ├── masuk/
  │   │   ├── http.py          # router FastAPI
  │   │   └── impor_csv.py     # perintah CLI pesanan borongan
  │   └── keluar/
  │       ├── sql.py           # RepositoriPesananSql
  │       └── pembayaran.py    # GerbangPembayaranHttp
  └── wiring.py                # merakit adapter ke port
  tests/pesanan/
  ├── palsu.py                 # adapter palsu
  └── kontrak_repositori.py    # tes kontrak: palsu vs SQL
  ```,
  [Struktur folder modul Pesanan. Nama folder mengikuti arah dependensi: `domain` dan `aplikasi` di pusat, `adapter` di luar.],
  label: <gbr-05-folder>,
)

Tiga folder utama mengikuti arah dependensi. `domain` hanya memakai pustaka standar Python. `aplikasi` hanya mengimpor `domain`. `adapter` boleh mengimpor keduanya, ditambah pustaka teknologi. Berkas `wiring.py` merakit semuanya.

Aturan ini mudah dilanggar tanpa sengaja. Satu baris `from sqlalchemy import select` di dalam _use case_ sudah cukup untuk membawa basis data kembali ke pusat. Lumbung menjaganya dengan import-linter, pustaka yang memeriksa impor terhadap kontrak di `pyproject.toml`. @kode-05-kontrak menunjukkan kontraknya.

#figure(
  ```toml
  [tool.importlinter]
  root_package = "lumbung"
  include_external_packages = true

  [[tool.importlinter.contracts]]
  name = "Inti Pesanan tidak mengenal teknologi"
  type = "forbidden"
  source_modules = ["lumbung.pesanan.domain",
                    "lumbung.pesanan.aplikasi"]
  forbidden_modules = ["lumbung.pesanan.adapter",
                       "sqlalchemy", "fastapi", "httpx"]
  ```,
  caption: [Kontrak import-linter yang melarang inti modul Pesanan mengimpor _adapter_ dan pustaka teknologi.],
) <kode-05-kontrak>

Kontrak ini berjalan di CI. Jika ada yang melanggar, _pull request_ tidak bisa digabung. Ini contoh _fitness function_ seperti yang diperkenalkan di #bab(1): keputusan arsitektur yang dijaga oleh mesin, bukan oleh ingatan.

== Clean Architecture

Robert C. Martin memperkenalkan Clean Architecture di blognya pada 2012, lalu menuliskannya lengkap dalam buku pada 2017.#footnote[Robert C. Martin, _Clean Architecture: A Craftsman's Guide to Software Structure and Design_, Prentice Hall, 2017.] Martin menyebut gaya ini sebagai upaya menyatukan beberapa gaya sebelumnya. Dua di antaranya adalah Hexagonal Architecture dan Onion Architecture dari Jeffrey Palermo.#footnote[Jeffrey Palermo, "The Onion Architecture: part 1", jeffreypalermo.com, 2008.] Tujuan semuanya sama: aturan bisnis tidak bergantung pada _framework_, antarmuka pengguna, basis data, atau sistem luar.

Martin menggambar arsitektur sebagai lingkaran bersarang, seperti di @gbr-05-clean. Lingkaran paling dalam berisi entitas, yaitu aturan bisnis yang paling umum dan paling jarang berubah. Lingkaran berikutnya berisi _use case_, alur khusus milik aplikasi ini, seperti `BuatPesanan`. Di luarnya ada _adapter_ antarmuka yang menerjemahkan data antara _use case_ dan dunia luar. Lingkaran terluar berisi _framework_ dan _driver_, seperti FastAPI dan PostgreSQL.

#let lingkaran-clean = box(width: 128mm, height: 72mm, text(font: font-sans, size: 7.6pt, {
  cincin-clean(128mm, 72mm, rgb("#667085"), rgb("#f2f4f7"))
  cincin-clean(100mm, 52mm, rgb("#16806f"), rgb("#e6f6f3"))
  cincin-clean(72mm, 32mm, rgb("#2f6db3"), rgb("#e8f1fb"))
  cincin-clean(42mm, 15mm, rgb("#6b3fc4"), rgb("#f2ecfd"))
  label-cincin(1.8mm, rgb("#667085"), [_Framework_ & _driver_], [FastAPI, PostgreSQL, API penyedia pembayaran])
  label-cincin(11.6mm, rgb("#16806f"), [_Adapter_ antarmuka], [_router_ HTTP, repositori SQL, klien HTTP])
  label-cincin(21.4mm, rgb("#2f6db3"), [_Use case_], [BuatPesanan, BatalkanPesanan])
  label-cincin(29.6mm, rgb("#6b3fc4"), [Entitas], [Pesanan, ItemPesanan])
  garis-panah(4mm, 39.1mm)
  kepala-kanan(41mm, 39.1mm)
  garis-panah(87mm, 39.1mm)
  kepala-kiri(84.5mm, 39.1mm)
  place(top + left, dx: 5mm, dy: 43.5mm, text(size: 6.8pt)[arah dependensi])
  place(top + right, dx: -5mm, dy: 43.5mm, text(size: 6.8pt)[arah dependensi])
}))

#gambar(
  lingkaran-clean,
  [Lingkaran Clean Architecture dengan contoh dari modul Pesanan. Dependensi kode sumber hanya boleh mengarah ke dalam.],
  label: <gbr-05-clean>,
)

Satu aturan mengikat semua lingkaran, yang disebut aturan dependensi (_dependency rule_). Dependensi kode sumber hanya boleh mengarah ke dalam. Kode di lingkaran dalam tidak boleh menyebut nama apa pun dari lingkaran luar, baik fungsi, kelas, maupun format data. Aturan ini sama dengan yang dijaga kontrak import-linter tadi.

=== Persamaan dan perbedaan dengan hexagonal

Jika Anda sudah menerapkan contoh hexagonal di atas, Anda sudah hampir menerapkan Clean Architecture. `Pesanan` adalah entitas. `BuatPesanan` adalah _use case_, yang oleh Martin juga disebut _interactor_. _Router_ FastAPI dan `RepositoriPesananSql` ada di lingkaran _adapter_.

Perbedaannya ada di tingkat aturan. Hexagonal hanya membagi dunia menjadi dalam dan luar, lalu tidak mengatur isi segi enamnya. Clean Architecture membagi bagian dalam menjadi entitas dan _use case_. Ia juga memberi nama untuk peran di lingkaran _adapter_: _controller_, _presenter_, dan _gateway_. Martin menyarankan agar data yang melintasi batas lingkaran berupa struktur sederhana, bukan entitas atau baris tabel.

Aturan tambahan itu berguna untuk tim besar yang butuh keseragaman. Harganya adalah jumlah kelas. Satu fitur sederhana di Clean Architecture versi penuh bisa melibatkan model permintaan, _use case_, model respons, _presenter_, dan _view model_. Sebagian besar tim di Lumbung mengambil aturan dependensinya, lalu melewatkan _presenter_ dan _view model_. _Router_ FastAPI cukup mengubah hasil _use case_ menjadi respons.

Di Python, _use case_ juga tidak harus berupa kelas. Fungsi biasa yang menerima _port_ sebagai parameter sudah memenuhi aturan dependensi, misalnya `buat_pesanan(perintah, repo, katalog, pembayaran)`. Lumbung memilih kelas karena _composition root_ cukup merakit objeknya sekali, lalu _router_ dan skrip CLI tinggal memanggil `jalankan()`. Keduanya sah. Yang dijaga adalah daftar impornya, bukan bentuk kodenya.

== Memilih di antara ketiganya

@tbl-05-banding merangkum perbedaan ketiga gaya.

#figure(
  table(
    columns: (1fr, 1.15fr, 1.15fr, 1.15fr),
    [Aspek], [Layered], [Hexagonal], [Clean],
    [Cara membagi kode], [Lapisan teknis, atas ke bawah], [Dalam dan luar, dihubungkan _port_], [Lingkaran bersarang],
    [Arah dependensi], [Ke bawah, menuju basis data], [Ke dalam, menuju inti], [Ke dalam, menuju entitas],
    [Aturan di dalam inti], [Tidak ada], [Tidak diatur], [Entitas dan _use case_ dipisah],
    [Mengetes aturan bisnis], [Butuh basis data atau _mock_], [_Adapter_ palsu di memori], [_Adapter_ palsu di memori],
    [Berkas per fitur], [Sedikit], [Sedang], [Paling banyak],
    [Cocok untuk], [CRUD, aturan bisnis tipis], [Aturan bisnis tebal, banyak integrasi], [Tim besar yang butuh keseragaman],
  ),
  caption: [Perbandingan Layered, Hexagonal, dan Clean Architecture.],
) <tbl-05-banding>

Hexagonal dan Clean Architecture bukan pilihan bawaan untuk semua kode. Keduanya membeli kemudahan tes dan kebebasan teknologi dengan lebih banyak berkas, lebih banyak penerjemahan data, dan satu lapis abstraksi tambahan. Untuk modul yang hampir seluruhnya CRUD, harga itu tidak sebanding.

Contohnya di Lumbung adalah halaman admin untuk mengelola banner promo. Isinya membuat, membaca, mengubah, dan menghapus banner, ditambah satu validasi tanggal. Jika ditulis dengan hexagonal, satu kolom baru di tabel banner butuh perubahan di entitas, _port_, _adapter_ SQL, model Pydantic, dan _adapter_ palsu. Dengan layered sederhana, perubahan yang sama cukup menyentuh model tabel dan skema Pydantic.

#tradeoff(judul: [Aturan praktis Lumbung])[
  Lumbung memakai hexagonal untuk modul yang punya aturan bisnis nyata dan lebih dari satu dependensi luar yang sering berubah: Pesanan, Pembayaran, dan Pengiriman. Modul yang hampir seluruhnya CRUD, seperti banner promo dan pengaturan kota layanan, memakai layered sederhana.

  Jika modul CRUD kelak tumbuh aturan bisnis, tim memindahkannya saat itu. Memindahkan modul kecil ke hexagonal butuh satu atau dua hari. Memelihara hexagonal yang tidak perlu menambah biaya setiap minggu.
]

Ada dua tanda bahwa _port_ dirancang kurang tepat. Tanda pertama adalah _port_ yang bocor. Contohnya `RepositoriPesanan` yang mengembalikan objek `Select` milik SQLAlchemy atau menerima parameter `sesi`. Teknologi masuk lagi ke pusat lewat pintu belakang.

Tanda kedua adalah _port_ yang meniru vendor. Nama metode dan parameternya disalin dari dokumentasi satu penyedia pembayaran, lengkap dengan kode status milik penyedia itu. _Port_ seperti ini harus diganti saat vendor berganti. Padahal _port_ dibuat justru supaya tidak perlu diganti. Cara mengujinya sederhana: bayangkan penyedia kedua. Jika _port_ Anda tidak masuk akal untuk penyedia itu, _port_ tersebut terlalu dekat dengan penyedia pertama.


=== Memindahkan kode lama sedikit demi sedikit

_Endpoint_ checkout di @kode-05-kusut tidak ditulis ulang dalam satu langkah. Lumbung memindahkannya ke bentuk hexagonal dalam empat _pull request_ kecil selama tiga minggu. Selama itu fitur lain tetap dirilis seperti biasa.

1. Isi _endpoint_ dipindah ke fungsi `buat_pesanan()` di paket aplikasi. Fungsi ini masih memakai sesi SQLAlchemy dan klien HTTP secara langsung. Perilakunya tidak berubah sama sekali.
2. Panggilan ke penyedia pembayaran dipindah ke balik _port_ `GerbangPembayaran`. Bagian ini didahulukan karena paling sulit dites dan paling sering membuat tes gagal secara acak.
3. Akses basis data dipindah ke balik `RepositoriPesanan`, dan harga ke balik `KatalogHarga`.
4. _Adapter_ palsu dan tes aturan bisnis ditulis. Sebagian besar tes lama yang butuh PostgreSQL dan _sandbox_ pembayaran dihapus. Yang tersisa hanya beberapa tes integrasi untuk setiap _adapter_.

Setiap langkah bisa dirilis dan dibatalkan sendiri. Jika langkah ketiga ternyata bermasalah, manfaat langkah kedua tetap ada. Urutannya juga mengikuti rasa sakit, bukan urutan di diagram. Bagian yang paling sering merepotkan tim dikerjakan lebih dulu.

Satu kesalahan sempat terjadi di langkah kedua. Versi pertama `GerbangPembayaran` mengembalikan objek respons dari pustaka milik penyedia pembayaran, persis tanda kedua di atas. Kesalahan itu baru terlihat di langkah keempat. Membuat objek palsu milik vendor ternyata jauh lebih sulit daripada membuat `Tagihan` sendiri. _Port_ itu diubah sebelum langkah keempat selesai.

#ai-corner(judul: [`LLMClient` adalah port])[
  Bagian V buku ini memakai satu antarmuka untuk semua pemanggilan model bahasa besar (LLM), yaitu `LLMClient`. Dari sudut pandang bab ini, `LLMClient` adalah _port_ di sisi yang digerakkan. Kode RAG di #bab(19) dan _agent_ di #bab(20) hanya mengenal _port_ ini. Mereka tidak tahu vendor mana yang menjawab.

  Di belakang _port_ itu ada beberapa _adapter_. Lumbung punya satu _adapter_ untuk setiap vendor yang pernah dipakai, ditambah satu yang memanggil model _gateway_ internal. Saat Dimas memindahkan ringkasan ulasan ke model yang lebih murah, kode ringkasan tidak berubah sama sekali. Yang berubah hanya konfigurasi. Definisi lengkap _port_ ini ada di #bab(18).

  _Adapter_ palsu untuk `LLMClient` sama bergunanya dengan _adapter_ palsu untuk repositori. @kode-05-llm-palsu mengembalikan jawaban yang sudah ditentukan tes dan mencatat pesan yang dikirim kepadanya.

  #figure(
    ```python
    class LLMPalsu:
        def __init__(self, jawaban: list[str]) -> None:
            self._jawaban = list(jawaban)
            self.diterima: list[list[Message]] = []

        async def generate(
            self, messages: list[Message], *, model: str,
            max_tokens: int = 1024, temperature: float = 0.2,
            tools: list[ToolSpec] | None = None,
        ) -> LLMResponse:
            self.diterima.append(messages)
            teks = self._jawaban.pop(0)
            return LLMResponse(
                text=teks,
                input_tokens=0,
                output_tokens=len(teks.split()),
                model=model,
            )

        # stream() dibuat serupa: jawaban dipecah per kata.
    ```,
    caption: [_Adapter_ palsu untuk _port_ `LLMClient`.],
  ) <kode-05-llm-palsu>

  Tes yang memakai `LLMPalsu` cepat, gratis, dan hasilnya selalu sama. Tes ini cocok untuk mengecek alur: apakah riwayat percakapan ikut dikirim, apakah _tool_ dipanggil saat model memintanya, dan apakah jawaban kosong ditangani. Tes ini tidak bisa mengukur apakah jawaban model bagus. Untuk itu Anda butuh evaluasi dengan model sungguhan, yang dibahas di #bab(21).
]

#daftar-periksa(
  [Apakah aturan bisnis bisa dites tanpa basis data, jaringan, atau _framework_ web?],
  [Apakah setiap _port_ ditulis dalam bahasa aplikasi, tanpa tipe atau istilah milik pustaka dan vendor?],
  [Apakah ada satu tempat yang merakit _adapter_ ke _port_?],
  [Apakah arah dependensi dijaga oleh pengecekan otomatis di CI?],
  [Apakah _adapter_ palsu berperilaku sama dengan _adapter_ sungguhan, dan adakah tes kontrak yang membuktikannya?],
  [Apakah kesalahan teknis diterjemahkan menjadi kesalahan aplikasi di _adapter_, sementara _bug_ tetap terlihat?],
  [Apakah aturan bisnis modul ini cukup tebal untuk membayar biaya hexagonal, atau layered sederhana sudah cukup?],
)

#latihan(
  [Ambil satu _endpoint_ di proyek Anda yang mencampur HTTP, aturan bisnis, dan basis data. Tandai setiap baris dengan salah satu dari empat urusan di @kode-05-kusut. Berapa persen barisnya yang benar-benar aturan bisnis?],
  [Gambar ulang @gbr-05-heksagon untuk modul Pengiriman Lumbung. _Port_ apa saja yang dibutuhkan di sisi yang digerakkan? Siapa saja penggeraknya?],
  [Tulis _adapter_ untuk `GerbangPembayaran` yang beralih ke penyedia cadangan jika penyedia utama melempar `PembayaranTidakTersedia`. Di mana _adapter_ ini dirakit? Apakah `BuatPesanan` perlu berubah?],
  [Tulis tes kontrak untuk `RepositoriPesanan` sebagai fungsi yang menerima sebuah repositori, lalu jalankan terhadap `RepositoriPesananPalsu` dari @kode-05-tes. Perilaku apa saja yang harus sama di semua _adapter_?],
  [Tulis ADR singkat yang menentukan modul mana di sistem Anda yang memakai hexagonal dan mana yang cukup layered. Sertakan syarat yang membuat sebuah modul perlu dipindah.],
)

#import "../template.typ": *
#import "../components.typ": *
#import "../diagrams.typ": *

// Bingkai putus-putus tanpa label, untuk kelompok node yang tingginya lebih dari satu baris.
// Labelnya ditaruh sebagai node terpisah supaya tidak jatuh di tengah bingkai.
#let bingkai(enclose, warna-garis) = node(
  enclose: enclose,
  stroke: (paint: warna-garis, thickness: 0.7pt, dash: "dashed"),
  fill: none, corner-radius: 5pt, inset: 9pt, snap: false, layer: -1,
)
#let label-bingkai(pos, warna-garis, isi) = node(pos, text(size: 0.92em, weight: "semibold", fill: warna-garis, isi))

// Gambar besar yang boleh mengapung ke atas atau bawah halaman, supaya tidak meninggalkan ruang kosong.
#let gambar-apung(isi, caption, label: none) = {
  let f = figure(muat(isi), caption: caption, kind: image, placement: auto)
  if label == none { f } else [#f #label]
}

= Event-Driven Architecture, Event Sourcing, dan CQRS <bab-08>

Pada 2022, fungsi `buat_pesanan()` di _monolith_ Lumbung mengerjakan tujuh hal. Ia menyimpan pesanan, mengurangi stok, mengirim email konfirmasi, mengirim notifikasi ke aplikasi, menambah poin loyalitas, memperbarui dasbor pemasok, dan mencatat data untuk tim analitik. Semua langkah itu berjalan berurutan di dalam satu permintaan HTTP.

Saat Panen Raya 2022, penyedia email yang dipakai Lumbung melambat. Pengiriman satu email yang biasanya 80 ms naik menjadi 3 detik. Karena email dikirim di tengah proses checkout, p95 checkout ikut naik dari 500 ms menjadi lebih dari 3 detik. Pelanggan menunggu lama hanya karena email konfirmasi, padahal email itu boleh saja tiba semenit kemudian.

Masalah kedua datang lebih pelan, tetapi lebih mahal. Setelah Lumbung pindah ke _modular monolith_ pada 2023, `buat_pesanan()` menjadi milik tim Pesanan. Setiap tim yang ingin bereaksi terhadap pesanan baru harus mengubah fungsi itu. Tim Promo mengantre untuk poin loyalitas. Tim Katalog mengantre untuk dasbor pemasok. Rina, _tech lead_ tim Pesanan, menghitung bahwa sepertiga _pull request_ yang ia tinjau dalam satu kuartal berasal dari tim lain.

Jalan keluarnya adalah membalik arah ketergantungan. Pesanan cukup mengumumkan bahwa sebuah pesanan baru saja dibuat. Siapa pun yang peduli bisa mendengarkan pengumuman itu dan bereaksi sendiri. Setelah bab ini, Anda akan bisa membedakan _event_ dari _command_, merancang konsumen yang aman terhadap pesan ganda, dan menjaga skema _event_ tetap kompatibel. Anda juga akan bisa menilai kapan Event Sourcing dan CQRS sepadan dengan biayanya.

== Event, command, dan pesan

Tiga kata ini sering dipakai bergantian, padahal artinya berbeda. Pesan adalah amplop: data yang dikirim dari satu komponen ke komponen lain lewat perantara, misalnya antrean atau _message broker_. Isi amplop itu bisa berupa _command_ atau _event_. Gregor Hohpe dan Bobby Woolf membedakan keduanya dalam katalog pola integrasi mereka.#footnote[Gregor Hohpe dan Bobby Woolf, _Enterprise Integration Patterns_, Addison-Wesley, 2003.]

_Command_ adalah permintaan agar sesuatu dikerjakan. Namanya berbentuk perintah, misalnya `KurangiStok` atau `KirimEmailKonfirmasi`. Pengirim tahu siapa yang akan mengerjakannya. Penerima boleh menolak, dan pengirim perlu tahu jika itu terjadi. Jika stok tidak cukup, `KurangiStok` gagal.

_Event_ adalah catatan bahwa sesuatu sudah terjadi. Namanya berbentuk lampau, misalnya `PesananDibuat` atau `PembayaranDiterima`. Pengirim tidak tahu siapa yang mendengarkan. Penerima tidak bisa menolak _event_, karena kejadiannya sudah lewat. Penerima hanya bisa memutuskan reaksinya.

Perbedaan ini menentukan arah ketergantungan. Dengan _command_, Pesanan harus tahu bahwa ada Notifikasi, Promo, dan Pemasok. Dengan _event_, Pesanan hanya tahu bahwa ia mengumumkan `PesananDibuat`. Pemilik modul Pemasok bisa menambah reaksi baru tanpa menyentuh satu baris pun kode Pesanan.

#catatan[
  Waspadai _event_ yang sebenarnya _command_ terselubung. Jika tim Pesanan menerbitkan `EmailKonfirmasiPerluDikirim` dan hanya Notifikasi yang diharapkan membacanya, itu _command_ yang diberi nama _event_. Ketergantungannya tetap ada, hanya tidak terlihat. Nama _event_ yang baik menggambarkan fakta di domain pengirim, bukan tugas untuk penerima.
]

== Topologi broker dan mediator

Mark Richards dan Neal Ford membagi arsitektur _event-driven_ menjadi dua topologi: broker dan mediator.#footnote[Mark Richards dan Neal Ford, _Fundamentals of Software Architecture_, O'Reilly, 2020.] Keduanya memakai _event_, tetapi berbeda dalam satu hal: ada atau tidaknya pengatur alur.

Topologi broker tidak punya pengatur pusat. Setiap komponen menerbitkan _event_ ke _message broker_, dan komponen lain bereaksi. Reaksi itu bisa menerbitkan _event_ baru yang memicu reaksi berikutnya. @gbr-08-pubsub menunjukkan alur setelah pesanan dibuat di Lumbung.

#gambar(
  arsitektur(
    spacing: (16mm, 5mm),
    svc((0, 1.5), [_Service_ Pesanan], name: <pesanan>),
    antrean((1, 1.5), [Topik pesanan], ket: [Kafka], name: <topik>),
    svc((2, 0), [Notifikasi], ket: [email, _push_], name: <notif>),
    svc((2, 1), [Promo], ket: [poin loyalitas], name: <promo>),
    svc((2, 2), [Pemasok], ket: [dasbor penjualan], name: <pemasok>),
    svc((2, 3), [Analitik], ket: [gudang data], name: <analitik>),
    edge(<pesanan>, <topik>, "-|>", [`PesananDibuat`]),
    edge(<topik>, <notif>, "-|>"),
    edge(<topik>, <promo>, "-|>"),
    edge(<topik>, <pemasok>, "-|>"),
    edge(<topik>, <analitik>, "-|>"),
    bingkai((<notif>, <analitik>), rgb("#2f6db3")),
    label-bingkai((2, 3.95), rgb("#2f6db3"), [Konsumen milik tim lain]),
  ),
  [Topologi broker di Lumbung. _Service_ Pesanan hanya tahu topiknya. Konsumen baru bisa ditambah tanpa mengubah penerbit.],
  label: <gbr-08-pubsub>,
)

Topologi ini cocok untuk reaksi yang saling lepas. Notifikasi tidak perlu menunggu Promo. Jika Analitik mati selama satu jam, pesanan tetap berjalan, dan Analitik mengejar ketertinggalan setelah hidup kembali. Menambah konsumen baru juga tidak mengubah apa pun di sisi Pesanan.

Kelemahannya, tidak ada satu tempat yang menunjukkan alur lengkap. Untuk menjawab "apa saja yang terjadi setelah `PesananDibuat`?", Anda harus membaca kode beberapa tim. Penanganan kesalahan juga tersebar. Jika poin loyalitas gagal ditambahkan, tidak ada komponen yang tahu bahwa alur bisnisnya belum lengkap.

Topologi mediator menaruh satu komponen di tengah. Mediator menerima _event_ awal, lalu mengirim _command_ ke setiap langkah secara berurutan. Ia menunggu hasilnya dan memutuskan langkah berikutnya. Alurnya terlihat di satu tempat dan kesalahan ditangani terpusat. Harganya, mediator menjadi titik _coupling_ baru dan bisa tumbuh menjadi modul besar yang tahu terlalu banyak.

Lumbung memakai keduanya. Reaksi sampingan setelah pesanan dibuat, seperti notifikasi, poin, dan analitik, memakai broker. Alur yang langkahnya harus berurutan dan bisa dibatalkan, seperti checkout yang melibatkan pembayaran, stok, dan pengiriman, memakai mediator. Pola untuk alur seperti itu disebut Saga dan dibahas di #bab(12).

== Empat arti "event-driven"

Martin Fowler mengamati bahwa orang yang berkata "sistem kami _event-driven_" bisa memaksudkan empat hal yang sangat berbeda.#footnote[Martin Fowler, "What do you mean by 'Event-Driven'?", martinfowler.com, 2017.] Membedakannya penting, karena biaya dan risikonya juga berbeda. @tbl-08-pola merangkum keempatnya.

#figure(
  table(
    columns: (0.95fr, 1.4fr, 1.25fr, 1.25fr),
    [Pola], [Cara kerja], [Contoh di Lumbung], [Biaya utama],
    [Event notification], [_Event_ hanya membawa id dan jenis kejadian. Konsumen bertanya balik jika butuh detail.], [`PesananDibuat` versi awal yang hanya berisi `id_pesanan`.], [Beban balik ke penerbit. Penerbit harus hidup saat konsumen bekerja.],
    [Event-carried state transfer], [_Event_ membawa data yang dibutuhkan konsumen. Konsumen menyimpan salinan sendiri.], [`ProdukDiubah` membawa nama, harga, dan stok. Pencarian menyimpan salinannya.], [Data ganda. Salinan tertinggal beberapa detik. _Event_ lebih besar.],
    [Event Sourcing], [Semua perubahan disimpan sebagai _event_. Keadaan dihitung dari _event_.], [Buku stok pemasok.], [Skema _event_ dijaga selamanya. Kueri butuh model baca.],
    [CQRS], [Model tulis dan model baca dipisah dan boleh berbeda bentuk.], [Halaman "Pesanan Saya".], [Dua model untuk dirawat. Konsistensi akhir di layar.],
  ),
  caption: [Empat pola yang sering disebut "_event-driven_", menurut pembagian Martin Fowler.],
) <tbl-08-pola>

Event notification adalah bentuk paling ringan. _Event_ hanya membawa sedikit data, misalnya `id_pesanan`. Konsumen yang butuh detail harus bertanya balik ke Pesanan lewat API. Bentuk ini mudah dimulai, tetapi _coupling_ saat berjalan masih ada. Saat Panen Raya 2024, lima konsumen yang bertanya balik untuk setiap pesanan membuat beban API Pesanan naik lima kali lipat.

Event-carried state transfer menaruh data yang dibutuhkan konsumen di dalam _event_. `ProdukDiubah` dari Katalog membawa nama, harga, kategori, dan stok terbaru. Komponen Pencarian menyimpan salinannya sendiri dan tidak pernah memanggil Katalog saat melayani pencarian. Pencarian tetap jalan walaupun Katalog sedang mati. Harganya adalah data ganda yang tertinggal beberapa detik dan ukuran _event_ yang lebih besar.

Dua pola terakhir, Event Sourcing dan CQRS, bukan soal komunikasi antar-_service_. Keduanya soal cara satu komponen menyimpan dan membaca datanya sendiri. Bagian akhir bab ini membahas keduanya.

== Kafka secara konseptual

Lumbung memakai Apache Kafka sebagai _message broker_ sejak 2024. Kafka berbeda dari antrean pesan klasik. Pada antrean klasik, pesan dihapus setelah satu konsumen memprosesnya. Kafka menyimpan _event_ sebagai log: daftar yang hanya bisa ditambah di ujungnya, disimpan di disk, dan bisa dibaca berulang kali oleh banyak pembaca. Jay Kreps, salah satu pembuat Kafka, menjelaskan mengapa log seperti ini menjadi fondasi yang berguna untuk sistem data.#footnote[Jay Kreps, "The Log: What every software engineer should know about real-time data's unifying abstraction", LinkedIn Engineering Blog, 2013.]

Ada lima konsep yang perlu Anda pahami.

Topik adalah nama kategori _event_, misalnya `pesanan` atau `produk`. Penerbit menulis ke topik, dan konsumen membaca dari topik.

Partisi adalah potongan dari sebuah topik. Topik `pesanan` di Lumbung punya 12 partisi. Setiap partisi adalah log tersendiri. Setiap _event_ di dalamnya punya nomor urut yang disebut _offset_. Partisi membuat satu topik bisa ditulis dan dibaca secara paralel.

Kunci menentukan partisi. Klien Kafka di sisi penerbit menghitung _hash_ dari kunci untuk memilih partisi, sehingga _event_ dengan kunci yang sama selalu masuk ke partisi yang sama. Pesanan memakai `id_pesanan` sebagai kunci. Akibatnya, `PesananDibuat`, `PesananDibayar`, dan `PesananDikirim` untuk satu pesanan selalu terbaca dalam urutan yang benar. Kafka tidak menjamin urutan antarpartisi. Jadi urutan hanya berlaku per kunci, bukan untuk seluruh topik.

_Consumer group_ adalah sekelompok konsumen yang berbagi pekerjaan. Di dalam satu grup, setiap partisi dibaca oleh tepat satu konsumen. Grup yang berbeda membaca topik yang sama secara terpisah, masing-masing dengan posisi bacanya sendiri. @gbr-08-partisi menunjukkan dua grup yang membaca topik `pesanan`. Agar gambar tetap kecil, topiknya diperlihatkan dengan tiga partisi.

#gambar(
  arsitektur(
    spacing: (15mm, 5mm),
    svc((1, -1.4), [_Service_ Pesanan], ket: [kunci: `id_pesanan`], name: <prod>),
    antrean((1, 0), [Partisi 0], name: <p0>),
    antrean((1, 1), [Partisi 1], name: <p1>),
    antrean((1, 2), [Partisi 2], name: <p2>),
    node(enclose: (<p0>, <p2>), stroke: (paint: rgb("#16806f"), thickness: 0.7pt, dash: "dashed"),
      fill: none, corner-radius: 5pt, inset: 9pt, snap: false, layer: -1, name: <topik>),
    label-bingkai((1, 3.0), rgb("#16806f"), [Topik pesanan]),
    svc((2.2, 0.5), [Notifikasi-1], name: <n1>),
    svc((2.2, 2), [Notifikasi-2], name: <n2>),
    bingkai((<n1>, <n2>), rgb("#2f6db3")),
    label-bingkai((2.2, 3.0), rgb("#2f6db3"), [Grup notifikasi]),
    svc((-0.2, 1), [Analitik-1], ket: [baca 3 partisi], name: <a1>),
    bingkai((<a1>,), rgb("#2f6db3")),
    label-bingkai((-0.2, 2.0), rgb("#2f6db3"), [Grup analitik]),
    edge(<prod>, <topik>, "-|>"),
    edge(<p0>, <n1>, "-|>"),
    edge(<p1>, <n1>, "-|>"),
    edge(<p2>, <n2>, "-|>"),
    edge(<p0>, <a1>, "-|>"),
    edge(<p1>, <a1>, "-|>"),
    edge(<p2>, <a1>, "-|>"),
  ),
  [Satu topik dibaca dua _consumer group_. Di grup notifikasi, setiap partisi dibaca tepat satu konsumen. Grup analitik membaca partisi yang sama dengan posisi baca (_offset_) sendiri.],
  label: <gbr-08-partisi>,
)

Retensi menentukan berapa lama _event_ disimpan. Bawaan Kafka adalah tujuh hari, terlepas dari sudah dibaca atau belum. Karena _event_ tidak hilang setelah dibaca, konsumen baru bisa membaca riwayat yang sudah lewat. Konsumen yang punya _bug_ juga bisa diulang dari _offset_ tertentu setelah _bug_ itu diperbaiki.

Model ini punya dua akibat praktis. Pertama, jumlah partisi adalah batas paralelisme. Grup notifikasi dengan 12 partisi tidak akan lebih cepat dengan 20 konsumen, karena 8 konsumen akan menganggur. Kedua, kunci yang terlalu ramai membuat satu partisi kewalahan. Lumbung pernah mencoba memakai `id_pemasok` sebagai kunci topik stok. Koperasi sayur terbesar, dengan 1.800 penawaran (#bab(6)), membuat satu partisi menerima 30% lalu lintas, sementara partisi lain hampir kosong.

== At-least-once dan konsumen idempoten

Konsumen Kafka mencatat posisinya dengan menyimpan _offset_ terakhir yang sudah selesai diproses. Langkah ini disebut _commit offset_. Urutan antara memproses dan _commit_ menentukan jaminan pengiriman.

Jika konsumen _commit_ dulu lalu memproses, kemudian mati di tengah jalan, _event_ itu tidak akan pernah diproses. Ini disebut _at-most-once_: paling banyak sekali, mungkin nol kali. Jika konsumen memproses dulu lalu _commit_, kemudian mati sebelum _commit_, konsumen pengganti akan membaca _event_ itu lagi. Ini disebut _at-least-once_: paling sedikit sekali, mungkin lebih.

Hampir semua sistem bisnis memilih _at-least-once_, karena kehilangan _event_ lebih buruk daripada menerimanya dua kali. Akibatnya, setiap konsumen harus siap menerima _event_ yang sama lebih dari sekali. Konsumen yang hasilnya tetap sama walaupun _event_ diproses berulang disebut konsumen idempoten.

Sebagian reaksi sudah idempoten dengan sendirinya. Menyetel status pesanan menjadi "dibayar" dua kali tidak mengubah apa pun. Reaksi lain tidak begitu. Menambah 15 poin loyalitas dua kali memberi pelanggan 30 poin. Untuk reaksi seperti ini, konsumen perlu mencatat _event_ mana yang sudah diproses. @kode-08-idempoten menunjukkan cara yang dipakai tim Promo.

#figure(
  ```python
  from uuid import UUID

  from pydantic import BaseModel
  from sqlalchemy import update
  from sqlalchemy.dialects.postgresql import insert
  from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

  from lumbung.promo.tabel import EventDiproses, SaldoPoin

  NAMA_KONSUMEN = "promo-poin"


  class PesananDibayar(BaseModel):
      event_id: UUID
      id_pesanan: str
      id_pelanggan: str
      total_rupiah: int


  async def tangani(
      buat_sesi: async_sessionmaker[AsyncSession], event: PesananDibayar
  ) -> None:
      async with buat_sesi.begin() as sesi:  # satu transaksi
          catat = (
              insert(EventDiproses)
              .values(konsumen=NAMA_KONSUMEN, event_id=event.event_id)
              .on_conflict_do_nothing()  # bentrok di batasan unik: lewati
              .returning(EventDiproses.event_id)
          )
          if (await sesi.execute(catat)).scalar_one_or_none() is None:
              return  # duplikat: event ini sudah pernah diproses

          poin = event.total_rupiah // 10_000  # 1 poin per Rp10.000
          await sesi.execute(
              update(SaldoPoin)
              .where(SaldoPoin.id_pelanggan == event.id_pelanggan)
              .values(poin=SaldoPoin.poin + poin)
          )
      # Sudah commit. Baru sekarang loop konsumen boleh commit offset.
  ```,
  caption: [Konsumen idempoten. Tabel `event_diproses` punya batasan unik pada pasangan konsumen dan `event_id`.],
) <kode-08-idempoten>

Kuncinya ada di satu transaksi. Pencatatan `event_id` dan penambahan poin terjadi di transaksi basis data yang sama. Jika salah satu gagal, keduanya batal, dan _event_ itu aman diproses ulang. Jika keduanya berhasil, pemrosesan berikutnya untuk _event_ yang sama akan berhenti di baris `return`.

Cara ini hanya berlaku jika efek sampingnya ada di basis data yang sama. Email dan notifikasi aplikasi tidak bisa ikut dalam transaksi. Untuk efek seperti itu, Lumbung mengirim `event_id` sebagai kunci idempotensi ke penyedia notifikasi, jika penyedianya mendukung. Jika tidak, Lumbung menerima bahwa sesekali pelanggan mendapat notifikasi ganda. #bab(10) membahas kunci idempotensi lebih rinci.

Ada satu jebakan lain. Karena urutan per partisi dijaga, satu _event_ yang selalu gagal diproses akan menahan semua _event_ di belakangnya. Tim Lumbung menyebutnya _event_ racun. Aturan mereka: coba ulang tiga kali dengan jeda, lalu pindahkan _event_ itu ke topik terpisah yang disebut _dead-letter topic_, dan lanjutkan ke _event_ berikutnya. Pemilik konsumen memeriksa topik itu setiap pagi.

#insiden(judul: [Notifikasi yang terkirim tiga kali])[
  Saat Panen Raya 2024, banyak pelanggan menerima notifikasi "pesanan Anda diterima" dua atau tiga kali. Penyebabnya berantai. Penyedia _push notification_ melambat menjadi 2 detik per permintaan. Konsumen Notifikasi mengambil 500 _event_ sekaligus, sesuai nilai bawaan `max.poll.records`, lalu memprosesnya satu per satu. Satu kelompok butuh hampir 17 menit, jauh di atas batas `max.poll.interval.ms` yang bawaannya 5 menit.

  Kafka menganggap konsumen itu macet dan memindahkan partisinya ke konsumen lain. Konsumen pengganti membaca ulang dari _offset_ terakhir yang sudah di-_commit_. Ia ikut lambat, lalu ikut dikeluarkan dari grup. Setiap putaran mengirim ulang notifikasi yang sama.

  Tim Notifikasi memperbaikinya dengan tiga langkah. Mereka mengambil 50 _event_ per kelompok, memberi _timeout_ 3 detik untuk setiap panggilan ke penyedia, dan mencatat `event_id` yang sudah terkirim di Redis selama 24 jam.
]

== Skema dan versi event

_Event_ adalah kontrak. Begitu `PesananDibuat` dibaca lima tim, mengubah bentuknya sama sulitnya dengan mengubah API publik. Bedanya, _event_ lama tetap tersimpan selama masa retensi. Konsumen harus bisa membaca _event_ yang ditulis kemarin. Sering kali konsumen juga harus bisa membaca _event_ dari penerbit versi yang lebih baru.

@kode-08-skema menunjukkan skema `PesananDibuat` di sisi penerbit, dan model yang lebih kecil di sisi konsumen Promo. Perhatikan komentar di setiap _field_ yang artinya bisa ditafsirkan berbeda.

#figure(
  ```python
  from datetime import datetime
  from typing import Literal
  from uuid import UUID

  from pydantic import BaseModel


  class PesananDibuat(BaseModel):
      """Skema v1 topik `pesanan`. Hanya boleh berubah kompatibel."""

      tipe: Literal["PesananDibuat"] = "PesananDibuat"
      versi_skema: Literal[1] = 1
      event_id: UUID
      terjadi_pada: datetime  # waktu UTC saat transaksi pesanan commit
      id_pesanan: str
      id_pelanggan: str
      total_rupiah: int  # harga barang setelah diskon, TANPA ongkos kirim
      kota_tujuan: str | None = None  # ditambahkan Maret 2024; opsional


  class PesananDibuatMenurutPromo(BaseModel):
      """Model di sisi konsumen Promo: hanya field yang dipakai Promo."""

      event_id: UUID
      id_pelanggan: str
      total_rupiah: int
  ```,
  caption: [Skema _event_ di sisi penerbit dan model yang lebih kecil di sisi konsumen.],
) <kode-08-skema>

Model di sisi konsumen sengaja hanya berisi _field_ yang dipakai. Pydantic v2 secara bawaan mengabaikan _field_ yang tidak dikenal. Karena itu konsumen Promo tetap bisa membaca `PesananDibuat` walaupun penerbit menambah _field_ baru seperti `kota_tujuan`. Jangan mengubah model _event_ di konsumen menjadi `extra="forbid"`. Pengaturan itu membuat setiap penambahan _field_ di penerbit menjadi perubahan yang merusak.

Ada dua arah kompatibilitas. Kompatibel mundur (_backward compatible_) berarti konsumen versi baru bisa membaca _event_ versi lama. Kompatibel maju (_forward compatible_) berarti konsumen versi lama bisa membaca _event_ versi baru. Penerbit dan konsumen dirilis oleh tim berbeda pada waktu berbeda. Karena itu Lumbung mewajibkan kedua arah untuk setiap topik yang dibaca lintas tim. @tbl-08-skema menunjukkan perubahan yang aman dan yang tidak.

#figure(
  table(
    columns: (1.5fr, 0.7fr, 2fr),
    [Perubahan], [Aman?], [Alasan],
    [Menambah _field_ opsional dengan nilai bawaan], [Ya], [Konsumen lama mengabaikannya. Konsumen baru memakai nilai bawaan saat membaca _event_ lama.],
    [Menambah _field_ wajib], [Tidak], [_Event_ lama tidak punya _field_ itu, sehingga konsumen baru gagal membacanya.],
    [Menghapus _field_], [Hanya jika opsional], [Konsumen lama yang masih mewajibkannya akan gagal.],
    [Mengganti nama _field_], [Tidak], [Sama dengan menghapus satu _field_ dan menambah _field_ wajib.],
    [Mengubah tipe, mis. `total_rupiah` dari angka ke teks], [Tidak], [Validasi di konsumen gagal, atau lebih buruk, data terbaca salah.],
    [Mengubah arti tanpa mengubah bentuk], [Tidak], [Paling berbahaya, karena tidak ada validator yang bisa mendeteksinya.],
  ),
  caption: [Perubahan skema _event_ dan dampaknya terhadap kompatibilitas.],
) <tbl-08-skema>

Baris terakhir pernah terjadi di Lumbung, sebelum komentar di @kode-08-skema ditulis. Tim Pesanan mengubah `total_rupiah` agar ikut menghitung ongkos kirim. Bentuk _event_ tidak berubah, jadi semua pengecekan lolos. Selama dua minggu, tim Promo memberi poin loyalitas untuk ongkos kirim. Sejak itu, setiap _field_ di skema _event_ wajib punya komentar yang menjelaskan artinya.

_Schema registry_ memindahkan aturan kompatibilitas dari disiplin manusia ke pengecekan otomatis. Registri menyimpan setiap versi skema per topik. Saat penerbit mendaftarkan skema baru yang melanggar aturan, registri menolaknya, sehingga _event_ yang rusak tidak pernah masuk ke topik. Format yang umum dipakai adalah Avro, Protocol Buffers, dan JSON Schema. Lumbung membuat JSON Schema dari model Pydantic dan mengecek kompatibilitasnya di CI sebelum rilis.

Untuk perubahan yang memang tidak kompatibel, buat _event_ versi baru. Lumbung pernah menerbitkan `PesananDibuat` versi 1 dan versi 2 bersamaan selama satu bulan. Tim Pesanan memberi tahu semua tim konsumen, memantau siapa yang masih membaca versi 1, lalu berhenti menerbitkannya setelah pembacanya habis.

#ai-corner(judul: [Event sebagai pemicu pipeline AI])[
  Banyak fitur AI di Lumbung dipicu oleh _event_. `DokumenDiperbarui` dari CMS memicu pemrosesan ulang dokumen (_ingestion_) ke indeks Tanya Lumbung (#bab(19)). `UlasanDitambahkan` memicu pembaruan ringkasan ulasan produk. Pekerjaan ini lambat dan mahal, sehingga cocok dijalankan di latar belakang.

  Konsumen yang memanggil LLM (model bahasa besar) punya masalah tambahan: setiap pemrosesan ulang berarti membayar token lagi. Pada awal 2025, Dimas merilis versi baru konsumen ringkasan ulasan dengan nama _consumer group_ baru. Grup baru belum punya _offset_ tersimpan, dan konfigurasinya memakai `auto.offset.reset=earliest`. Konsumen itu membaca ulang ulasan tujuh hari terakhir, sekitar 90.000 _event_, dan memanggil `lumbung-sedang` untuk setiap _event_. Tagihan LLM hari itu sebelas kali lipat dari biasanya.

  Sejak itu, konsumen AI di Lumbung mengikuti tiga aturan. Pertama, kunci idempotensi dihitung dari isi masukan: _hash_ dari id produk, daftar id ulasan, versi _prompt_, dan alias model. Jika hasil untuk kunci itu sudah ada, LLM tidak dipanggil. Kedua, ringkasan tidak dibuat ulang untuk setiap ulasan. Konsumen menunggu 10 ulasan baru atau satu jam, mana yang lebih dulu. Ketiga, setiap konsumen punya batas biaya harian. Jika batas itu terlewati, konsumen berhenti dan memberi tahu pemiliknya.
]

== Event Sourcing

Kebanyakan aplikasi menyimpan keadaan terakhir. Tabel stok berisi satu baris per produk dengan kolom `jumlah`. Saat stok berubah, baris itu ditimpa. Riwayat perubahannya hilang, kecuali ada tabel catatan terpisah yang sering tidak lengkap.

Event Sourcing membalik cara ini. Yang disimpan adalah semua _event_ yang mengubah keadaan, sesuai urutan terjadinya. Keadaan saat ini bukan sumber kebenaran. Keadaan dihitung dengan memutar ulang _event_ dari awal. Martin Fowler menuliskan pola ini pada 2005.#footnote[Martin Fowler, "Event Sourcing", martinfowler.com, 2005.]

Analogi yang paling dekat adalah rekening bank. Bank tidak hanya menyimpan saldo Anda. Bank menyimpan setiap transaksi, dan saldo adalah hasil penjumlahan transaksi itu. Jika ada selisih, bank bisa menelusuri transaksi mana yang salah. Analogi ini berhenti di satu titik: aturan pembukuan bank sudah berumur ratusan tahun, sedangkan skema _event_ Anda dirancang sendiri dan bisa keliru.

Lumbung memakai Event Sourcing untuk satu hal saja: buku stok pemasok. Pemasok sering bertanya "kenapa stok saya tinggal 12 padahal pagi tadi 50?". Tim Pemasok butuh jawaban yang bisa ditelusuri langkah demi langkah. @gbr-08-timeline menunjukkan aliran _event_ untuk satu produk.

#figure(
  placement: auto,
  kind: image,
  muat(arsitektur(
    spacing: (12mm, 3.2mm),
    antrean((0, 0), [StokDitambah +50], ket: [v1 · 07.10, kiriman pagi]),
    antrean((0, 1), [StokDipesan 8], ket: [v2 · 08.42, pesanan A]),
    antrean((0, 2), [StokDipesan 30], ket: [v3 · 09.15, pesanan B]),
    antrean((0, 3), [StokDisesuaikan −2], ket: [v4 · 11.00, 2 karung rusak]),
    antrean((0, 4), [StokDitambah +40], ket: [v5 · 13.30, kiriman siang]),
    antrean((0, 5), [StokDipesan 5], ket: [v6 · 14.05, pesanan C]),
    kotak((1, 0), [50]),
    kotak((1, 1), [42]),
    kotak((1, 2), [12]),
    kotak((1, 3), [10]),
    kotak((1, 4), [50]),
    kotak((1, 5), [45]),
    store((2, 3), [Snapshot], ket: [v4: tersedia 10]),
    edge((0, 0), (1, 0), "-|>"),
    edge((0, 1), (1, 1), "-|>"),
    edge((0, 2), (1, 2), "-|>"),
    edge((0, 3), (1, 3), "-|>"),
    edge((0, 4), (1, 4), "-|>"),
    edge((0, 5), (1, 5), "-|>"),
    edge((1, 3), (2, 3), "--|>", [simpan]),
    node((0, -0.8), text(fill: warna.abu, weight: "semibold")[_Event_ (disimpan)]),
    node((1, -0.8), text(fill: warna.abu, weight: "semibold")[Stok tersedia]),
  )),
  caption: [Buku stok satu produk beras dalam satu hari. Hanya kolom kiri yang disimpan sebagai sumber kebenaran. Kolom kanan dihitung. Untuk membaca stok, sistem cukup memuat _snapshot_ v4 lalu memutar v5 dan v6.],
) <gbr-08-timeline>

Memutar ulang ribuan _event_ setiap kali membaca stok terlalu lambat. Solusinya adalah _snapshot_: salinan keadaan pada versi tertentu. Untuk membangun keadaan, sistem mengambil _snapshot_ terakhir, lalu hanya memutar _event_ setelahnya. Lumbung membuat _snapshot_ setiap 200 _event_ per produk. _Snapshot_ boleh dibuang dan dibuat ulang kapan saja, karena sumber kebenarannya tetap _event_.

Event Sourcing memberi beberapa hal yang sulit didapat dengan cara biasa. Anda punya jejak audit lengkap. Anda bisa menjawab "berapa stok pada 3 Maret pukul 10.00?". Anda juga bisa membuat tampilan data baru dari riwayat lama. Biayanya juga besar:

- _Event_ tidak boleh diubah atau dihapus. Kesalahan diperbaiki dengan _event_ koreksi, misalnya `StokDisesuaikan`.
- Skema _event_ harus bisa dibaca selamanya, bukan hanya selama masa retensi.
- Menghapus data pribadi atas permintaan pengguna menjadi rumit. Salah satu caranya adalah mengenkripsi data pribadi dengan kunci per pengguna, lalu membuang kuncinya saat diminta.
- Pertanyaan seperti "produk mana yang stoknya di bawah 10?" tidak bisa dijawab langsung dari _event_. Anda butuh model baca terpisah.

Kesalahan yang paling sering terjadi saat menerapkan Event Sourcing adalah mencampur pengecekan aturan bisnis dengan penerapan _event_. @kode-08-stok memisahkan keduanya.

#figure(
  placement: auto,
  ```python
  from dataclasses import dataclass


  @dataclass(frozen=True)
  class StokDitambah:
      jumlah: int


  @dataclass(frozen=True)
  class StokDipesan:
      id_pesanan: str
      jumlah: int


  @dataclass(frozen=True)
  class StokDisesuaikan:  # koreksi setelah hitung fisik di gudang
      selisih: int


  EventStok = StokDitambah | StokDipesan | StokDisesuaikan


  @dataclass(frozen=True)
  class Stok:
      tersedia: int = 0
      versi: int = 0  # jumlah event yang sudah diterapkan


  def terapkan(stok: Stok, event: EventStok) -> Stok:
      # Event sudah terjadi, jadi fungsi ini tidak pernah menolak.
      match event:
          case StokDitambah(jumlah=n) | StokDisesuaikan(selisih=n):
              perubahan = n
          case StokDipesan(jumlah=n):
              perubahan = -n
      return Stok(stok.tersedia + perubahan, stok.versi + 1)


  def pesan_stok(stok: Stok, id_pesanan: str, jumlah: int) -> StokDipesan:
      # Command boleh ditolak. Aturan bisnis dicek sebelum event dibuat.
      if jumlah > stok.tersedia:
          raise ValueError(f"stok tidak cukup: tersedia {stok.tersedia}")
      return StokDipesan(id_pesanan=id_pesanan, jumlah=jumlah)
  ```,
  caption: [Event Sourcing untuk stok. `pesan_stok()` menangani _command_ dan boleh menolak. `terapkan()` menangani _event_ dan tidak pernah menolak.],
) <kode-08-stok>

Dengan pemisahan ini, `terapkan()` cukup menghitung. Membangun keadaan dari _snapshot_ cukup dengan `functools.reduce(terapkan, event_baru, snapshot)`. Jika `terapkan()` dibiarkan menolak _event_, satu aturan baru bisa membuat riwayat lama tidak bisa diputar ulang lagi.

Saya tidak menyarankan Event Sourcing sebagai gaya bawaan untuk seluruh sistem. Pakai untuk bagian yang menjadikan riwayat sebagai fitur bisnis, seperti buku besar keuangan, stok, atau alur persetujuan. Untuk sebagian besar data lain, tabel biasa dengan kolom `diubah_pada` sudah cukup.

#block(breakable: false)[#catatan[
  Kafka bukan tempat yang ideal untuk menyimpan _event_ Event Sourcing. Kafka tidak bisa mengambil semua _event_ milik satu produk secara efisien. Kafka juga tidak punya cara bawaan untuk mencegah dua penulis menambah _event_ ke produk yang sama secara bersamaan. Lumbung menyimpan _event_ stok di tabel PostgreSQL dengan batasan unik pada pasangan `(id_produk, versi)`. Penulis kedua akan gagal karena versinya bentrok, lalu mencoba ulang dengan keadaan terbaru. Setelah tersimpan, _event_ diteruskan ke Kafka untuk konsumen lain.
]]

== CQRS

_Command Query Responsibility Segregation_ (CQRS) memisahkan model untuk menulis dari model untuk membaca.#footnote[Istilah ini dipopulerkan oleh Greg Young. Lihat Martin Fowler, "CQRS", martinfowler.com, 2011.] Idenya berasal dari prinsip _Command-Query Separation_ milik Bertrand Meyer. Menurut prinsip itu, metode yang mengubah keadaan sebaiknya tidak mengembalikan data, dan metode yang mengembalikan data sebaiknya tidak mengubah keadaan. CQRS membawa prinsip itu ke tingkat arsitektur.

Alasannya, kebutuhan menulis dan membaca sering bertolak belakang. Model tulis Pesanan dirancang untuk menjaga aturan bisnis. Item tidak boleh ditambah setelah dibayar, dan total harus cocok dengan rinciannya. Halaman "Pesanan Saya" butuh hal lain: daftar pesanan dengan nama produk, foto, status pembayaran, dan status pengiriman terakhir. Data itu tersebar di empat _bounded context_ dengan basis data masing-masing. Menyusunnya dengan memanggil empat sumber setiap kali halaman dibuka terlalu berat untuk 1,2 juta pengguna aktif bulanan.

@gbr-08-cqrs menunjukkan susunan yang dipakai Lumbung.

#gambar-apung(
  arsitektur(
    spacing: (13mm, 9mm),
    aktor((0, 1), [Pelanggan], name: <plg>),
    svc((1, 0), [API tulis], ket: [buat, bayar, batal], name: <tulis>),
    store((2, 0), [DB Pesanan], ket: [model tulis], name: <dbtulis>),
    antrean((3, 0), [Kafka], ket: [_event_ pesanan, bayar, kirim], name: <kafka>),
    svc((3, 2), [Proyektor], name: <proyektor>),
    store((2, 2), [Tabel baca], ket: [`ringkasan_pesanan`], name: <dbbaca>),
    svc((1, 2), [API baca], ket: [Pesanan Saya], name: <baca>),
    edge(<plg>, <tulis>, "-|>", [_command_]),
    edge(<tulis>, <dbtulis>, "-|>"),
    edge(<dbtulis>, <kafka>, "-|>", [_event_]),
    edge(<kafka>, <proyektor>, "-|>"),
    edge(<proyektor>, <dbbaca>, "-|>", [perbarui]),
    edge(<baca>, <dbbaca>, "-|>", [baca]),
    edge(<plg>, <baca>, "-|>", [kueri], label-side: right),
    zona((<tulis>, <kafka>), [Sisi tulis], warna-garis: rgb("#2f6db3")),
    zona((<baca>, <proyektor>), [Sisi baca], warna-garis: rgb("#16806f")),
  ),
  [CQRS di halaman "Pesanan Saya". Proyektor membaca _event_ dari beberapa topik dan menyusun tabel yang bentuknya mengikuti layar.],
  label: <gbr-08-cqrs>,
)

Proyektor adalah konsumen yang membaca _event_ dan memperbarui tabel baca. Tabel baca bentuknya mengikuti layar, bukan aturan bisnis. Satu baris di `ringkasan_pesanan` berisi semua yang dibutuhkan satu kartu di halaman "Pesanan Saya". Tabel ini boleh dibuang dan dibangun ulang dari _event_ kapan saja.

CQRS tidak mewajibkan Event Sourcing, dan sebaliknya. Model tulis Pesanan di Lumbung tetap tabel biasa. _Event_ untuk proyektor diterbitkan setelah transaksi pesanan berhasil. Cara menerbitkannya dengan aman, tanpa kehilangan _event_ saat proses mati di tengah jalan, dibahas di #bab(12).

=== Konsistensi akhir di layar

Model baca selalu tertinggal dari model tulis. Di Lumbung, jedanya biasanya di bawah satu detik. Saat Panen Raya, jeda itu bisa mencapai 20 detik. Sifat ini disebut konsistensi akhir (_eventual consistency_): jika tidak ada perubahan baru, semua salinan pada akhirnya akan sama. #bab(10) membahas model konsistensi secara lebih rinci.

Jeda ini terlihat oleh pengguna. Seminggu setelah CQRS dirilis, tim Dukungan Pelanggan menerima keluhan. Pelanggan membuat pesanan, diarahkan ke "Pesanan Saya", dan pesanannya belum muncul. Sebagian pelanggan lalu memesan ulang. Lumbung memperbaikinya dengan tiga langkah:

1. Respons dari _endpoint_ pembuatan pesanan sudah berisi data pesanan lengkap. Aplikasi langsung menampilkannya di atas daftar tanpa menunggu model baca.
2. Respons itu juga membawa nomor versi. Jika model baca belum mencapai versi tersebut, halaman menampilkan label "sedang diperbarui".
3. Tombol "Buat pesanan" mengirim kunci idempotensi yang sama selama isi keranjang tidak berubah, sehingga pesanan yang dikirim ulang tidak tercatat dua kali.

Konsistensi akhir harus ikut dirancang di layar, bukan disembunyikan. Putuskan bersama _product manager_ apa yang dilihat pengguna selama jeda itu.

== Kapan tidak memakai EDA

Arsitektur _event-driven_ (EDA) memindahkan kerumitan, tidak menghapusnya. Ada tiga situasi saat EDA lebih banyak merugikan.

Pertama, saat pemanggil butuh jawaban sekarang. Checkout harus tahu apakah stok cukup dan pembayaran disetujui sebelum menampilkan "pesanan berhasil". Membungkus panggilan ini sebagai _event_ lalu menunggu _event_ balasan hanya menambah jeda dan menambah titik gagal. Panggilan sinkron biasa lebih jujur.

Kedua, saat Anda perlu memahami alur ketika ada masalah. Di dalam satu proses, _stack trace_ menunjukkan urutan kejadian. Di sistem _event-driven_, satu pesanan bisa melewati enam konsumen di enam proses. Tanpa _correlation id_ di setiap _event_ dan _tracing_ terdistribusi (#bab(15)), mencari penyebab satu notifikasi yang hilang bisa menghabiskan setengah hari.

Ketiga, saat tim masih kecil. Kafka harus dioperasikan, dipantau, dan ditingkatkan versinya. Untuk empat engineer dengan 2.000 pesanan per hari, seperti Lumbung pada 2021, antrean tugas sederhana di atas Redis atau tabel PostgreSQL sudah cukup untuk mengirim email di latar belakang.

#tradeoff(judul: [Yang Anda tukar saat memakai event])[
  Anda mendapat penerbit yang tidak perlu tahu konsumennya, konsumen yang boleh mati tanpa menghentikan penerbit, dan riwayat yang bisa dibaca ulang. Anda membayar dengan konsistensi akhir, pesan ganda yang harus ditangani setiap konsumen, skema yang harus dijaga kompatibel, dan alur yang tidak terlihat di satu tempat. Sebelum mengubah panggilan fungsi menjadi _event_, tanyakan apakah pemanggil benar-benar tidak peduli dengan hasilnya.
]

#daftar-periksa(
  [Apakah setiap pesan jelas jenisnya: _event_ (fakta yang sudah terjadi) atau _command_ (permintaan yang boleh ditolak)?],
  [Apakah ada _event_ yang sebenarnya _command_ terselubung, karena hanya satu konsumen yang diharapkan membacanya?],
  [Kunci partisi apa yang dipakai? Apakah urutan yang dibutuhkan bisnis memang cukup dijaga per kunci itu?],
  [Apakah setiap konsumen aman menerima _event_ yang sama dua kali, dan apakah hal itu dites?],
  [Ke mana _event_ yang selalu gagal dipindahkan, dan siapa yang memeriksanya?],
  [Apakah kompatibilitas skema _event_ dicek otomatis sebelum rilis, dan apakah arti setiap _field_ tertulis?],
  [Untuk setiap model baca, berapa jeda yang wajar, dan apa yang dilihat pengguna selama jeda itu?],
  [Apakah ada alur yang dibuat asinkron padahal pemanggilnya butuh jawaban langsung?],
)

#block(breakable: false)[#latihan(
  [Gambar alur "pesanan dibatalkan" di Lumbung dengan topologi broker, lalu dengan topologi mediator. Pada versi mana pertanyaan "apakah dana pelanggan sudah dikembalikan?" lebih mudah dijawab?],
  [Ubah @kode-08-idempoten agar efek sampingnya adalah mengirim email lewat API pihak ketiga, bukan menulis ke basis data. Jaminan apa yang hilang, dan bagaimana Anda menguranginya?],
  [Tambahkan _event_ `StokDilepas` (stok kembali karena pesanan dibatalkan) ke @kode-08-stok. Tulis tes yang membangun stok dari awal dan dari _snapshot_, lalu memastikan hasil keduanya sama.],
  [Pilih satu topik _event_ di sistem Anda. Tulis aturan kompatibilitasnya sebagai keputusan tim, lalu sebutkan tiga perubahan yang akan ditolak oleh aturan itu.],
)]

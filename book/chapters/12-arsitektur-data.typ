#import "../template.typ": *
#import "../components.typ": *
#import "../diagrams.typ": *

= Arsitektur Data <bab-12>

Sampai awal 2023, semua data Lumbung tinggal di satu basis data PostgreSQL. Pesanan, stok, pembayaran, dan katalog ada di satu tempat. Satu transaksi bisa mengurangi stok, membuat pesanan, dan mencatat pembayaran sekaligus. Jika satu langkah gagal, semuanya dibatalkan bersama.

Panen Raya 2023 menunjukkan batasnya. Lima menit setelah promo dibuka, CPU basis data menyentuh 98%. Sepertiga bebannya berasal dari halaman produk yang dibaca berulang-ulang. Seperempat lagi berasal dari dasbor tim bisnis yang menghitung penjualan per kota setiap menit. Checkout ikut tersendat. Latensi p95-nya naik dari 600 ms menjadi 4 detik.

Setahun kemudian, masalahnya berbalik arah. Pembayaran dan Pengiriman menjadi _service_ sendiri dengan basis data sendiri, sehingga beban terbagi. Namun transaksi yang dulu mencakup semuanya sudah hilang. Sebuah pesanan bisa tercatat lunas di Pembayaran, tetapi masih menunggu pembayaran di Pesanan.

Setelah bab ini, Anda akan bisa memilih jenis basis data, memakai replika dan _cache_ tanpa menyajikan data basi di tempat yang salah, dan memecah data dengan _sharding_. Anda juga akan bisa menjaga konsistensi lintas _service_ dengan Transactional Outbox dan Saga.

== Memilih jenis basis data

Setiap jenis basis data dirancang untuk pola akses tertentu. Pertanyaan yang tepat bukan "basis data mana yang terbaik?", tetapi "bagaimana data ini akan dibaca dan ditulis?". @tbl-12-jenis merangkum delapan jenis yang paling sering Anda temui.

#figure(
  table(
    columns: (0.9fr, 1.6fr, 1.1fr, 1.4fr),
    [Jenis], [Kuat untuk], [Contoh], [Di Lumbung],
    [Relasional], [Transaksi, relasi antartabel, kueri yang belum terbayang saat desain], [PostgreSQL, MySQL], [Pesanan, pembayaran, akun, pemasok],
    [Dokumen], [Objek dengan bentuk beragam yang dibaca utuh], [MongoDB], [Tidak dipakai. Atribut produk memakai kolom JSONB di PostgreSQL.],
    [_Key-value_], [Baca dan tulis per kunci dalam hitungan milidetik], [Redis, DynamoDB], [_Cache_, sesi, penghitung batas laju],
    [_Wide-column_], [Tulisan bervolume sangat besar, dibaca per kunci partisi], [Cassandra, ScyllaDB], [Tidak dipakai],
    [Pencarian], [Teks bebas, faset, toleransi salah ketik], [OpenSearch, Elasticsearch], [Pencarian katalog],
    [Graf], [Relasi berlapis, misalnya "teman dari teman"], [Neo4j], [Tidak dipakai],
    [Vektor], [Mencari berdasarkan kemiripan makna], [pgvector, Qdrant], [Tanya Lumbung dan pencarian semantik (#bab(19))],
    [_Time-series_], [Data berurut waktu, agregasi per jendela waktu], [Prometheus, TimescaleDB], [Metrik sistem, lokasi kurir],
  ),
  caption: [Jenis basis data dan pemakaiannya di Lumbung.],
) <tbl-12-jenis>

Memakai beberapa jenis penyimpanan dalam satu sistem disebut _polyglot persistence_.#footnote[Martin Fowler, "PolyglotPersistence", martinfowler.com, 2011.] Biayanya sering diremehkan. Setiap basis data baru butuh orang yang paham cara mencadangkan, memulihkan, memantau, dan memperbaruinya. Data juga harus disalin dari sumber utama. Setiap jalur salinan adalah tempat baru bagi data untuk tidak cocok.

Untuk tim di bawah 30 engineer, saya menyarankan PostgreSQL sebagai pilihan awal untuk hampir semua kebutuhan. Tambahkan sistem lain hanya jika ada beban nyata yang tidak tertangani. PostgreSQL bisa menyimpan JSON, mencari teks dasar, dan menyimpan vektor lewat pgvector. Lumbung baru menambah OpenSearch pada 2024, saat pencarian teks PostgreSQL tidak lagi cukup untuk faset dan salah ketik di 600.000 produk.

== Replikasi dan data yang tertinggal

Replikasi berarti menyimpan salinan data yang sama di beberapa mesin. Tujuannya dua: membagi beban baca, dan tetap punya data jika satu mesin rusak.

Model yang paling umum adalah _leader-follower_, sering juga disebut _primary-replica_. Semua tulisan masuk ke satu _leader_. _Leader_ mencatat setiap perubahan di log, lalu mengirim log itu ke beberapa _follower_. _Follower_ menerapkan perubahan yang sama dan melayani permintaan baca. @gbr-12-replikasi menunjukkan susunan basis data Pesanan di Lumbung.

#gambar(
  arsitektur(
    spacing: (20mm, 14mm),
    store((0, 0), [_Leader_], ket: [semua tulisan]),
    store((1, 0), [_Follower_ 1], ket: [baca]),
    store((2, 0), [_Follower_ 2], ket: [baca]),
    svc((1, 1.3), [_Service_ Pesanan]),
    edge((1, 1.3), (0, 0), "-|>", [tulis], label-side: left),
    edge((1, 1.3), (1, 0), "--|>"),
    edge((1, 1.3), (2, 0), "--|>", [baca], label-side: right),
    edge((0, 0), (1, 0), "-|>", [log]),
    edge((0, 0), (2, 0), "-|>", [log, _lag_ 10 ms sampai puluhan detik], bend: 32deg),
  ),
  [Replikasi _leader-follower_. _Follower_ menerima log dari _leader_ secara asinkron, sehingga selalu sedikit tertinggal.],
  label: <gbr-12-replikasi>,
)

Pengiriman log ke _follower_ biasanya asinkron. _Leader_ tidak menunggu _follower_ sebelum menjawab "berhasil" ke aplikasi. Akibatnya, _follower_ selalu sedikit tertinggal. Jarak ini disebut _replication lag_. Dalam keadaan normal, _lag_ di Lumbung sekitar 10–50 ms. Saat ada migrasi besar, _lag_ pernah mencapai 40 detik.

_Lag_ kecil pun cukup untuk membingungkan pengguna. Seorang pembeli membayar pesanan, lalu langsung diarahkan ke halaman "Pesanan Saya". Halaman itu membaca dari _follower_ yang tertinggal 200 ms, sehingga pesanan masih berstatus "Menunggu pembayaran". Pembeli mengira pembayarannya gagal dan membayar lagi.

Masalah ini disebut pelanggaran _read-your-writes_: pengguna tidak melihat tulisannya sendiri. #bab(10) membahas model konsistensi ini. Ada tiga cara umum mengatasinya.

1. Baca dari _leader_ untuk data yang baru diubah. Lumbung menyimpan waktu tulis terakhir setiap pengguna di Redis. Selama 5 detik setelah menulis, semua bacaan pengguna itu diarahkan ke _leader_.
2. Baca dari _follower_ yang sudah cukup baru. PostgreSQL memberi setiap posisi log sebuah nomor yang disebut LSN (_log sequence number_). Aplikasi menyimpan LSN setelah menulis, lalu hanya memakai _follower_ yang sudah melewati posisi itu.
3. Jangan membaca ulang sama sekali. Halaman konfirmasi menampilkan data dari respons `POST`, bukan dari bacaan baru.

Lumbung memakai cara pertama dan ketiga. Cara kedua paling tepat, tetapi butuh dukungan di lapisan akses data yang belum mereka punya.

Replikasi asinkron punya akibat lain. Jika _leader_ mati sebelum log terkirim, beberapa tulisan terakhir hilang saat _follower_ dinaikkan menjadi _leader_ baru. Proses pengambilalihan ini disebut _failover_. Untuk basis data Pembayaran, Lumbung memakai satu _follower_ sinkron: _leader_ menunggu konfirmasi dari _follower_ itu sebelum menjawab. Latensi tulis naik sekitar 2 ms. Sebagai gantinya, tidak ada transaksi pembayaran yang hilang saat _failover_.

== Sharding: memecah data ke beberapa mesin

Replika membagi beban baca, tetapi semua tulisan tetap masuk ke satu _leader_. Saat satu mesin tidak lagi sanggup menampung tulisan atau ukuran data, data itu harus dipecah. Memecah data ke beberapa mesin disebut _sharding_. Setiap bagiannya disebut _shard_.

Keputusan pertama adalah kunci _shard_: kolom yang menentukan sebuah baris masuk ke _shard_ mana. Ada dua cara utama memetakannya.

- Berdasarkan rentang. Pemasok dengan id 1–3.000 masuk ke _shard_ A, 3.001–6.000 ke _shard_ B, dan seterusnya. Kueri rentang menjadi efisien. Namun pemasok baru selalu masuk ke _shard_ terakhir, sehingga _shard_ itu menanggung beban paling berat.
- Berdasarkan _hash_. Hitung _hash_ dari kunci, lalu petakan hasilnya ke _shard_. Beban tersebar lebih rata, tetapi kueri rentang harus bertanya ke semua _shard_.

Lumbung belum memecah basis data Pesanan. Sebanyak 120.000 pesanan per hari masih nyaman untuk satu PostgreSQL besar. Tabel pesanan memang dipecah per bulan, tetapi lewat partisi tabel PostgreSQL di dalam satu basis data. Kueri yang menyebut rentang tanggal hanya membaca partisi yang relevan, dan data yang berumur lebih dari dua tahun cukup dipindahkan per partisi ke arsip. Pada 2025, tim Pesanan membuat rancangan _sharding_ untuk proyeksi 2027. @gbr-12-sharding menunjukkan rancangan itu, termasuk masalah yang mereka temukan saat menguji data Panen Raya.

#gambar(
  arsitektur(
    spacing: (6mm, 9mm),
    svc((1.5, 0), [_Service_ Pesanan]),
    kotak((1.5, 1), [Peta partisi], ket: [`hash(pemasok_id)` → 256 partisi]),
    store((0, 2), [_Shard_ 0], ket: [partisi 0–63]),
    store((1, 2), [_Shard_ 1], ket: [partisi 64–127]),
    store((2, 2), [_Shard_ 2], ket: [partisi 128–191]),
    store((3, 2), [_Shard_ 3], ket: [partisi 192–255]),
    bahaya((2, 3), [Kunci panas], ket: [satu koperasi beras:\ 9% pesanan Panen Raya]),
    edge((1.5, 0), (1.5, 1), "-|>"),
    edge((1.5, 1), (0, 2), "-|>"),
    edge((1.5, 1), (1, 2), "-|>"),
    edge((1.5, 1), (2, 2), "-|>"),
    edge((1.5, 1), (3, 2), "-|>"),
    edge((2, 2), (2, 3), "--"),
  ),
  [Rancangan _sharding_ pesanan berdasarkan _hash_ `pemasok_id`. Kunci dipetakan ke 256 partisi tetap, lalu partisi dibagi ke _shard_. _Hash_ membagi kunci secara rata, tetapi tidak membagi beban secara rata.],
  label: <gbr-12-sharding>,
)

Masalah yang mereka temukan disebut _hot key_ atau kunci panas. _Hash_ menyebarkan pemasok secara rata ke semua _shard_. Namun saat Panen Raya, satu koperasi beras besar menerima 9% dari semua pesanan, dan semua pesanannya jatuh ke _shard_ yang sama. _Shard_ itu menanggung sekitar 1,4 kali beban _shard_ lain. Solusinya biasanya khusus untuk kunci itu. Kunci panas bisa dipecah dengan akhiran: jika `pemasok_id` koperasi itu 812, pesanannya disebar ke kunci `812-0` sampai `812-7`. Pilihan lain, kunci itu dipindahkan ke _shard_ sendiri.

Masalah terakhir adalah menambah _shard_. Dengan rumus sederhana `hash(kunci) % N`, mengubah N dari 4 menjadi 5 memindahkan sekitar 80% data. Karena itu rancangan Lumbung memakai 256 partisi yang jumlahnya tetap, lalu membagi partisi itu ke mesin. Menambah mesin cukup dengan memindahkan beberapa partisi utuh, bukan menghitung ulang semua kunci. Kafka dan Elasticsearch memakai ide yang mirip. Martin Kleppmann membahas variasi lainnya secara rinci.#footnote[Martin Kleppmann, _Designing Data-Intensive Applications_, O'Reilly, 2017, Bab 5 (replikasi) dan Bab 6 (partisi).]

#catatan[
  _Sharding_ adalah langkah terakhir, bukan yang pertama. Sebelum memecah data, coba dulu indeks yang tepat, replika baca, _cache_, partisi tabel per waktu, dan pemindahan data lama ke arsip. Setelah data dipecah, transaksi dan _join_ lintas _shard_ menjadi mahal, dan setiap kueri harus tahu kunci _shard_-nya.
]

== Caching

_Cache_ adalah salinan data yang disimpan dekat dengan pemakainya, supaya data itu tidak perlu diambil ulang dari tempat yang lebih lambat. Di Lumbung, halaman detail produk dibaca sekitar 400 kali untuk setiap kali produk itu berubah. Membaca dari basis data setiap kali adalah pemborosan.

Pola yang paling umum adalah _cache-aside_. Aplikasi mencari data di _cache_ dulu. Jika ada (_hit_), data itu langsung dipakai. Jika tidak ada (_miss_), aplikasi membaca dari basis data lalu menyimpan salinannya ke _cache_ untuk permintaan berikutnya. _Cache_ tidak tahu apa-apa tentang basis data. Aplikasilah yang mengatur keduanya.

Pada _write-through_, setiap tulisan ke basis data langsung diikuti tulisan ke _cache_. Data yang pernah ditulis selalu segar di _cache_. Harganya, setiap tulisan sedikit lebih lambat, dan _cache_ terisi data yang mungkin tidak pernah dibaca.

Ada juga _write-behind_: aplikasi hanya menulis ke _cache_, lalu _cache_ menyalinnya ke basis data belakangan. Tulisan menjadi sangat cepat. Namun jika _cache_ mati sebelum menyalin, data hilang. Lumbung hanya memakai pola ini untuk penghitung jumlah tayangan produk, yang boleh meleset beberapa angka.

=== Invalidasi dan TTL

Bagian tersulit dari _cache_ adalah memutuskan kapan salinan sudah tidak berlaku. Ada dua alat untuk itu. TTL (_time to live_) membuat salinan kedaluwarsa sendiri setelah waktu tertentu. Invalidasi aktif menghapus salinan saat data aslinya berubah.

Lumbung memakai keduanya. Saat harga produk berubah, _service_ Katalog menghapus kunci _cache_ produk itu. TTL 5 menit tetap dipasang sebagai jaring pengaman. Jika penghapusan gagal, data basi paling lama bertahan 5 menit. Urutannya penting: tulis ke basis data dulu, baru hapus _cache_. Jika urutannya dibalik, permintaan lain bisa mengisi _cache_ dengan data lama di antara kedua langkah. Urutan yang benar pun masih punya celah kecil saat pembaca dan penulis berpapasan. TTL menutup celah itu.

Tidak semua bacaan boleh memakai _cache_. Harga di halaman produk boleh basi 5 menit. Harga saat checkout tidak boleh, sehingga checkout selalu menanyakan harga langsung ke _service_ Katalog. Keputusan "data ini boleh basi berapa lama" adalah keputusan bisnis. Tulis jawabannya untuk setiap jenis data sebelum memasang _cache_.

=== Cache stampede

_Cache_ yang bekerja baik punya efek samping: basis data hanya disiapkan untuk sebagian kecil beban. Jika satu kunci yang populer kedaluwarsa, ratusan permintaan _miss_ di detik yang sama. Semuanya membaca ke basis data untuk data yang sama. Fenomena ini disebut _cache stampede_.

#insiden(judul: [Ribuan kunci kedaluwarsa pada detik yang sama])[
  Menjelang Panen Raya 2024, tim Katalog memanaskan _cache_ untuk 3.000 produk promo pukul 19.55, lima menit sebelum promo dibuka. Semua kunci diberi TTL yang sama, 5 menit. Pukul 20.00, tepat saat lalu lintas melonjak, semua kunci itu kedaluwarsa bersamaan.

  Dalam dua detik, basis data Katalog menerima sekitar 40.000 kueri. Koneksi habis, dan halaman produk menampilkan _error_ selama empat menit. Perbaikannya ada dua: TTL diberi variasi acak, dan hanya satu proses yang boleh mengisi ulang satu kunci. Tim juga menambahkan aturan bahwa pemanasan _cache_ selesai minimal 30 menit sebelum promo, dengan TTL yang lebih panjang dari durasi promo.
]

@kode-12-cache menerapkan kedua perbaikan itu dengan redis-py. Variasi acak, atau _jitter_, membuat kunci kedaluwarsa pada waktu yang berbeda-beda. Kunci pengisi memakai perintah `SET` dengan opsi `nx` (hanya berhasil jika kunci belum ada), sehingga hanya satu proses yang membaca ke basis data. Proses lain menunggu sebentar, lalu membaca hasilnya dari _cache_.

#figure(
  ```python
  import asyncio
  import json
  import random
  from typing import Any

  import redis.asyncio as redis

  r = redis.from_url("redis://cache:6379", decode_responses=True)
  TTL_DASAR = 300  # detik


  def ttl_acak() -> int:
      return int(TTL_DASAR * random.uniform(0.8, 1.2))  # jitter 20%


  async def ambil_produk(produk_id: str) -> dict[str, Any]:
      kunci = f"produk:{produk_id}"
      kunci_isi = f"mengisi:{kunci}"
      for _ in range(40):  # menunggu paling lama sekitar 2 detik
          if (isi := await r.get(kunci)) is not None:
              return json.loads(isi)
          # hanya satu proses yang berhasil memasang kunci_isi
          if await r.set(kunci_isi, "1", nx=True, ex=10):
              try:
                  produk = await baca_dari_db(produk_id)
                  await r.set(kunci, json.dumps(produk), ex=ttl_acak())
                  return produk
              finally:
                  await r.delete(kunci_isi)
          await asyncio.sleep(0.05)  # proses lain sedang mengisi
      return await baca_dari_db(produk_id)  # menyerah, baca langsung
  ```,
  caption: [_Cache-aside_ dengan TTL acak dan kunci pengisi untuk mencegah _cache stampede_.],
  placement: auto,
) <kode-12-cache>

Kode itu juga menjaga dua kemungkinan buruk. Kunci pengisi punya TTL 10 detik, sehingga proses yang mati di tengah jalan tidak mengunci selamanya. Lalu, jika menunggu terlalu lama, fungsi menyerah dan membaca langsung ke basis data. Lebih baik satu permintaan lambat daripada pengguna menunggu tanpa batas. Versi produksi Lumbung juga menyimpan token acak di kunci pengisi dan hanya menghapusnya jika tokennya masih sama.

== Transactional Outbox

Setelah Pembayaran dipisah pada 2024, _service_ Pesanan harus melakukan dua hal saat pesanan dibuat. Ia menyimpan pesanan ke basis datanya, lalu mengirim _event_ `PesananDibuat` ke Kafka. Kode pertamanya terlihat wajar: simpan, _commit_, lalu kirim _event_.

Kode itu punya celah. Jika proses mati setelah _commit_ tetapi sebelum _event_ terkirim, pesanan tersimpan tanpa _event_. Pembayaran tidak pernah tahu ada tagihan. Jika urutannya dibalik, _event_ bisa terkirim untuk pesanan yang akhirnya gagal disimpan. Masalah ini disebut _dual write_: menulis ke dua sistem yang tidak berbagi transaksi. Di Lumbung, sekitar 40 pesanan per minggu tersangkut karena celah ini. Sebagian besar terjadi saat _deployment_ mematikan pod di tengah permintaan.

Pola Transactional Outbox menutup celah itu.#footnote[Chris Richardson, _Microservices Patterns_, Manning, 2018. Buku ini juga membahas Saga secara rinci.] _Service_ tidak mengirim _event_ langsung ke Kafka. Ia menulis _event_ ke tabel `outbox` di basis data yang sama, dalam transaksi yang sama dengan pesanan. Keduanya tersimpan bersama atau gagal bersama. Proses terpisah yang disebut _relay_ membaca tabel `outbox` lalu mengirim isinya ke Kafka. @gbr-12-outbox menunjukkan alurnya.

#gambar(
  arsitektur(
    spacing: (12mm, 10mm),
    store((0, 0.9), [`pesanan`]),
    store((1, 0.9), [`outbox`]),
    zona(((0, 0.9), (1, 0.9)), [Satu transaksi PostgreSQL], warna-garis: rgb("#b8661a")),
    svc((0.5, 2.2), [_Service_ Pesanan]),
    svc((2, 0.9), [_Relay_], ket: [_polling_ atau CDC]),
    antrean((3, 0.9), [Kafka], ket: [`pesanan.v1`]),
    svc((3, -0.2), [Pembayaran]),
    svc((3, 2.0), [Notifikasi]),
    edge((0.5, 2.2), (0, 0.9), "-|>", [INSERT], label-side: left),
    edge((0.5, 2.2), (1, 0.9), "-|>", [INSERT], label-side: right),
    edge((1, 0.9), (2, 0.9), "-|>", [baca], label-pos: 0.75),
    edge((2, 0.9), (3, 0.9), "-|>", [kirim]),
    edge((3, 0.9), (3, -0.2), "-|>"),
    edge((3, 0.9), (3, 2.0), "-|>"),
  ),
  [Transactional Outbox. Pesanan dan _event_-nya ditulis dalam satu transaksi. _Relay_ mengirim _event_ ke Kafka setelah transaksi berhasil, minimal sekali.],
  label: <gbr-12-outbox>,
)

@kode-12-outbox menunjukkan kedua sisinya. Fungsi `buat_pesanan` menulis pesanan dan baris `outbox` di dalam satu blok transaksi. Fungsi `jalankan_relay` memakai cara paling sederhana, yaitu _polling_: mengambil baris yang belum terkirim, mengirimnya, lalu menandainya terkirim. Cara lain, CDC, dibahas di akhir bab.

#figure(
  ```python
  async def buat_pesanan(
      sesi: AsyncSession, data: DataPesanan
  ) -> Pesanan:
      async with sesi.begin():  # satu transaksi untuk keduanya
          pesanan = Pesanan.baru(data)
          sesi.add(pesanan)
          await sesi.flush()  # supaya pesanan.id terisi
          sesi.add(Outbox(
              topik="pesanan.v1",
              kunci=str(pesanan.id),  # kunci partisi Kafka
              payload={"jenis": "PesananDibuat", "id": pesanan.id,
                       "total": pesanan.total, "versi": 1},
          ))
      return pesanan


  async def jalankan_relay(
      buat_sesi: async_sessionmaker[AsyncSession], produsen: Produsen
  ) -> None:
      while True:
          async with buat_sesi.begin() as sesi:
              kueri = (
                  select(Outbox)
                  .where(Outbox.terkirim_pada.is_(None))
                  .order_by(Outbox.id)
                  .limit(100)
                  .with_for_update(skip_locked=True)
              )
              baris = list((await sesi.scalars(kueri)).all())
              for b in baris:
                  await produsen.kirim(b.topik, b.kunci, b.payload)
                  b.terkirim_pada = datetime.now(UTC)
          if not baris:
              await asyncio.sleep(0.2)  # tidak ada event baru
  ```,
  caption: [Menulis pesanan dan _event_ dalam satu transaksi (atas), dan _relay_ yang mengirim _event_ ke Kafka (bawah).],
  placement: auto,
) <kode-12-outbox>

Perhatikan apa yang terjadi jika _relay_ mati setelah mengirim _event_ tetapi sebelum transaksinya di-_commit_. Baris itu belum bertanda terkirim, sehingga _relay_ berikutnya mengirimnya lagi. Outbox menjamin _event_ terkirim minimal sekali, bukan tepat sekali. Konsumen harus idempoten, seperti dibahas di #bab(8).

Klausa `SKIP LOCKED` membuat beberapa instans _relay_ bisa berjalan tanpa mengambil baris yang sama. Harganya, urutan antar-instans tidak dijamin. Lumbung menjalankan satu _relay_ aktif per basis data, karena urutan _event_ per pesanan penting. Baris yang sudah terkirim dihapus setelah tujuh hari oleh tugas terjadwal.

== Saga: transaksi yang tersebar

Outbox menjamin satu _service_ tidak kehilangan _event_. Namun checkout Lumbung melibatkan empat _service_. Pesanan membuat pesanan, Pembayaran menagih, Katalog mengurangi stok, dan Pengiriman memesan kurir. Tidak ada satu transaksi basis data yang bisa mencakup keempatnya.

Saga adalah cara menjalankan proses bisnis panjang sebagai rangkaian transaksi lokal. Setiap langkah melakukan _commit_ di _service_-nya sendiri. Jika satu langkah gagal, langkah sebelumnya tidak bisa di-_rollback_ karena sudah di-_commit_. Sebagai gantinya, setiap langkah punya kompensasi, yaitu aksi yang membatalkan efek bisnisnya. Pembayaran dikompensasi dengan pengembalian dana. Pengurangan stok dikompensasi dengan mengembalikan stok. Ide ini berasal dari makalah Hector Garcia-Molina dan Kenneth Salem tentang transaksi yang berjalan lama.#footnote[Hector Garcia-Molina dan Kenneth Salem, "Sagas", _Proceedings of the ACM SIGMOD International Conference on Management of Data_, 1987.]

Kompensasi berbeda dari _rollback_. Pengembalian dana tetap tercatat di mutasi rekening pembeli. Notifikasi "pembayaran berhasil" mungkin sudah terkirim. Saga memberi konsistensi _eventual_ (#bab(10)) dengan jejak yang terlihat, bukan atomisitas. Karena itu, tim produk dan tim Dukungan Pelanggan perlu tahu seperti apa pesanan yang "dibatalkan oleh sistem".

=== Koreografi atau orkestrasi

Ada dua cara mengatur langkah-langkah saga. Pada koreografi, tidak ada pengatur pusat. Setiap _service_ bereaksi pada _event_ dari _service_ lain. Pembayaran mendengar `PesananDibuat` lalu menerbitkan `PembayaranBerhasil`, yang didengar Katalog, dan seterusnya. Pada orkestrasi, satu komponen yang disebut orkestrator memegang alurnya. Ia memberi perintah ke setiap _service_, menunggu jawabannya, lalu memutuskan langkah berikutnya atau kompensasinya.

Lumbung memulai dengan koreografi pada 2024 karena terasa lebih sederhana. Empat bulan kemudian, tidak ada yang bisa menjawab "pesanan ini sedang di langkah mana?" tanpa membaca log empat _service_. Menambah pemeriksaan kecurangan berarti mengubah tiga _service_. Lumbung lalu pindah ke orkestrasi. Orkestrator checkout tinggal di _service_ Pesanan dan menyimpan status setiap saga di tabelnya sendiri. @gbr-12-saga menunjukkan alurnya saat pengiriman gagal.

#gambar(
  urutan(
    ("Orkestrator", "Pengiriman", "Katalog", "Pembayaran"),
    (
      ("Orkestrator", "Pembayaran", "tagih Rp248.000"),
      ("Pembayaran", "Orkestrator", "berhasil", "balas"),
      ("Orkestrator", "Katalog", "kurangi stok"),
      ("Katalog", "Orkestrator", "berhasil", "balas"),
      ("Orkestrator", "Pengiriman", "pesan kurir"),
      ("Pengiriman", "Orkestrator", "gagal: kurir penuh", "balas"),
      ("Orkestrator", "Katalog", "kompensasi: kembalikan stok"),
      ("Katalog", "Orkestrator", "selesai", "balas"),
      ("Orkestrator", "Pembayaran", "kompensasi: kembalikan dana"),
      ("Pembayaran", "Orkestrator", "selesai", "balas"),
    ),
    lebar-kolom: 32mm,
  ),
  [Saga checkout dengan orkestrasi. Saat Pengiriman gagal, orkestrator menjalankan kompensasi dengan urutan terbalik, lalu menandai pesanan dibatalkan.],
  label: <gbr-12-saga>,
)

Ada tiga aturan yang Lumbung pelajari dari saga ini. Pertama, kompensasi tidak boleh "gagal". Jika pengembalian dana gagal karena Pembayaran sedang mati, orkestrator mencobanya lagi sampai berhasil, sehingga kompensasi harus idempoten. Kedua, status saga harus tersimpan di basis data. Orkestrator yang mati di tengah jalan harus bisa melanjutkan dari langkah terakhir. Ketiga, urutan langkah dipilih dengan sengaja. Langkah yang tidak bisa dibatalkan, seperti menyerahkan barang ke kurir, diletakkan paling akhir.

=== Saga tidak punya isolasi

Transaksi basis data biasa menyembunyikan keadaan setengah jadi dari transaksi lain. Saga tidak bisa. Setelah langkah pembayaran selesai dan sebelum kurir dipesan, pesanan itu sudah terlihat oleh _service_ lain. Pada bulan pertama, pemasok di portal melihat pesanan baru dan mulai mengemas barang. Beberapa menit kemudian saga gagal, dan pesanan dibatalkan. Pemasok mengemas barang untuk pesanan yang tidak pernah ada.

Perbaikannya adalah status yang jujur. Selama saga berjalan, pesanan berstatus `DIPROSES`, dan portal pemasok tidak menampilkan pesanan dengan status itu. Pesanan baru muncul setelah statusnya `SIAP_DIKEMAS`, yaitu setelah semua langkah berhasil. Chris Richardson menyebut teknik ini _semantic lock_: status di dalam data memberi tahu pihak lain bahwa data itu belum boleh diandalkan.

#tradeoff(judul: [Kapan memakai koreografi])[
  Koreografi masih cocok untuk alur pendek dua atau tiga langkah tanpa kompensasi rumit, misalnya "pesanan dibayar, kirim notifikasi, perbarui poin loyalitas". Setiap _service_ cukup bereaksi pada satu _event_, dan tidak ada komponen pusat yang harus dijaga. Begitu alurnya punya kompensasi atau lebih dari tiga langkah, orkestrasi lebih mudah dipahami, diuji, dan dipantau. Harganya, orkestrator menjadi komponen penting yang harus selalu tersedia, dan logika alur terkumpul di satu tim.
]

== Data untuk analitik: CDC dan gudang data

Basis data produksi Lumbung dirancang untuk OLTP (_online transaction processing_). Bebannya berupa banyak transaksi kecil, dan masing-masing membaca atau menulis beberapa baris lewat indeks. Pertanyaan bisnis seperti "berapa penjualan beras per kota per minggu selama setahun?" termasuk OLAP (_online analytical processing_). Kuerinya sedikit, tetapi masing-masing memindai jutaan baris dan menjumlahkan beberapa kolom.

Kedua beban ini butuh bentuk penyimpanan yang berbeda. OLTP cocok dengan penyimpanan per baris. OLAP cocok dengan penyimpanan per kolom, karena kueri hanya membaca beberapa kolom dari tabel yang lebar. Kolom yang isinya mirip juga bisa dikompresi dengan sangat baik. Contoh gudang data kolumnar adalah BigQuery, Snowflake, Redshift, dan ClickHouse.

Pada Panen Raya 2023 di awal bab, seperempat beban basis data produksi berasal dari dasbor bisnis. Kueri analitik menghabiskan CPU dan memori yang dibutuhkan checkout. Memindahkan dasbor ke replika juga bukan jawaban penuh. Kueri panjang di replika bisa membuat replika tertinggal, atau dibatalkan oleh replika itu sendiri. Skema produksi juga tidak dirancang untuk analisis.

Sejak 2024, data Lumbung mengalir ke gudang data dengan jeda sekitar lima menit. Tim bisnis bebas menulis kueri seberat apa pun di sana, dan basis data produksi hanya melayani aplikasi. Jalur alirannya memakai _Change Data Capture_ (CDC).

CDC membaca log perubahan basis data secara langsung. Setiap INSERT, UPDATE, dan DELETE yang tercatat di _write-ahead log_ PostgreSQL diubah menjadi _event_ dan dikirim ke Kafka. Aplikasi tidak perlu diubah sama sekali. Alat yang paling dikenal untuk ini adalah Debezium, yang berjalan di atas Kafka Connect. Lumbung juga memakai jalur yang sama untuk menyalin perubahan produk ke OpenSearch, sehingga hasil pencarian mengikuti perubahan dalam hitungan detik.

Kelemahan CDC adalah bentuk _event_-nya. Yang dialirkan adalah baris tabel, bukan peristiwa bisnis. Konsumen yang membaca CDC dari tabel `pesanan` terikat pada skema internal tabel itu. Jika tim Pesanan mengganti nama kolom, konsumen ikut rusak. Ini persis jenis _coupling_ yang ingin dihindari saat memisahkan _service_.

Karena itu Lumbung memakai satu aturan. CDC dari tabel internal hanya boleh dipakai oleh tim pemilik tabel dan oleh gudang data, yang punya lapisan transformasi sendiri. _Service_ lain membaca _event_ bisnis dari tabel `outbox`. Debezium bisa menjadi _relay_ untuk tabel itu, sehingga Outbox dan CDC bekerja bersama: aplikasi menulis _event_ yang bermakna, dan CDC mengantarnya tanpa _polling_.

#ai-corner(judul: [Indeks vektor juga sebuah salinan data])[
  Pencarian semantik Lumbung ("bumbu rendang untuk 10 orang") menyimpan _embedding_ deskripsi produk, yaitu deretan angka yang mewakili makna teks, di pgvector. Indeks ini adalah salinan data Katalog, sama seperti _cache_ atau indeks OpenSearch. Semua masalah salinan berlaku: isinya bisa basi dan masih menyimpan produk yang sudah dihapus.

  Lumbung mengisinya lewat CDC. _Worker_ membaca perubahan tabel produk, membuat _embedding_ baru, lalu menulisnya ke pgvector. Ada tiga keputusan yang membuat jalur ini murah dan benar. Pertama, _embedding_ hanya dihitung ulang jika teksnya berubah. Stok dan harga berubah sekitar 500.000 kali per hari, sementara nama dan deskripsi hanya berubah sekitar 15.000 kali. Setiap baris menyimpan _hash_ dari teks yang di-_embed_, dan _worker_ melewati perubahan yang _hash_-nya sama. Kedua, _event_ DELETE ikut diproses, sehingga produk yang dihapus tidak muncul lagi di pencarian. Ketiga, setiap baris menyimpan versi model _embedding_. Saat model diganti, Lumbung mengisi kolom baru di latar belakang untuk 600.000 produk, lalu memindahkan pencarian ke kolom itu setelah selesai. #bab(19) membahas _pipeline ingestion_ secara lengkap.
]

#daftar-periksa(
  [Untuk setiap basis data baru yang diusulkan, siapa yang akan mencadangkan, memulihkan, dan memantaunya?],
  [Bacaan mana yang boleh dilayani replika, dan bacaan mana yang harus melihat tulisan terakhir pengguna?],
  [Untuk setiap data yang di-_cache_, berapa lama data itu boleh basi, dan siapa yang memutuskan angka itu?],
  [Apakah TTL _cache_ diberi variasi acak, dan apakah ada perlindungan terhadap _cache stampede_?],
  [Apakah ada kode yang menulis ke basis data lalu mengirim _event_ secara terpisah (_dual write_)?],
  [Untuk setiap saga, apa kompensasi setiap langkah, dan apakah kompensasi itu idempoten?],
  [Apakah ada _service_ lain yang membaca tabel internal Anda lewat CDC?],
  [Apakah ada kueri analitik yang masih berjalan di basis data produksi?],
)

#latihan(
  [Ambil satu halaman di aplikasi Anda yang menampilkan data setelah pengguna menyimpan sesuatu. Apa yang terjadi jika halaman itu membaca dari replika yang tertinggal 2 detik? Pilih salah satu dari tiga cara di subbab replikasi dan jelaskan alasannya.],
  [Ubah @kode-12-cache agar kunci pengisi memakai token acak dan hanya dihapus oleh pemiliknya. Mengapa penghapusan biasa bisa berbahaya jika pembacaan basis data butuh lebih dari 10 detik?],
  [Gambar sequence diagram saga checkout dengan koreografi untuk kasus yang sama seperti @gbr-12-saga. Bandingkan jumlah _event_ dan jumlah _service_ yang harus tahu tentang kompensasi.],
  [Tulis ADR untuk memilih kunci _shard_ tabel pesanan: `pemasok_id`, `pembeli_id`, atau `id` pesanan. Untuk setiap pilihan, kueri apa yang menjadi mahal?],
  [Cari satu tempat di sistem Anda yang menulis ke basis data lalu mengirim pesan ke antrean. Rancang ulang dengan Transactional Outbox, termasuk cara membersihkan baris lama.],
)

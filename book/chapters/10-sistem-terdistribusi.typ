#import "../template.typ": *
#import "../components.typ": *
#import "../diagrams.typ": *

// Gambar besar yang boleh mengapung ke atas atau bawah halaman.
#let gambar-apung(isi, caption, label: none, placement: auto) = {
  let f = figure(muat(isi), caption: caption, kind: image, placement: placement)
  if label == none { f } else [#f #label]
}
#let gambar-bawah = gambar-apung.with(placement: bottom)

= Fundamental Sistem Terdistribusi <bab-10>

Dua bulan setelah Pembayaran dipisah menjadi _service_ sendiri pada 2024, Lumbung mengalami malam yang panjang. Penyedia dompet digital yang dipakai Pembayaran melambat. Panggilan yang biasanya selesai dalam 400 ms kini butuh 6 sampai 9 detik.

Pesanan memanggil Pembayaran dengan _timeout_ 5 detik, nilai bawaan pustaka httpx. Setelah 5 detik, Pesanan menyerah dan menampilkan "Pembayaran gagal, silakan coba lagi". Banyak pelanggan menekan tombol bayar sekali lagi. Padahal permintaan pertama tidak gagal. Permintaan itu hanya lambat, dan tetap berhasil di sisi penyedia beberapa detik kemudian. Malam itu, 212 pelanggan terdebit dua kali.

Saat Pesanan dan Pembayaran masih satu aplikasi, masalah ini tidak mungkin terjadi. Panggilan fungsi hanya punya dua hasil: berhasil, atau gagal dengan _exception_. Panggilan lewat jaringan punya hasil ketiga: tidak diketahui. Hampir semua kesulitan sistem terdistribusi berasal dari hasil ketiga ini.

Setelah bab ini, Anda akan bisa memilih nilai _timeout_ dengan alasan yang jelas, menjelaskan CAP dan PACELC dengan benar, dan memilih model konsistensi untuk setiap fitur. Anda juga akan bisa mengurutkan kejadian tanpa bergantung pada jam dinding, dan membuat _endpoint_ yang aman dipanggil ulang.

== Delapan asumsi yang salah

Pada 1990-an, L. Peter Deutsch dan rekan-rekannya di Sun Microsystems menyusun daftar asumsi yang sering dibuat programmer saat pertama kali membangun sistem terdistribusi. James Gosling kemudian menambahkan butir kedelapan. Daftar ini dikenal sebagai _fallacies of distributed computing_. Semua asumsi di bawah ini salah:

1. Jaringan andal.
2. Latensi nol.
3. _Bandwidth_ tidak terbatas.
4. Jaringan aman.
5. Topologi tidak berubah.
6. Ada satu administrator.
7. Biaya transportasi nol.
8. Jaringan seragam.

Saat dibaca, daftar ini terasa jelas. Masalahnya, kode yang kita tulis sering diam-diam mengandalkan asumsi tersebut. Panggilan `pembayaran.tagih()` terlihat persis seperti panggilan fungsi biasa. Tidak ada yang mengingatkan bahwa panggilan itu bisa hilang di tengah jalan, butuh 9 detik, atau dikirim ke alamat pod yang baru saja dipindahkan Kubernetes.

Akibat terbesarnya adalah kegagalan parsial. Di dalam satu proses, semua bagian hidup atau mati bersama. Di sistem terdistribusi, sebagian komponen bisa gagal sementara yang lain tetap berjalan. Lebih sulit lagi, komponen yang masih hidup sering tidak tahu bagian mana yang gagal.

@tbl-10-latensi memberi gambaran kasar tentang asumsi kedua. Pakai tabel ini untuk membandingkan, bukan untuk merencanakan kapasitas.

#figure(
  placement: auto,
  table(
    columns: (2.2fr, 1fr, 1.2fr),
    align: (left + horizon, right + horizon, right + horizon),
    [Operasi], [Perkiraan waktu], [Kelipatan panggilan fungsi],
    [Panggilan fungsi di dalam proses Python], [0,1 µs], [1×],
    [Membaca acak dari SSD NVMe], [100 µs], [1.000×],
    [GET ke Redis di jaringan yang sama], [0,5 ms], [5.000×],
    [Kueri PostgreSQL sederhana lewat indeks], [1–5 ms], [10.000–50.000×],
    [Panggilan HTTP antar-_service_ di satu klaster], [2–10 ms], [20.000–100.000×],
    [Pulang-pergi Jakarta–Singapura], [20 ms], [200.000×],
    [Pulang-pergi Jakarta–pantai timur Amerika Serikat], [250 ms], [2,5 juta×],
    [Token pertama dari API LLM], [0,3–2 detik], [3–20 juta×],
  ),
  caption: [Perkiraan orde besaran latensi. Angka nyata bergantung pada perangkat keras, beban, dan jarak; yang penting adalah perbandingannya.],
) <tbl-10-latensi>

Perhatikan lompatannya. Memindahkan satu panggilan fungsi ke balik jaringan membuatnya puluhan ribu kali lebih lambat. Sepuluh panggilan antar-_service_ yang berurutan di satu permintaan checkout bisa menghabiskan 100 ms hanya untuk perjalanan di jaringan, sebelum ada pekerjaan apa pun.

== Timeout: lambat atau mati?

Saat Pesanan menunggu jawaban Pembayaran, ada empat kemungkinan. Permintaan hilang sebelum sampai. Pembayaran sedang bekerja dengan lambat. Pembayaran sudah selesai, tetapi jawabannya hilang di jalan. Atau Pembayaran mati. Dari sisi Pesanan, keempatnya terlihat sama: tidak ada jawaban.

Tidak ada cara membedakan "lambat" dari "mati" hanya dengan menunggu. Satu-satunya alat yang Anda punya adalah batas waktu menunggu, yaitu _timeout_. _Timeout_ tidak memberi tahu apa yang terjadi. _Timeout_ hanya memberi tahu kapan Anda berhenti menunggu.

Memilih nilainya berarti menyeimbangkan dua risiko. _Timeout_ yang terlalu panjang membuat pemanggil menumpuk koneksi dan _worker_ yang menunggu, sehingga satu dependensi lambat bisa melumpuhkan pemanggilnya. _Timeout_ yang terlalu pendek membuang permintaan yang sebenarnya akan berhasil, dan setiap permintaan yang dibuang menambah satu hasil "tidak diketahui". Lumbung memakai tiga langkah:

1. Lihat distribusi latensi dependensi saat normal, terutama p99 dan p99,9 (#bab(2)).
2. Lihat anggaran waktu pemanggil. Berapa lama pelanggan masih mau menunggu di halaman checkout, dan berapa bagian dari waktu itu yang boleh dipakai Pembayaran?
3. Pilih nilai sedikit di atas p99,9 normal, selama masih muat di anggaran. Jika tidak muat, masalahnya ada di desain alur, bukan di angka _timeout_.

Setelah insiden debit ganda, p99,9 panggilan Pembayaran saat normal tercatat 900 ms. Lumbung memasang _timeout_ total 1,2 detik. Perubahan yang lebih penting ada di cara menafsirkan _timeout_. Pesanan tidak lagi menampilkan "pembayaran gagal". Pesanan menyimpan status `BELUM_DIKETAHUI`, menampilkan "kami sedang memastikan pembayaran Anda", lalu menanyakan status ke Pembayaran beberapa detik kemudian. @kode-10-timeout menunjukkan pemanggilnya.

#figure(
  ```python
  import asyncio

  import httpx

  # Batas per tahap: connect 0,3 detik; read, write, dan pool 1 detik.
  klien = httpx.AsyncClient(
      base_url="http://pembayaran.internal",
      timeout=httpx.Timeout(1.0, connect=0.3),
  )


  async def tagih(
      id_pesanan: str, jumlah: int, kunci: str
  ) -> dict[str, str]:
      try:
          # Batas total, karena timeout httpx hanya berlaku per tahap.
          async with asyncio.timeout(1.2):
              r = await klien.post(
                  "/pembayaran",
                  json={"id_pesanan": id_pesanan, "jumlah_rupiah": jumlah},
                  headers={"Idempotency-Key": kunci},
              )
              r.raise_for_status()
              return r.json()
      except (TimeoutError, httpx.TimeoutException):
          # Bukan gagal: hasilnya belum diketahui dan harus dicek ulang.
          return {"status": "BELUM_DIKETAHUI"}
  ```,
  caption: [Memanggil Pembayaran dengan _timeout_ per tahap dan batas total. Saat waktu habis, hasilnya dicatat sebagai belum diketahui.],
) <kode-10-timeout>

Batas total itu perlu karena _timeout_ `read` di httpx berlaku untuk setiap potongan data, bukan untuk seluruh respons. Server yang mengirim satu byte setiap 0,9 detik tidak akan pernah memicu _timeout_ 1 detik. Tanpa `asyncio.timeout()`, panggilan seperti itu bisa menahan pemanggilnya tanpa batas.

Dependensi juga perlu tahu kapan pemanggilnya menyerah. Jika Pesanan sudah berhenti menunggu, Pembayaran tidak perlu menyelesaikan pekerjaan yang jawabannya tidak akan dibaca. Teknik ini disebut _deadline propagation_: pemanggil mengirim sisa waktunya, dan setiap langkah di bawahnya memakai sisa itu sebagai batas. gRPC punya mekanisme _deadline_ bawaan untuk ini. Untuk HTTP, Lumbung mengirim sisa waktu dalam milidetik lewat _header_, bukan jam tenggat, karena jam antarmesin bisa berselisih. Topik _retry_ dan Circuit Breaker dibahas di #bab(13).

== CAP dan PACELC

Lumbung menyimpan data penting di lebih dari satu tempat, supaya satu mesin yang mati tidak menghentikan layanan. Salinan data ini disebut replika. Replika membawa masalah baru saat jaringan di antara mereka terputus.

Keadaan ketika dua kelompok mesin sama-sama hidup tetapi tidak bisa saling berkomunikasi disebut partisi jaringan. @gbr-10-partisi menunjukkan contohnya. Data stok cabai merah direplikasi di dua zona. Jaringan antarzona terputus selama 90 detik. Pada saat itu, pelanggan di zona 2 ingin membeli 3 kg cabai terakhir.

#gambar-bawah(
  arsitektur(
    spacing: (12mm, 7mm),
    aktor((0, 0), [Pelanggan A], name: <pa>),
    aktor((2, 0), [Pelanggan B], name: <pb>),
    svc((0, 1), [Replika zona 1], ket: [stok cabai: 3 kg], name: <n1>),
    svc((2, 1), [Replika zona 2], ket: [stok cabai: 3 kg], name: <n2>),
    bahaya((1, 1), [Jaringan putus], ket: [90 detik], name: <putus>),
    edge(<pa>, <n1>, "-|>", [beli 3 kg], label-side: left),
    edge(<pb>, <n2>, "-|>", [beli 3 kg]),
    edge(<n1>, <putus>, "--"),
    edge(<putus>, <n2>, "--"),
    keputusan((2, 2), [Terima pesanan B\ tanpa cek zona 1?], name: <q>),
    kotak((1, 2), [Tolak dulu], ket: [konsisten, tidak tersedia], name: <c>),
    bahaya((2, 3), [Terima], ket: [tersedia, bisa jual 6 kg], name: <a>),
    edge(<n2>, <q>, "-|>"),
    edge(<q>, <c>, "-|>", [pilih C], label-side: right),
    edge(<q>, <a>, "-|>", [pilih A]),
  ),
  [Partisi jaringan antara dua replika stok. Selama partisi, replika zona 2 harus memilih: menolak permintaan, atau melayaninya dengan risiko menjual stok yang sudah dijual zona 1.],
  label: <gbr-10-partisi>,
)

Replika zona 2 punya dua pilihan. Ia bisa menolak atau menunda pesanan sampai jaringan pulih. Data tetap konsisten, tetapi layanan tidak tersedia bagi pelanggan B. Ia juga bisa menerima pesanan berdasarkan data lokal. Layanan tetap tersedia, tetapi jika zona 1 juga menjual 3 kg yang sama, Lumbung menjual 6 kg cabai yang hanya ada 3 kg.

Eric Brewer mengajukan pilihan ini sebagai dugaan pada 2000. Seth Gilbert dan Nancy Lynch membuktikannya pada 2002, dan hasilnya dikenal sebagai teorema CAP.#footnote[Eric Brewer, "Towards Robust Distributed Systems", _keynote_ PODC, 2000. Seth Gilbert dan Nancy Lynch, "Brewer's Conjecture and the Feasibility of Consistent, Available, Partition-Tolerant Web Services", _ACM SIGACT News_, 2002.] Isinya: saat terjadi partisi, sistem tidak bisa sekaligus konsisten (setiap pembacaan melihat penulisan terakhir) dan tersedia (setiap permintaan ke mesin yang hidup mendapat jawaban yang bukan _error_).

CAP sering diringkas sebagai "pilih dua dari tiga". Ringkasan ini menyesatkan. Partisi bukan sesuatu yang bisa Anda pilih untuk tidak terjadi. Selama data Anda ada di lebih dari satu mesin, partisi akan terjadi. Pilihan antara C dan A hanya muncul saat partisi berlangsung. Brewer sendiri menulis koreksi atas ringkasan ini dua belas tahun kemudian.#footnote[Eric Brewer, "CAP Twelve Years Later: How the 'Rules' Have Changed", _IEEE Computer_, Februari 2012.]

=== PACELC: pilihan sehari-hari

Partisi jarang terjadi. Pilihan yang Anda hadapi setiap hari ada di saat jaringan normal. Daniel Abadi melengkapi CAP dengan PACELC: jika ada partisi (P), pilih antara ketersediaan (A) dan konsistensi (C); selain itu (E, _else_), pilih antara latensi (L) dan konsistensi (C).#footnote[Daniel Abadi, "Consistency Tradeoffs in Modern Distributed Database System Design", _IEEE Computer_, Februari 2012.]

Bagian kedua inilah yang paling sering dirasakan. Jika PostgreSQL menunggu replika mengonfirmasi setiap penulisan (replikasi sinkron), data aman di dua tempat, tetapi setiap penulisan lebih lambat. Jika tidak menunggu (replikasi asinkron), penulisan cepat, tetapi replika tertinggal beberapa milidetik sampai beberapa detik. Pembacaan dari replika bisa mengembalikan data lama.

Lumbung membuat pilihan berbeda untuk data yang berbeda:

- Stok dan pembayaran: konsistensi di kedua keadaan. Lebih baik menolak pesanan selama 90 detik daripada menjual barang yang tidak ada atau mendebit dua kali.
- Keranjang belanja: ketersediaan dan latensi. Pelanggan harus tetap bisa menambah barang. Jika dua salinan keranjang berbeda, isinya digabung setelah jaringan pulih.
- Halaman katalog: latensi. Harga yang tertinggal beberapa detik di halaman daftar masih bisa diterima, karena harga dicek ulang ke sumbernya saat checkout.

== Model konsistensi

Kata "konsisten" dipakai untuk banyak hal. Model konsistensi adalah kontrak antara penyimpanan data dan program yang memakainya. Kontrak itu menjawab satu pertanyaan: setelah ada beberapa penulisan, nilai apa saja yang boleh dikembalikan oleh pembacaan? @gbr-10-spektrum mengurutkan model yang paling sering Anda temui, dari yang paling kuat sampai yang paling lemah.

#gambar(
  arsitektur(
    spacing: (8mm, 3mm),
    kotak((1, 0), [Linearizable], ket: [voucher sekali pakai], width: 46mm),
    kotak((1, 1), [Sequential], ket: [urutan perubahan harga satu produk], width: 46mm),
    kotak((1, 2), [Causal], ket: [balasan muncul setelah ulasannya], width: 46mm),
    kotak((1, 3), [Jaminan sesi], ket: [pemasok melihat harga barunya], width: 46mm),
    kotak((1, 4), [Eventual], ket: [label "terjual 1,2 rb"], width: 46mm),
    edge((0, 0), (0, 4), "<|-|>", stroke: 1pt + warna.aksen),
    node((-1, 0), inset: 0pt, align(right, text(fill: warna.aksen, weight: "semibold")[Lebih kuat\ #text(fill: warna.abu, weight: "regular")[lebih lambat, sering menolak]])),
    node((-1, 4), inset: 0pt, align(right, text(fill: warna.aksen, weight: "semibold")[Lebih lemah\ #text(fill: warna.abu, weight: "regular")[lebih cepat, tetap melayani]])),
  ),
  [Spektrum model konsistensi dengan contoh fitur Lumbung. Urutan ini disederhanakan. Jaminan sesi biasanya dipasang di atas model yang lebih lemah.],
  label: <gbr-10-spektrum>,
)

Linearizable adalah model terkuat.#footnote[Maurice Herlihy dan Jeannette Wing, "Linearizability: A Correctness Condition for Concurrent Objects", _ACM TOPLAS_, 1990.] Sistem berperilaku seolah-olah hanya ada satu salinan data. Begitu sebuah penulisan selesai, setiap pembacaan sesudahnya, oleh siapa pun, melihat nilai itu. Di Lumbung, voucher sekali pakai butuh model ini. Jika dua pod mencoba memakai voucher yang sama pada saat bersamaan, tepat satu yang boleh berhasil. Lumbung mendapatkannya dengan satu perintah `UPDATE voucher SET dipakai = true WHERE kode = :kode AND dipakai = false` di server utama PostgreSQL. Jaminan ini hilang jika aplikasi membaca status voucher dari replika, lalu memutuskan berdasarkan hasil itu.

Sequential lebih lemah. Semua pembaca melihat urutan perubahan yang sama, tetapi tidak harus pada saat yang sama. Perubahan harga satu produk di Lumbung dikirim lewat Kafka dengan kunci `id_produk`. Semua _cache_ menerapkan perubahan dalam urutan yang sama, walaupun _cache_ yang satu bisa tertinggal sedetik dari yang lain.

Causal hanya menjaga urutan untuk kejadian yang saling berhubungan. Balasan pemasok untuk sebuah ulasan tidak boleh muncul sebelum ulasannya. `PesananDibatalkan` tidak boleh diproses sebelum `PesananDibuat`. Dua ulasan dari dua pelanggan yang tidak saling berhubungan boleh terlihat dalam urutan berbeda di halaman yang berbeda.

Jaminan sesi berlaku untuk satu pengguna.#footnote[Douglas B. Terry dkk., "Session Guarantees for Weakly Consistent Replicated Data", _PDIS_, 1994.] Dua yang paling berguna adalah _read-your-writes_ dan _monotonic reads_. _Read-your-writes_ berarti pengguna selalu melihat perubahannya sendiri. Pemasok yang baru mengubah harga harus melihat harga baru saat halamannya dimuat ulang, walaupun pembeli lain masih melihat harga lama sedetik lagi. _Monotonic reads_ berarti pengguna tidak pernah melihat data mundur. Tanpa jaminan ini, pelanggan bisa melihat status "dikirim", menekan muat ulang, lalu melihat "dikemas" karena permintaannya jatuh ke replika yang tertinggal. Cara mendapatkan jaminan ini di replikasi basis data dibahas di #bab(12).

Eventual adalah model paling lemah. Jika tidak ada penulisan baru, semua salinan pada akhirnya akan sama. Selama menunggu, pembacaan boleh mengembalikan apa saja yang pernah ditulis. Label "terjual 1,2 rb", jumlah ulasan, dan indeks pencarian di Lumbung cukup memakai model ini.

Jadi, pilih model per fitur, bukan per sistem. Satu fitur pun bisa memakai dua model. Halaman produk menampilkan "tersisa 3" dari replika, dan model _eventual_ cukup untuk itu. Saat pelanggan menekan tombol bayar, stok dicek ulang di server utama dengan model linearizable. Pembacaan yang murah dipakai untuk tampilan, dan pembacaan yang mahal hanya untuk keputusan.

#tradeoff(judul: [Konsistensi kuat atau lemah])[
  Model yang kuat membuat kode aplikasi sederhana. Anda tidak perlu memikirkan data lama atau konflik. Harganya ada dua, seperti yang sudah Anda lihat di CAP dan PACELC: latensi, karena setiap penulisan menunggu koordinasi, dan penolakan saat partisi.

  Model yang lemah cepat dan tetap menjawab saat jaringan bermasalah. Kerumitannya pindah ke aplikasi: penggabungan konflik, layar yang menampilkan data lama, dan _bug_ yang hanya muncul saat beban tinggi. Pilihan yang paling sering tepat adalah model kuat untuk sedikit data yang menyangkut uang dan stok, dan model lemah untuk sisanya. Tambahkan jaminan sesi supaya pengguna tidak bingung dengan perubahannya sendiri.
]

== Waktu dan jam

Setiap server punya jam sendiri. Jam itu digerakkan kristal kuarsa yang tidak pernah benar-benar tepat. Selisih kecil per detik menumpuk menjadi beberapa detik per minggu. Protokol NTP menyelaraskan jam secara berkala dengan server waktu. Di pusat data yang sehat, selisih antarserver biasanya beberapa milidetik. Saat NTP bermasalah, selisihnya bisa mencapai detik, dan jam bisa melompat mundur saat dikoreksi.

Ada dua akibat praktis. Pertama, jangan mengukur durasi dengan jam dinding. Pakai `time.monotonic()`, yang tidak pernah mundur. Kedua, jangan mengurutkan kejadian dari banyak mesin berdasarkan _timestamp_. Aturan "penulisan dengan _timestamp_ terbaru menang" bisa membuang penulisan yang sebenarnya terjadi belakangan, hanya karena jam mesinnya tertinggal.

Lumbung belajar ini saat Panen Raya 2024. Harga promo dijadwalkan mulai pukul 20.00.00. Satu pod punya jam yang 4 detik lebih cepat, sehingga mulai memberi harga promo pukul 19.59.56. Dalam 4 detik itu, 37 pesanan mendapat harga promo, dan tangkapan layarnya beredar di media sosial. Sejak itu, waktu mulai promo dicek terhadap jam basis data, yaitu fungsi `now()` di PostgreSQL, sebagai satu sumber waktu. Bagas juga memasang peringatan yang berbunyi jika selisih jam sebuah node melebihi 100 ms.

=== Jam logis Lamport

Jika jam dinding tidak bisa dipercaya untuk urutan, apa yang bisa? Leslie Lamport menjawabnya pada 1978 dengan jam logis.#footnote[Leslie Lamport, "Time, Clocks, and the Ordering of Events in a Distributed System", _Communications of the ACM_, 1978.] Jam logis bukan jam. Ia hanya penghitung, dan hanya punya tiga aturan:

1. Sebelum setiap kejadian lokal, tambah penghitung dengan satu.
2. Saat mengirim pesan, sertakan nilai penghitung.
3. Saat menerima pesan, setel penghitung ke nilai terbesar antara milik sendiri dan milik pengirim, lalu tambah satu.

@gbr-10-lamport menunjukkan aturan ini pada tiga _service_ Lumbung. Sebelum pesan pertama, penghitung Pesanan bernilai 1, Pembayaran 5, dan Notifikasi 3.

#gambar(
  urutan(
    ("Pesanan", "Pembayaran", "Notifikasi"),
    (
      ("Pesanan", "Pembayaran", "tagih (L=2 → 6)"),
      ("Pembayaran", "Notifikasi", "PembayaranDiterima (L=7 → 8)"),
      ("Pembayaran", "Pesanan", "berhasil (L=8 → 9)", "balas"),
    ),
    lebar-kolom: 44mm,
    tinggi-baris: 9mm,
  ),
  [Jam Lamport pada tiga _service_. Angka pertama adalah nilai saat dikirim, angka kedua nilai penerima setelah aturan ketiga diterapkan.],
  label: <gbr-10-lamport>,
)

Jam Lamport menjamin satu hal. Jika kejadian A menyebabkan kejadian B, nilai A pasti lebih kecil dari nilai B. Kebalikannya tidak berlaku. Nilai yang lebih kecil tidak berarti kejadian itu menyebabkan yang lain; keduanya bisa saja terjadi bersamaan tanpa saling tahu. Untuk mendeteksi kejadian yang bersamaan, sistem memakai _vector clock_, yang menyimpan satu penghitung untuk setiap node. @kode-10-lamport menunjukkan jam Lamport dalam kode.

#figure(
  ```python
  from dataclasses import dataclass


  @dataclass
  class JamLamport:
      nilai: int = 0

      def kejadian_lokal(self) -> int:
          self.nilai += 1
          return self.nilai

      def kirim(self) -> int:
          return self.kejadian_lokal()  # dikirim bersama pesan

      def terima(self, nilai_pengirim: int) -> int:
          self.nilai = max(self.nilai, nilai_pengirim) + 1
          return self.nilai
  ```,
  caption: [Jam logis Lamport. Nilainya bukan waktu, melainkan urutan yang konsisten dengan sebab-akibat.],
) <kode-10-lamport>

Anda jarang perlu menulis kode ini sendiri. Yang lebih sering terjadi, Anda memakai sistem yang sudah menyediakan urutan. _Offset_ Kafka memberi urutan per partisi. Nomor urut transaksi di basis data memberi urutan per basis data. Yang perlu Anda ingat adalah batasnya. _Offset_ Kafka tidak mengurutkan _event_ di partisi yang berbeda. Karena itu semua _event_ untuk satu pesanan harus memakai kunci yang sama, supaya masuk ke partisi yang sama.

== Idempotensi dan idempotency key

Kembali ke insiden debit ganda. Akar masalahnya: permintaan "debit pelanggan ini Rp185.000" dikirim dua kali, dan Pembayaran menjalankan keduanya. Operasi disebut idempoten jika menjalankannya berkali-kali memberi efek yang sama dengan menjalankannya sekali.

Spesifikasi HTTP menyebut GET, PUT, dan DELETE sebagai metode idempoten. POST tidak.#footnote[R. Fielding, M. Nottingham, dan J. Reschke (ed.), RFC 9110, "HTTP Semantics", IETF, 2022.] Membuat pembayaran adalah POST, sehingga idempotensinya harus dibangun sendiri. Caranya adalah kunci idempotensi (_idempotency key_). Klien membuat satu nilai unik untuk setiap niat membayar, misalnya UUID yang dibuat saat halaman checkout dibuka. Klien mengirim nilai itu di _header_ `Idempotency-Key` pada setiap percobaan, termasuk percobaan ulang. _Header_ ini dipopulerkan oleh Stripe dan sudah diusulkan menjadi standar di IETF.

Server memperlakukan kunci itu dengan empat aturan:

1. Kunci belum pernah terlihat: catat kunci dengan status "diproses" dan sidik isi permintaan (_hash_ dari isinya), kerjakan, lalu simpan responsnya.
2. Kunci sudah selesai dan sidiknya sama: kembalikan respons yang tersimpan tanpa mengerjakan ulang.
3. Kunci sudah ada tetapi sidiknya berbeda: tolak dengan 422. Klien memakai ulang kunci untuk permintaan lain, dan itu _bug_ di klien.
4. Kunci masih diproses: jawab 409, dan klien mencoba lagi sebentar kemudian.

@gbr-10-idempotensi menunjukkan skenario yang menimpa Lumbung, kali ini dengan kunci idempotensi.

#gambar-apung(
  urutan(
    ("Pesanan", "Pembayaran", "Basis data", "Dompet digital"),
    (
      ("Pesanan", "Pembayaran", "POST, kunci K"),
      ("Pembayaran", "Basis data", "klaim K: diproses"),
      ("Pembayaran", "Dompet digital", "debit Rp185.000, kunci K"),
      ("Dompet digital", "Pembayaran", "berhasil (7 detik)", "balas"),
      ("Pembayaran", "Basis data", "K selesai + respons"),
      ("Pembayaran", "Pesanan", "201 (terlambat)", "balas"),
      ("Pesanan", "Pembayaran", "coba ulang, kunci K"),
      ("Pembayaran", "Basis data", "cari K"),
      ("Basis data", "Pembayaran", "selesai + respons", "balas"),
      ("Pembayaran", "Pesanan", "201 yang sama", "balas"),
    ),
    lebar-kolom: 33mm,
  ),
  [Percobaan ulang dengan kunci idempotensi. Respons pertama tiba setelah Pesanan menyerah. Percobaan kedua mendapat respons yang tersimpan, sehingga pelanggan hanya terdebit sekali.],
  label: <gbr-10-idempotensi>,
)

@kode-10-idempotensi menunjukkan versi sederhana di FastAPI. Kunci disimpan di tabel PostgreSQL dengan batasan unik, sehingga dua permintaan yang tiba bersamaan tidak bisa sama-sama menang.

#figure(
  placement: auto,
  ```python
  import hashlib
  from typing import Annotated, Any

  from fastapi import Depends, FastAPI, Header, HTTPException
  from sqlalchemy.dialects.postgresql import insert
  from sqlalchemy.ext.asyncio import AsyncSession

  from lumbung.pembayaran.db import KunciIdempotensi, ambil_sesi
  from lumbung.pembayaran.dompet import PermintaanBayar, debit

  app = FastAPI()


  @app.post("/pembayaran", status_code=201)
  async def buat_pembayaran(
      data: PermintaanBayar,
      idempotency_key: Annotated[str, Header(max_length=64)],
      sesi: Annotated[AsyncSession, Depends(ambil_sesi)],
  ) -> dict[str, Any]:
      sidik = hashlib.sha256(data.model_dump_json().encode()).hexdigest()
      klaim = (
          insert(KunciIdempotensi)
          .values(kunci=idempotency_key, sidik=sidik, status="diproses")
          .on_conflict_do_nothing(index_elements=["kunci"])
          .returning(KunciIdempotensi.kunci)
      )
      baru = (await sesi.execute(klaim)).scalar_one_or_none() is not None
      await sesi.commit()  # klaim harus terlihat oleh permintaan lain

      catatan = await sesi.get(KunciIdempotensi, idempotency_key)
      if not baru:
          if catatan.sidik != sidik:
              raise HTTPException(422, "Kunci dipakai untuk isi berbeda")
          if catatan.status == "diproses":
              raise HTTPException(409, "Permintaan sama sedang diproses")
          return catatan.respons  # jawaban lama, tanpa debit ulang

      respons = await debit(data, kunci=idempotency_key)
      catatan.status, catatan.respons = "selesai", respons
      await sesi.commit()
      return respons
  ```,
  caption: [_Endpoint_ pembayaran dengan kunci idempotensi. FastAPI membaca parameter `idempotency_key` dari _header_ `Idempotency-Key`.],
) <kode-10-idempotensi>

Ada tiga hal yang tidak terlihat di kode ini, tetapi penting di produksi. Pertama, kunci sebaiknya berlaku per pelanggan, supaya kunci milik satu pelanggan tidak bisa bentrok dengan milik pelanggan lain. Kedua, kunci punya masa berlaku, misalnya 24 jam, lalu dihapus. Ketiga, Pembayaran meneruskan kunci yang sama ke penyedia dompet digital. Jika proses mati setelah klaim tetapi sebelum status menjadi "selesai", proses pemulihan bisa mencoba debit lagi dengan kunci yang sama tanpa risiko debit ganda. Brandur Leach menulis panduan rinci untuk pola ini di PostgreSQL, termasuk cara menangani proses yang mati di tengah jalan.#footnote[Brandur Leach, "Implementing Stripe-like Idempotency Keys in Postgres", brandur.org, 2017.]

=== Mitos exactly-once

Beberapa produk mengiklankan _exactly-once_, misalnya Kafka dan antrean FIFO di Amazon SQS. Label itu mudah dibaca sebagai janji bahwa setiap pesan sampai tepat sekali. Lewat jaringan yang bisa kehilangan pesan, janji seperti itu tidak bisa ditepati. Pengirim yang tidak menerima konfirmasi tidak tahu apakah pesannya hilang atau konfirmasinya yang hilang. Ia harus memilih: kirim ulang dan berisiko ganda, atau tidak mengirim ulang dan berisiko hilang.

Yang bisa dicapai adalah efek tepat sekali: pengiriman _at-least-once_ ditambah pemrosesan idempoten. Fitur _exactly-once_ di Kafka pun hanya berlaku untuk alur baca, proses, dan tulis yang seluruhnya terjadi di dalam Kafka. Begitu efeknya keluar dari Kafka, misalnya mendebit dompet atau mengirim email, Anda kembali butuh idempotensi seperti di @kode-10-idempotensi atau di konsumen idempoten pada #bab(8).

== Konsensus: pakai yang sudah ada

Beberapa masalah menuntut beberapa mesin menyepakati satu nilai, walaupun ada mesin yang mati dan pesan yang terlambat. Siapa _leader_ saat ini? Konfigurasi mana yang terbaru? Apakah transaksi ini sudah _commit_? Masalah ini disebut konsensus. Kedengarannya sederhana, tetapi algoritma yang benar terkenal sulit dibuat.

Raft adalah algoritma konsensus yang dirancang Diego Ongaro dan John Ousterhout supaya lebih mudah dipahami daripada pendahulunya, Paxos.#footnote[Diego Ongaro dan John Ousterhout, "In Search of an Understandable Consensus Algorithm", _USENIX ATC_, 2014.] Satu node dipilih menjadi _leader_. Semua penulisan lewat _leader_. Penulisan dianggap sah setelah disimpan oleh mayoritas node. Klaster tiga node tetap berjalan jika satu node mati, dan klaster lima node tetap berjalan jika dua node mati. Saat partisi, sisi yang berisi minoritas berhenti menerima penulisan. Dalam bahasa CAP, Raft memilih konsistensi.

Mengapa harus mayoritas? Ambil contoh klaster lima node yang terbelah menjadi kelompok dua dan tiga node. Hanya kelompok tiga yang punya mayoritas, sehingga hanya kelompok itu yang boleh memilih _leader_ dan menerima penulisan. Kelompok dua menunggu sampai jaringan pulih. Tanpa aturan mayoritas, kedua kelompok bisa sama-sama memilih _leader_ dan menerima penulisan yang saling bertentangan. Keadaan ini disebut _split brain_, dan memperbaikinya hampir selalu butuh campur tangan manusia. Karena itu klaster konsensus memakai jumlah node ganjil. Klaster empat node hanya tahan satu node mati, sama seperti klaster tiga node, tetapi lebih mahal.

Saran saya sederhana: jangan menulis algoritma konsensus sendiri. Pakai sistem yang sudah menerapkannya dan sudah diuji bertahun-tahun. etcd, tempat Kubernetes menyimpan seluruh keadaannya, memakai Raft. Kafka sejak versi 4.0 hanya memakai mode KRaft, yaitu konsensus berbasis Raft di dalam Kafka sendiri, dan tidak lagi butuh ZooKeeper. Di Lumbung, penjadwal tugas harian memilih satu pod sebagai pelaksana lewat objek Lease milik Kubernetes, yang pada akhirnya bersandar pada etcd. Namun kunci apa pun yang punya masa berlaku, entah Lease atau kunci di Redis, bisa kedaluwarsa saat pemegangnya tertahan. Insiden berikut menunjukkan akibatnya.

#insiden(judul: [Pencairan dana pemasok yang terkirim dua kali])[
  Tugas pencairan dana pemasok berjalan setiap malam di dua pod. Agar hanya satu yang bekerja, tim memakai kunci Redis berumur 60 detik yang terus diperpanjang.

  Suatu malam, pod pertama memanggil API bank tanpa _timeout_ dan tertahan 75 detik. Kuncinya kedaluwarsa, dan pod kedua mengambil alih. Saat panggilan bank selesai, pod pertama melanjutkan daftarnya karena merasa masih memegang kunci. Sebanyak 61 pemasok menerima pencairan ganda, dan tim keuangan butuh dua minggu untuk menariknya kembali.

  Perbaikannya ada tiga. Setiap panggilan ke bank diberi _timeout_. Setiap pengambilan kunci menghasilkan nomor yang selalu naik, disebut _fencing token_, dan tabel pencairan menolak penulisan dengan nomor lebih kecil dari nomor terakhir.#footnote[Martin Kleppmann menjelaskan mengapa kunci terdistribusi tanpa _fencing token_ tidak aman dalam "How to do distributed locking", martin.kleppmann.com, 2016.] Setiap pencairan juga dikirim ke bank dengan kunci idempotensi `id_pemasok` ditambah tanggal.
]

#ai-corner(judul: [Panggilan LLM adalah panggilan jaringan yang paling lambat])[
  Di @tbl-10-latensi, panggilan LLM ada di baris paling bawah. Semua isi bab ini berlaku untuknya, dengan tiga tambahan. Pertama, _timeout_ untuk _streaming_ perlu dipecah. Lumbung memakai tiga batas: token pertama dalam 4 detik, jeda antartoken paling lama 5 detik, dan seluruh jawaban dalam 60 detik (kodenya ada di #bab(13)). Satu _timeout_ 30 detik tidak bisa membedakan penyedia yang macet dari jawaban panjang yang sedang mengalir.

  Kedua, _agent_ adalah program yang membiarkan model memilih dan memanggil fungsi, yang disebut _tool_ (#bab(20)). _Tool_ yang sama bisa terpanggil dua kali, karena orkestrator mencoba ulang setelah _timeout_ atau model meminta aksi yang sama sekali lagi. _Tool_ yang punya efek, seperti mengajukan pengembalian dana, harus idempoten. Kunci idempotensinya perlu berasal dari niat bisnisnya, misalnya id pesanan ditambah jenis aksi. Id panggilan dari model tidak cukup, karena model yang meminta ulang menghasilkan id baru.

  Ketiga, Tanya Lumbung memakai RAG: sebelum menjawab, ia mengambil potongan dokumen yang relevan dari sebuah indeks (#bab(19)). Indeks ini memakai konsistensi _eventual_: kebijakan yang baru diubah baru bisa ditemukan setelah dokumennya diindeks ulang. Karena itu jawaban selalu menampilkan tanggal pembaruan dokumen sumbernya.
]

#daftar-periksa(
  [Apakah setiap panggilan jaringan punya _timeout_ eksplisit, dan apakah nilainya berasal dari data latensi dependensi?],
  [Saat _timeout_ terjadi, apakah sistem mencatat hasilnya sebagai "belum diketahui", bukan "gagal"?],
  [Untuk setiap data penting, apa pilihannya saat partisi: menolak, atau tetap melayani dan menggabungkan belakangan?],
  [Model konsistensi apa yang dibutuhkan setiap fitur, dan apakah penyimpanan datanya benar-benar memberikannya?],
  [Apakah ada logika yang mengurutkan kejadian dari banyak mesin memakai jam dinding?],
  [Apakah setiap _endpoint_ POST yang mengubah uang atau stok menerima kunci idempotensi?],
  [Apakah ada kunci terdistribusi yang dipakai tanpa _fencing token_?],
  [Apakah tim memakai sistem konsensus yang sudah ada, bukan membuat sendiri?],
)

#block(breakable: false)[#latihan(
  [Gambar ulang @gbr-10-partisi untuk keranjang belanja. Pilihan mana yang Anda ambil? Bagaimana dua isi keranjang yang berbeda digabung setelah jaringan pulih?],
  [Pilih satu dependensi di sistem Anda. Cari p50, p99, dan p99,9 latensinya. Tentukan nilai _timeout_ dan tuliskan alasannya dalam tiga kalimat.],
  [@kode-10-idempotensi punya celah. Jika proses mati setelah klaim tetapi sebelum status "selesai", kunci tertahan di status "diproses" selamanya. Rancang proses pemulihannya.],
  [Hitung nilai jam Lamport untuk tiga _service_ yang saling mengirim lima pesan. Temukan dua kejadian dengan nilai berbeda yang sebenarnya tidak saling memengaruhi.],
)]

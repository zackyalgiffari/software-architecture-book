#import "../template.typ": *
#import "../components.typ": *
#import "../diagrams.typ": *

= Resilience dan Scalability <bab-13>

Panen Raya 2024 dibuka pukul 20.00. Tujuh menit kemudian, API salah satu mitra kurir mulai menjawab dalam 25 detik, padahal biasanya 300 ms. _Service_ Pengiriman memanggil API itu untuk menghitung ongkos kirim di halaman checkout.

Tidak ada komponen yang mati. Semua panggilan akhirnya dijawab. Namun dalam empat menit, checkout Lumbung berhenti melayani siapa pun, termasuk pembeli yang memilih kurir lain. Semua _worker_ Pengiriman sedang menunggu mitra yang lambat. _Service_ Pesanan menunggu Pengiriman. Aplikasi mobile yang tidak sabar mengirim ulang permintaan, sehingga antrean makin panjang.

Dependensi yang lambat ternyata lebih berbahaya daripada dependensi yang mati. Dependensi yang mati gagal dengan cepat. Dependensi yang lambat menahan sumber daya pemanggilnya sampai habis.

Ketahanan (_resilience_) adalah kemampuan sistem tetap melayani saat sebagian komponennya bermasalah. Skalabilitas adalah kemampuan sistem tetap cepat saat bebannya naik. Setelah bab ini, Anda akan bisa memasang _timeout_, _retry_, dan Circuit Breaker tanpa memperparah gangguan. Anda juga akan bisa membatasi kerusakan dengan Bulkhead dan _load shedding_, menerapkan _rate limiting_, dan menghitung kapasitas untuk lonjakan seperti Panen Raya.

== Timeout berlapis

_Timeout_ adalah batas waktu menunggu jawaban. Insiden di awal bab terjadi karena panggilan ke mitra kurir memakai _timeout_ 30 detik. Setiap panggilan yang lambat menahan satu koneksi dan satu slot _worker_ selama setengah menit.

#bab(10) membahas cara memilih nilai _timeout_ untuk satu panggilan. Di sistem dengan banyak lapisan, ada aturan tambahan: _timeout_ lapisan dalam harus lebih pendek daripada lapisan luar. Misalkan gateway menyerah setelah 5 detik, tetapi Pesanan masih menunggu Pengiriman sampai 10 detik. Pesanan terus bekerja untuk permintaan yang sudah ditinggalkan pengguna. Pekerjaan itu sia-sia, tetapi tetap memakan kapasitas.

Lumbung menyusun _timeout_ checkout sebagai anggaran waktu. Gateway memberi 3 detik. Pesanan memakai paling lama 2,5 detik, dan dari situ memberi Pengiriman 900 ms untuk ongkos kirim. Pengiriman memberi mitra kurir 500 ms per percobaan. Sisa anggaran dikirim ke lapisan berikutnya lewat _header_, sehingga _service_ di hilir tahu kapan pemanggilnya akan menyerah (_deadline propagation_, #bab(10)).

_Timeout_ per tahap di httpx saja tidak cukup. Seperti dibahas di #bab(10), _timeout_ baca berlaku untuk setiap potongan data, bukan untuk seluruh respons. Karena itu Lumbung selalu memasang batas total dengan `asyncio.timeout()` di sekeliling panggilan, termasuk semua percobaan ulangnya.

== Retry tanpa badai

Banyak kegagalan di sistem terdistribusi bersifat sementara. Paket hilang, pod sedang dimulai ulang, atau _leader_ basis data sedang berganti. Mencoba ulang (_retry_) sering berhasil. Namun _retry_ juga alat yang paling mudah mengubah masalah kecil menjadi besar. Setiap _retry_ adalah beban tambahan yang datang tepat saat dependensi sedang kesulitan.

Lumbung memegang tiga aturan. Pertama, hanya _error_ sementara yang dicoba ulang: _timeout_, 503, dan 429. _Error_ 400 atau 404 tidak akan berubah jika diulang. Kedua, hanya operasi idempoten yang dicoba ulang (#bab(10)). Ketiga, jeda antarpercobaan bertambah secara eksponensial dan diberi variasi acak.

Aturan ketiga butuh penjelasan. Misalkan Pembayaran dimulai ulang, dan 1.000 klien gagal pada detik yang sama. Dengan _exponential backoff_ biasa, semua klien menunggu 1 detik, lalu 2, lalu 4. Beban tetap datang bergelombang, karena semua klien memakai jadwal yang sama. Marc Brooker dari AWS menunjukkan bahwa variasi acak, atau _jitter_, memecah gelombang ini.#footnote[Marc Brooker, "Exponential Backoff And Jitter", AWS Architecture Blog, 2015.] Pada strategi _full jitter_, setiap klien menunggu waktu acak antara nol dan batas eksponensialnya. @gbr-13-retry menunjukkan hasil simulasinya.

#gambar(
  grafik(
    xlabel: [Detik setelah kegagalan],
    ylabel: [Percobaan ulang per detik],
    legend: (position: top + right),
    ylim: (0, 2900),
    yaxis: (exponent: 0),
    lq.plot(
      (0, 0.5, 1, 1.5, 2, 2.5, 3, 3.5, 4, 4.5, 5, 5.5, 6, 6.5, 7, 7.5, 8, 8.5, 9, 9.5, 10, 10.5, 11, 11.5, 12, 12.5, 13, 13.5, 14, 14.5, 15, 15.5),
      (0, 0, 2000, 0, 0, 0, 2000, 0, 0, 0, 0, 0, 0, 0, 2000, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2000, 0),
      mark: none, label: [_Backoff_ tanpa _jitter_],
    ),
    lq.plot(
      (0, 0.5, 1, 1.5, 2, 2.5, 3, 3.5, 4, 4.5, 5, 5.5, 6, 6.5, 7, 7.5, 8, 8.5, 9, 9.5, 10, 10.5, 11, 11.5, 12, 12.5, 13, 13.5, 14, 14.5, 15, 15.5),
      (1114, 1468, 610, 646, 628, 426, 334, 298, 358, 320, 310, 268, 212, 174, 198, 186, 158, 208, 196, 214, 190, 220, 158, 146, 126, 118, 142, 92, 68, 88, 54, 54),
      mark: none, label: [_Backoff_ dengan _full jitter_],
    ),
  ),
  [Simulasi 1.000 klien yang gagal bersamaan, dengan batas jeda 1, 2, 4, lalu 8 detik. Tanpa _jitter_, semua klien kembali pada detik yang sama. Dengan _full jitter_, beban tersebar dan menurun. #ilustratif],
  label: <gbr-13-retry>,
)

Tenacity menyediakan strategi ini sebagai `wait_random_exponential`. @kode-13-retry menggabungkan _timeout_ per tahap, _retry_ dengan _full jitter_, dan batas total.

#figure(
  ```python
  import asyncio

  import httpx
  from tenacity import (
      retry, retry_if_exception_type, stop_after_attempt,
      wait_random_exponential,
  )

  klien = httpx.AsyncClient(
      base_url="http://mitra-kurir.internal",
      timeout=httpx.Timeout(0.5, connect=0.1),  # per tahap
  )


  class GagalSementara(Exception):
      """Error yang layak dicoba ulang: timeout, 429, 503."""


  @retry(
      retry=retry_if_exception_type(GagalSementara),
      wait=wait_random_exponential(multiplier=0.1, max=1),  # full jitter
      stop=stop_after_attempt(3),
      reraise=True,
  )
  async def _ambil_tarif(kode_rute: str) -> int:
      try:
          resp = await klien.get(f"/tarif/{kode_rute}")
      except httpx.TimeoutException as e:
          raise GagalSementara() from e
      if resp.status_code in (429, 503):
          raise GagalSementara()
      resp.raise_for_status()  # error lain tidak dicoba ulang
      return int(resp.json()["tarif"])


  async def ambil_tarif(kode_rute: str) -> int:
      async with asyncio.timeout(0.9):  # batas total, termasuk retry
          return await _ambil_tarif(kode_rute)
  ```,
  caption: [_Timeout_ per tahap, _retry_ dengan _full jitter_ hanya untuk _error_ sementara, dan batas total 900 ms.],
  placement: auto,
) <kode-13-retry>

_Retry_ juga berlipat di setiap lapisan. Jika aplikasi mobile, BFF, dan Pesanan masing-masing mencoba tiga kali, satu ketukan tombol bisa menjadi 27 panggilan ke Pembayaran. Lumbung mengatasinya dengan dua aturan. _Retry_ hanya dilakukan di satu lapisan, yaitu yang paling dekat dengan dependensi yang gagal. Setiap klien juga punya anggaran _retry_: jumlah _retry_ tidak boleh melebihi 10% dari jumlah permintaan. Jika dependensi sedang benar-benar rusak, anggaran itu cepat habis, dan klien berhenti menambah beban. Buku _Site Reliability Engineering_ dari Google membahas teknik ini.#footnote[Betsy Beyer, Chris Jones, Jennifer Petoff, dan Niall Richard Murphy (ed.), _Site Reliability Engineering_, O'Reilly, 2016, bab "Handling Overload".]

Ada satu variasi _retry_ yang tujuannya berbeda, yaitu memotong ekor latensi. Jeffrey Dean dan Luiz André Barroso menyebutnya _hedged request_.#footnote[Jeffrey Dean dan Luiz André Barroso, "The Tail at Scale", _Communications of the ACM_, 2013.] Jika permintaan pertama belum dijawab setelah melewati p95 latensi normalnya, klien mengirim permintaan kedua ke replika lain dan memakai jawaban yang datang lebih dulu. Beban tambahannya hanya sekitar 5%, karena hanya permintaan paling lambat yang dikirim dua kali. Lumbung memakainya untuk bacaan katalog yang idempoten, tidak pernah untuk tulisan.

#insiden(judul: [Rilis dua menit yang menjadi gangguan empat belas menit])[
  Pada Oktober 2024, tim Pembayaran merilis versi baru dengan _rolling update_, yaitu mengganti pod lama dengan pod baru secara bertahap. Selama sekitar 40 detik, sebagian permintaan gagal dengan 503. Aplikasi mobile, BFF Mobile, dan Pesanan masing-masing mencoba ulang tiga kali, dengan jeda tetap 1 detik dan tanpa _jitter_.

  Lalu lintas ke Pembayaran melonjak sekitar sembilan kali lipat. Setiap pod baru yang lolos pemeriksaan kesiapan (_readiness probe_) langsung kebanjiran, gagal di pemeriksaan berikutnya, lalu dikeluarkan lagi dari pembagian lalu lintas. Rilis yang seharusnya selesai dalam dua menit berubah menjadi gangguan empat belas menit. Setelah insiden ini, _retry_ hanya boleh dilakukan di Pesanan, dengan _full jitter_ dan anggaran _retry_ 10%.
]

== Circuit Breaker

Kembali ke insiden mitra kurir. _Timeout_ yang lebih pendek mengurangi kerusakan, tetapi tidak menghilangkannya. Dengan _timeout_ 500 ms, setiap panggilan ke mitra yang lambat tetap menghabiskan 500 ms dan tetap gagal. Lebih baik berhenti memanggilnya sama sekali untuk sementara.

Circuit Breaker melakukan itu. Michael Nygard mempopulerkan pola ini dalam _Release It!_.#footnote[Michael T. Nygard, _Release It! Design and Deploy Production-Ready Software_, edisi ke-2, Pragmatic Bookshelf, 2018. Edisi pertama terbit 2007.] Namanya diambil dari pemutus arus listrik di rumah. Saat arus berlebih, pemutus memutus aliran supaya kabel tidak terbakar. Bedanya, pemutus listrik harus dinaikkan lagi dengan tangan. Circuit Breaker di perangkat lunak mencoba menyambung lagi sendiri.

@gbr-13-cb menunjukkan tiga statusnya. Dalam status tertutup, panggilan lewat seperti biasa, dan _breaker_ mencatat hasilnya. Jika persentase kegagalan dalam jendela terakhir melewati ambang, _breaker_ berpindah ke status terbuka. Dalam status terbuka, semua panggilan langsung gagal tanpa menyentuh jaringan. Setelah jeda tertentu, _breaker_ masuk ke status setengah terbuka dan membiarkan satu panggilan uji lewat. Jika panggilan itu berhasil, _breaker_ tertutup lagi. Jika gagal, _breaker_ terbuka lagi dan menunggu jeda berikutnya.

#gambar(
  arsitektur(
    spacing: (22mm, 14mm),
    kotak((0, 0), [Tertutup], ket: [_closed_: panggilan lewat,\ hasil dicatat], name: <tutup>),
    bahaya((2, 0), [Terbuka], ket: [_open_: langsung gagal,\ tanpa panggilan jaringan], name: <buka>),
    keputusan((1, 1.3), [Setengah terbuka\ #text(weight: "regular", size: 0.85em)[satu panggilan uji]], name: <uji>),
    edge(<tutup>, <buka>, "-|>", [gagal ≥ 50% dari 20 panggilan terakhir]),
    edge(<buka>, <uji>, "-|>", [setelah 10 detik], label-side: left),
    edge(<uji>, <tutup>, "-|>", [uji berhasil], label-side: left),
    edge(<uji>, <buka>, "-|>", [uji gagal], bend: -25deg, label-side: right),
  ),
  [Tiga status Circuit Breaker. Angka ambang dan jeda adalah nilai yang dipakai Lumbung untuk mitra kurir.],
  label: <gbr-13-cb>,
)

@kode-13-cb adalah implementasi kecilnya. _Breaker_ menyimpan hasil 20 panggilan terakhir. Panggilan pertama setelah jeda menjadi panggilan uji. Panggilan lain yang datang selama uji berlangsung tetap ditolak.

#figure(
  ```python
  import time
  from collections import deque
  from collections.abc import Awaitable, Callable
  from typing import TypeVar

  T = TypeVar("T")


  class SirkuitTerbuka(Exception):
      pass


  class CircuitBreaker:
      def __init__(
          self, ambang: float = 0.5, jendela: int = 20, jeda: float = 10
      ) -> None:
          self.ambang, self.jeda = ambang, jeda
          self.gagal: deque[bool] = deque(maxlen=jendela)
          self.status = "tertutup"
          self.dibuka_pada = 0.0

      async def panggil(self, fungsi: Callable[[], Awaitable[T]]) -> T:
          if self.status == "terbuka":
              if time.monotonic() - self.dibuka_pada < self.jeda:
                  raise SirkuitTerbuka()  # gagal cepat
              self.status = "setengah"  # panggilan ini menjadi uji
          elif self.status == "setengah":
              raise SirkuitTerbuka()  # uji lain sedang berjalan
          gagal = False
          try:
              return await fungsi()
          except (TimeoutError, GagalSementara):
              gagal = True
              raise
          finally:
              self._catat(gagal=gagal)  # selalu dicatat agar uji tidak macet

      def _catat(self, gagal: bool) -> None:
          if self.status == "setengah":
              self.status = "terbuka" if gagal else "tertutup"
              self.dibuka_pada = time.monotonic()
              self.gagal.clear()
              return
          self.gagal.append(gagal)
          penuh = len(self.gagal) == self.gagal.maxlen
          if penuh and sum(self.gagal) / len(self.gagal) >= self.ambang:
              self.status, self.dibuka_pada = "terbuka", time.monotonic()
  ```,
  caption: [Circuit Breaker sederhana. Hanya _error_ yang menandakan dependensi bermasalah yang dihitung sebagai kegagalan.],
  placement: auto,
) <kode-13-cb>

Pemanggil yang menerima `SirkuitTerbuka` harus punya rencana cadangan. Untuk ongkos kirim, Lumbung menyembunyikan mitra kurir yang _breaker_-nya terbuka dan menampilkan mitra lain. _Breaker_ dipasang per mitra, bukan satu untuk seluruh Pengiriman. Jika satu _breaker_ dipakai bersama, satu mitra yang rusak akan memutus semua mitra.

_Breaker_ di @kode-13-cb menyimpan statusnya di memori setiap pod, sehingga setiap pod belajar sendiri. Dengan 16 pod Pengiriman, artinya ada 16 panggilan uji setiap kali jeda berakhir, dan Lumbung menerima biaya itu. Sebagian tim memasang perilaku serupa di _service mesh_, yaitu lapisan proksi yang berdiri di samping setiap _service_ dan mengatur lalu lintasnya. Contohnya fitur _outlier detection_ di Envoy. Dengan begitu, _breaker_ tidak perlu ditulis ulang di setiap _service_.

== Membatasi kerusakan

Circuit Breaker bereaksi setelah kegagalan terlihat. Pola-pola berikut membatasi seberapa jauh kerusakan bisa menyebar, bahkan sebelum _breaker_ terbuka.

=== Bulkhead

Kapal dibagi menjadi beberapa ruang kedap air yang disebut sekat (_bulkhead_). Jika lambung bocor, air hanya memenuhi satu ruang, dan kapal tetap mengapung. Pola Bulkhead menerapkan ide yang sama pada sumber daya. Setiap dependensi mendapat jatah sendiri, sehingga satu dependensi yang bermasalah tidak menghabiskan jatah yang lain.

Di Pengiriman, setiap mitra kurir sekarang mendapat `asyncio.Semaphore(20)`: paling banyak 20 panggilan bersamaan per pod. Panggilan ke-21 langsung gagal, bukan mengantre. Pemakaian biasa lewat `async with` justru membuat panggilan menunggu giliran, sehingga kode Lumbung mengecek `locked()` lebih dulu. Seandainya sekat ini sudah ada pada 2024, mitra yang lambat hanya menghabiskan 20 slot, dan slot lain tetap melayani mitra lain. Bulkhead juga berlaku di tingkat yang lebih besar. Lumbung menjalankan checkout dan halaman katalog di kelompok pod yang terpisah, sehingga lonjakan orang yang melihat-lihat tidak memakan kapasitas checkout.

=== Load shedding

Saat beban melebihi kapasitas, ada dua pilihan. Server bisa melayani semua orang dengan lambat, atau menolak sebagian dan melayani sisanya dengan cepat. Pilihan pertama terdengar adil, tetapi biasanya berakhir dengan tidak melayani siapa pun. Permintaan menumpuk di antrean, latensi melewati _timeout_ klien, klien mencoba ulang, dan server mengerjakan permintaan yang jawabannya tidak lagi ditunggu.

_Load shedding_ adalah menolak sebagian permintaan dengan sengaja saat server kelebihan beban. Lumbung membuang permintaan berdasarkan prioritas. Rekomendasi produk dan ulasan dibuang paling dulu, sedangkan checkout dan pembayaran paling akhir. Sinyalnya adalah lama permintaan menunggu di antrean server, bukan CPU. Jika sebuah permintaan sudah menunggu lebih dari 200 ms sebelum mulai diproses, server langsung membalas 503 dengan _header_ `Retry-After`.

Penolakan ini hanya membantu jika klien menghormatinya. Aplikasi mobile Lumbung membaca `Retry-After`, menampilkan pesan "Sedang ramai, mencoba lagi dalam 5 detik", lalu menunggu sesuai angka itu. Klien yang langsung mengulang setelah 503 hanya memindahkan antrean dari server ke jaringan.

=== Backpressure

_Backpressure_ adalah cara komponen yang kewalahan meminta komponen di hulunya untuk melambat. Contoh paling sederhana adalah antrean yang ukurannya dibatasi. Saat antrean penuh, produsen harus menunggu atau menolak. Tekanan merambat ke belakang, bukan menumpuk di tengah.

Antrean tanpa batas menyembunyikan masalah sampai terlambat. _Worker_ Notifikasi Lumbung dulu memakai `asyncio.Queue()` tanpa `maxsize`. Saat penyedia SMS melambat pada Panen Raya, antrean di memori tumbuh sampai 2 GB, dan pod mati kehabisan memori. Semua notifikasi di antrean itu hilang. Sekarang antreannya dibatasi 1.000 item. Saat penuh, _worker_ berhenti mengambil pesan dari Kafka, dan pesan menunggu dengan aman di sana.

=== Rencana cadangan

Rencana cadangan (_fallback_) menentukan apa yang dilihat pengguna saat sebuah dependensi gagal. Sistem yang menurun dengan anggun (_graceful degradation_) tetap menjalankan fungsi utamanya, walaupun fitur pelengkapnya hilang. @tbl-13-cadangan menunjukkan rencana cadangan Lumbung.

#figure(
  table(
    columns: (1fr, 1.3fr, 1.7fr),
    [Fitur], [Gangguan], [Rencana cadangan],
    [Rekomendasi produk], [_Service_ rekomendasi lambat atau mati], [Produk terlaris per kota dari _cache_, diperbarui setiap jam],
    [Ongkos kirim], [Breaker satu mitra kurir terbuka], [Sembunyikan mitra itu, tampilkan mitra lain],
    [Pencarian semantik], [Model _embedding_ atau pgvector gagal], [Pencarian kata kunci di OpenSearch],
    [Ulasan produk], [Penyimpanan ulasan lambat], [Sembunyikan bagian ulasan],
    [Tanya Lumbung], [Semua model gagal], [Tombol "hubungi petugas"],
    [Pembayaran], [Gerbang pembayaran tidak menjawab], [Tidak ada cadangan. Tampilkan pesan yang jelas, jangan menebak status (#bab(10)).],
  ),
  caption: [Rencana cadangan untuk beberapa fitur Lumbung.],
) <tbl-13-cadangan>

Baris terakhir sama pentingnya dengan baris lain. Tidak semua fungsi boleh punya cadangan. Menganggap pembayaran berhasil saat statusnya tidak diketahui jauh lebih mahal daripada menolak transaksi. Jalur cadangan juga jarang dijalankan, sehingga mudah rusak tanpa ketahuan. Subbab terakhir membahas cara mengujinya.

== Rate limiting

_Load shedding_ melindungi server dari beban total yang berlebihan. _Rate limiting_ melindungi dari satu pemakai yang memakai terlalu banyak. Tanpa batas laju, satu integrasi mitra yang salah konfigurasi bisa menghabiskan kapasitas yang seharusnya dibagi dengan ribuan pembeli.

Algoritma yang paling umum adalah _token bucket_ atau ember token. @gbr-13-ember menggambarkannya. Setiap pemakai punya ember berisi token. Ember diisi ulang dengan laju tetap, misalnya 10 token per detik, sampai kapasitasnya penuh, misalnya 20 token. Setiap permintaan mengambil satu token. Jika ember kosong, permintaan ditolak dengan 429. Kapasitas ember menentukan seberapa besar lonjakan singkat yang boleh lewat. Laju pengisian menentukan rata-rata jangka panjangnya.

#gambar(
  arsitektur(
    spacing: (14mm, 9mm),
    kotak((0, 0), [Pengisi], ket: [10 token per detik]),
    store((1, 0), [Ember token], ket: [kapasitas 20]),
    aktor((0, 1.3), [Permintaan masuk]),
    keputusan((1, 1.3), [Ada token?]),
    svc((2.4, 0.7), [Diteruskan], ket: [token berkurang 1]),
    bahaya((2.4, 1.9), [Ditolak: 429], ket: [dengan `Retry-After`]),
    edge((0, 0), (1, 0), "-|>", [isi]),
    edge((0, 1.3), (1, 1.3), "-|>"),
    edge((1, 0), (1, 1.3), "-|>", [ambil 1], label-side: left),
    edge((1, 1.3), (2.4, 0.7), "-|>", [ya]),
    edge((1, 1.3), (2.4, 1.9), "-|>", [tidak], label-side: right),
  ),
  [_Token bucket_. Lonjakan sampai 20 permintaan boleh lewat sekaligus, tetapi rata-rata jangka panjangnya dibatasi 10 permintaan per detik.],
  label: <gbr-13-ember>,
)

@kode-13-ember tidak memakai _timer_ untuk mengisi ember. Token dihitung ulang saat ada permintaan, berdasarkan waktu yang berlalu sejak permintaan terakhir. Cara ini murah, karena ember yang tidak dipakai tidak memakan CPU sama sekali.

#figure(
  ```python
  import time
  from dataclasses import dataclass, field


  @dataclass
  class EmberToken:
      kapasitas: float  # lonjakan maksimum
      laju: float  # token per detik
      token: float = field(init=False)
      terakhir: float = field(init=False)

      def __post_init__(self) -> None:
          self.token = self.kapasitas
          self.terakhir = time.monotonic()

      def ambil(self, jumlah: float = 1.0) -> bool:
          sekarang = time.monotonic()
          berlalu = sekarang - self.terakhir
          # isi ulang sesuai waktu berlalu, tanpa melebihi kapasitas
          isi = self.token + berlalu * self.laju
          self.token = min(self.kapasitas, isi)
          self.terakhir = sekarang
          if self.token >= jumlah:
              self.token -= jumlah
              return True
          return False


  ember_per_mitra: dict[str, EmberToken] = {}


  def boleh_lewat(id_mitra: str) -> bool:
      if id_mitra not in ember_per_mitra:
          ember_per_mitra[id_mitra] = EmberToken(kapasitas=20, laju=10)
      return ember_per_mitra[id_mitra].ambil()
  ```,
  caption: [_Token bucket_ di memori, satu ember untuk setiap mitra API.],
  placement: auto,
) <kode-13-ember>

Kode itu menyimpan ember di memori satu proses. Jika ada 12 pod, batas efektifnya menjadi 12 kali lipat. Untuk batas yang benar-benar global, status ember disimpan di Redis dan diperbarui dengan skrip Lua, supaya membaca dan menulis token terjadi dalam satu langkah atomik.

Algoritma lain memakai jendela waktu. Jendela tetap (_fixed window_) menghitung permintaan per menit kalender. Kelemahannya, klien bisa mengirim 100 permintaan di detik terakhir satu menit dan 100 lagi di detik pertama menit berikutnya. Hasilnya 200 permintaan dalam dua detik. Jendela geser (_sliding window_) menghitung permintaan dalam 60 detik terakhir dari saat ini, sehingga lonjakan di batas menit hilang.

Lumbung menerapkan batas laju di tiga tempat. Gateway membatasi per kunci API dan per alamat IP untuk menahan penyalahgunaan kasar. _Service_ membatasi per pengguna untuk operasi yang mahal, seperti Tanya Lumbung. Untuk Tanya Lumbung, yang diambil dari ember adalah jumlah token LLM, bukan jumlah permintaan. Satu pertanyaan panjang bisa seratus kali lebih mahal daripada pertanyaan pendek (#bab(23)). Terakhir, klien yang memanggil API mitra membatasi dirinya sendiri, supaya Lumbung tidak melanggar kuota mitra lalu diblokir.

== Menambah kapasitas

Ada dua cara menambah kapasitas. Skala vertikal berarti mesin yang lebih besar: lebih banyak CPU, memori, atau disk. Skala horizontal berarti lebih banyak mesin yang berbagi beban.

Skala vertikal sederhana, karena kode tidak perlu berubah. Batasnya adalah ukuran mesin terbesar dan harganya, yang naik lebih cepat daripada kapasitasnya. Satu mesin besar juga tetap satu titik gagal. Lumbung masih menskalakan PostgreSQL Pesanan secara vertikal, karena memecah basis data jauh lebih mahal (#bab(12)).

Skala horizontal bisa tumbuh jauh melampaui satu mesin, tetapi menuntut satu syarat: _service_ tidak boleh menyimpan status di memori prosesnya. Jika sesi pengguna tersimpan di memori pod A, pod B tidak mengenali pengguna itu di permintaan berikutnya. Lumbung menyimpan sesi di Redis, berkas unggahan di penyimpanan objek, dan pekerjaan latar belakang di Kafka. Hasilnya, setiap pod bisa melayani permintaan apa pun, dan pod bisa ditambah atau dibuang kapan saja.

_Load balancer_ membagi permintaan ke pod-pod itu. Strategi _round robin_ membagi secara bergiliran, dan cukup untuk permintaan yang waktunya seragam. Jika sebagian permintaan butuh 20 ms dan sebagian 2 detik, _round robin_ bisa menumpuk permintaan lambat di satu pod. Strategi _least outstanding requests_ mengirim ke pod dengan permintaan aktif paling sedikit. Variasi yang murah adalah _power of two choices_: pilih dua pod secara acak, lalu kirim ke yang lebih lengang.#footnote[Michael Mitzenmacher, "The Power of Two Choices in Randomized Load Balancing", _IEEE Transactions on Parallel and Distributed Systems_, 2001.]

=== Autoscaling selalu terlambat

_Autoscaling_ menambah atau mengurangi pod secara otomatis berdasarkan metrik, misalnya CPU atau jumlah permintaan per pod. Di Kubernetes, tugas ini dikerjakan oleh _Horizontal Pod Autoscaler_ (HPA). Masalahnya, _autoscaling_ selalu bereaksi terlambat, karena beberapa jeda saling dijumlahkan:

- Metrik dikumpulkan setiap 15–60 detik.
- HPA mengevaluasi metrik secara berkala, bawaannya setiap 15 detik.
- Pod baru butuh 30–90 detik untuk mengunduh _image_, memulai aplikasi, dan lolos _readiness probe_.
- Jika klaster penuh, mesin baru butuh 2–5 menit untuk disiapkan.

Satu putaran bisa memakan 3–7 menit. Untuk lonjakan besar, kapasitas juga naik bertahap, karena sebagian pod baru harus menunggu mesin baru siap. Untuk lalu lintas yang naik perlahan sepanjang pagi, jeda ini tidak masalah. Untuk Panen Raya, yang naik 20 kali lipat dalam dua menit, jeda ini fatal. @gbr-13-autoscaling menunjukkan simulasi Lumbung untuk API publik.

#gambar(
  grafik(
    xlabel: [Menit setelah pukul 19.50 (promo dibuka di menit ke-10)],
    ylabel: [Permintaan per detik],
    legend: (position: bottom + right),
    ylim: (0, 2400),
    yaxis: (exponent: 0),
    lq.fill-between(
      (10.1, 10.5, 11, 11.5, 12, 13, 13, 15, 15, 17, 17, 19, 19),
      (250, 900, 1400, 1700, 1800, 1800, 1800, 1800, 1800, 1800, 1800, 1800, 1800),
      y2: (250, 250, 250, 250, 250, 250, 500, 500, 1000, 1000, 1500, 1500, 1800),
      fill: rgb("#b42318").transparentize(75%),
      label: [Kelebihan beban],
    ),
    lq.plot((0, 10, 10.5, 11, 11.5, 12, 30), (90, 90, 900, 1400, 1700, 1800, 1800), mark: none, label: [Lalu lintas]),
    lq.plot((0, 13, 13, 15, 15, 17, 17, 19, 19, 30), (250, 250, 500, 500, 1000, 1000, 1500, 1500, 2100, 2100), mark: none, label: [Kapasitas reaktif]),
    lq.plot((0, 30), (2100, 2100), mark: none, stroke: (dash: "dashed"), label: [Kapasitas terjadwal]),
  ),
  [Lalu lintas Panen Raya dan kapasitas API publik. Kapasitas reaktif hanya mengandalkan _autoscaling_ dan tertinggal sekitar sembilan menit. Kapasitas terjadwal sudah dinaikkan pukul 19.30. Area merah adalah permintaan yang tidak terlayani. #ilustratif],
  label: <gbr-13-autoscaling>,
)

Karena itu Lumbung tidak mengandalkan _autoscaling_ untuk Panen Raya. Pukul 19.30, pod dan mesin dinaikkan secara terjadwal ke kapasitas puncak yang sudah dihitung. _Autoscaling_ tetap aktif, tetapi hanya untuk lonjakan di atas perkiraan. Setelah promo selesai, kapasitas diturunkan pelan-pelan dalam satu jam.

Menurunkan kapasitas juga butuh kehati-hatian. Jika HPA membuang pod segera setelah beban turun sesaat, pod itu harus dibuat lagi semenit kemudian, dan sistem terus berayun naik turun. Karena itu HPA menunggu dulu sebelum menurunkan jumlah pod. Bawaannya lima menit, dan Lumbung memperpanjangnya menjadi lima belas menit selama periode promo.

== Merencanakan dan menguji kapasitas

Berapa pod yang harus disiapkan pukul 19.30? Lumbung menjawabnya dengan Hukum Little.#footnote[John D. C. Little, "A Proof for the Queuing Formula: L = λW", _Operations Research_, 1961.] Hukum ini menyatakan bahwa rata-rata jumlah permintaan yang sedang berada di dalam sistem ($L$) sama dengan laju kedatangan ($lambda$) dikali rata-rata waktu setiap permintaan di dalam sistem ($W$).

$ L = lambda W $

Contoh sehari-hari: 2 pembeli datang ke kasir setiap menit, dan setiap pembeli menghabiskan 3 menit di antrean dan di kasir. Rata-rata ada 6 pembeli di area kasir. Hukum ini berlaku untuk sistem apa pun yang stabil, tanpa peduli bentuk antreannya. Yang dibutuhkan hanya rata-rata. @tbl-13-kapasitas menunjukkan hitungan untuk _service_ Pesanan saat Panen Raya 2026.

#figure(
  table(
    columns: (1.25fr, 1.9fr, 0.95fr),
    [Langkah], [Hitungan], [Hasil],
    [1. Laju puncak checkout ($lambda$)], [Puncak Panen Raya 2025 sebesar 120 per detik, ditambah pertumbuhan 25%], [150 per detik],
    [2. Waktu rata-rata di Pesanan ($W$)], [Dari _trace_ produksi; p95-nya 0,75 detik], [0,35 detik],
    [3. Permintaan bersamaan ($L$)], [150 × 0,35], [52,5],
    [4. Kapasitas aman per pod], [Uji beban: di atas 8 permintaan bersamaan, p95 melewati 800 ms], [8 per pod],
    [5. Pod minimum], [52,5 ÷ 8, dibulatkan ke atas], [7 pod],
    [6. Pod dengan cadangan], [Utilisasi 60%: 52,5 ÷ (8 × 0,6) = 10,9; dibulatkan agar rata di 3 zona], [12 pod],
    [7. Koneksi basis data aktif], [150 × 0,12 detik waktu di basis data], [18 rata-rata, _pool_ 12 × 5 = 60],
    [8. Panggilan ke Pembayaran], [150 × 0,2 detik], [30 bersamaan],
  ),
  caption: [Perencanaan kapasitas _service_ Pesanan untuk Panen Raya 2026 dengan Hukum Little.],
) <tbl-13-kapasitas>

Langkah 6 adalah langkah yang paling sering dilewati. Kapasitas yang pas 100% berarti antrean mulai terbentuk pada lonjakan sekecil apa pun, dan latensi naik tajam saat utilisasi mendekati penuh. Cadangan 40% juga memberi ruang jika satu dari tiga zona _cloud_ mati. Dalam kasus itu, 8 pod yang tersisa bekerja pada utilisasi sekitar 82%, masih di bawah batas.

Hukum Little juga menjelaskan insiden di awal bab. Pengiriman memanggil mitra kurir itu sekitar 40 kali per detik. Saat $W$ naik dari 0,3 detik menjadi 25 detik, $L$ naik dari 12 menjadi 1.000 panggilan bersamaan, padahal $lambda$ tidak berubah. Tidak ada pod yang disiapkan untuk menahan 1.000 panggilan bersamaan ke satu mitra. _Timeout_ dan Bulkhead memotong $W$ dan $L$ sebelum hal itu terjadi.

Angka di tabel tetap perkiraan. Dua minggu sebelum Panen Raya, Lumbung mengujinya dengan uji beban di lingkungan _staging_ yang datanya menyerupai produksi, sampai 1,5 kali $lambda$ target. Uji beban sering menemukan batas yang tidak terlihat di hitungan, misalnya batas koneksi di _pooler_ basis data atau kuota API mitra.

=== Chaos engineering

Uji beban menjawab pertanyaan "apakah sistem kuat menahan beban?". _Chaos engineering_ menjawab pertanyaan lain: "apakah sistem bertahan saat sebagian komponennya rusak?". Caranya adalah eksperimen terkendali. Tim merumuskan hipotesis, misalnya "jika satu mitra kurir lambat 5 detik, checkout tetap berjalan dengan mitra lain". Lalu gangguan itu dimasukkan dengan sengaja, dan hasilnya diamati. Netflix mempopulerkan praktik ini lewat Chaos Monkey, alat yang mematikan _instance_ produksi secara acak.#footnote[Casey Rosenthal dan Nora Jones, _Chaos Engineering: System Resiliency in Practice_, O'Reilly, 2020.]

Lumbung memulainya dengan sederhana. Sebulan sekali, tim platform yang dipimpin Bagas mengadakan hari latihan di _staging_. Mereka memperlambat API mitra, mematikan satu node Redis, dan memutus satu zona. Eksperimen pertama langsung menemukan masalah. Rekomendasi cadangan "produk terlaris" tidak pernah tampil, karena kunci _cache_-nya salah ketik sejak dibuat. Jalur cadangan itu belum pernah dijalankan sekali pun.

#ai-corner(judul: [Saat penyedia LLM lambat atau menolak])[
  Penyedia LLM adalah dependensi eksternal yang paling sering bermasalah di Tanya Lumbung. Gangguannya punya tiga bentuk khas. Pertama, HTTP 429 saat Lumbung melewati kuota token per menit. Kedua, latensi yang melebar: token pertama yang biasanya muncul dalam 0,8 detik bisa mundur menjadi 6 detik saat penyedia sedang padat. Ketiga, aliran yang berhenti di tengah: token sudah mengalir, lalu diam.

  Semua pola di bab ini berlaku, dengan satu tambahan: _streaming_ butuh tiga _timeout_. Batas token pertama menentukan kapan berhenti menunggu dan pindah model. Lumbung memakai 4 detik, jauh di atas target 1,5 detik, karena tujuannya menangkap penyedia yang macet, bukan yang sedikit lambat. Batas jeda antartoken mendeteksi aliran yang macet. Batas total mencegah jawaban yang tidak pernah selesai. Pada contoh di bawah, _error_ 429 dan 503 dari penyedia dibungkus menjadi `LLMSibuk`. Model _gateway_ Lumbung (#bab(18)) menangani _error_ yang sama dengan mencoba ulang dan berpindah rute. _Gateway_ itu juga memasang Circuit Breaker per penyedia dan per model.

  Rencana cadangannya adalah model lain. Jika `lumbung-besar` gagal atau terlalu lambat sebelum token pertama, Tanya Lumbung pindah ke `lumbung-sedang`, yang dipetakan ke penyedia berbeda. Perpindahan ini hanya aman sebelum token pertama terkirim. Setelah pengguna melihat separuh jawaban, berganti model diam-diam menghasilkan jawaban campuran. Karena itu, aliran yang macet di tengah dihentikan dengan pesan _error_ dan tombol "coba lagi". Menunggu `Retry-After` selama 20 detik juga bukan pilihan untuk percakapan; lebih baik langsung pindah model. @kode-13-llm menunjukkan alurnya.
]

#figure(
  ```python
  import asyncio
  from collections.abc import AsyncIterator


  async def alirkan_jawaban(
      llm: LLMClient, pesan: list[Message]
  ) -> AsyncIterator[str]:
      for model in ("lumbung-besar", "lumbung-sedang"):
          aliran = aiter(llm.stream(pesan, model=model, max_tokens=800))
          try:
              async with asyncio.timeout(4.0):  # batas token pertama
                  token = await anext(aliran)
          except (TimeoutError, LLMSibuk, SirkuitTerbuka):
              continue  # belum ada yang terkirim: aman pindah model
          while True:
              yield token
              try:
                  async with asyncio.timeout(5.0):  # batas jeda token
                      token = await anext(aliran)
              except StopAsyncIteration:
                  return  # jawaban selesai
              # TimeoutError di sini diteruskan: aliran putus di tengah
      raise LayananAITidakTersedia("semua model gagal")
  ```,
  caption: [_Streaming_ dengan batas token pertama, batas jeda antartoken, dan model cadangan. Batas total 60 detik dipasang di _endpoint_ yang memanggil fungsi ini.],
) <kode-13-llm>

#daftar-periksa(
  [Apakah setiap panggilan jaringan punya _timeout_, dan apakah _timeout_ lapisan dalam lebih pendek daripada lapisan luar?],
  [Apakah _retry_ hanya dilakukan di satu lapisan, hanya untuk _error_ sementara, dengan _jitter_ dan anggaran _retry_?],
  [Untuk setiap dependensi, apa yang terjadi jika ia lambat 30 detik, bukan mati?],
  [Apakah Circuit Breaker dan Bulkhead dipasang per dependensi, bukan satu untuk semua?],
  [Fitur mana yang dibuang lebih dulu saat kelebihan beban, dan siapa yang memutuskan urutannya?],
  [Apakah setiap antrean di memori punya batas ukuran?],
  [Untuk lonjakan yang sudah diketahui jadwalnya, apakah kapasitas dinaikkan sebelum lonjakan, bukan menunggu _autoscaling_?],
  [Kapan terakhir kali jalur cadangan benar-benar dijalankan?],
)

#latihan(
  [Gambar rantai panggilan untuk satu fitur di sistem Anda, lengkap dengan _timeout_ dan jumlah _retry_ di setiap lapisan. Berapa panggilan maksimum yang bisa sampai ke dependensi paling bawah untuk satu klik pengguna?],
  [Ubah @kode-13-cb agar ambang kegagalan hanya dihitung jika jendela berisi minimal 10 panggilan, lalu tambahkan metrik yang mencatat setiap perubahan status.],
  [Ubah @kode-13-ember agar status ember disimpan di Redis. Bagian mana yang harus atomik, dan apa yang terjadi jika Redis tidak bisa dihubungi?],
  [Hitung ulang @tbl-13-kapasitas jika $W$ naik menjadi 0,6 detik karena Pembayaran melambat. Berapa pod yang dibutuhkan, dan apakah _pool_ koneksi basis data masih cukup?],
  [Rancang satu eksperimen _chaos engineering_ untuk sistem Anda. Tulis hipotesis, gangguan yang dimasukkan, metrik yang diamati, dan kondisi untuk menghentikan eksperimen.],
)

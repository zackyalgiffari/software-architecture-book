#import "../template.typ": *
#import "../components.typ": *
#import "../diagrams.typ": *

= Observability <bab-15>

Pada suatu Jumat malam di Oktober 2024, pukul 20.15, latensi p95 checkout naik dari 600 ms menjadi lebih dari 6 detik. Dasbor menunjukkan CPU dan memori semua _service_ normal. Basis data juga normal. Tidak ada lonjakan _error_ yang mencolok. Lima engineer membuka log dari enam _service_ di jendela terpisah, lalu mencocokkan cap waktu satu per satu.

Tim baru menemukan penyebabnya setelah 40 menit. API ongkos kirim milik satu mitra kurir melambat, tetapi hanya untuk alamat di Sumatra. Pesanan ke Jawa tetap cepat, sehingga grafik rata-rata latensi Pengiriman terlihat wajar. Masalahnya baru terlihat saat seseorang memfilter log berdasarkan kota tujuan. Filter itu tidak ada di dasbor mana pun, karena tidak ada yang pernah membayangkan pertanyaan seperti itu.

Dalam laporan pascainsiden, Bagas menulis satu kalimat yang kemudian sering dikutip di Lumbung: "Dasbor kita bisa memberi tahu bahwa ada yang salah, tetapi tidak bisa membantu mencari tahu kenapa." Bab ini membahas cara menutup jarak antara dua hal itu.

Setelah bab ini, Anda akan bisa menulis log yang bisa dihubungkan antar-_service_, memilih metrik tanpa membuat tagihan membengkak, dan memasang _distributed tracing_ dengan OpenTelemetry. Anda juga akan bisa merumuskan SLO beserta _alert_ yang hanya berbunyi saat pengguna benar-benar terdampak.

== Monitoring dan observabilitas

_Monitoring_ menjawab pertanyaan yang sudah Anda ketahui sebelumnya. Apakah CPU di atas 80%? Apakah jumlah respons 5xx naik? Anda menentukan pertanyaannya lebih dulu, lalu memasang dasbor dan _alert_ untuknya. Cara ini bekerja baik untuk kegagalan yang sudah pernah terjadi.

Ada satu jenis _monitoring_ yang tetap wajib, yaitu pengecekan dari luar (_black-box monitoring_). Setiap menit, skrip di dua lokasi, Jakarta dan Medan, membuka halaman produk, menambah barang ke keranjang, lalu menjalankan checkout dengan akun uji. Pengecekan ini menangkap masalah yang tidak terlihat dari dalam sistem, seperti DNS yang salah atau sertifikat CDN yang kedaluwarsa. Ia juga tetap bekerja pukul tiga pagi, saat lalu lintas pengguna terlalu sedikit untuk membentuk grafik yang berarti.

Observabilitas adalah kemampuan untuk menjawab pertanyaan yang belum pernah Anda pikirkan, tanpa menambah kode dan merilis ulang. Istilahnya berasal dari teori kendali. Charity Majors, Liz Fong-Jones, dan George Miranda membawanya ke dunia perangkat lunak dalam buku mereka.#footnote[Charity Majors, Liz Fong-Jones, dan George Miranda, _Observability Engineering_, O'Reilly, 2022.] Pertanyaan "kenapa checkout lambat hanya untuk Sumatra dan hanya untuk satu kurir?" tidak akan pernah ada di dasbor yang dibuat sebelumnya. Sistem yang bisa diamati memungkinkan Anda memotong data menurut dimensi apa pun saat insiden sedang berlangsung.

Bahan bakunya biasanya dibagi menjadi tiga sinyal, ditambah satu yang makin sering dipakai:

- Log: catatan kejadian satu per satu, lengkap dengan detailnya.
- Metrik: angka yang diagregasi dari waktu ke waktu. Murah disimpan dan cepat dikueri.
- _Trace_: jejak satu permintaan saat melewati banyak _service_.
- Profil (_profile_): tempat CPU dan memori dihabiskan, sampai ke tingkat fungsi.

Sinyal-sinyal ini paling berguna jika bisa dihubungkan satu sama lain. Dari titik yang melonjak di grafik latensi, Anda melompat ke contoh _trace_ yang lambat. Dari _trace_ itu, Anda melompat ke log permintaan yang sama. Tanpa penghubung, setiap sinyal menjadi pulau terpisah, dan engineer kembali mencocokkan cap waktu dengan tangan seperti malam Panen Raya itu.

== Log terstruktur

Log berbentuk teks bebas, seperti `Pesanan 918273 gagal dibayar`, mudah ditulis tetapi sulit dicari. Untuk mencari semua kegagalan pembayaran QRIS di Medan, Anda harus menulis _regex_ yang rapuh. Log terstruktur menulis setiap kejadian sebagai objek JSON dengan kolom yang tetap. Pencarian berubah menjadi kueri biasa terhadap kolom `event`, `metode`, dan `kota`.

Di Lumbung, setiap baris log wajib punya enam kolom: waktu dalam UTC, level, nama _service_, versi, nama kejadian, dan `trace_id`. Kolom terakhir paling berharga. Dengan `trace_id`, semua log dari satu permintaan bisa dikumpulkan walaupun tersebar di enam _service_. Seandainya kolom ini sudah ada saat insiden di awal bab, kelima engineer itu cukup menjalankan satu kueri untuk mengumpulkan log sebuah checkout yang lambat.

@kode-15-log menunjukkan _formatter_ JSON dengan pustaka standar `logging`. Pustaka seperti structlog memberi fitur lebih banyak, tetapi idenya sama.

#figure(
  ```python
  import json
  import logging
  import os
  import sys
  from datetime import UTC, datetime

  from opentelemetry import trace

  VERSI = os.environ.get("LUMBUNG_VERSI", "lokal")


  class FormatJSON(logging.Formatter):
      def format(self, record: logging.LogRecord) -> str:
          konteks = trace.get_current_span().get_span_context()
          waktu = datetime.fromtimestamp(record.created, UTC)
          data = {
              "waktu": waktu.isoformat(),
              "level": record.levelname,
              "service": "pesanan",
              "versi": VERSI,
              "event": record.getMessage(),
              "trace_id": (
                  trace.format_trace_id(konteks.trace_id)
                  if konteks.is_valid
                  else None
              ),
              **getattr(record, "kolom", {}),
          }
          if record.exc_info:
              data["error"] = self.formatException(record.exc_info)
          return json.dumps(data, ensure_ascii=False)


  penangan = logging.StreamHandler(sys.stdout)  # dikumpulkan Collector
  penangan.setFormatter(FormatJSON())
  logging.basicConfig(level=logging.INFO, handlers=[penangan])
  log = logging.getLogger("lumbung.pesanan")

  log.info("pembayaran_gagal", extra={"kolom": {"metode": "qris"}})
  ```,
  caption: [_Formatter_ JSON yang menambahkan `trace_id` dari _span_ OpenTelemetry yang sedang aktif. Kolom tambahan dikirim lewat argumen `extra`.],
) <kode-15-log>

Ada dua aturan lain yang sama pentingnya. Pertama, data pribadi tidak masuk log. Nomor telepon, alamat, dan isi pesan pelanggan tidak boleh ditulis utuh (#bab(14)). Sebagai pengaman kedua, OpenTelemetry Collector (dibahas di subbab _tracing_) menyamarkan pola nomor telepon dan email, untuk berjaga-jaga jika ada kode yang lupa.

Kedua, volume. Log adalah sinyal paling mahal per kejadian. Pada 2024, log menghabiskan 60% biaya observabilitas Lumbung. Tim menurunkannya dengan mematikan level DEBUG di produksi dan menyimpan log permintaan yang sukses hanya sebagai sampel 10%. Log _error_ tetap disimpan semua.

Level log juga perlu disepakati, karena tanpa kesepakatan setiap engineer memakai level sesuai seleranya. Di Lumbung, ERROR berarti ada permintaan pengguna yang gagal dan perlu diselidiki. WARNING berarti ada yang tidak normal tetapi sudah ditangani, misalnya _retry_ yang akhirnya berhasil. INFO dipakai untuk kejadian bisnis penting seperti pesanan dibuat atau pembayaran diterima. Aturan ini membuat jumlah log ERROR bisa dipakai sebagai sinyal, bukan kebisingan.

== Metrik dan biaya kardinalitas

Metrik adalah angka yang dihitung dari banyak kejadian. Karena sudah diagregasi, metrik murah disimpan untuk waktu lama dan cepat ditampilkan sebagai grafik. Ada tiga jenis dasar:

- _Counter_: angka yang hanya naik, misalnya jumlah permintaan atau jumlah _error_. Yang biasanya dilihat adalah lajunya per detik.
- _Gauge_: angka yang bisa naik dan turun, misalnya jumlah koneksi aktif atau panjang antrean.
- Histogram: sebaran nilai dalam beberapa ember (_bucket_), misalnya latensi. Dari histogram, persentil seperti p95 bisa dihitung.

Untuk latensi, selalu pakai histogram. Persentil yang sudah dihitung di setiap pod tidak bisa digabungkan. Rata-rata p95 dari 30 pod bukan p95 seluruh klaster, dan bisa meleset jauh. Histogram bisa dijumlahkan ember demi ember, lalu persentilnya dihitung dari gabungan itu. #bab(2) menjelaskan kenapa rata-rata latensi menyesatkan.

=== RED dan USE

Dengan ribuan metrik yang mungkin dikumpulkan, Anda butuh pegangan untuk memilih. Ada dua metode yang populer. Tom Wilkie merumuskan metode RED untuk _service_ yang melayani permintaan. Brendan Gregg merumuskan metode USE untuk sumber daya seperti CPU, disk, dan _pool_ koneksi.#footnote[Brendan Gregg, "Thinking Methodically about Performance", _ACM Queue_, 2012.] @tbl-15-red-use membandingkan keduanya.

#figure(
  table(
    columns: (0.6fr, 1fr, 1.8fr, 1.9fr),
    [Metode], [Dipakai untuk], [Yang diukur], [Contoh di Lumbung],
    [RED], [_Service_ yang menerima permintaan], [_Rate_: permintaan per detik. _Errors_: permintaan gagal per detik. _Duration_: sebaran latensi.], [`POST /checkout` saat jam sibuk: 25 RPS, 0,05% gagal, p95 540 ms.],
    [USE], [Sumber daya: CPU, memori, disk, _pool_ koneksi], [_Utilization_: persen waktu sibuk. _Saturation_: pekerjaan yang menunggu. _Errors_: kesalahan sumber daya.], [_Pool_ koneksi PostgreSQL milik Pesanan: 70% terpakai, 12 permintaan menunggu koneksi.],
  ),
  caption: [Metode RED dan USE.],
) <tbl-15-red-use>

Lumbung menaruh tiga grafik RED di bagian paling atas dasbor setiap _service_. Metrik USE ada di bawahnya, untuk dilihat setelah RED menunjukkan ada yang tidak beres. Urutan ini mengikuti cara orang mencari masalah: mulai dari gejala yang dirasakan pengguna, baru turun ke penyebab.

Konsumen Kafka butuh perhatian khusus, karena ia tidak menerima permintaan HTTP sehingga RED-nya tidak jelas. Metrik terpenting untuk konsumen adalah ketertinggalan (_consumer lag_): jumlah pesan yang sudah masuk ke topik tetapi belum diproses. Dalam bahasa USE, ini adalah saturasi. Konsumen Notifikasi bisa terlihat sehat dari CPU dan _error_-nya, padahal tertinggal 40.000 pesan dan pelanggan menerima kabar "pesanan dikirim" satu jam terlambat.

=== Kardinalitas

Metrik biasanya punya label, yaitu pasangan nama dan nilai seperti `status="500"` yang dipakai untuk memotong data. Setiap kombinasi unik nilai label membentuk satu deret waktu (_time series_) yang disimpan sendiri. Metrik `http_requests_total` dengan label `endpoint` (20 nilai), `status` (5 nilai), dan `pod` (30 nilai) menghasilkan 3.000 deret waktu. Jumlah itu masih wajar. Jika seseorang menambahkan label `id_pengguna`, jumlahnya bisa dikalikan sampai 1,2 juta. Basis data metrik melambat, lalu tagihannya melonjak.

Jumlah nilai unik sebuah label disebut kardinalitas. Aturannya sederhana: label metrik hanya untuk nilai yang jumlahnya kecil dan terbatas, seperti nama _endpoint_, kode status, dan wilayah. Nilai yang jumlahnya tidak terbatas, seperti id pengguna, id pesanan, dan URL lengkap, tempatnya di log dan _trace_. Lumbung memasang _alert_ yang memberi tahu tim pemilik jika satu metrik melewati 10.000 deret waktu.

== Distributed tracing

_Trace_ adalah catatan perjalanan satu permintaan. Ia terdiri atas beberapa _span_. Satu _span_ mewakili satu unit kerja, misalnya satu panggilan HTTP, satu kueri basis data, atau satu fungsi penting. Setiap _span_ punya waktu mulai, durasi, atribut, dan _span_ induk. Dari hubungan induk dan anak itu, alat seperti Jaeger atau Grafana Tempo menggambar diagram air terjun (_waterfall_) seperti @gbr-15-waterfall.

#let air-terjun(rentang, total, tanda, lebar: 66mm, tinggi: 8pt) = text(font: font-sans, size: 7.2pt, grid(
  columns: (46mm, lebar, 14mm),
  row-gutter: 3.2pt,
  column-gutter: 3pt,
  align: (left + horizon, left + horizon, right + horizon),
  ..rentang.map(r => (
    pad(left: r.at(3) * 2.6mm, r.at(0)),
    box(width: lebar, height: tinggi, tanda.map(t => place(dx: lebar * t / total, line(angle: 90deg, length: tinggi, stroke: 0.3pt + warna.garis))).join() + place(dx: lebar * r.at(1) / total, box(width: calc.max(lebar * r.at(2) / total, 1.2pt), height: tinggi, radius: 1pt, fill: r.at(4).fill, stroke: 0.6pt + r.at(4).stroke))),
    text(fill: warna.abu, r.at(5)),
  )).flatten(),
  [],
  box(width: lebar, height: 9pt, tanda.map(t => place(dx: lebar * t / total - 3pt, text(fill: warna.abu, str(t / 1000).replace(".", ",") + " s"))).join()),
  [],
))

#gambar(
  air-terjun(
    (
      ("POST /checkout (gateway)", 0, 1150, 0, palet.service, "1.150 ms"),
      ("Pesanan: buat_pesanan", 15, 1120, 1, palet.service, "1.120 ms"),
      ("DB: SELECT keranjang", 25, 35, 2, palet.data, "35 ms"),
      ("Katalog: cek_stok", 70, 120, 2, palet.service, "120 ms"),
      ("Pengiriman: hitung_ongkir", 200, 540, 2, palet.bahaya, "540 ms"),
      ("HTTP ke kurir A", 215, 500, 3, palet.bahaya, "timeout"),
      ("HTTP ke kurir B", 215, 140, 3, palet.service, "140 ms"),
      ("Promo: hitung_diskon", 760, 70, 2, palet.service, "70 ms"),
      ("Pembayaran: buat_tagihan", 840, 270, 2, palet.service, "270 ms"),
      ("DB: INSERT pesanan", 1115, 18, 2, palet.data, "18 ms"),
    ),
    1150,
    (0, 250, 500, 750, 1000),
  ),
  [_Trace_ satu checkout yang lambat saat Panen Raya 2025. Indentasi menunjukkan hubungan induk dan anak. Panggilan ke kurir A berhenti di _timeout_ 500 ms, sehingga Pengiriman hanya menampilkan kurir B.],
  label: <gbr-15-waterfall>,
)

Gambar itu diambil dari Panen Raya 2025, saat API kurir yang sama kembali melambat. Kali ini Lumbung sudah memasang _timeout_ dan rencana cadangan (#bab(13)), sehingga checkout tetap jalan. Namun p95-nya naik ke 1,1 detik, di atas target 800 ms. Satu pandangan ke _trace_ sudah cukup: panggilan ke kurir A selalu berhenti di _timeout_ 500 ms. Atribut kota tujuan pada _span_ itu menunjukkan bahwa semua _trace_ yang lambat menuju Sumatra. Pertanyaan yang setahun sebelumnya butuh 40 menit kini terjawab dalam dua klik.

=== Propagasi konteks

Agar _span_ dari enam _service_ bisa disusun menjadi satu _trace_, setiap _service_ harus meneruskan identitas _trace_ ke _service_ berikutnya. Mekanisme ini disebut propagasi konteks. Standar yang dipakai hampir semua alat sekarang adalah W3C Trace Context.#footnote[W3C, "Trace Context", W3C Recommendation, 2020.] Konteks ikut terkirim lewat _header_ HTTP `traceparent`, misalnya:

```text
traceparent: 00-4bf92f3577b34da6a3ce929d0e0e4736-00f067aa0ba902b7-01
```

Bagian pertama adalah versi format. Bagian kedua adalah id _trace_, 32 karakter heksadesimal. Bagian ketiga adalah id _span_ pemanggil. Bagian terakhir berisi _flag_, misalnya apakah _trace_ ini disampel. Untuk _event_ Kafka, _service_ pengirim menitipkan konteks yang sama di _header_ pesan. Dengan begitu, _trace_ bisa berlanjut ke konsumen yang memproses pesan itu beberapa detik kemudian.

=== OpenTelemetry

OpenTelemetry (OTel) adalah standar terbuka untuk menghasilkan dan mengirim log, metrik, dan _trace_. Ia lahir pada 2019 dari penggabungan dua proyek sebelumnya, OpenTracing dan OpenCensus. Keuntungan utamanya bagi arsitektur adalah pemisahan. Kode Anda bergantung pada API OpenTelemetry, bukan pada vendor penyimpanan tertentu. @gbr-15-otel menunjukkan aliran datanya di Lumbung.

#gambar(
  arsitektur(
    spacing: (11mm, 6mm),
    svc((0, 0), [Pesanan], ket: [SDK OTel]),
    svc((0, 1), [Pengiriman], ket: [SDK OTel]),
    svc((0, 2), [Tanya Lumbung], ket: [SDK OTel]),
    kotak((1, 1), [OTel Collector], ket: [_batch_, _sampling_,\ sensor data pribadi]),
    store((2, 0), [_Trace_], ket: [Tempo]),
    store((2, 1), [Metrik], ket: [Prometheus]),
    store((2, 2), [Log], ket: [Loki]),
    ext((3, 1), [Grafana], ket: [dasbor & alert]),
    edge((0, 0), (1, 1), "-|>"),
    edge((0, 1), (1, 1), "-|>", [OTLP]),
    edge((0, 2), (1, 1), "-|>"),
    edge((1, 1), (2, 0), "-|>"),
    edge((1, 1), (2, 1), "-|>"),
    edge((1, 1), (2, 2), "-|>"),
    edge((2, 0), (3, 1), "-|>"),
    edge((2, 1), (3, 1), "-|>"),
    edge((2, 2), (3, 1), "-|>"),
  ),
  [_Pipeline_ OpenTelemetry di Lumbung. _Service_ hanya tahu alamat Collector. Penyimpanan di sebelah kanan bisa diganti tanpa mengubah kode _service_.],
  label: <gbr-15-otel>,
)

SDK di setiap _service_ mengirim data lewat protokol OTLP ke OpenTelemetry Collector. Collector adalah proses terpisah yang mengumpulkan, mengolah, lalu meneruskan data ke penyimpanan. Di Collector, Lumbung menyamarkan data pribadi, menambahkan atribut seperti nama klaster, dan menjalankan _sampling_. Saat Lumbung pindah penyimpanan _trace_ pada 2025, yang berubah hanya konfigurasi Collector. Tidak ada satu baris kode _service_ pun yang disentuh.

@kode-15-otel memasang OpenTelemetry di _service_ Pesanan. Instrumentasi otomatis untuk FastAPI dan httpx membuat _span_ untuk setiap permintaan masuk dan keluar. Instrumentasi httpx juga menambahkan _header_ `traceparent` ke setiap panggilan keluar.

#figure(
  ```python
  from fastapi import FastAPI
  from opentelemetry import trace
  from opentelemetry.exporter.otlp.proto.grpc.trace_exporter import (
      OTLPSpanExporter,
  )
  from opentelemetry.instrumentation.fastapi import FastAPIInstrumentor
  from opentelemetry.instrumentation.httpx import HTTPXClientInstrumentor
  from opentelemetry.sdk.resources import Resource
  from opentelemetry.sdk.trace import TracerProvider
  from opentelemetry.sdk.trace.export import BatchSpanProcessor


  def pasang_tracing(app: FastAPI, versi: str) -> None:
      sumber = Resource.create(
          {"service.name": "pesanan", "service.version": versi}
      )
      penyedia = TracerProvider(resource=sumber)
      # alamat Collector dibaca dari OTEL_EXPORTER_OTLP_ENDPOINT
      penyedia.add_span_processor(BatchSpanProcessor(OTLPSpanExporter()))
      trace.set_tracer_provider(penyedia)
      # span untuk setiap permintaan masuk, kecuali probe Kubernetes
      FastAPIInstrumentor.instrument_app(
          app, excluded_urls="healthz,readyz"
      )
      # span untuk setiap panggilan keluar, plus header traceparent
      HTTPXClientInstrumentor().instrument()
  ```,
  caption: [Memasang _tracing_ OpenTelemetry di _service_ FastAPI. Data dikirim berkelompok (_batch_) ke Collector agar tidak menambah latensi permintaan.],
) <kode-15-otel>

Instrumentasi otomatis hanya melihat batas proses: permintaan masuk, panggilan HTTP keluar, kueri basis data. Untuk logika bisnis yang penting, tambahkan _span_ manual dengan atribut yang berguna saat mencari masalah, seperti @kode-15-span. Di sinilah nilai berkardinalitas tinggi seperti kota tujuan boleh dicatat. Jika fungsi melempar _exception_, `start_as_current_span` otomatis mencatatnya dan menandai _span_ itu gagal.

#figure(
  ```python
  tracer = trace.get_tracer("lumbung.pengiriman")


  async def hitung_ongkir(pesanan: Pesanan, kurir: KlienKurir) -> int:
      with tracer.start_as_current_span("hitung_ongkir") as span:
          span.set_attribute("lumbung.kurir", kurir.nama)
          span.set_attribute("lumbung.kota_tujuan", pesanan.kota_tujuan)
          span.set_attribute("lumbung.berat_gram", pesanan.berat_gram)
          biaya = await kurir.tarif(
              asal=pesanan.kota_asal,
              tujuan=pesanan.kota_tujuan,
              berat_gram=pesanan.berat_gram,
          )
          span.set_attribute("lumbung.ongkir_rupiah", biaya)
          return biaya
  ```,
  caption: [_Span_ manual dengan atribut bisnis. Atribut inilah yang memungkinkan pertanyaan "apakah yang lambat hanya tujuan Sumatra?" dijawab dari data _trace_.],
) <kode-15-span>

=== Sampling

Menyimpan semua _trace_ dari 1.800 permintaan per detik itu mahal. _Sampling_ memilih sebagian _trace_ untuk disimpan. Ada dua cara.

_Head sampling_ memutuskan di awal permintaan, misalnya 5% secara acak, dan keputusannya ikut diteruskan lewat _flag_ di `traceparent`. Cara ini murah. Kelemahannya, _trace_ yang lambat atau gagal punya peluang yang sama besar untuk dibuang, padahal justru itu yang paling dicari saat insiden.

_Tail sampling_ menunggu sampai _trace_ selesai di Collector, baru memutuskan. Lumbung menyimpan semua _trace_ yang mengandung _error_ atau lebih lambat dari 2 detik, ditambah 5% dari sisanya. Harganya ada dua. Collector harus menahan semua _span_ di memori selama beberapa detik. Semua _span_ dari satu _trace_ juga harus sampai ke instans Collector yang sama, sehingga Lumbung memasang dua lapis Collector: lapis pertama membagi _span_ berdasarkan id _trace_, lapis kedua yang memutuskan.

#tradeoff(judul: [Berapa banyak data yang layak disimpan])[
  Setiap sinyal yang disimpan memudahkan _debugging_ berikutnya, dan setiap sinyal juga ditagih. Pada 2025, biaya observabilitas Lumbung mencapai sekitar 9% dari tagihan infrastruktur. Mereka menetapkan batas 10% dan mengatur masa simpan sesuai kegunaan. Metrik disimpan 13 bulan, supaya Panen Raya tahun ini bisa dibandingkan dengan tahun lalu. _Trace_ disimpan 14 hari, karena hampir semua penyelidikan insiden selesai dalam seminggu. Log biasa disimpan 30 hari, log _error_ 90 hari. Menyimpan semuanya selamanya terdengar aman, tetapi biayanya tumbuh lebih cepat daripada manfaatnya.
]

=== Profil berkelanjutan

_Trace_ bisa memberi tahu bahwa _span_ `hitung_peringkat` di Katalog memakan 300 ms. _Trace_ tidak memberi tahu baris kode mana yang menghabiskan waktu itu. Untuk pertanyaan seperti ini, Anda butuh profil. _Profiler_ mengambil sampel tumpukan panggilan (_stack trace_) puluhan kali per detik, lalu menjumlahkannya. Hasilnya menunjukkan fungsi mana yang paling banyak memakai CPU atau memori.

Dulu profil hanya diambil di laptop saat ada masalah. Sekarang alat seperti Pyroscope atau Parca bisa mengambilnya terus-menerus di produksi dengan beban tambahan beberapa persen CPU. Lumbung memakainya untuk _service_ yang berat di komputasi, seperti Katalog & Pencarian. Pada 2025, profil menunjukkan bahwa 40% CPU Katalog habis untuk mengurai JSON yang sama berulang kali. Satu _cache_ kecil menurunkan jumlah pod Katalog dari 24 menjadi 15. OpenTelemetry sedang mengembangkan profil sebagai sinyal keempat, sehingga kelak profil bisa ditautkan langsung ke _span_.

== SLI, SLO, dan error budget

Metrik dan _trace_ menjawab pertanyaan "apa yang terjadi?". SLO menjawab pertanyaan yang lebih penting bagi bisnis: apakah pengguna terlayani dengan cukup baik? Google memopulerkan konsep ini lewat buku _Site Reliability Engineering_.#footnote[Betsy Beyer, Chris Jones, Jennifer Petoff, dan Niall Richard Murphy (ed.), _Site Reliability Engineering_, O'Reilly, 2016.]

Ada tiga istilah yang saling berkait:

- SLI (_service level indicator_) adalah ukuran dari sudut pandang pengguna. Biasanya berupa proporsi: jumlah kejadian baik dibagi jumlah semua kejadian. Contohnya, proporsi permintaan checkout yang berhasil.
- SLO (_service level objective_) adalah target untuk SLI dalam satu jendela waktu. Contohnya, 99,9% permintaan checkout berhasil dalam 30 hari.
- _Error budget_ adalah porsi yang boleh gagal, yaitu 100% dikurangi SLO. Dengan SLO 99,9%, _error budget_-nya 0,1%.

@tbl-15-slo menunjukkan SLO utama Lumbung. SLI diukur di API _gateway_, sedekat mungkin dengan pengguna. Kegagalan yang tidak pernah sampai ke _service_, misalnya saat _gateway_ membalas 503 karena tidak ada pod yang siap, tetap ikut terhitung.

#figure(
  table(
    columns: (1.1fr, 2.4fr, 0.6fr, 0.7fr),
    [Layanan], [SLI (kejadian baik dibagi semua kejadian)], [SLO], [Jendela],
    [Checkout: ketersediaan], [Permintaan `POST /checkout` yang tidak berakhir dengan 5xx atau _timeout_], [99,9%], [30 hari],
    [Checkout: latensi], [Permintaan checkout yang selesai dalam 800 ms], [95%], [30 hari],
    [Pencarian produk], [Permintaan pencarian yang selesai dalam 300 ms], [99%], [30 hari],
    [Tanya Lumbung], [Pertanyaan yang token pertamanya muncul dalam 1,5 detik], [95%], [30 hari],
    [Notifikasi pesanan], [Perubahan status pesanan yang sampai ke pelanggan dalam 60 detik], [99%], [30 hari],
  ),
  caption: [SLO utama Lumbung pada 2026.],
) <tbl-15-slo>

Angka di tabel perlu diterjemahkan agar terasa. Checkout Lumbung menerima sekitar 3,6 juta permintaan dalam 30 hari. _Error budget_ 0,1% berarti sekitar 3.600 permintaan boleh gagal dalam sebulan. Jika semua kegagalan itu terjadi sekaligus sebagai gangguan total, durasinya setara 43 menit.

Mengapa tidak menargetkan 100%? Setiap tambahan angka sembilan biayanya naik berlipat, sementara pengguna tidak bisa membedakan 99,99% dari 100%. Jaringan seluler mereka sendiri gagal jauh lebih sering dari itu. SLO yang baik berada sedikit di atas titik saat pengguna mulai merasa terganggu, bukan setinggi mungkin.

SLO juga berbeda dari SLA (_service level agreement_). SLA adalah janji tertulis kepada pelanggan atau mitra, biasanya dengan konsekuensi uang jika dilanggar. Lumbung punya SLA dengan restoran mitra untuk API pemesanan grosir: ketersediaan 99,5% per bulan. Lumbung membuat SLO internal untuk API yang sama lebih ketat, yaitu 99,9%, supaya tim sudah bergerak jauh sebelum SLA terancam.

_Error budget_ juga mengubah cara tim berdebat. Kebijakan Lumbung tertulis: selama _error budget_ masih ada, tim bebas merilis sesering apa pun. Jika _error budget_ habis, rilis fitur baru berhenti, dan tim memakai waktunya untuk keandalan sampai anggaran pulih. Debat "kita terlalu sering merilis" berubah menjadi angka yang disepakati bersama oleh produk dan engineering.

== Alert berbasis burn rate

_Alert_ lama di Lumbung berbunyi jika tingkat _error_ di atas 1% selama 5 menit. Aturan ini punya dua masalah. Lonjakan singkat yang tidak berarti membangunkan orang di tengah malam. Sebaliknya, _error_ 0,5% yang berlangsung enam hari tidak pernah memicu _alert_, padahal menghabiskan seluruh _error budget_ bulan itu.

_Burn rate_ mengukur seberapa cepat _error budget_ terpakai: tingkat kegagalan saat ini dibagi tingkat kegagalan yang diizinkan SLO. _Burn rate_ 1 berarti anggaran habis tepat di akhir jendela 30 hari. _Burn rate_ 10 berarti anggaran habis dalam 3 hari. @gbr-15-burn menunjukkan dua bulan yang berbeda di Lumbung.

#let label-biasa = [Bulan biasa (_burn rate_ 0,6)]
#let label-insiden = [Bulan dengan dua insiden]

#gambar(
  grafik(
    xlabel: [Hari dalam jendela 30 hari],
    ylabel: [Sisa _error budget_ (%)],
    legend: (position: bottom + left),
    xlim: (0, 30),
    ylim: (-20, 105),
    lq.plot((0, 30), (100, 40), mark: none, label: label-biasa),
    lq.plot((0, 12, 12.2, 21, 21.1, 30), (100, 76, 41, 23, 8, -10), mark: none, label: label-insiden),
    lq.hlines(0, stroke: (paint: rgb("#b42318"), thickness: 0.7pt, dash: "dashed")),
    lq.place(12.6, 62, align: left, text(size: 6.6pt, fill: warna.abu, "insiden 1")),
    lq.place(21.5, 16, align: left, text(size: 6.6pt, fill: warna.abu, "insiden 2")),
  ),
  [Sisa _error budget_ SLO ketersediaan checkout. Di bulan kedua, anggaran habis pada hari ke-25, sehingga rilis fitur dihentikan sampai akhir jendela. #ilustratif],
  label: <gbr-15-burn>,
)

_The Site Reliability Workbook_ menganjurkan _alert_ yang melihat dua jendela waktu sekaligus.#footnote[Betsy Beyer, Niall Richard Murphy, David K. Rensin, Kent Kawahara, dan Stephen Thorne (ed.), _The Site Reliability Workbook_, O'Reilly, 2018.] Jendela panjang memastikan masalahnya cukup serius. Jendela pendek memastikan masalahnya masih berlangsung, sehingga _alert_ berhenti tidak lama setelah masalah selesai. Lumbung memakai tiga aturan dari buku itu:

1. _Burn rate_ 14,4 dalam 1 jam dan dalam 5 menit terakhir: panggil engineer _on-call_. Artinya, 2% anggaran sebulan habis dalam satu jam.
2. _Burn rate_ 6 dalam 6 jam dan dalam 30 menit terakhir: panggil engineer _on-call_. Artinya, 5% anggaran habis dalam enam jam.
3. _Burn rate_ 1 dalam 3 hari dan dalam 6 jam terakhir: buat tiket untuk jam kerja.

@kode-15-burn menuliskan logikanya dalam Python supaya mudah dibaca. Di produksi, Lumbung menulisnya sebagai aturan _alert_ di sistem metrik, tetapi logikanya sama.

#figure(
  ```python
  from dataclasses import dataclass

  SLO = 0.999
  ANGGARAN = 1 - SLO  # 0,1% permintaan boleh gagal


  @dataclass(frozen=True)
  class AturanAlert:
      jendela_panjang: str
      jendela_pendek: str
      ambang: float
      tindakan: str


  ATURAN = (
      AturanAlert("1h", "5m", 14.4, "panggil on-call"),
      AturanAlert("6h", "30m", 6.0, "panggil on-call"),
      AturanAlert("3d", "6h", 1.0, "buat tiket"),
  )


  def burn_rate(gagal: int, total: int) -> float:
      return 0.0 if total == 0 else (gagal / total) / ANGGARAN


  def periksa(hitungan: dict[str, tuple[int, int]]) -> list[str]:
      """hitungan: jendela -> (jumlah gagal, jumlah total)."""
      hasil: list[str] = []
      for a in ATURAN:
          panjang = burn_rate(*hitungan[a.jendela_panjang])
          pendek = burn_rate(*hitungan[a.jendela_pendek])
          if panjang >= a.ambang and pendek >= a.ambang:
              hasil.append(f"{a.tindakan}: burn rate {panjang:.1f}")
      return hasil
  ```,
  caption: [_Alert burn rate_ dengan dua jendela. _Alert_ hanya berbunyi jika kedua jendela melewati ambang yang sama.],
) <kode-15-burn>

== Dasbor dan kelelahan alert

_Alert_ yang terlalu banyak sama berbahayanya dengan _alert_ yang terlalu sedikit. Engineer yang menerima puluhan _alert_ tidak penting setiap minggu akan berhenti membaca _alert_. Kondisi ini disebut kelelahan _alert_ (_alert fatigue_).

#insiden(judul: [_Alert_ yang tidak lagi dibaca])[
  Pada awal 2024, tim Pesanan menerima rata-rata 140 _alert_ per minggu. Sebagian besar berasal dari aturan seperti "CPU di atas 80%" atau "antrean Kafka lebih dari 1.000 pesan", yang biasanya pulih sendiri dalam beberapa menit. Engineer _on-call_ mulai membisukan saluran _alert_ di malam hari.

  Suatu malam, _alert_ "disk basis data Pesanan 90%" berbunyi tepat waktu, di antara 30 _alert_ lain yang tidak penting malam itu. Tidak ada yang membacanya. Satu jam kemudian disk penuh, dan semua checkout gagal selama 50 menit.

  Setelah insiden ini, tim menghapus 80% aturan _alert_. Yang tersisa adalah _alert burn rate_ untuk setiap SLO, ditambah beberapa _alert_ untuk penyebab yang pasti berujung masalah, seperti disk yang diperkirakan penuh dalam 24 jam.
]

Lumbung kini memegang beberapa aturan sederhana untuk _alert_:

- _Alert_ yang memanggil orang harus berdasarkan gejala yang dirasakan pengguna, bukan penyebab yang mungkin. CPU 90% bukan masalah jika latensi checkout tetap normal.
- Setiap panggilan harus butuh tindakan manusia saat itu juga. Jika bisa menunggu besok pagi, jadikan tiket.
- Setiap _alert_ punya pemilik dan tautan ke _runbook_, yaitu dokumen singkat berisi langkah pertama yang perlu diambil.
- Jumlah panggilan diukur. Target Lumbung adalah rata-rata tidak lebih dari dua panggilan di luar jam kerja per minggu untuk setiap rotasi _on-call_.

Dasbor mengikuti prinsip yang mirip. Dasbor yang baik menjawab satu pertanyaan, bukan memuat 60 panel yang tidak pernah dibaca. Lumbung menyusunnya berlapis. Lapis pertama berisi status SLO semua layanan. Lapis kedua berisi metrik RED setiap _service_. Lapis ketiga berisi metrik USE dan dependensi. Dari setiap grafik latensi, ada tautan ke contoh _trace_ pada titik waktu yang sama, sehingga perpindahan dari gejala ke penyebab hanya butuh satu klik.

Observabilitas juga perlu dijaga saat sistem berubah. Di Lumbung, sebuah fitur belum dianggap selesai sebelum memenuhi tiga syarat. _Endpoint_ baru harus muncul di metrik RED. Setiap panggilan ke dependensi eksternal yang baru harus punya _span_ dengan atribut yang berguna. Alur bisnis yang baru harus punya minimal satu panel di dasbor tim. Ketiganya masuk daftar periksa _pull request_, sehingga tidak bergantung pada ingatan siapa pun.

#ai-corner(judul: [Trace untuk pemanggilan LLM])[
  Satu pertanyaan ke Tanya Lumbung melewati beberapa tahap: menulis ulang kueri, mencari potongan dokumen, memanggil _tool_, lalu memanggil LLM untuk jawaban akhir. Saat jawaban lambat, mahal, atau salah, Dimas perlu tahu tahap mana penyebabnya. Dimas bisa memakai _trace_ yang sama seperti untuk checkout, dengan atribut tambahan khas LLM: nama model, jumlah token masukan dan keluaran, waktu sampai token pertama, dan biaya.

  OpenTelemetry punya konvensi penamaan untuk atribut ini, misalnya `gen_ai.request.model` dan `gen_ai.usage.input_tokens`, walaupun statusnya masih dalam pengembangan. @kode-15-llm menunjukkan _span_ di sekitar panggilan `LLMClient`.

  #figure(
    ```python
    async def jawab_tercatat(
        llm: LLMClient,
        pesan: list[Message],
        harga: dict[str, tuple[float, float]],  # Rp per 1 juta token
    ) -> LLMResponse:
        model = "lumbung-besar"
        with tracer.start_as_current_span(f"chat {model}") as span:
            span.set_attribute("gen_ai.operation.name", "chat")
            span.set_attribute("gen_ai.request.model", model)
            hasil = await llm.generate(pesan, model=model)
            span.set_attributes({
                "gen_ai.usage.input_tokens": hasil.input_tokens,
                "gen_ai.usage.output_tokens": hasil.output_tokens,
            })
            masuk, keluar = harga[model]
            biaya = (
                hasil.input_tokens * masuk
                + hasil.output_tokens * keluar
            ) / 1_000_000
            span.set_attribute("lumbung.biaya_rupiah", biaya)
            return hasil
    ```,
    caption: [_Span_ untuk satu panggilan LLM dengan jumlah token dan biaya.],
  ) <kode-15-llm>

  Lumbung tidak menyimpan isi _prompt_ dan jawaban sebagai atribut _span_, karena isinya sering memuat data pribadi pelanggan dan ukurannya besar. Keduanya masuk ke penyimpanan terpisah, dengan penyamaran dan masa simpan yang lebih pendek. #bab(21) membahas cara memakai _trace_ ini untuk evaluasi kualitas jawaban.
]

#block(breakable: false, daftar-periksa(
  [Apakah setiap baris log berformat terstruktur dan membawa `trace_id`?],
  [Apakah ada data pribadi di log atau di atribut _span_?],
  [Apakah latensi dicatat sebagai histogram, bukan rata-rata atau persentil per pod?],
  [Apakah ada label metrik dengan nilai tak terbatas, seperti id pengguna atau URL lengkap?],
  [Apakah konteks _trace_ diteruskan lewat HTTP dan lewat _header_ pesan Kafka?],
  [Apakah setiap layanan penting punya SLI dari sudut pandang pengguna, SLO, dan kebijakan tertulis saat _error budget_ habis?],
  [Apakah setiap _alert_ yang memanggil orang butuh tindakan saat itu juga, dan punya _runbook_?],
))

#latihan(
  [Pilih satu _endpoint_ di sistem Anda. Tulis SLI ketersediaan dan latensinya sebagai rumus "kejadian baik dibagi semua kejadian". Dari mana data untuk setiap bagian rumus itu diambil?],
  [Sebuah _endpoint_ menerima 50 permintaan per detik. Hitung _error budget_ dalam jumlah permintaan per 30 hari untuk SLO 99,5% dan 99,95%. Berapa _burn rate_ jika 2% permintaan gagal selama satu jam?],
  [Ubah @kode-15-log agar nilai di kolom tambahan yang berisi nomor telepon atau email otomatis disamarkan sebelum ditulis.],
  [Gambar _waterfall_ untuk satu permintaan di sistem Anda berdasarkan pemahaman Anda sendiri. Jika sudah ada _tracing_, bandingkan dengan _trace_ yang sebenarnya. Di mana tebakan Anda paling meleset?],
  [Kumpulkan semua _alert_ yang berbunyi di tim Anda selama sebulan terakhir. Berapa persen yang benar-benar butuh tindakan saat itu juga? _Alert_ mana yang bisa diganti _alert burn rate_?],
)

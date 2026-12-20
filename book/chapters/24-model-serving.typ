#import "../template.typ": *
#import "../components.typ": *
#import "../diagrams.typ": *

= Model Serving dan ML Platform <bab-24>

Pada Oktober 2025, tim hukum Lumbung mengajukan satu pertanyaan ke Dimas. Setiap malam, pekerjaan pelabelan tiket mengirim teks tiket lengkap ke penyedia LLM. Teks itu berisi nama, alamat, dan nomor telepon pelanggan. Penyamaran otomatis dari #bab(22) menangkap NIK dan nomor telepon, tetapi alamat yang ditulis bebas, seperti "rumah cat hijau depan masjid", sering lolos. Apakah data ini perlu keluar dari Lumbung?

Dimas mengusulkan menjalankan model terbuka (_open-weight_), yaitu model yang bobotnya bisa diunduh siapa pun, di klaster Lumbung sendiri. Bagas, pemimpin tim platform, tidak menolak, tetapi ia bertanya: "Siapa yang bangun pukul tiga pagi kalau GPU-nya bermasalah?" Pertanyaan itu tepat. Memakai API penyedia berarti menyewa kemampuan sekaligus menyewa tim operasional mereka. Menjalankan model sendiri berarti mengambil alih keduanya.

Lumbung sebenarnya sudah menjalankan beberapa model sendiri. Model _embedding_ dan _reranker_ untuk RAG (#bab(19)) dan pencarian produk berjalan di dua GPU kecil milik tim Katalog & Pencarian. Model prediksi waktu kirim dan deteksi kecurangan sudah berjalan sejak 2024. Yang baru adalah model bahasa berukuran miliaran parameter, dengan kebutuhan memori dan pola beban yang sangat berbeda.

Setelah bab ini, Anda akan bisa menimbang _self-host_ dan API dengan angka, menghitung kebutuhan memori GPU, dan merancang _serving_ model di Kubernetes. Anda juga akan bisa mengelola versi model di registri dan memahami _pipeline fine-tuning_ serta _serving_ ML klasik.

== Self-host atau API

Keputusan _self-host_, yaitu menjalankan model di infrastruktur sendiri, sering diperdebatkan dengan satu argumen saja: biaya, atau privasi, atau "kita harus menguasai teknologinya". Keputusan yang baik menimbang beberapa hal sekaligus. @tbl-24-pertimbangan merangkum pertimbangan yang dipakai Lumbung.

#figure(
  table(
    columns: (1.1fr, 1.5fr, 1.5fr),
    [Pertimbangan], [API penyedia], [_Self-host_],
    [Biaya pada volume kecil], [Murah. Bayar per token yang dipakai.], [Mahal. GPU tetap dibayar saat menganggur.],
    [Biaya pada volume sangat besar], [Naik lurus mengikuti volume.], [Bisa lebih murah per token jika GPU terpakai penuh.],
    [Privasi data], [Data keluar dari infrastruktur sendiri; bergantung pada kontrak.], [Data tetap di dalam jaringan sendiri.],
    [Kualitas model], [Model paling mampu tersedia.], [Terbatas pada model terbuka, yang biasanya tertinggal beberapa bulan.],
    [Kontrol versi], [Penyedia bisa mengubah atau memensiunkan model.], [Versi dikunci sendiri, diganti kapan Anda mau.],
    [Kemampuan tim], [Cukup integrasi HTTP.], [Butuh keahlian GPU, server inferensi, dan _on-call_.],
  ),
  caption: [Pertimbangan memilih antara API penyedia dan _self-host_.],
) <tbl-24-pertimbangan>

Biaya biasanya menjadi bagian yang paling banyak disalahpahami. Penyedia API menagih per token, sehingga biayanya naik lurus. Biaya _self-host_ berbentuk tangga. Anda membayar GPU per jam, entah GPU itu sibuk atau menganggur. Anda juga membayar waktu engineer untuk mengurusnya. Lumbung memperkirakan setengah waktu satu engineer, sekitar Rp25 juta per bulan.

@gbr-24-impas membandingkan keduanya untuk tugas model kecil: API `lumbung-kecil` lawan model terbuka 8 miliar parameter (8B) yang di-_host_ sendiri. Sewa satu GPU 24 GB sekitar Rp12 juta per bulan. Satu GPU itu mampu melayani sekitar 12 miliar token per bulan untuk beban Lumbung, yang sebagian besar berupa token masukan. Lumbung butuh minimal dua GPU supaya layanan tetap hidup saat satu GPU bermasalah.

#gambar(
  grafik(
    width: 10cm, height: 4.8cm,
    xlabel: [Miliar token per bulan],
    ylabel: [Juta rupiah per bulan],
    xlim: (0, 30), ylim: (0, 100),
    legend: (position: bottom + right),
    lq.plot((0, 30), (0, 93.6), mark: none, label: [API `lumbung-kecil`]),
    lq.plot((0, 24, 24, 30), (49, 49, 61, 61), mark: none, label: [_Self-host_ model 8B, minimal 2 GPU]),
    lq.vlines(4.3, stroke: (paint: warna.abu, dash: "dashed", thickness: 0.8pt)),
    lq.place(4.6, 90, align: left)[volume Lumbung\ saat ini (± 4,3 miliar)],
    lq.scatter((15.7,), (49,), color: warna.tinta),
    lq.place(16.4, 46, align: left + top)[titik impas ± 15,7 miliar],
  ),
  [Biaya bulanan API dan _self-host_ untuk model kecil. Biaya _self-host_ mencakup GPU dan setengah waktu satu engineer. #ilustratif],
  label: <gbr-24-impas>,
)

Dengan harga ini, _self-host_ baru lebih murah di atas sekitar 16 miliar token per bulan. Volume Lumbung untuk tugas model kecil sekitar 4,3 miliar token per bulan. Di volume itu, API hanya berbiaya sekitar Rp13 juta, sedangkan _self-host_ Rp49 juta. Dari sisi uang saja, jawabannya jelas: tetap memakai API.

Grafik ini pun masih terlalu optimistis untuk _self-host_. Model terbuka baru muncul setiap beberapa bulan, dan setiap pergantian butuh evaluasi ulang, uji beban, dan rilis bertahap. _Image_ kontainer server inferensi perlu diperbarui untuk tambalan keamanan. Seseorang juga harus memantau kapasitas sebelum promo besar. Pekerjaan ini tidak muncul di tagihan, dan perkiraan setengah waktu satu engineer sering tidak cukup untuk menampungnya.

Lumbung tetap memutuskan _self-host_, tetapi dengan cakupan sempit. Hanya pekerjaan yang menyentuh teks tiket mentah yang pindah ke model sendiri: pelabelan tiket dan ringkasan tiket untuk petugas. Alasannya privasi, bukan biaya, dan tim menulis alasan itu terang-terangan di ADR. Jawaban Tanya Lumbung tetap memakai API, karena kualitas model terbuka berukuran 8 miliar parameter masih di bawah `lumbung-besar` untuk pertanyaan berat.

Keputusan ini juga punya syarat peninjauan ulang. Jika volume model kecil melewati 12 miliar token per bulan, tim akan menghitung ulang apakah penulisan ulang kueri dan _router_ (#bab(23)) layak ikut pindah. Di model _gateway_ (#bab(18)), model sendiri ini mendapat alias baru: `lumbung-lokal`.

== Di dalam server inferensi

Menjalankan LLM untuk banyak pengguna tidak sama dengan menjalankannya di laptop. Masalahnya ada di cara GPU bekerja saat menghasilkan token.

Ingat dua tahap dari #bab(23): _prefill_ membaca seluruh _prompt_, lalu _decode_ menghasilkan token satu per satu. Pada tahap _decode_, setiap langkah menghasilkan satu token per permintaan, dan setiap langkah mengharuskan GPU membaca seluruh bobot model dari memorinya. Untuk model 8B dalam format 16-bit, itu sekitar 16 GB per langkah. Kemampuan hitung GPU sebagian besar menganggur, karena yang membatasi adalah kecepatan membaca memori.

Jalan keluarnya adalah _batching_: memproses banyak permintaan sekaligus. Bobot dibaca sekali, lalu dipakai untuk menghasilkan token bagi semua permintaan di dalam _batch_. Dengan 30 permintaan dalam satu _batch_, _throughput_ bisa naik berlipat kali tanpa membuat setiap token jauh lebih lambat.

=== Continuous batching

_Batching_ sederhana punya masalah. Server menunggu sampai _batch_ penuh, lalu memproses semuanya sampai permintaan terpanjang selesai. Jawaban "Terima kasih, sama-sama" yang hanya lima token harus menunggu jawaban lain yang 600 token. Selama itu, permintaan baru tidak bisa mengisi slot yang sudah kosong.

_Continuous batching_ menjadwalkan ulang _batch_ di setiap langkah _decode_. Permintaan yang selesai langsung keluar, dan permintaan baru langsung masuk menggantikannya. Sistem Orca memperkenalkan ide penjadwalan per iterasi ini.#footnote[Gyeong-In Yu dkk., "Orca: A Distributed Serving System for Transformer-Based Generative Models", _OSDI_, 2022.] Hasilnya, GPU hampir selalu penuh dan antrean bergerak lebih cepat.

=== PagedAttention dan KV cache

Saat menghasilkan token, model menyimpan dua vektor, _key_ dan _value_, untuk setiap token sebelumnya di setiap lapisan. Tanpa simpanan ini, model harus menghitung ulang seluruh percakapan di setiap langkah. Simpanan ini disebut KV _cache_, dan ukurannya tumbuh seiring panjang percakapan.

Sistem lama memesan memori KV _cache_ untuk panjang maksimum di awal setiap permintaan. Jika batasnya 8.000 token tetapi jawaban hanya butuh 1.000, sisanya terbuang. Tim di balik vLLM, server inferensi sumber terbuka, memperkenalkan PagedAttention untuk mengatasi pemborosan ini.#footnote[Woosuk Kwon dkk., "Efficient Memory Management for Large Language Model Serving with PagedAttention", _SOSP_, 2023.] Idenya dipinjam dari memori virtual di sistem operasi. KV _cache_ dipecah menjadi blok kecil berukuran tetap, dan blok diberikan sedikit demi sedikit sesuai kebutuhan. Permintaan yang awalan _prompt_-nya sama bahkan bisa berbagi blok. Ini versi _self-host_ dari _prompt caching_ di #bab(23). Makalah tersebut melaporkan _throughput_ dua sampai empat kali lebih tinggi dibanding sistem sebelumnya pada latensi yang setara.

Lumbung memakai vLLM karena tiga hal: _continuous batching_ dan PagedAttention sudah bawaan, server HTTP-nya kompatibel dengan API OpenAI, dan komunitasnya besar. Alternatif yang sering dibandingkan antara lain Text Generation Inference dari Hugging Face, SGLang, dan TensorRT-LLM dari NVIDIA, yang biasanya dijalankan di balik Triton Inference Server. TensorRT-LLM sering memberi performa tertinggi di GPU NVIDIA, tetapi butuh langkah kompilasi model dan keahlian lebih. Untuk laptop engineer, llama.cpp atau Ollama sudah cukup.

== Menghitung memori GPU

Pertanyaan pertama saat memilih GPU adalah: apakah modelnya muat, dan berapa banyak percakapan yang bisa berjalan bersamaan? Anda bisa menghitung jawabannya dengan aritmetika sederhana.

Memori GPU terbagi ke tiga bagian. Bagian pertama adalah bobot model: jumlah parameter dikali jumlah byte per parameter. Model 8 miliar parameter dalam format 16-bit (2 byte) butuh 16 GB. Bagian kedua adalah cadangan untuk aktivasi dan kebutuhan internal server, sekitar 2 GB untuk model sebesar ini. Bagian ketiga, sisanya, dipakai untuk KV _cache_.

Ukuran KV _cache_ per token bergantung pada arsitektur model: 2 (_key_ dan _value_) × jumlah lapisan × jumlah kepala KV × dimensi per kepala × byte per angka. Pada model modern dengan _grouped-query attention_ (GQA), beberapa kepala atensi (_attention head_) berbagi satu kepala KV, sehingga jumlahnya kecil. Banyak model 8B memakai 32 lapisan, 8 kepala KV, dan dimensi 128. Hasilnya 131.072 byte, atau sekitar 0,13 MB per token. @kode-24-memori menghitungnya.

#figure(
  ```python
  from dataclasses import dataclass

  GB = 1e9


  @dataclass(frozen=True)
  class Model:
      parameter: float     # jumlah parameter, mis. 8e9
      lapisan: int
      kepala_kv: int       # model dengan GQA punya sedikit kepala KV
      dimensi_kepala: int


  def kv_per_token(m: Model, byte_kv: float = 2) -> float:
      # 2 = satu vektor key dan satu vektor value
      return 2 * m.lapisan * m.kepala_kv * m.dimensi_kepala * byte_kv


  def kapasitas_token(
      m: Model, gpu_gb: float, byte_param: float, cadangan_gb: float = 2
  ) -> int:
      sisa = (gpu_gb - cadangan_gb) * GB - m.parameter * byte_param
      if sisa <= 0:
          raise ValueError("bobot model tidak muat di GPU ini")
      return int(sisa // kv_per_token(m))


  m8b = Model(parameter=8e9, lapisan=32, kepala_kv=8, dimensi_kepala=128)
  for nama, byte in [("16-bit", 2), ("8-bit", 1), ("4-bit", 0.5)]:
      token = kapasitas_token(m8b, gpu_gb=24, byte_param=byte)
      print(nama, token, "token, ±", token // 4_500, "permintaan")
  # 16-bit 45776 token, ± 10 permintaan
  # 8-bit 106811 token, ± 23 permintaan
  # 4-bit 137329 token, ± 30 permintaan
  ```,
  caption: [Menghitung berapa token KV _cache_ yang muat di GPU 24 GB, dengan permintaan rata-rata 4.500 token.],
) <kode-24-memori>

Angka "± 10 permintaan" penting untuk kapasitas. Jika setiap permintaan rata-rata 4.500 token, GPU 24 GB dengan model 16-bit hanya bisa memproses sekitar sepuluh permintaan bersamaan. Permintaan kesebelas menunggu di antrean. Dari angka ini, Hukum Little (#bab(13)) memberi jumlah GPU yang dibutuhkan: jumlah permintaan bersamaan sama dengan laju kedatangan dikali lama setiap permintaan.

=== Kuantisasi

Kuantisasi menyimpan setiap bobot dengan lebih sedikit bit: 8 atau 4 bit, bukan 16. Bobot model 8B turun dari 16 GB ke 8 GB atau 4 GB. Memori yang dihemat menjadi ruang KV _cache_, sehingga lebih banyak permintaan bisa berjalan bersamaan. @gbr-24-memori menunjukkan pembagiannya.

#gambar(
  grafik(
    width: 10cm, height: 4.4cm,
    xlabel: [Memori GPU (GB)],
    xlim: (0, 112),
    ylim: (-0.6, 3.6),
    yaxis: (ticks: ((0, [70B 4-bit · GPU 80 GB]), (1, [8B 4-bit · GPU 24 GB]), (2, [8B 8-bit · GPU 24 GB]), (3, [8B 16-bit · GPU 24 GB])), subticks: none),
    legend: (position: right + top),
    lq.hbar((16, 8, 4, 35), (3, 2, 1, 0), base: 0, width: 0.55, label: [Bobot]),
    lq.hbar((22, 22, 22, 77), (3, 2, 1, 0), base: (16, 8, 4, 35), width: 0.55, label: [KV _cache_]),
    lq.hbar((24, 24, 24, 80), (3, 2, 1, 0), base: (22, 22, 22, 77), width: 0.55, label: [Cadangan]),
    lq.place(25.5, 3, align: left + horizon)[± 46 ribu token],
    lq.place(25.5, 2, align: left + horizon)[± 107 ribu token],
    lq.place(25.5, 1, align: left + horizon)[± 137 ribu token],
    lq.place(81.5, 0, align: left + horizon)[± 128 ribu token],
  ),
  [Pembagian memori GPU untuk beberapa konfigurasi. Angka di kanan adalah kapasitas KV _cache_. Model 70B memakai 80 lapisan, sehingga KV _cache_ per tokennya 2,5 kali model 8B. #ilustratif],
  label: <gbr-24-memori>,
)

Kuantisasi tidak gratis. Kualitas jawaban bisa turun, dan penurunannya berbeda per tugas. Untuk 8-bit, penurunannya biasanya kecil. Untuk 4-bit, beberapa tugas tetap baik dan beberapa lainnya turun terasa. Metode seperti GPTQ dan AWQ mengurangi penurunan ini, tetapi satu-satunya cara tahu pasti adalah menjalankan himpunan evaluasi Anda sendiri (#bab(21)) pada model yang sudah dikuantisasi. Lumbung memakai 8-bit untuk pelabel tiket. Versi 4-bit lebih hemat, tetapi akurasi kategori "pengembalian dana" turun empat poin, dan kategori itu yang paling mahal jika salah.

Model yang tidak muat di satu GPU bisa dibagi ke beberapa GPU dengan _tensor parallelism_, yang memecah setiap lapisan ke beberapa GPU. Model 70B dalam 16-bit butuh 140 GB hanya untuk bobot, sehingga perlu minimal dua GPU 80 GB. Pembagian ini menambah komunikasi antar-GPU, jadi pilih GPU dengan koneksi antar-GPU yang cepat, seperti NVLink, jika Anda menempuh jalan ini.

== Serving di Kubernetes

Lumbung menjalankan vLLM di klaster Kubernetes yang sama dengan _service_ lain, tetapi di kelompok node terpisah yang punya GPU. Tim platform memberi _taint_ pada node GPU, semacam tanda "dilarang masuk" bagi pod (#bab(16)). Hanya pod yang memang meminta GPU yang dijadwalkan ke sana. Tanpa _taint_, pod biasa bisa menempati node GPU yang mahal, dan pod vLLM malah tidak kebagian tempat. @gbr-24-serving menunjukkan susunannya.

#gambar(
  arsitektur(
    spacing: (18mm, 11mm),
    svc((0, 0), [Model _gateway_], ket: [alias → _backend_]),
    llm((1, 0), [vLLM `lumbung-lokal`], ket: [2–6 pod · node GPU]),
    store((2, 0), [Registri model], ket: [MLflow]),
    svc((0, 1), [Helpdesk & _job_ label], ket: [pemakai `lumbung-lokal`]),
    svc((1, 1), [Prometheus], ket: [metrik antrean]),
    svc((2, 1), [KEDA], ket: [_autoscaler_]),
    edge((0, 0), (1, 0), "-|>", [permintaan]),
    edge((0, 1), (0, 0), "-|>", [permintaan]),
    edge((2, 0), (1, 0), "-|>", [bobot]),
    edge((1, 0), (1, 1), "-|>", [metrik]),
    edge((1, 1), (2, 1), "-|>", [kueri]),
    edge((2, 1), (1, 0), "-|>", [ubah replika], label-side: right),
  ),
  [Arsitektur _serving_ `lumbung-lokal`. Tidak ada rute cadangan ke API penyedia, karena teks tiket tidak boleh keluar dari Lumbung.],
  label: <gbr-24-serving>,
)

=== Autoscaling berdasarkan antrean

_Autoscaling_ berdasarkan CPU, yang biasa dipakai untuk _service_ web, tidak berguna di sini. Pekerjaan berat terjadi di GPU, bukan di CPU. Pemakaian GPU juga menyesatkan, karena _continuous batching_ membuat GPU terlihat sibuk bahkan saat beban sedang.

Sinyal yang lebih jujur adalah antrean. vLLM mengekspos metrik Prometheus seperti `vllm:num_requests_waiting` (jumlah permintaan yang menunggu) dan `vllm:kv_cache_usage_perc` (seberapa penuh KV _cache_). Jika permintaan mulai menunggu, kapasitas memang kurang. Lumbung memakai KEDA, _autoscaler_ berbasis _event_ untuk Kubernetes, untuk membaca metrik itu dan mengubah jumlah replika.

```yaml
apiVersion: keda.sh/v1alpha1
kind: ScaledObject
metadata:
  name: vllm-lumbung-lokal
spec:
  scaleTargetRef:
    name: vllm-lumbung-lokal      # Deployment vLLM
  minReplicaCount: 2              # warm pool: tidak pernah turun ke nol
  maxReplicaCount: 6
  triggers:
    - type: prometheus
      metadata:
        serverAddress: http://prometheus.monitoring:9090
        query: sum(vllm:num_requests_waiting{namespace="ai-serving"})
        threshold: "4"            # rata-rata 4 antrean per replika
```

Lumbung sengaja tidak memakai satu pola yang umum untuk model sendiri. Banyak tim memasang _spillover_: jika antrean di server sendiri terlalu panjang, _gateway_ mengirim permintaan berikutnya ke API penyedia. Untuk `lumbung-lokal`, cara itu membatalkan alasan _self-host_ itu sendiri, karena teks tiket akan keluar dari Lumbung. Alasan sebuah keputusan ikut membatasi pilihan cadangannya. Saat antrean penuh, pelabelan malam cukup menunggu, dan ringkasan tiket ditampilkan sedikit lebih lambat.

Masalah terbesar _serving_ LLM adalah waktu menyala (_cold start_). Pod vLLM baru harus menunggu node GPU disiapkan (tiga sampai lima menit di penyedia _cloud_), menarik _image_ kontainer yang besarnya belasan GB, lalu memuat 16 GB bobot ke memori GPU. Totalnya bisa lima sampai sepuluh menit. Lonjakan beban yang datang dalam satu menit tidak bisa ditolong oleh _autoscaling_ yang butuh sepuluh menit.

Lumbung menjawabnya dengan tiga cara. Pertama, _warm pool_: selalu ada minimal dua replika yang menyala, walaupun malam hari bebannya kecil. Kedua, setiap node GPU menyalin bobot model ke disk lokalnya saat node dibuat, sehingga pod baru tidak mengunduh ulang dari _object storage_. Ketiga, ambang KEDA sengaja rendah, empat permintaan menunggu per replika, supaya penambahan replika dimulai lebih awal. _Readiness probe_ setiap pod baru lolos setelah server selesai memuat model, sehingga Kubernetes tidak mengirim lalu lintas ke pod yang belum siap.

#insiden(judul: [Dua GPU dikosongkan bersamaan])[
  Pada Januari 2026, petugas dukungan sudah terbiasa membaca ringkasan tiket dari `lumbung-lokal` di layar _helpdesk_. Suatu pagi pukul 09.10, penyedia _cloud_ menjalankan pemeliharaan terjadwal pada kelompok node GPU. Kedua node dikosongkan hampir bersamaan, sehingga kedua pod vLLM mati.

  Pod pengganti butuh sembilan menit untuk siap, karena node baru harus menyalin bobot ke disk lokalnya lebih dulu. Selama itu, panel ringkasan di _helpdesk_ menampilkan _error_ merah tanpa penjelasan. Beberapa petugas mengira tiketnya rusak dan membukanya berulang kali, sehingga permintaan yang menunggu makin banyak.

  Tim menambahkan tiga hal. Pertama, PodDisruptionBudget yang melarang lebih dari satu pod vLLM dikosongkan sekaligus, ditambah aturan agar kedua pod berada di zona berbeda. Kedua, panel ringkasan kini menampilkan "Ringkasan belum tersedia" dan tiket tetap bisa dikerjakan tanpa ringkasan. Ketiga, tes bulanan yang sengaja mematikan satu pod vLLM. Seperti dibahas di #bab(13), cara gagal yang belum pernah dicoba belum bisa dianggap aman.
]

=== Memanggil vLLM dari model _gateway_

vLLM menyediakan _endpoint_ yang kompatibel dengan API OpenAI, seperti `/v1/chat/completions`. Artinya, adapter `KlienKompatibelOpenAI` dari #bab(18) bisa dipakai tanpa perubahan. Yang berbeda hanya alamatnya. Model _gateway_ cukup menambah satu rute untuk alias `lumbung-lokal`.

Ada satu hal khusus. vLLM bisa memuat adapter LoRA, yaitu bobot tambahan kecil hasil _fine-tuning_ yang dipasang di atas model dasar (dibahas di subbab _fine-tuning_). Jangan tertukar dengan adapter `LLMClient` di #bab(18). Setiap adapter LoRA dipanggil dengan namanya sendiri di _field_ `model`. Jadi _gateway_ memetakan alias Lumbung ke nama adapter, bukan ke nama model dasar. @kode-24-vllm menunjukkan rute itu beserta pemeriksaan kesiapannya.

#figure(
  ```python
  import httpx

  URL_VLLM = "http://vllm-lumbung-lokal.ai-serving:8000"

  # Adapter dari Bab 18 dipakai apa adanya; hanya alamatnya yang beda.
  lokal = KlienKompatibelOpenAI(
      base_url=f"{URL_VLLM}/v1", api_key=KUNCI_VLLM
  )

  # Alias Lumbung -> nama adapter LoRA yang dimuat vLLM.
  ADAPTER = {
      "lumbung-lokal": "pelabel-tiket",
      "lumbung-lokal-ringkas": "peringkas-tiket",
  }


  async def rute_lokal_siap(http: httpx.AsyncClient) -> bool:
      """Dijalankan gateway tiap 10 detik, bukan per permintaan."""
      try:
          sehat = await http.get(f"{URL_VLLM}/health", timeout=1.0)
          if sehat.status_code != 200:
              return False
          r = await http.get(f"{URL_VLLM}/v1/models", timeout=1.0)
          r.raise_for_status()
          dimuat = {m["id"] for m in r.json()["data"]}
      except httpx.HTTPError:
          return False
      return set(ADAPTER.values()) <= dimuat
  ```,
  caption: [Rute `lumbung-lokal` di model _gateway_. Selama `rute_lokal_siap()` bernilai `False`, _gateway_ langsung menolak permintaan ke alias lokal dengan pesan _error_ yang jelas.],
) <kode-24-vllm>

`/health` hanya menjawab apakah mesin vLLM hidup. Server bisa sehat tetapi belum memuat adapter yang dibutuhkan, misalnya karena salah konfigurasi saat rilis. Daftar di `/v1/models` memastikan adapter `pelabel-tiket` benar-benar ada. Tanpa pemeriksaan ini, setiap permintaan baru ketahuan gagal setelah sampai di vLLM, lalu dicoba ulang dengan sia-sia.

Pemeriksaan berjalan di latar belakang, bukan di setiap permintaan. Saat rute lokal tidak siap, _gateway_ langsung menjawab dengan _error_ 503 tanpa menunggu _timeout_ koneksi. Pemanggil, yaitu _helpdesk_ dan _job_ pelabelan, tahu cara menangani _error_ itu: _helpdesk_ menampilkan tiket tanpa ringkasan, dan _job_ pelabelan mencoba lagi beberapa menit kemudian. Keputusan _retry_ tetap ada di satu tempat untuk setiap pemanggil, supaya tidak ada _retry_ berlapis yang menggandakan beban (#bab(13)).

== Registri model

Begitu ada lebih dari satu versi model, tim perlu cepat tahu versi mana yang berjalan di produksi, data latihnya, skor evaluasinya, dan cara kembali ke versi sebelumnya. Registri model menyimpan semua jawaban itu di satu tempat.

Lumbung memakai MLflow. Setiap model yang terdaftar punya nomor versi yang terus bertambah. Setiap versi bisa diberi _tag_, misalnya skor evaluasi dan sidik (_hash_) data latih. Setiap versi juga bisa diberi _alias_, yaitu nama yang bisa dipindah, seperti `produksi` atau `kandidat`. Kode _serving_ memuat model lewat alias, misalnya `models:/pelabel-tiket@produksi`. Mengganti model produksi cukup dengan memindahkan alias, tanpa mengubah kode atau konfigurasi _deployment_. @kode-24-registri menunjukkan langkah promosi yang dijalankan _pipeline_ setelah evaluasi.

#figure(
  ```python
  from mlflow import MlflowClient

  NAMA = "pelabel-tiket"
  SKOR_MINIMUM = 0.90


  def promosikan(versi: str, skor: float, sidik_data: str) -> bool:
      klien = MlflowClient()
      klien.set_model_version_tag(NAMA, versi, "skor_eval", f"{skor:.3f}")
      klien.set_model_version_tag(NAMA, versi, "sidik_data", sidik_data)

      produksi = klien.get_model_version_by_alias(NAMA, "produksi")
      skor_lama = float(produksi.tags.get("skor_eval", "0"))
      if skor < max(SKOR_MINIMUM, skor_lama):
          klien.set_registered_model_alias(NAMA, "kandidat", versi)
          return False  # ditinjau manusia, tidak otomatis naik

      lama = produksi.version
      klien.set_registered_model_alias(NAMA, "sebelumnya", lama)
      klien.set_registered_model_alias(NAMA, "produksi", versi)
      return True
  ```,
  caption: [Promosi versi model di MLflow. _Rollback_ cukup dengan memindahkan alias `produksi` ke versi yang ditandai `sebelumnya`.],
) <kode-24-registri>

Untuk LLM yang di-_fine-tune_, Lumbung tidak mendaftarkan bobot penuh 16 GB, melainkan adapter kecil beserta catatan model dasarnya. _Tag_ versi juga mencatat versi _prompt_ yang dipakai saat evaluasi. Model, adapter, dan _prompt_ adalah satu kesatuan. Mengganti salah satunya tanpa mengevaluasi ulang sama saja dengan merilis kode yang belum dites.

== Pipeline fine-tuning

_Fine-tuning_ melatih ulang model yang sudah ada dengan data Anda sendiri. #bab(19) sudah membahas kapan _fine-tuning_ bukan jawaban yang tepat: untuk fakta yang sering berubah, RAG lebih cocok. _Fine-tuning_ cocok untuk tugas sempit yang formatnya tetap, seperti pelabelan tiket. Di Lumbung, setiap tiket diberi satu dari 14 kategori, tingkat urgensi, dan sentimen.

Angkanya meyakinkan. Model kecil lewat API mencapai akurasi 86% pada himpunan uji. Model terbuka 8B tanpa pelatihan tambahan hanya 78%. Setelah di-_fine-tune_ dengan 12.000 tiket berlabel, model yang sama mencapai 91%.

Lumbung memakai LoRA (_Low-Rank Adaptation_).#footnote[Edward J. Hu dkk., "LoRA: Low-Rank Adaptation of Large Language Models", arXiv:2106.09685, 2021.] LoRA tidak mengubah bobot asli model. Ia menambahkan matriks kecil di beberapa lapisan, lalu hanya matriks kecil itu yang dilatih. Untuk GPT-3, makalahnya melaporkan jumlah parameter yang dilatih berkurang sekitar 10.000 kali. Hasil pelatihan Lumbung berupa adapter sekitar 50 MB, bukan salinan model 16 GB. Varian QLoRA melatih adapter di atas model dasar yang sudah dikuantisasi 4-bit, sehingga pelatihan muat di GPU yang lebih kecil.#footnote[Tim Dettmers dkk., "QLoRA: Efficient Finetuning of Quantized LLMs", _NeurIPS_, 2023.]

Adapter yang kecil membawa keuntungan arsitektur. vLLM bisa melayani beberapa adapter di atas satu model dasar, dengan opsi `--enable-lora` dan `--lora-modules`. Pelabel tiket dan peringkas tiket Lumbung memakai dua adapter berbeda di atas model dasar yang sama, di GPU yang sama. @gbr-24-finetune menunjukkan _pipeline_ lengkapnya.

#gambar(
  arsitektur(
    spacing: (8mm, 10mm),
    store((0, 0), [Tiket berlabel], ket: [label petugas]),
    svc((1, 0), [Bersihkan], ket: [duplikat, PII]),
    svc((2, 0), [Bagi per waktu], ket: [latih / uji]),
    llm((3, 0), [Latih LoRA], ket: [_job_ GPU]),
    svc((3, 1), [Evaluasi], ket: [vs produksi]),
    store((2, 1), [Registri model], ket: [alias kandidat]),
    svc((1, 1), [_Shadow_ → _canary_], ket: [#bab(16), #bab(17)]),
    llm((0, 1), [Produksi], ket: [vLLM + adapter]),
    edge((0, 0), (1, 0), "-|>"),
    edge((1, 0), (2, 0), "-|>"),
    edge((2, 0), (3, 0), "-|>"),
    edge((3, 0), (3, 1), "-|>"),
    edge((3, 1), (2, 1), "-|>", [lolos]),
    edge((2, 1), (1, 1), "-|>"),
    edge((1, 1), (0, 1), "-|>"),
    edge((0, 1), (0, 0), "--|>", [koreksi petugas], label-side: left),
  ),
  [_Pipeline fine-tuning_ pelabel tiket. Koreksi petugas di produksi menjadi data latih putaran berikutnya.],
  label: <gbr-24-finetune>,
)

Tim sering salah di dua langkah _pipeline_ ini. Pertama, pembagian data. Jika tiket dibagi secara acak, tiket dari minggu yang sama masuk ke data latih dan data uji sekaligus. Model terlihat pintar karena sudah "melihat" pola minggu itu. Lumbung membagi berdasarkan waktu: tiga bulan terakhir untuk uji, sisanya untuk latih. Pembagian ini meniru kenyataan, karena model akan menghadapi tiket dari masa depan.

Kedua, penyamaran data. Samarkan data latih walaupun model berjalan di dalam Lumbung. Model bisa menghafal potongan data latihnya dan mengeluarkannya kembali di jawaban. Alamat pelanggan tidak boleh muncul di ringkasan tiket orang lain.

Rilis model baru mengikuti jalur yang sama dengan kode. Model baru berjalan dalam mode _shadow_ selama seminggu, sama dengan _parallel run_ di #bab(17): ia menerima tiket nyata, tetapi hasilnya hanya dicatat dan dibandingkan dengan model produksi. Setelah itu model naik ke _canary_ 10% (#bab(16)), lalu 100%.

== ML klasik: batch, online, dan feature store

Tidak semua model di Lumbung adalah LLM. Model prediksi waktu kirim dan deteksi kecurangan adalah model _gradient boosting_ biasa, yang ukurannya hanya beberapa MB dan berjalan di CPU. Arsitektur _serving_-nya ditentukan oleh satu pertanyaan: kapan prediksi dibutuhkan? @tbl-24-batch-online membandingkan dua jawabannya.

#figure(
  table(
    columns: (1fr, 1.5fr, 1.5fr),
    [Aspek], [_Serving_ _batch_], [_Serving_ _online_],
    [Kapan prediksi dibuat], [Terjadwal, misalnya setiap malam.], [Saat diminta, di jalur permintaan pengguna.],
    [Latensi], [Tidak penting; yang penting selesai sebelum pagi.], [Puluhan milidetik.],
    [Sumber fitur], [Gudang data.], [_Online store_ seperti Redis, ditambah data dari permintaan.],
    [Cara gagal], [Prediksi basi jika _job_ gagal.], [Kesalahan atau _timeout_ di jalur pengguna.],
    [Contoh di Lumbung], [Prakiraan permintaan per produk per pemasok, dipakai _agent_ stok (#bab(20)).], [Perkiraan waktu kirim di halaman checkout; skor kecurangan saat pembayaran.],
  ),
  caption: [_Serving_ _batch_ dan _online_ untuk model ML klasik.],
) <tbl-24-batch-online>

Pilih _batch_ jika memungkinkan. Hasilnya cukup ditulis ke tabel, dan aplikasi membacanya seperti data biasa. Tidak ada _service_ tambahan yang harus selalu hidup. Prakiraan permintaan stok cukup dihitung sekali semalam untuk 9.000 pemasok.

Skor kecurangan tidak bisa begitu, karena skor harus dihitung dari transaksi yang sedang berjalan. Sebuah _service_ FastAPI kecil melayani model ini dan memuatnya dari registri saat mulai. Anggarannya 50 ms dari total 800 ms checkout. Jika _service_ ini lambat atau mati, checkout tidak boleh ikut gagal. Pembayaran memakai aturan sederhana sebagai cadangan, misalnya menahan transaksi di atas Rp5 juta dari akun berumur kurang dari sehari, sesuai pola _graceful degradation_ di #bab(13).

=== Feature store

Model waktu kirim memakai fitur, yaitu nilai masukan untuk model, seperti "rata-rata waktu kemas pemasok tujuh hari terakhir". Lumbung menghitung fitur ini di dua tempat: di gudang data dengan SQL untuk pelatihan, dan di _service_ dengan Python untuk _serving_. Dua implementasi dari satu definisi hampir pasti suatu saat berbeda. Perbedaan ini disebut _training-serving skew_.

#catatan(judul: [Selisih tujuh jam])[
  Model waktu kirim Lumbung pernah memperkirakan pesanan sore selalu tiba sehari lebih lambat. Penyebabnya: fitur "jam pesanan" di data latih dihitung dalam UTC, sedangkan _service_ _serving_ memakai WIB. Pesanan pukul 17.00 WIB terlihat seperti pesanan pukul 10.00 bagi model saat dilatih, tetapi tetap 17.00 saat _serving_. Tidak ada tes yang gagal, karena kedua kode benar menurut asumsinya masing-masing.
]

_Feature store_ mengatasi ini dengan mendefinisikan fitur satu kali. Definisi yang sama dipakai untuk mengisi _offline store_ (untuk pelatihan, biasanya di gudang data) dan _online store_ (untuk _serving_, biasanya di Redis). _Offline store_ juga menjawab pertanyaan "berapa nilai fitur ini pada saat transaksi itu terjadi?", sehingga data latih tidak memakai informasi dari masa depan. Feast adalah contoh _feature store_ sumber terbuka.

Untuk tiga model, Lumbung tidak memasang _feature store_ lengkap. Mereka memulai dengan satu pustaka Python berisi definisi fitur, yang dipakai _job_ pelatihan dan _service_ _serving_ sekaligus. Sebuah tes membandingkan hasil keduanya untuk sampel data yang sama. Jika jumlah model bertambah dan banyak fitur dipakai bersama, _feature store_ menjadi layak.

D. Sculley dan rekan-rekannya di Google menulis bahwa kode model hanya sebagian kecil dari sistem ML nyata. Sisanya adalah pengumpulan data, pengecekan data, _serving_, pemantauan, dan konfigurasi.#footnote[D. Sculley dkk., "Hidden Technical Debt in Machine Learning Systems", _NeurIPS_, 2015.] Hampir semua masalah yang Lumbung hadapi di bab ini, dari GPU yang dikosongkan sampai selisih zona waktu, terjadi di bagian "sisanya" itu.

#daftar-periksa(
  [Apa alasan utama _self-host_: biaya, privasi, atau kontrol? Apakah alasan itu ditulis di ADR beserta syarat peninjauan ulangnya?],
  [Berapa token KV _cache_ yang muat per GPU, dan berapa permintaan bersamaan yang bisa dilayani dengan panjang _prompt_ rata-rata Anda?],
  [Apakah _autoscaling_ memakai sinyal antrean, bukan CPU? Berapa lama pod baru siap dari nol?],
  [Apa yang terjadi jika semua pod model sendiri mati? Jika ada _fallback_ ke API, apakah ia tidak melanggar alasan _self-host_ Anda?],
  [Apakah setiap versi model di registri mencatat skor evaluasi, sidik data latih, dan versi _prompt_?],
  [Apakah data latih dibagi berdasarkan waktu dan sudah disamarkan?],
  [Apakah fitur model ML dihitung dari satu definisi yang sama untuk pelatihan dan _serving_?],
)

#latihan(
  [Hitung ulang @gbr-24-impas dengan harga GPU dan harga API yang berlaku di tempat Anda. Pada volume berapa titik impasnya? Faktor apa selain biaya yang mengubah keputusan Anda?],
  [Pakai @kode-24-memori untuk model 14B dengan 48 lapisan, 8 kepala KV, dan dimensi 128 di GPU 48 GB. Berapa permintaan 4.500 token yang bisa berjalan bersamaan dalam 16-bit dan 8-bit?],
  [Gambar ulang @gbr-24-serving untuk kasus model yang dipakai hanya pada jam kerja. Apakah _warm pool_ masih perlu? Apa risikonya jika replika boleh turun ke nol?],
  [Ubah @kode-24-registri agar promosi juga gagal jika skor salah satu kategori turun lebih dari tiga poin, walaupun skor total naik.],
  [Tulis ADR untuk memilih _serving_ _batch_ atau _online_ bagi model rekomendasi produk di halaman utama Lumbung.],
)

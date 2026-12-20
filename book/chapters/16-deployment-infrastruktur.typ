#import "../template.typ": *
#import "../components.typ": *
#import "../diagrams.typ": *

= Deployment dan Infrastruktur <bab-16>

Pada 2022, Lumbung merilis seminggu sekali, setiap Kamis malam. Satu engineer masuk ke server lewat SSH, menjalankan `git pull`, memasang dependensi, lalu menjalankan ulang aplikasi. Biasanya rilis selesai dalam satu jam. Kadang tidak.

Engineer Lumbung masih sering menceritakan rilis 17 November 2022. Pustaka pembuat PDF faktur di server produksi ternyata berbeda versi dari yang ada di laptop engineer. Semua faktur gagal dibuat. Mengembalikan versi lama butuh dua jam, karena tidak ada yang tahu persis versi apa yang sebelumnya terpasang. Sejak hari itu tim takut merilis. Rilis makin jarang, setiap rilis membawa makin banyak perubahan, dan setiap rilis makin berisiko.

Pada akhir 2024, Lumbung merilis rata-rata 40 kali sehari ke produksi. Mengembalikan versi lama butuh kurang dari lima menit. Perubahan ini tidak datang dari satu alat ajaib. Ia datang dari beberapa keputusan: artefak yang tidak berubah, _pipeline_ yang sama untuk semua _service_, strategi rilis yang membatasi kerusakan, dan infrastruktur yang ditulis sebagai kode.

Setelah bab ini, Anda akan bisa menulis Dockerfile yang layak untuk produksi, membaca manifest Kubernetes yang umum, dan merancang _pipeline_ CI/CD dengan promosi antar-lingkungan. Anda juga akan bisa memilih strategi rilis dan mengubah skema basis data tanpa menghentikan layanan.

== Kontainer: satu artefak untuk semua lingkungan

Masalah Kamis malam itu berakar pada satu hal: yang berjalan di produksi berbeda dari yang diuji. Kontainer menyelesaikannya dengan membungkus kode, _runtime_ Python, dan semua dependensi menjadi satu _image_. CI menguji _image_ itu, lalu _staging_ dan produksi menjalankan _image_ yang persis sama. Registri, gudang tempat _image_ disimpan, mengenali setiap _image_ dari _digest_-nya, yaitu _hash_ SHA-256 dari isinya. Dengan _digest_, "versi yang sama" bisa dibuktikan, bukan diasumsikan.

@kode-16-docker menunjukkan Dockerfile standar untuk _service_ Python di Lumbung.

#figure(
  ```dockerfile
  # Tahap 1: pasang dependensi; compiler hanya ada di tahap ini
  FROM python:3.12-slim AS pembangun
  RUN apt-get update \
      && apt-get install -y --no-install-recommends build-essential \
      && rm -rf /var/lib/apt/lists/*
  RUN python -m venv /opt/venv
  ENV PATH="/opt/venv/bin:$PATH"
  COPY requirements.lock .
  RUN pip install --no-cache-dir --require-hashes -r requirements.lock

  # Tahap 2: image akhir, hanya berisi yang dibutuhkan saat berjalan
  FROM python:3.12-slim
  RUN useradd --uid 10001 --no-create-home lumbung
  WORKDIR /app
  COPY --from=pembangun /opt/venv /opt/venv
  COPY src/ ./src/
  ENV PATH="/opt/venv/bin:$PATH" \
      PYTHONPATH=/app/src \
      PYTHONDONTWRITEBYTECODE=1 \
      PYTHONUNBUFFERED=1
  USER 10001
  EXPOSE 8000
  CMD ["uvicorn", "lumbung.pesanan.main:app", \
       "--host", "0.0.0.0", "--port", "8000"]
  ```,
  caption: [Dockerfile dua tahap dengan pengguna bukan root. _Image_ akhir tidak berisi _compiler_, berkas sementara, atau rahasia.],
) <kode-16-docker>

Beberapa keputusan di Dockerfile itu disengaja:

- Dua tahap (_multi-stage build_). _Compiler_ dan alat bangun hanya ada di tahap pertama. _Image_ akhir berukuran sekitar 190 MB, dibanding lebih dari 1 GB jika semuanya dijadikan satu. Node menarik _image_ kecil lebih cepat saat menjalankan pod baru, dan _image_ kecil berisi lebih sedikit paket yang bisa bercelah.
- Pengguna bukan root. Jika penyerang berhasil menjalankan kode di dalam kontainer, ia tidak langsung punya hak root. Kubernetes bisa memaksakan aturan ini lewat `runAsNonRoot`.
- Urutan lapisan. Dockerfile menyalin dan memasang dependensi lebih dulu, baru menyalin kode. Perubahan kode tidak memicu pemasangan ulang dependensi, sehingga waktu _build_ turun dari empat menit menjadi 40 detik.
- Opsi `--require-hashes` memastikan paket yang dipasang sama persis dengan yang dikunci (#bab(14)).
- Tidak ada rahasia dan tidak ada konfigurasi per lingkungan di dalam _image_. Kubernetes menyuntikkan keduanya saat kontainer berjalan.

Satu aturan lagi berlaku di luar Dockerfile. _Pipeline_ memberi tag _image_ dengan _hash_ _commit_ Git, dan manifest Kubernetes (berkas YAML yang menyatakan apa yang harus berjalan di klaster) merujuknya dengan _digest_. Lumbung tidak pernah memakai tag `latest` di produksi, karena tag itu bisa menunjuk ke isi yang berbeda dari hari ke hari.

== Kubernetes secara konseptual

Kubernetes bekerja dengan keadaan yang dideklarasikan (_desired state_). Anda tidak memerintahkan "jalankan tiga pod lagi". Anda menyatakan "seharusnya ada enam pod dengan _image_ ini". _Controller_ di dalam Kubernetes terus membandingkan pernyataan itu dengan keadaan nyata, lalu memperbaiki selisihnya. Jika satu node mati dan dua pod hilang, _controller_ membuat dua pod baru di node lain tanpa ada yang menekan tombol. Putaran ini disebut _reconciliation loop_.

@gbr-16-k8s menunjukkan objek Kubernetes yang dipakai setiap _service_ di Lumbung.

#gambar(
  arsitektur(
    spacing: (10mm, 11mm),
    kotak((0, 0), [Ingress], ket: [aturan _host_ & jalur]),
    kotak((1, 0), [Service], ket: [nama & IP stabil]),
    svc((2, 0), [Pod × 6], ket: [kontainer + _probe_]),
    kotak((3, 0), [ConfigMap & Secret], ket: [konfigurasi, rahasia]),
    kotak((0, 1.4), [HPA], ket: [6 sampai 40 replika]),
    kotak((1, 1.4), [Deployment], ket: [_image_ + jumlah replika]),
    kotak((2, 1.4), [ReplicaSet], ket: [satu per versi]),
    edge((0, 0), (1, 0), "-|>"),
    edge((1, 0), (2, 0), "-|>", [pod siap]),
    edge((3, 0), (2, 0), "-|>"),
    edge((0, 1.4), (1, 1.4), "-|>", [ubah]),
    edge((1, 1.4), (2, 1.4), "-|>", [kelola]),
    edge((2, 1.4), (2, 0), "-|>", [buat & hapus]),
  ),
  [Objek Kubernetes untuk satu _service_. Baris atas mengatur jalan masuk lalu lintas. Baris bawah mengatur berapa banyak pod dan versi mana yang berjalan.],
  label: <gbr-16-k8s>,
)

Pod adalah unit terkecil: satu atau beberapa kontainer yang berbagi jaringan. Kubernetes memperlakukan pod sebagai barang sekali pakai, jadi jangan menyimpan data penting di dalamnya. Deployment menyatakan _image_ dan jumlah pod yang diinginkan, lalu mengelola pergantian versi lewat ReplicaSet. Service memberi satu nama dan alamat yang stabil, lalu membagi lalu lintas ke pod yang sedang siap. Ingress mengatur jalur HTTP dari luar klaster ke Service yang tepat. HorizontalPodAutoscaler (HPA) mengubah jumlah replika berdasarkan metrik seperti CPU. #bab(13) membahas jeda reaksi _autoscaling_ dan cara mengatasinya.

@kode-16-k8s menunjukkan manifest Deployment dan HPA untuk _service_ Pesanan.

#figure(
  ```yaml
  apiVersion: apps/v1
  kind: Deployment
  metadata:
    name: pesanan
  spec:
    # replicas sengaja tidak ditulis: jumlah pod diatur HPA di bawah
    selector:
      matchLabels: {app: pesanan}
    strategy:
      rollingUpdate: {maxUnavailable: 0, maxSurge: 25%}
    template:
      metadata:
        labels: {app: pesanan}
      spec:
        securityContext: {runAsNonRoot: true}
        containers:
          - name: pesanan
            image: registry.lumbung.id/pesanan@sha256:3b1f...9c2e
            envFrom:
              - configMapRef: {name: pesanan-config}
              - secretRef: {name: pesanan-rahasia}
            resources:
              requests: {cpu: 500m, memory: 512Mi}
              limits: {memory: 512Mi}
            readinessProbe:
              httpGet: {path: /readyz, port: 8000}
              periodSeconds: 5
            livenessProbe:
              httpGet: {path: /healthz, port: 8000}
              periodSeconds: 10
              failureThreshold: 3
  ---
  apiVersion: autoscaling/v2
  kind: HorizontalPodAutoscaler
  metadata:
    name: pesanan
  spec:
    scaleTargetRef: {apiVersion: apps/v1, kind: Deployment, name: pesanan}
    minReplicas: 6
    maxReplicas: 40
    metrics:
      - type: Resource
        resource:
          name: cpu
          target: {type: Utilization, averageUtilization: 60}
  ```,
  caption: [Deployment dan HPA untuk _service_ Pesanan. _Image_ dirujuk dengan _digest_, bukan tag.],
) <kode-16-k8s>

=== Tiga jenis probe

Kubernetes mengenal tiga _probe_ untuk mengecek kondisi kontainer. _Startup probe_ menunggu sampai aplikasi selesai menyala, misalnya selesai memuat model atau menghangatkan _cache_. _Readiness probe_ menentukan apakah pod boleh menerima lalu lintas. Jika _probe_ ini gagal, Kubernetes mengeluarkan pod itu sementara dari Service, tetapi tidak mematikannya. _Liveness probe_ menentukan apakah proses macet. Jika _probe_ ini gagal beberapa kali berturut-turut, Kubernetes menjalankan ulang kontainernya.

Pengaturan `maxUnavailable: 0` di @kode-16-k8s bekerja bersama _readiness probe_. Saat versi baru dirilis, Kubernetes menambah pod baru lebih dulu, menunggu sampai pod itu siap, baru mematikan pod lama. Kapasitas tidak pernah turun di bawah jumlah pod yang sedang berjalan selama rilis. Manifest itu juga sengaja tidak menulis `replicas`. Jika ditulis, setiap kali manifest diterapkan ulang, jumlah pod kembali ke angka itu dan melawan keputusan HPA.

Bagian `resources` juga disengaja. _Request_ adalah jatah yang dipesan. _Scheduler_ memakainya untuk memilih node yang masih punya ruang. _Limit_ adalah batas atas. Kontainer yang memakai memori melebihi _limit_ langsung dimatikan, dan Kubernetes mencatat statusnya sebagai `OOMKilled`. Lumbung menyamakan _request_ dan _limit_ memori. Dengan begitu, pod tidak pernah memakai memori melebihi jatah yang dipesan, dan node tidak kehabisan memori karena beberapa pod melewati jatahnya bersamaan. Untuk CPU, Lumbung hanya memasang _request_. Dengan batas CPU, kontainer diperlambat paksa (_throttling_) walaupun node sedang longgar, dan itu muncul sebagai lonjakan latensi yang sulit dijelaskan.

#catatan[
  Jangan memeriksa basis data atau _service_ lain di _liveness probe_. Saat PostgreSQL melambat, semua pod gagal _liveness_ pada waktu yang sama, lalu Kubernetes menjalankan ulang semuanya sekaligus. Masalah kecil di basis data berubah menjadi checkout mati total, ditambah lonjakan koneksi baru saat semua pod menyala kembali. _Liveness_ hanya menjawab satu pertanyaan: apakah proses ini macet?
]

#ai-corner(judul: [Node GPU di klaster yang sama])[
  Lumbung menjalankan sendiri model _embedding_ dan _reranker_ untuk Tanya Lumbung (#bab(19)). Keduanya butuh GPU. Node GPU harganya berlipat-lipat dibanding node biasa, sehingga pod biasa tidak boleh ikut menempati node itu. Lumbung menaruh GPU di kelompok node (_node pool_) terpisah dan memberinya _taint_, semacam tanda "dilarang masuk" bagi pod. _Scheduler_ hanya menempatkan pod yang punya _toleration_ (izin untuk melewati tanda itu) dan meminta sumber daya `nvidia.com/gpu` di sana.

  _Autoscaling_ untuk GPU juga lebih lambat. _Image_ dengan pustaka CUDA dan bobot model bisa berukuran belasan GB, sehingga pod baru butuh beberapa menit sebelum siap. Lumbung menyimpan bobot model di disk lokal node dan selalu menyisakan satu replika cadangan yang sudah hangat. #bab(24) membahas arsitektur _serving_ model secara lengkap.
]

== Pipeline CI/CD

CI (_continuous integration_) berarti engineer menggabungkan perubahan ke cabang utama sesering mungkin, dan _pipeline_ memverifikasinya secara otomatis. CD (_continuous delivery_) berarti setiap perubahan yang lolos _pipeline_ siap dirilis ke produksi kapan saja, cukup dengan satu persetujuan. Jez Humble dan David Farley menjabarkan praktik ini dalam buku mereka.#footnote[Jez Humble dan David Farley, _Continuous Delivery_, Addison-Wesley, 2010.] Jika langkah persetujuan itu pun dihapus, namanya menjadi _continuous deployment_.

@gbr-16-pipeline menunjukkan _pipeline_ Lumbung. Baris atas berjalan sekali untuk setiap perubahan. Baris bawah memindahkan hasil yang sama dari satu lingkungan ke lingkungan berikutnya.


Prinsip terpentingnya: bangun sekali, rilis berkali-kali. CI membangun _image_ satu kali setelah _merge_. _Staging_ dan produksi menjalankan _digest_ yang persis sama. Yang berbeda hanya konfigurasinya. Membangun ulang _image_ untuk produksi, walaupun dari _commit_ yang sama, membuka peluang perbedaan, misalnya _image_ dasar yang diperbarui semalam.

Promosi antar-lingkungan di Lumbung memakai pola GitOps. Lumbung menyimpan keadaan yang diinginkan untuk setiap lingkungan, termasuk _digest_ yang harus berjalan, di sebuah repositori Git. Argo CD di dalam klaster terus menyamakan isi klaster dengan isi repositori itu. Promosi ke produksi berarti satu _pull request_ yang mengganti _digest_. _Rollback_ berarti `git revert`. Setiap perubahan produksi otomatis punya jejak: siapa yang mengubah, kapan, dan siapa yang menyetujui.

#gambar(
  arsitektur(
    spacing: (11mm, 9mm),
    kotak((0, 0), [_Pull request_], ket: [lint, tes unit,\ tes arsitektur]),
    svc((1, 0), [Bangun _image_], ket: [sekali per _commit_]),
    svc((2, 0), [Pindai & tanda tangan], ket: [CVE, SBOM, Sigstore]),
    store((3, 0), [Registri], ket: [`sha256:3b1f…`]),
    svc((3, 1.8), [Staging], ket: [tes integrasi\ & kontrak]),
    keputusan((2, 1.8), [Lolos?]),
    svc((1, 1.8), [Canary], ket: [5% sampai 100%]),
    svc((0, 1.8), [Produksi]),
    edge((0, 0), (1, 0), "-|>", [_merge_]),
    edge((1, 0), (2, 0), "-|>"),
    edge((2, 0), (3, 0), "-|>"),
    edge((3, 0), (3, 1.8), "-|>", [_digest_ sama]),
    edge((3, 1.8), (2, 1.8), "-|>"),
    edge((2, 1.8), (1, 1.8), "-|>", [ya]),
    edge((1, 1.8), (0, 1.8), "-|>", [sehat]),
    zona(((0, 0), (3, 0)), [CI: sekali per perubahan], warna-garis: rgb("#2f6db3")),
    zona(((0, 1.8), (3, 1.8)), [CD: promosi _image_ yang sama], warna-garis: rgb("#16806f")),
  ),
  [_Pipeline_ CI/CD Lumbung. _Image_ dibangun sekali, lalu _digest_ yang sama dipromosikan ke _staging_ dan produksi. Jika tes _staging_ atau analisis _canary_ gagal, promosi berhenti.],
  label: <gbr-16-pipeline>,
)

Lumbung mengukur hasilnya dengan empat metrik dari riset DORA (_DevOps Research and Assessment_). Buku _Accelerate_ merangkum keempatnya: frekuensi rilis, waktu dari _commit_ sampai produksi, persentase rilis yang menimbulkan masalah, dan waktu pemulihan.#footnote[Nicole Forsgren, Jez Humble, dan Gene Kim, _Accelerate_, IT Revolution Press, 2018.] Antara 2022 dan akhir 2024, frekuensi rilis naik dari seminggu sekali menjadi sekitar 40 kali sehari. Waktu pemulihan turun dari dua jam menjadi kurang dari lima menit. Persentase rilis bermasalah justru turun, dari sekitar 20% menjadi 4%, karena setiap rilis membawa perubahan yang jauh lebih kecil.

== Strategi rilis

_Deployment_ dan rilis adalah dua hal yang berbeda. _Deployment_ berarti kode baru sudah terpasang dan berjalan. Rilis berarti pengguna mulai merasakan perubahannya. Memisahkan keduanya membuat rilis tidak lagi menakutkan: kode baru bisa terpasang di produksi tanpa langsung mengenai semua pengguna. @tbl-16-rilis merangkum empat strategi yang dipakai Lumbung.

#figure(
  table(
    columns: (0.9fr, 1.3fr, 1.3fr, 1.5fr),
    [Strategi], [_Rollback_], [Biaya tambahan], [Cocok untuk],
    [_Rolling update_], [Beberapa menit, lewat _rolling update_ ke versi lama], [Hampir tidak ada], [Sebagian besar perubahan rutin],
    [_Blue-green_], [Detik: _router_ dipindahkan kembali], [Kapasitas dua kali lipat selama rilis], [Perubahan besar yang perlu diuji utuh sebelum dibuka],
    [_Canary_], [Detik. Hanya sebagian kecil pengguna terdampak], [Metrik per versi dan analisis otomatis], [Jalur kritis: checkout, pembayaran],
    [_Feature flag_], [Detik, tanpa rilis ulang], [Cabang kode tambahan dan utang _flag_], [Fitur baru, eksperimen, tombol darurat],
  ),
  caption: [Empat strategi rilis di Lumbung.],
) <tbl-16-rilis>

_Rolling update_ adalah bawaan Kubernetes dan cukup untuk sebagian besar perubahan. Kubernetes mengganti pod lama dengan pod baru sedikit demi sedikit. Selama beberapa menit, dua versi berjalan bersamaan dan sama-sama menerima lalu lintas. Akibatnya, setiap perubahan API dan skema basis data harus cocok untuk kedua versi.

=== Blue-green

_Blue-green_ menjalankan dua lingkungan lengkap, seperti @gbr-16-blue-green.#footnote[Martin Fowler, "BlueGreenDeployment", martinfowler.com, 2010.] Tim memasang versi baru di lingkungan yang sedang tidak aktif, mengujinya dengan lalu lintas internal, lalu memindahkan _router_ dalam satu langkah. Jika ada masalah, tim cukup memindahkan _router_ kembali, dan itu selesai dalam hitungan detik.

#gambar(
  arsitektur(
    spacing: (15mm, 8mm),
    aktor((0, 0.5), [Pengguna]),
    kotak((1, 0.5), [_Router_], ket: [Ingress / _load balancer_]),
    svc((2, 0), [Blue: versi 41], ket: [aktif, melayani 100%]),
    svc((2, 1), [Green: versi 42], ket: [siaga, diuji internal]),
    store((3, 0.5), [Basis data], ket: [dipakai bersama]),
    edge((0, 0.5), (1, 0.5), "-|>"),
    edge((1, 0.5), (2, 0), "-|>"),
    edge((1, 0.5), (2, 1), "--|>"),
    edge((2, 0), (3, 0.5), "-|>"),
    edge((2, 1), (3, 0.5), "-|>"),
  ),
  [_Blue-green_. Kedua versi berjalan penuh. Garis putus-putus adalah jalur setelah _router_ dipindahkan ke green. _Rollback_ berarti memindahkannya kembali ke blue. Basis data tidak ikut digandakan.],
  label: <gbr-16-blue-green>,
)

Harganya, kapasitas harus dua kali lipat selama rilis. Basis data juga tidak ikut digandakan, sehingga skemanya tetap harus cocok untuk kedua versi. Lumbung memakai _blue-green_ untuk perubahan besar pada API _gateway_, yang lebih mudah diuji utuh daripada diganti sedikit demi sedikit.

=== Canary

_Canary_ mengirim sebagian kecil lalu lintas ke versi baru, membandingkan metriknya dengan versi lama, lalu menaikkan porsinya bertahap.#footnote[Danilo Sato, "CanaryRelease", martinfowler.com, 2014.] Namanya berasal dari burung kenari yang dulu dibawa penambang batu bara untuk mendeteksi gas beracun lebih awal. @gbr-16-canary menunjukkan dua rilis checkout di Lumbung.

#let label-sehat = [Rilis sehat]
#let label-batal = [Rilis dibatalkan otomatis]

#gambar(
  grafik(
    xlabel: [Menit sejak rilis dimulai],
    ylabel: [Lalu lintas ke versi baru (%)],
    legend: (position: top + left),
    xlim: (0, 150),
    ylim: (-3, 105),
    lq.plot((0, 60, 60, 90, 90, 110, 110, 150), (5, 5, 25, 25, 50, 50, 100, 100), mark: none, label: label-sehat),
    lq.plot((0, 60, 60, 71, 71, 100), (5, 5, 25, 25, 0, 0), mark: none, stroke: (thickness: 1.2pt, dash: "dashed"), label: label-batal),
    lq.place(73, 10, align: left, text(size: 6.6pt, fill: warna.abu, "p95 naik 35%: kembali ke 0%")),
  ),
  [Dua rilis checkout dengan _canary_ bertahap 5%, 25%, 50%, lalu 100%. Rilis kedua dibatalkan otomatis di tahap 25% karena latensinya memburuk. #ilustratif],
  label: <gbr-16-canary>,
)

Lumbung memakai Argo Rollouts untuk menjalankan tahapan ini. Di setiap tahap, analisis otomatis membandingkan versi baru dengan versi lama. Jika tingkat _error_ versi baru lebih dari 1,5 kali versi lama, atau p95-nya lebih buruk 20%, Argo Rollouts membatalkan rilis tanpa menunggu manusia. Pada rilis kedua di gambar, p95 naik 35% di tahap 25%, dan semua lalu lintas kembali ke versi lama pada menit ke-71.

Tahap _canary_ harus cukup lama agar datanya berarti. Pada jam sibuk, checkout menerima sekitar 25 permintaan per detik. Porsi 5% berarti sekitar 1,25 permintaan per detik, sehingga tahap pertama berjalan 60 menit dan mengumpulkan sekitar 4.500 permintaan. Dengan jumlah itu, _error_ 0,05% berarti sekitar dua permintaan gagal, sedangkan _error_ 0,5% berarti sekitar 22. Selisih sebesar itu cukup jelas untuk analisis otomatis. Pada pukul tiga pagi lalu lintasnya terlalu sedikit, sehingga Lumbung hanya menjalankan _canary_ checkout pada jam kerja.

=== Feature flag

_Feature flag_ memisahkan rilis dari _deployment_ sepenuhnya. Kode fitur baru sudah terpasang di produksi, tetapi tersembunyi di balik sebuah kondisi. Tim produk bisa menyalakannya untuk karyawan Lumbung dulu, lalu untuk 10% pengguna, lalu untuk semua orang, tanpa rilis ulang.#footnote[Pete Hodgson, "Feature Toggles (aka Feature Flags)", martinfowler.com, 2017.] @kode-16-flag menunjukkan inti mekanismenya.

#figure(
  ```python
  import hashlib

  from pydantic import BaseModel


  class Flag(BaseModel):
      nama: str
      aktif: bool = False  # tombol mati untuk keadaan darurat
      persen: int = 0  # 0 sampai 100
      daftar_izin: set[str] = set()  # mis. akun karyawan Lumbung


  def ember(nama_flag: str, id_pengguna: str) -> int:
      """Nomor ember 0-99 yang stabil untuk pasangan flag dan pengguna."""
      kunci = f"{nama_flag}:{id_pengguna}".encode()
      return int.from_bytes(hashlib.sha256(kunci).digest()[:4]) % 100


  def flag_menyala(flag: Flag, id_pengguna: str) -> bool:
      if not flag.aktif:
          return False
      if id_pengguna in flag.daftar_izin:
          return True
      return ember(flag.nama, id_pengguna) < flag.persen


  async def ongkir_checkout(pesanan: Pesanan, pengguna: Pengguna) -> int:
      if flag_menyala(FLAGS["ongkir-v2"], pengguna.id):
          return await hitung_ongkir_v2(pesanan)
      return await hitung_ongkir(pesanan)
  ```,
  caption: [_Feature flag_ dengan pembagian persentase yang stabil per pengguna. Definisi _flag_ dibaca dari layanan konfigurasi, bukan dari kode.],
) <kode-16-flag>

Fungsi `ember()` memastikan pengguna yang sama selalu masuk ember yang sama. Pengguna yang hari ini melihat fitur baru tidak akan kehilangannya besok. Nama _flag_ ikut di-_hash_, sehingga kelompok 10% untuk satu _flag_ tidak sama dengan kelompok 10% untuk _flag_ lain. Tanpa itu, pengguna yang sama akan selalu menjadi kelinci percobaan untuk semua fitur baru.

_Flag_ juga utang. Setiap _flag_ menambah cabang kode yang harus diuji dalam dua keadaan. Lumbung memberi setiap _flag_ rilis tanggal kedaluwarsa, dan CI memberi peringatan jika _flag_ yang berumur lebih dari 60 hari masih ada di kode. Pengecualiannya adalah _flag_ operasional, seperti tombol untuk mematikan rekomendasi produk saat Panen Raya, yang memang dirancang untuk hidup lama.

== Migrasi basis data dengan expand and contract

Kode bisa dikembalikan dalam hitungan detik. Skema basis data tidak. Selama _rolling update_ atau _canary_, kode versi lama dan versi baru berjalan bersamaan terhadap basis data yang sama. Setiap perubahan skema harus cocok untuk keduanya. Lumbung mempelajari ini dengan cara yang mahal.

#insiden(judul: [Kolom yang diganti nama di tengah rilis])[
  Pada Maret 2024, tim Pesanan mengganti nama kolom `alamat` menjadi `alamat_kirim` di tabel `pesanan`. Mereka merilis migrasi dan kode baru bersamaan. _Pipeline_ menjalankan migrasi lebih dulu, tepat sebelum _rolling update_ dimulai.

  Selama tujuh menit _rolling update_, pod versi lama masih melayani sebagian lalu lintas. Setiap kueri mereka yang menyentuh kolom `alamat` gagal, karena kolom itu sudah tidak ada. Sekitar 30% checkout gagal sampai semua pod terganti. _Rollback_ kode tidak menolong, karena justru kode lama yang rusak.
]

Pola yang mencegah masalah ini disebut _expand and contract_, atau _parallel change_.#footnote[Danilo Sato, "ParallelChange", martinfowler.com, 2014.] Pola ini memecah perubahan besar menjadi beberapa langkah kecil. Setiap langkah cocok dengan kode sebelum dan sesudahnya. @gbr-16-expand menunjukkan langkah-langkahnya untuk kasus Lumbung berikutnya: mengganti kolom teks `alamat_kirim` dengan kolom `alamat_id` yang merujuk ke tabel `alamat` yang baru.

#let teks-abu(t) = text(fill: warna.abu, t)

#gambar(
  arsitektur(
    spacing: (6mm, 5mm),
    kotak((0, 0), [1. _Expand_], ket: [tambah tabel `alamat`\ dan kolom `alamat_id`]),
    kotak((1, 0), [2. Tulis ganda], ket: [tulis kedua kolom,\ isi data lama]),
    kotak((2, 0), [3. Pindah baca], ket: [baca kolom baru,\ tetap tulis ganda]),
    kotak((3, 0), [4. _Contract_], ket: [berhenti tulis\ dan hapus kolom lama]),
    edge((0, 0), (1, 0), "-|>"),
    edge((1, 0), (2, 0), "-|>"),
    edge((2, 0), (3, 0), "-|>"),
    node((0, 1), teks-abu[skema: lama + baru]),
    node((1, 1), teks-abu[skema: lama + baru]),
    node((2, 1), teks-abu[skema: lama + baru]),
    node((3, 1), teks-abu[skema: baru saja]),
    edge((-0.45, 1.6), (3.45, 1.6), "-|>", stroke: 0.6pt + warna.abu),
    node((0, 2), teks-abu[hari 1]),
    node((1, 2), teks-abu[hari 2 sampai 8]),
    node((2, 2), teks-abu[hari 9]),
    node((3, 2), teks-abu[hari 16]),
  ),
  [_Expand and contract_ untuk mengganti `alamat_kirim` dengan `alamat_id`. Setiap langkah adalah rilis terpisah, dan setiap langkah bisa dikembalikan ke langkah sebelumnya tanpa merusak data.],
  label: <gbr-16-expand>,
)

1. _Expand_. Tambahkan tabel dan kolom baru yang boleh kosong. Kode lama tidak terpengaruh, karena ia tidak tahu kolom itu ada.
2. Tulis ganda. Rilis kode yang menulis ke kolom lama dan kolom baru sekaligus. Sebuah _job_ mengisi kolom baru untuk baris lama secara bertahap, 5.000 baris per kelompok dengan jeda di antaranya, supaya basis data tidak terbebani.
3. Pindah baca. Rilis kode yang membaca dari kolom baru, tetapi masih menulis ke keduanya. Jika ada masalah, kode bisa dikembalikan ke langkah 2 dengan aman.
4. _Contract_. Rilis kode yang berhenti menulis kolom lama. Setelah seminggu tanpa masalah, hapus kolom lama.

@kode-16-migrasi menunjukkan migrasi Alembic untuk langkah pertama.

#figure(
  ```python
  """Tahap expand: tabel alamat dan kolom pesanan.alamat_id."""
  import sqlalchemy as sa
  from alembic import op

  revision = "0042_expand_alamat"
  down_revision = "0041_kuota_promo"


  def upgrade() -> None:
      op.create_table(
          "alamat",
          sa.Column("id", sa.BigInteger(), primary_key=True),
          sa.Column("id_pelanggan", sa.BigInteger(), nullable=False),
          sa.Column("baris", sa.Text(), nullable=False),
          sa.Column("kota", sa.String(64), nullable=False),
      )
      # boleh kosong dan tanpa nilai bawaan: kode lama tidak mengisinya
      op.add_column(
          "pesanan",
          sa.Column("alamat_id", sa.BigInteger(), nullable=True),
      )
      # CREATE INDEX CONCURRENTLY tidak boleh berjalan di dalam transaksi
      with op.get_context().autocommit_block():
          op.create_index(
              "ix_pesanan_alamat_id",
              "pesanan",
              ["alamat_id"],
              postgresql_concurrently=True,
          )


  def downgrade() -> None:
      op.drop_index("ix_pesanan_alamat_id", table_name="pesanan")
      op.drop_column("pesanan", "alamat_id")
      op.drop_table("alamat")
  ```,
  caption: [Migrasi tahap _expand_ dengan Alembic. Tidak ada yang dihapus atau diganti nama di tahap ini.],
) <kode-16-migrasi>

Dua detail di kode itu sering terlewat. Migrasi membuat kolom baru tanpa nilai bawaan dan boleh kosong, sehingga PostgreSQL cukup mengubah katalognya tanpa menulis ulang tabel. Indeksnya memakai `CONCURRENTLY` di luar transaksi, supaya tabel `pesanan` tidak terkunci untuk penulisan selama PostgreSQL membangun indeks. Pada tabel berisi puluhan juta baris, pembuatan indeks biasa bisa mengunci tabel itu belasan menit.

_Pipeline_ Lumbung menjalankan migrasi sebagai langkah tersendiri sebelum _rolling update_. Setiap migrasi memasang `lock_timeout` lima detik di PostgreSQL. Jika migrasi tidak mendapat kunci tabel dalam lima detik, ia gagal, dan _pipeline_ mencobanya lagi nanti. Lebih baik migrasi gagal daripada antrean kueri checkout menumpuk di belakang satu `ALTER TABLE` yang menunggu kunci.

Seluruh proses memakan dua sampai tiga minggu dan empat kali rilis. Itu mahal. Untuk tabel yang hanya dipakai fitur yang belum dirilis, Lumbung mengubah skemanya langsung. Untuk tabel yang dibaca kode yang sedang melayani pengguna, tidak ada jalan pintas.

== Konfigurasi dan The Twelve-Factor App

The Twelve-Factor App adalah dua belas prinsip untuk aplikasi yang berjalan di platform modern, ditulis Adam Wiggins dari Heroku pada 2011.#footnote[Adam Wiggins, "The Twelve-Factor App", 12factor.net, 2011.] Banyak prinsipnya sekarang terasa biasa, karena Kubernetes dan platform sejenis dibangun dengan asumsi yang sama. Tiga prinsip paling relevan dengan bab ini:

- Konfigurasi disimpan di _environment_, terpisah dari kode. Ujiannya: bisakah repositori ini dibuka untuk publik saat ini juga tanpa membocorkan rahasia apa pun?
- _Build_, rilis, dan jalankan adalah tahap yang terpisah. _Image_ ditambah konfigurasi menghasilkan rilis yang punya nomor dan tidak bisa diubah.
- Lingkungan pengembangan, _staging_, dan produksi dibuat semirip mungkin. Basis data lokal juga PostgreSQL, bukan SQLite.

Prinsip lain sudah dibahas di bab lain, misalnya log sebagai aliran _event_ ke stdout (#bab(15)) dan proses yang bisa dimatikan dengan cepat dan rapi (#bab(7)).

@kode-16-config menunjukkan cara Lumbung membaca konfigurasi dengan pydantic-settings. Kelas `Pengaturan` membaca semua nilai dari variabel _environment_ berawalan `LUMBUNG_`, lalu memvalidasinya saat aplikasi menyala.

#figure(
  ```python
  from pydantic import Field, PostgresDsn, SecretStr
  from pydantic_settings import BaseSettings, SettingsConfigDict


  class Pengaturan(BaseSettings):
      model_config = SettingsConfigDict(env_prefix="LUMBUNG_")

      lingkungan: str = "lokal"
      database_url: PostgresDsn  # wajib: tidak ada nilai bawaan
      redis_url: str = "redis://localhost:6379/0"
      kunci_api_kurir: SecretStr  # tersamar saat dicetak ke log
      batas_waktu_kurir_ms: int = Field(default=800, gt=0)
      # Tanya Lumbung: lihat AI Corner di bawah
      model_tanya_lumbung: str = "lumbung-besar"
      versi_prompt_tanya_lumbung: str = "jawab-v14"


  # gagal saat menyala jika LUMBUNG_DATABASE_URL tidak ada
  pengaturan = Pengaturan()
  ```,
  caption: [Konfigurasi dari variabel _environment_. Nilai wajib yang hilang atau nilai yang tidak valid membuat aplikasi gagal menyala.],
) <kode-16-config>

Validasi saat menyala itu penting. Jika `LUMBUNG_DATABASE_URL` lupa diisi di lingkungan baru, pod gagal menyala, _readiness probe_ tidak pernah lolos, dan _rolling update_ berhenti dengan pod lama tetap melayani. Tanpa validasi, kesalahan yang sama baru muncul pukul dua pagi, saat permintaan pertama yang butuh nilai itu datang.

#ai-corner(judul: [Prompt dan model sebagai konfigurasi])[
  Perhatikan dua kolom terakhir di @kode-16-config. Bagi Tanya Lumbung, versi _prompt_ dan alias model adalah konfigurasi, bukan konstanta di kode. Tim tetap menyimpan teks _prompt_ di repositori dan mengetesnya seperti kode (#bab(18)). Yang dipindah ke konfigurasi adalah pilihan versi mana yang sedang aktif.

  Akibatnya, perubahan _prompt_ melewati jalur yang sama dengan perubahan kode: evaluasi otomatis sebagai gerbang (#bab(21)), lalu _canary_. Ada dua perbedaan. Pertama, _canary prompt_ dibagi per percakapan, bukan per permintaan, supaya satu percakapan tidak berganti gaya di tengah jalan. Kedua, _canary prompt_ berjalan lebih lama, sekitar dua hari, karena perubahan kualitas jawaban lebih halus daripada lonjakan _error_. Metrik yang dibandingkan juga berbeda: tingkat eskalasi ke petugas, jawaban yang diberi jempol bawah, rata-rata token per jawaban, dan waktu sampai token pertama.
]

== Infrastruktur sebagai kode dan platform internal

Klaster, basis data, jaringan, dan antrean perlu dikelola dengan disiplin yang sama seperti aplikasi. Dengan _Infrastructure as Code_ (IaC), tim menulis infrastruktur sebagai berkas teks di Git, meninjaunya lewat _pull request_, lalu menyerahkan penerapannya kepada alat. Terraform dan OpenTofu memakai bahasa deklaratif HCL. OpenTofu adalah turunan sumber terbuka dari Terraform yang muncul setelah HashiCorp mengubah lisensi Terraform pada 2023. Pulumi membolehkan bahasa umum seperti Python.

Cara kerja Terraform dan OpenTofu mirip Kubernetes. Anda menulis keadaan yang diinginkan. Perintah `plan` menunjukkan selisih antara kode dan infrastruktur nyata sebelum apa pun diubah. Perintah `apply` menjalankan perubahan itu. Alat itu menyimpan pemetaan antara kode dan sumber daya nyata di berkas _state_. Simpan berkas ini di tempat bersama yang mendukung penguncian, supaya dua orang tidak menerapkan perubahan bersamaan. Berkas ini juga sering berisi rahasia, jadi batasi siapa yang bisa membacanya.

Repositori infrastruktur Lumbung berisi klaster Kubernetes, PostgreSQL terkelola, Redis, Kafka, _bucket_ penyimpanan, DNS, dan hak akses IAM. Aturannya sederhana. Perubahan infrastruktur produksi hanya lewat _pull request_ ke repositori infrastruktur, dan akses konsol _cloud_ untuk engineer hanya bisa membaca. Setiap malam, _pipeline_ menjalankan `plan` terhadap produksi. Jika ada selisih, berarti seseorang mengubah infrastruktur di luar kode, dan tim platform mendapat tiket.

=== Platform engineering

Pada akhir 2024, Lumbung punya sekitar 25 _service_. Setiap tim menulis Dockerfile, manifest Kubernetes, _pipeline_, dasbor, dan _alert_-nya sendiri. Hasilnya 25 variasi dari hal yang sama, dan membuat _service_ baru butuh dua minggu.

Tim platform yang dipimpin Bagas mengubah pendekatannya. Mereka membangun _internal developer platform_ (IDP): kumpulan alat dan templat yang membuat jalan yang benar menjadi jalan yang paling mudah. Templat _service_ baru sudah berisi Dockerfile seperti @kode-16-docker, manifest dengan _probe_ yang benar, _pipeline_ dengan _canary_, OpenTelemetry yang terpasang, dasbor RED, dan SLO bawaan. Membuat _service_ baru kini butuh satu jam. Matthew Skelton dan Manuel Pais menyebut tim seperti ini _platform team_, yang tugasnya mengurangi beban kognitif tim produk.#footnote[Matthew Skelton dan Manuel Pais, _Team Topologies_, IT Revolution Press, 2019.]

Templat ini disebut _golden path_. Tim boleh keluar dari jalur itu jika punya alasan, tetapi harus mengurus sendiri semua yang tidak lagi disediakan platform. Dalam praktik, hampir semua tim tetap di jalur, karena jalur itu memang lebih murah.

=== Biaya sebagai karakteristik arsitektur

FinOps adalah praktik membuat biaya _cloud_ terlihat dan menjadi tanggung jawab tim yang memakainya. Langkah pertamanya membosankan tetapi wajib: beri label tim dan _service_ pada setiap sumber daya. Tanpa label, tagihan bulanan hanya satu angka besar yang tidak bisa ditindaklanjuti.

Langkah berikutnya adalah biaya per unit bisnis. Lumbung memakai biaya infrastruktur per pesanan. Pada awal 2025, angkanya Rp410. Penyebab terbesarnya ternyata _request_ CPU yang terlalu tinggi. Banyak pod meminta 2 CPU tetapi rata-rata hanya memakai 0,3 CPU, sehingga node penuh oleh kapasitas yang dipesan tetapi tidak dipakai. Setelah tim menyesuaikan _request_ dengan pemakaian nyata, angkanya turun menjadi Rp290 tanpa mengubah satu baris kode aplikasi.

#daftar-periksa(
  [Apakah _image_ yang berjalan di produksi sama persis, sampai _digest_-nya, dengan yang diuji di _staging_?],
  [Apakah kontainer berjalan sebagai pengguna bukan root, tanpa rahasia di dalam _image_?],
  [Apakah _liveness probe_ hanya memeriksa proses itu sendiri, tanpa dependensi?],
  [Berapa lama _rollback_ ke versi sebelumnya, dan kapan terakhir kali dicoba?],
  [Apakah setiap perubahan skema cocok untuk kode versi lama dan versi baru sekaligus?],
  [Apakah jalur kritis dirilis dengan _canary_ dan dibatalkan otomatis berdasarkan metrik?],
  [Apakah setiap _feature flag_ punya pemilik dan tanggal kedaluwarsa?],
  [Apakah setiap sumber daya _cloud_ berlabel tim dan _service_, sehingga biayanya bisa ditelusuri?],
)

#latihan(
  [Ambil Dockerfile salah satu _service_ Anda. Ukur ukuran _image_ dan waktu _build_ setelah satu baris kode diubah. Terapkan _multi-stage build_ dan urutan lapisan seperti @kode-16-docker, lalu ukur lagi.],
  [Rancang langkah _expand and contract_ untuk memecah kolom `nama_lengkap` menjadi `nama_depan` dan `nama_belakang` di tabel yang dibaca tiga _service_. Tulis isi setiap rilis dan kapan masing-masing aman dikembalikan.],
  [Hitung berapa lama tahap _canary_ 5% harus berjalan di _endpoint_ Anda agar terkumpul minimal 10.000 permintaan, pada jam sibuk dan pada jam sepi.],
  [Ubah @kode-16-flag agar sebuah _flag_ bisa dinyalakan hanya untuk kota tertentu. Apa risikonya jika daftar kota itu ikut di-_hash_ bersama id pengguna?],
  [Tulis ADR untuk memilih antara _rolling update_ dan _canary_ bagi _service_ Pembayaran. Sertakan metrik yang dipakai untuk membatalkan rilis secara otomatis.],
)

#import "../template.typ": *
#import "../components.typ": *

#heading(level: 1, numbering: none)[Lampiran A: Glosarium]

Glosarium ini berisi istilah yang paling sering muncul di buku. Setiap entri memuat istilahnya, padanan atau kepanjangannya jika ada, lalu definisi singkat. Nomor bab di sisi kanan menunjuk bab yang membahas istilah itu paling lengkap. Contoh, angka, dan pertimbangan memilihnya ada di bab tersebut. Istilah asing dicetak miring, sedangkan singkatan dan nama pola dicetak tegak.

// Subjudul huruf tidak bernomor dan tidak masuk daftar isi.
#set heading(numbering: none, outlined: false)

// Satu entri glosarium: istilah, padanan (opsional), bab utama (opsional), lalu definisi.
#let istilah(nama, isi, padanan: none, bab-utama: none) = block(width: 100%, below: 0.95em, breakable: false)[
  #text(size: 10pt, weight: "semibold")[#nama]
  #if padanan != none [#text(size: 9.4pt, fill: warna.abu)[(#padanan)]]
  #if bab-utama != none [#h(1fr) #text(font: font-sans, size: 7.6pt, fill: warna.aksen)[#bab(bab-utama)]]
  \
  #text(size: 9.6pt)[#isi]
]

== A

#istilah([ADR], padanan: [_Architecture Decision Record_], bab-utama: 4)[Dokumen pendek yang mencatat satu keputusan arsitektur beserta konteks, pilihan yang dipertimbangkan, dan konsekuensinya. ADR yang sudah diterima tidak diubah; keputusan baru ditulis sebagai ADR baru.]
#istilah([_Agent_], bab-utama: 20)[Sistem LLM yang menentukan alurnya sendiri: memilih _tool_ yang dipanggil, kapan memanggilnya, dan kapan pekerjaan selesai. Secara mekanis, _agent_ adalah _loop_ yang memanggil model dan menjalankan _tool_ sampai model berhenti memintanya.]
#istilah([_Aggregate_], bab-utama: 6)[Sekelompok objek domain yang diperlakukan sebagai satu kesatuan saat data berubah. Kode dari luar hanya berbicara dengan akarnya (_aggregate root_), dan akar itu menjaga aturan yang harus selalu benar.]
#istilah([ANN], padanan: [_Approximate Nearest Neighbor_], bab-utama: 19)[Jenis indeks di basis data vektor yang menemukan vektor terdekat dengan sangat cepat, dengan imbalan kadang melewatkan satu atau dua hasil terbaik. HNSW adalah indeks ANN yang paling umum.]
#istilah([_Anticorruption layer_], padanan: [ACL], bab-utama: 6)[Lapisan penerjemah yang dibuat konteks hilir supaya model milik konteks hulu tidak merembes ke modelnya sendiri. _Adapter_ ke penyedia pembayaran adalah contoh yang paling umum.]
#istilah([API _gateway_], bab-utama: 11)[Satu pintu masuk untuk semua lalu lintas dari luar. _Gateway_ mengurus hal yang sama untuk semua _service_, seperti TLS, verifikasi token, pembatasan laju, _routing_, dan pencatatan.]
#istilah([Arsitektur evolusioner], padanan: [_evolutionary architecture_], bab-utama: 17)[Arsitektur yang mendukung perubahan terarah dan bertahap di berbagai dimensi. Arah perubahannya dijaga dengan _fitness function_.]
#istilah([Arsitektur perangkat lunak], padanan: [_software architecture_], bab-utama: 1)[Kumpulan keputusan penting tentang bentuk sistem yang mahal atau lambat diubah belakangan. Contohnya cara sistem dipecah, cara bagian-bagiannya berkomunikasi, dan siapa pemilik data.]
#istilah([_At-least-once_], bab-utama: 8)[Jaminan bahwa setiap pesan diproses paling sedikit sekali, mungkin lebih. Hampir semua sistem bisnis memilih jaminan ini, sehingga setiap konsumen harus idempoten.]
#istilah([_Autoscaling_], bab-utama: 13)[Penambahan atau pengurangan jumlah pod secara otomatis berdasarkan metrik, misalnya CPU atau panjang antrean. _Autoscaling_ selalu bereaksi terlambat, jadi lonjakan yang sudah diketahui jadwalnya perlu kapasitas yang disiapkan lebih dulu.]

== B

#istilah([_Backpressure_], bab-utama: 13)[Cara komponen yang kewalahan meminta komponen di hulunya untuk melambat. Contoh paling sederhana adalah antrean berukuran terbatas yang membuat produsen menunggu saat antrean penuh.]
#istilah([Basis data vektor], padanan: [_vector database_], bab-utama: 19)[Basis data yang menyimpan _embedding_ dan mencari vektor yang paling dekat dengan vektor pertanyaan. Pencarian cepatnya memakai indeks ANN.]
#istilah([BFF], padanan: [_Backend for Frontend_], bab-utama: 11)[_Service_ kecil yang dibuat khusus untuk satu jenis antarmuka pengguna dan dimiliki tim pembuat antarmuka itu. BFF menggabungkan banyak panggilan ke _service_ lain menjadi satu _endpoint_ untuk satu layar.]
#istilah([_Blue-green_], bab-utama: 16)[Strategi rilis dengan dua lingkungan lengkap. Versi baru dipasang di lingkungan yang tidak aktif, lalu _router_ dipindahkan dalam satu langkah dan bisa dikembalikan dalam hitungan detik.]
#istilah([_Bounded context_], padanan: [batas konteks], bab-utama: 6)[Batas tempat satu model domain dan satu bahasa berlaku secara konsisten. Di luar batas itu, kata yang sama boleh berarti lain, dan batas ini tidak harus sama dengan batas _service_.]
#istilah([Branch by Abstraction], bab-utama: 17)[Pola mengganti implementasi di dalam kode dengan membuat "cabang" di balik sebuah antarmuka. Implementasi lama dan baru hidup berdampingan di _branch_ utama sampai yang lama bisa dihapus.]
#istilah([Bulkhead], padanan: [sekat], bab-utama: 13)[Pola yang memberi setiap dependensi jatah sumber daya sendiri, misalnya batas jumlah panggilan bersamaan. Satu dependensi yang bermasalah tidak bisa menghabiskan jatah dependensi lain.]
#istilah([_Burn rate_], bab-utama: 15)[Kecepatan _error budget_ terpakai, yaitu tingkat kegagalan saat ini dibagi tingkat kegagalan yang diizinkan SLO. _Burn rate_ 1 berarti anggaran habis tepat di akhir jendela waktu SLO.]

== C

#istilah([C4], padanan: [model C4], bab-utama: 4)[Cara menggambar arsitektur dengan empat tingkat zoom: konteks sistem, kontainer, komponen, dan kode. Kontainer di sini berarti bagian yang dijalankan atau menyimpan data secara terpisah, bukan kontainer Docker.]
#istilah([_Cache_], bab-utama: 12)[Salinan data yang disimpan dekat dengan pemakainya, supaya data itu tidak perlu diambil ulang dari tempat yang lebih lambat. Salinan bisa kedaluwarsa sendiri lewat TTL (_time to live_) atau dihapus saat data aslinya berubah.]
#istilah([_Canary_], bab-utama: 16)[Strategi rilis yang mengirim sebagian kecil lalu lintas ke versi baru, membandingkan metriknya dengan versi lama, lalu menaikkan porsinya bertahap. Rilis dibatalkan jika metrik versi baru memburuk.]
#istilah([CAP], bab-utama: 10)[Teorema yang menyatakan bahwa saat terjadi partisi jaringan, sistem harus memilih antara konsisten dan tersedia. Pilihan ini hanya muncul selama partisi berlangsung, bukan "pilih dua dari tiga" setiap saat.]
#istilah([_Cascade_], bab-utama: 23)[Teknik menghemat biaya dengan mengirim pertanyaan ke model murah lebih dulu, lalu memeriksa jawabannya. Jika pemeriksaan gagal, pertanyaan dikirim ulang ke model yang lebih mahal.]
#istilah([CDC], padanan: [_Change Data Capture_], bab-utama: 12)[Teknik membaca log perubahan basis data, lalu mengubah setiap INSERT, UPDATE, dan DELETE menjadi _event_. Aplikasi yang menulis data tidak perlu diubah sama sekali.]
#istilah([_Chaos engineering_], bab-utama: 13)[Eksperimen terkendali yang sengaja merusak sebagian sistem untuk menguji hipotesis tentang ketahanannya. Contoh hipotesisnya: jika satu mitra kurir lambat 5 detik, checkout tetap berjalan.]
#istilah([_Chunking_], bab-utama: 19)[Memotong dokumen panjang menjadi potongan kecil (_chunk_) sebelum diindeks. Pencarian bekerja di tingkat potongan, sehingga ukuran dan batas potongan menentukan apa yang bisa ditemukan.]
#istilah([Circuit Breaker], bab-utama: 13)[Pola yang berhenti memanggil dependensi yang sedang bermasalah untuk sementara, sehingga pemanggil langsung mendapat jawaban gagal. Setelah jeda tertentu, _breaker_ membiarkan satu panggilan uji lewat untuk mencoba menyambung lagi.]
#istilah([Clean Architecture], bab-utama: 5)[Gaya dari Robert C. Martin yang menyusun kode sebagai lingkaran bersarang: entitas, _use case_, _adapter_, lalu _framework_ dan _driver_. Dependensi kode hanya boleh mengarah ke dalam.]
#istilah([_Connascence_], bab-utama: 3)[Kosakata dari Meilir Page-Jones untuk menggolongkan ikatan antarbagian kode. Dua bagian disebut _connascent_ jika perubahan pada satu bagian mengharuskan perubahan pada bagian lain supaya program tetap benar.]
#istilah([_Context map_], bab-utama: 6)[Gambar hubungan antar-_bounded context_: siapa di hulu, siapa di hilir, dan pola hubungannya. Contoh polanya _customer-supplier_, _conformist_, dan _anticorruption layer_.]
#istilah([_Continuous batching_], bab-utama: 24)[Teknik server inferensi yang menjadwalkan ulang _batch_ di setiap langkah _decode_. Permintaan yang selesai langsung keluar dan permintaan baru langsung masuk, sehingga GPU hampir selalu penuh.]
#istilah([_Coupling_], bab-utama: 3)[Seberapa besar satu modul bergantung pada modul lain. Ukuran praktisnya: jika modul A berubah, seberapa besar kemungkinan modul B juga harus berubah.]
#istilah([CQRS], padanan: [_Command Query Responsibility Segregation_], bab-utama: 8)[Pola yang memisahkan model untuk menulis dari model untuk membaca. Model baca disusun khusus untuk tampilan dan selalu sedikit tertinggal dari model tulis.]

== D

#istilah([_Dark launch_], bab-utama: 17)[Menjalankan jalur baru di produksi dengan lalu lintas nyata tanpa menampilkan hasilnya ke pengguna. Yang diuji adalah perilaku di bawah beban nyata, seperti latensi dan pemakaian memori.]
#istilah([DDD], padanan: [_Domain-Driven Design_], bab-utama: 6)[Pendekatan dari Eric Evans yang menaruh pemahaman bisnis di pusat desain perangkat lunak. Bagian strategisnya membagi domain menjadi _bounded context_, sedangkan bagian taktisnya memberi pola seperti _entity_, _value object_, dan _aggregate_.]
#istilah([_Distributed monolith_], bab-utama: 7)[Sistem yang sudah dipecah menjadi banyak _service_, tetapi tetap harus diubah dan dirilis bersama. Sistem ini menanggung biaya _microservices_ dan kelemahan _monolith_ sekaligus.]
#istilah([DRY], padanan: [_Don't Repeat Yourself_], bab-utama: 3)[Prinsip bahwa setiap potong pengetahuan punya satu representasi yang jelas di dalam sistem. Yang dilarang adalah pengetahuan yang diulang, bukan kode yang kebetulan mirip.]
#istilah([_Dual LLM_], padanan: [pola], bab-utama: 22)[Pola pertahanan dari Simon Willison yang memisahkan model pembaca konten tidak tepercaya dari model yang boleh bertindak. Model karantina tidak punya _tool_, dan hasilnya hanya diteruskan sebagai variabel atau data berskema ketat.]
#istilah([_Durable execution_], bab-utama: 20)[Menyimpan hasil setiap langkah ke penyimpanan yang tahan lama, supaya _run_ yang terputus bisa dilanjutkan dari langkah terakhir. Pola ini penting untuk _agent_ yang berjalan lama atau menunggu persetujuan.]

== E

#istilah([_Embedding_], bab-utama: 19)[Daftar angka (vektor) yang mewakili makna sebuah teks. Teks yang maknanya mirip menghasilkan vektor yang letaknya berdekatan, walaupun kata-katanya berbeda.]
#istilah([_Error budget_], bab-utama: 15)[Porsi kegagalan yang masih diizinkan, yaitu 100% dikurangi SLO. Dengan SLO 99,9%, _error budget_-nya 0,1%.]
#istilah([Evaluasi], bab-utama: 21)[Pengukuran kualitas dengan menjalankan sistem pada himpunan kasus yang mewakili pemakaian nyata (_golden set_). Setiap keluaran dinilai dengan kriteria tertulis, lalu skornya dibandingkan dengan versi sebelumnya.]
#istilah([_Event_], bab-utama: 8)[Catatan bahwa sesuatu sudah terjadi, dengan nama berbentuk lampau seperti `PesananDibuat`. Berbeda dengan _command_, pengirim _event_ tidak tahu siapa yang mendengarkan, dan penerima tidak bisa menolaknya.]
#istilah([Event Sourcing], bab-utama: 8)[Pola yang menyimpan semua _event_ yang mengubah keadaan sesuai urutan terjadinya, bukan hanya keadaan terakhir. Keadaan saat ini dihitung dengan memutar ulang _event_ tersebut.]
#istilah([Event Storming], bab-utama: 6)[Lokakarya dari Alberto Brandolini untuk menemukan batas konteks bersama orang bisnis. Peserta menulis kejadian penting di domain pada catatan tempel, lalu menyusunnya sesuai urutan waktu.]
#istilah([_Expand and contract_], padanan: [_parallel change_], bab-utama: 16)[Cara mengubah skema basis data dalam beberapa rilis kecil: tambah yang baru, tulis ganda, pindahkan pembacaan, lalu hapus yang lama. Setiap langkah cocok untuk kode versi lama dan versi baru yang berjalan bersamaan.]

== F

#istilah([_Faithfulness_], bab-utama: 21)[Metrik evaluasi RAG yang mengukur berapa bagian klaim di jawaban yang didukung konteks. Jawaban dipecah menjadi klaim, lalu setiap klaim dicek terhadap potongan yang diambil.]
#istilah([_Fallback_], padanan: [rencana cadangan], bab-utama: 13)[Apa yang dilakukan sistem saat sebuah dependensi gagal, misalnya menampilkan data dari _cache_ atau menyembunyikan fitur pelengkap. Dengan rencana cadangan, sistem menurun dengan anggun (_graceful degradation_) dan fungsi utamanya tetap berjalan.]
#istilah([_Feature flag_], bab-utama: 16)[Kondisi di kode yang menyembunyikan fitur yang sudah terpasang di produksi. Fitur bisa dinyalakan untuk karyawan, lalu sebagian pengguna, lalu semua orang, tanpa rilis ulang.]
#istilah([_Fine-tuning_], bab-utama: 24)[Melatih ulang model yang sudah ada dengan data sendiri. Teknik ini cocok untuk tugas sempit yang formatnya tetap, seperti pelabelan tiket, dan kurang cocok untuk fakta yang sering berubah.]
#istilah([_Fitness function_], bab-utama: 17)[Pengecekan otomatis yang menilai secara objektif apakah sistem masih memenuhi karakteristik arsitektur yang dipilih. Bentuknya bisa tes unit, kueri metrik di produksi, uji beban, atau pemindaian kode.]

== G

#istilah([GraphQL], bab-utama: 11)[Spesifikasi API yang membuat klien menulis kueri berisi persis _field_ yang ia butuhkan, lalu server mengembalikan data dengan bentuk yang sama. Pilihan ini cocok untuk klien yang butuh bentuk data berbeda-beda.]
#istilah([gRPC], bab-utama: 11)[_Framework_ RPC buatan Google yang kontraknya ditulis dalam Protocol Buffers dan berjalan di atas HTTP/2. Pilihan ini cocok untuk panggilan antar-_service_ yang sangat sering.]
#istilah([_Guardrail_], bab-utama: 22)[Pemeriksaan otomatis di sekitar model yang mencegah masukan atau keluaran tertentu lewat. Satu _guardrail_ tidak pernah cukup, sehingga pemeriksaan dipasang berlapis.]

== H

#istilah([Hexagonal Architecture], padanan: [_Ports and Adapters_], bab-utama: 5)[Gaya dari Alistair Cockburn yang menaruh logika bisnis di pusat dan menghubungkannya ke dunia luar lewat _port_ dan _adapter_. Di gaya ini tidak ada "atas" dan "bawah", hanya "di dalam" dan "di luar".]
#istilah([Hukum Conway], padanan: [_Conway's Law_], bab-utama: 1)[Pengamatan Melvin Conway bahwa organisasi menghasilkan desain yang strukturnya meniru struktur komunikasi organisasi itu. Karena itu bentuk tim ikut menentukan bentuk sistem.]
#istilah([Hukum Little], padanan: [_Little's Law_], bab-utama: 13)[Rumus antrean $L = lambda W$: jumlah rata-rata permintaan di dalam sistem sama dengan laju kedatangan dikali waktu rata-rata tiap permintaan. Rumus ini dipakai untuk menghitung kapasitas, misalnya jumlah pod yang perlu disiapkan.]
#istilah([_Human-in-the-loop_], bab-utama: 20)[Pola yang mewajibkan persetujuan manusia sebelum _agent_ menjalankan aksi berisiko. _Run_ disimpan selama menunggu, lalu dilanjutkan saat persetujuan datang.]
#istilah([_Hybrid search_], bab-utama: 19)[Pencarian vektor dan pencarian kata kunci yang dijalankan bersamaan, lalu hasilnya digabung, biasanya dengan _Reciprocal Rank Fusion_ (RRF). Cara ini menangkap makna sekaligus istilah persis seperti kode produk.]

== I

#istilah([Idempoten], bab-utama: 10)[Sifat operasi yang memberi efek sama walaupun dijalankan berkali-kali. Operasi yang dicoba ulang dan konsumen pesan _at-least-once_ harus idempoten.]
#istilah([_Idempotency key_], padanan: [kunci idempotensi], bab-utama: 10)[Nilai unik yang dibuat klien untuk satu niat, misalnya satu pembayaran, dan dikirim ulang di setiap percobaan. Server memakainya untuk mengenali permintaan ganda dan mengembalikan respons yang tersimpan.]
#istilah([_Information hiding_], bab-utama: 3)[Prinsip dari David Parnas: modul dibentuk di sekitar rahasia, misalnya format penyimpanan, bukan di sekitar langkah kerja. Jika rahasia itu berubah, hanya satu modul yang ikut berubah.]
#istilah([_Infrastructure as Code_], padanan: [IaC], bab-utama: 16)[Praktik menulis infrastruktur sebagai berkas teks di Git, meninjaunya lewat _pull request_, lalu menyerahkan penerapannya kepada alat seperti Terraform atau OpenTofu.]

== J

#istilah([Jendela konteks], padanan: [_context window_], bab-utama: 18)[Batas jumlah token yang bisa diproses model dalam satu panggilan, termasuk masukan dan keluarannya. Mengisi jendela sampai penuh menaikkan biaya dan latensi, dan bisa menurunkan kualitas jawaban.]
#istilah([_Jitter_], bab-utama: 13)[Variasi acak pada jeda _retry_, biasanya dipasangkan dengan _exponential backoff_ yang melipatgandakan jeda di setiap percobaan. Tanpa _jitter_, klien yang gagal bersamaan akan mencoba ulang bersamaan juga.]
#istilah([JWT], padanan: [_JSON Web Token_], bab-utama: 14)[Format token yang terdiri atas _header_, kumpulan klaim, dan tanda tangan, dipisahkan titik. JWT ditandatangani tetapi tidak dienkripsi, jadi siapa pun yang memegangnya bisa membaca isinya.]

== K

#istilah([Karakteristik arsitektur], padanan: [_architecture characteristics_], bab-utama: 2)[Sifat sistem yang tidak berhubungan langsung dengan fungsi bisnis, tetapi memengaruhi strukturnya dan menentukan keberhasilannya. Contohnya ketersediaan, latensi, skalabilitas, keamanan, dan kemudahan dirilis.]
#istilah([Kardinalitas], padanan: [_cardinality_], bab-utama: 15)[Jumlah nilai unik sebuah label metrik. Setiap kombinasi nilai label menjadi deret waktu tersendiri, jadi label dengan nilai tak terbatas, seperti id pengguna, bisa membuat basis data metrik kewalahan.]
#istilah([Keluaran terstruktur], padanan: [_structured output_], bab-utama: 18)[Jawaban model dalam bentuk data, biasanya JSON sesuai skema, untuk diproses kode. Jawaban itu divalidasi, dan jika gagal, pesan galatnya dikirim kembali ke model untuk diperbaiki.]
#istilah([Keputusan arsitektur], bab-utama: 1)[Keputusan yang akibatnya menyebar ke banyak bagian sistem atau banyak tim, sehingga mahal atau lambat untuk diubah. Contohnya cara sistem dipecah dan siapa pemilik data.]
#istilah([Ketersediaan], padanan: [_availability_], bab-utama: 2)[Persentase waktu sistem bisa dipakai dalam satu periode. Target 99,9% per 30 hari berarti sistem boleh mati paling lama 43,2 menit.]
#istilah([Kohesi], padanan: [_cohesion_], bab-utama: 3)[Seberapa erat isi satu modul saling berhubungan. Modul yang kohesif berisi hal-hal yang berubah bersama karena alasan yang sama.]
#istilah([Konsensus], bab-utama: 10)[Cara membuat beberapa mesin menyepakati satu nilai walaupun ada mesin yang mati atau pesan yang terlambat. Algoritmanya, seperti Raft, sulit dibuat dengan benar, jadi pakailah implementasi yang sudah ada.]
#istilah([Konsistensi akhir], padanan: [_eventual consistency_], bab-utama: 10)[Model konsistensi paling lemah: jika tidak ada perubahan baru, semua salinan data pada akhirnya akan sama. Selama menunggu, pembaca bisa melihat data lama.]
#istilah([Kuantisasi], padanan: [_quantization_], bab-utama: 24)[Menyimpan bobot model dengan angka yang lebih kecil, misalnya 8-bit atau 4-bit, bukan 16-bit. Memori yang dihemat bisa dipakai untuk KV _cache_, sehingga lebih banyak permintaan berjalan bersamaan.]
#istilah([KV _cache_], bab-utama: 24)[Simpanan vektor _key_ dan _value_ untuk setiap token sebelumnya, supaya model tidak menghitung ulang seluruh teks di setiap langkah. PagedAttention di vLLM memecahnya menjadi blok kecil supaya memori GPU tidak terbuang.]

== L

#istilah([Latensi], padanan: [_latency_], bab-utama: 2)[Waktu dari permintaan dikirim sampai respons diterima. Latensi diukur dengan persentil, bukan rata-rata, karena sebarannya punya ekor panjang berisi permintaan lambat.]
#istilah([Layered Architecture], bab-utama: 5)[Gaya yang membagi kode menjadi lapisan mendatar, biasanya presentasi, bisnis, persistensi, dan basis data. Setiap lapisan hanya boleh memanggil lapisan tepat di bawahnya, kecuali lapisan yang ditandai terbuka.]
#istilah([_Lethal trifecta_], bab-utama: 22)[Tiga hal yang tidak boleh dimiliki satu alur AI sekaligus: akses ke data pribadi, paparan konten tidak tepercaya, dan kemampuan berkomunikasi ke luar. Jika ketiganya berkumpul, instruksi di konten tidak tepercaya bisa menyuruh model mengirim data pribadi keluar.]
#istilah([LLM], padanan: [_large language model_, model bahasa besar], bab-utama: 18)[Model yang menghasilkan teks dengan menebak kelanjutannya, satu token demi satu token. Jawabannya tidak selalu sama untuk masukan yang sama, dan sesekali salah dengan nada yakin.]
#istilah([LLM sebagai penilai], padanan: [_LLM-as-a-judge_], bab-utama: 21)[Memakai LLM untuk menilai keluaran LLM lain dengan rubrik tertulis. Penilai ini murah dan cepat, tetapi punya bias, misalnya bias posisi, sehingga perlu dikalibrasi terhadap penilaian manusia.]
#istilah([LLMOps], bab-utama: 21)[Praktik mengukur dan mengoperasikan komponen LLM di produksi, mulai dari evaluasi dan gerbang di CI sampai _tracing_ dan umpan balik pengguna.]
#istilah([_Load shedding_], bab-utama: 13)[Menolak sebagian permintaan dengan sengaja saat server kelebihan beban, supaya sisanya tetap dilayani dengan cepat. Permintaan berprioritas rendah dibuang lebih dulu.]
#istilah([LoRA], padanan: [_Low-Rank Adaptation_], bab-utama: 24)[Teknik _fine-tuning_ yang tidak mengubah bobot asli model. LoRA hanya melatih matriks kecil tambahan di beberapa lapisan, sehingga hasilnya berupa _adapter_ berukuran puluhan megabita.]

== M

#istilah([MCP], padanan: [_Model Context Protocol_], bab-utama: 20)[Protokol terbuka untuk menghubungkan aplikasi AI dengan sumber data dan _tool_. Satu sumber data cukup menyediakan satu server MCP, dan semua aplikasi yang mendukung MCP bisa memakainya.]
#istilah([_Microkernel_], padanan: [arsitektur _plugin_], bab-utama: 9)[Gaya yang memisahkan sistem menjadi inti kecil yang stabil dan _plugin_ yang menambah kemampuan. Inti dan _plugin_ berhubungan lewat kontrak yang jelas.]
#istilah([_Microservices_], bab-utama: 7)[Gaya yang membangun satu aplikasi dari sekumpulan _service_ kecil, masing-masing dimodelkan di sekitar satu kemampuan bisnis. Ciri terpentingnya, setiap _service_ bisa dirilis sendiri dan memiliki datanya sendiri.]
#istilah([Model _gateway_], bab-utama: 18)[_Service_ internal yang dilewati semua panggilan ke model. _Gateway_ memetakan alias model ke vendor, mencoba ulang dan beralih ke cadangan, membatasi laju per fitur, serta mencatat token dan biaya.]
#istilah([_Model routing_], bab-utama: 23)[Memilih model sesuai tingkat kesulitan pertanyaan. Sebuah _router_ menilai pertanyaan lebih dulu, lalu meneruskannya ke model paling murah yang cukup mampu.]
#istilah([Modul dalam], padanan: [_deep module_], bab-utama: 3)[Istilah John Ousterhout untuk modul dengan antarmuka kecil tetapi kemampuan besar. Lawannya, modul dangkal, punya antarmuka yang hampir serumit isinya.]
#istilah([_Modular monolith_], bab-utama: 6)[Satu aplikasi yang dirilis sebagai satu kesatuan, tetapi kodenya dibagi menjadi modul per _bounded context_. Batas antarmodul dijaga seketat batas antar-_service_, biasanya dengan pengecekan otomatis.]

== O

#istilah([OAuth 2.0 dan OpenID Connect], bab-utama: 14)[OAuth 2.0 adalah kerangka untuk mendelegasikan akses: pengguna mengizinkan aplikasi memanggil API atas namanya tanpa menyerahkan kata sandi. OpenID Connect (OIDC) menambahkan _ID token_ yang menyatakan siapa penggunanya.]
#istilah([Observabilitas], padanan: [_observability_], bab-utama: 15)[Kemampuan menjawab pertanyaan baru tentang perilaku sistem tanpa menambah kode dan merilis ulang. _Monitoring_, sebaliknya, hanya menjawab pertanyaan yang sudah ditentukan sebelumnya.]
#istilah([Orkestrasi dan koreografi], bab-utama: 12)[Pada koreografi, setiap _service_ bereaksi pada _event_ dari _service_ lain tanpa pengatur pusat. Pada orkestrasi, satu komponen orkestrator memegang alur saga dan memberi perintah ke setiap langkah.]

== P

#istilah([PACELC], bab-utama: 10)[Perluasan CAP dari Daniel Abadi. Jika ada partisi, pilih ketersediaan atau konsistensi; jika tidak (_else_), pilih latensi atau konsistensi.]
#istilah([_Parallel run_], bab-utama: 17)[Menjalankan implementasi lama dan baru untuk permintaan yang sama, membandingkan hasilnya, tetapi tetap memakai hasil yang lama. Tim mendapat data nyata tentang perbedaan keduanya tanpa mengganggu pengguna.]
#istilah([Persentil], padanan: [p50, p95, p99], bab-utama: 2)[Ukuran sebaran latensi: p95 sebesar 640 ms berarti 95% permintaan selesai dalam 640 ms atau kurang. Latensi p50 adalah median, dan p99 adalah batas yang hanya dilewati satu dari seratus permintaan.]
#istilah([_Pipes and Filters_], padanan: [gaya _pipeline_], bab-utama: 9)[Gaya yang memecah pekerjaan menjadi urutan langkah (_filter_) yang dihubungkan saluran (_pipe_). Setiap _filter_ menerima data, mengubahnya, lalu meneruskannya tanpa tahu siapa yang ada sebelum atau sesudahnya.]
#istilah([_Port_ dan _adapter_], bab-utama: 5)[_Port_ adalah antarmuka yang didefinisikan aplikasi dalam bahasanya sendiri, misalnya `RepositoriPesanan`. _Adapter_ adalah kode yang menghubungkan _port_ dengan teknologi tertentu, misalnya PostgreSQL atau FastAPI.]
#istilah([_Prefill_ dan _decode_], bab-utama: 23)[Dua tahap kerja LLM. Pada _prefill_, model membaca seluruh _prompt_ sekaligus; pada _decode_, model menghasilkan jawaban satu token demi satu token.]
#istilah([_Probe_], bab-utama: 16)[Pemeriksaan berkala Kubernetes terhadap kontainer. _Readiness probe_ menentukan apakah pod boleh menerima lalu lintas, sedangkan _liveness probe_ menentukan apakah proses macet dan perlu dijalankan ulang.]
#istilah([_Prompt_], bab-utama: 18)[Instruksi dan data yang dikirim ke model dalam satu panggilan. _Prompt_ mengendalikan perilaku sistem, jadi perlakukan seperti kode: disimpan di repositori, punya versi, ditinjau, dan dites.]
#istilah([_Prompt caching_], bab-utama: 23)[Fitur penyedia model yang menyimpan hasil perhitungan bagian awal _prompt_ selama beberapa menit. Permintaan berikutnya dengan awalan yang persis sama diproses lebih cepat dan ditagih lebih murah.]
#istilah([_Prompt injection_], bab-utama: 22)[Serangan yang menyelipkan instruksi ke teks yang dibaca model, sehingga model mengikuti instruksi penyerang. Pada jenis tidak langsung, instruksi ditanam di data yang nanti diambil aplikasi, seperti dokumen atau ulasan.]

== R

#istilah([RAG], padanan: [_Retrieval-Augmented Generation_], bab-utama: 19)[Pola yang mencari potongan dokumen yang relevan lebih dulu, lalu memasukkannya ke _prompt_ sebagai konteks. LLM diminta menjawab hanya berdasarkan konteks itu dan bisa menyebut sumbernya.]
#istilah([_Rate limiting_], padanan: [pembatasan laju], bab-utama: 13)[Membatasi jumlah permintaan dari satu pemakai dalam rentang waktu tertentu, supaya ia tidak menghabiskan kapasitas bersama. Algoritma yang paling umum adalah _token bucket_ (ember token).]
#istilah([ReAct], bab-utama: 20)[Pola dari Shunyu Yao dkk. yang membuat model bergantian menulis penalaran, mengambil aksi, lalu membaca hasilnya. _Loop_ _agent_ yang umum dipakai sekarang adalah bentuk modern dari pola ini.]
#istilah([_Recall\@k_], bab-utama: 19)[Persentase pertanyaan yang potongan jawabannya ada di _k_ hasil teratas pencarian. Ini metrik utama untuk bagian pencarian RAG, karena LLM tidak bisa menjawab dari potongan yang tidak ia lihat.]
#istilah([RED dan USE], bab-utama: 15)[Dua metode memilih metrik. RED (_rate_, _errors_, _duration_) untuk _service_ yang melayani permintaan; USE (_utilization_, _saturation_, _errors_) untuk sumber daya seperti CPU, disk, dan _pool_ koneksi.]
#istilah([_Red teaming_], bab-utama: 22)[Latihan saat sekelompok orang sengaja mencoba membobol sistem sendiri. Setiap temuan dijadikan kasus di himpunan uji adversarial.]
#istilah([Replikasi], padanan: [_replication_], bab-utama: 12)[Menyimpan salinan data yang sama di beberapa mesin untuk membagi beban baca dan bertahan saat satu mesin rusak. Pada model _leader-follower_, semua tulisan masuk ke _leader_, dan _follower_ bisa tertinggal sesaat.]
#istilah([_Reranking_], bab-utama: 19)[Menilai ulang kandidat hasil pencarian dengan model _cross-encoder_ yang membaca pertanyaan dan potongan bersama-sama. Cara ini lebih tepat tetapi lebih lambat, jadi hanya dipakai untuk menyaring puluhan kandidat menjadi beberapa.]
#istilah([_Retry_], padanan: [coba ulang], bab-utama: 13)[Mencoba ulang panggilan yang gagal karena gangguan sementara. Hanya _error_ sementara dan operasi idempoten yang boleh dicoba ulang, dengan jeda yang makin panjang dan diberi _jitter_.]
#istilah([RFC], padanan: [_Request for Comments_], bab-utama: 4)[Dokumen usulan yang dibahas sebelum perubahan besar diputuskan, berisi masalah, tujuan dan bukan-tujuan, usulan, alternatif, dan risiko. Banyak perusahaan menyebutnya _design doc_.]
#istilah([_Rolling update_], bab-utama: 16)[Strategi rilis bawaan Kubernetes yang mengganti pod lama dengan pod baru sedikit demi sedikit. Selama beberapa menit dua versi berjalan bersamaan, jadi perubahan API dan skema harus cocok untuk keduanya.]

== S

#istilah([Saga], bab-utama: 12)[Cara menjalankan proses bisnis panjang lintas _service_ sebagai rangkaian transaksi lokal. Jika satu langkah gagal, langkah sebelumnya dibatalkan lewat kompensasi, misalnya pengembalian dana, bukan lewat _rollback_.]
#istilah([_Self-host_], bab-utama: 24)[Menjalankan model terbuka sendiri di server inferensi, bukan memanggil API penyedia. Alasan terkuatnya biasanya privasi data, sedangkan biaya operasionalnya sering lebih besar dari perkiraan.]
#istilah([_Semantic cache_], bab-utama: 23)[_Cache_ yang menyimpan jawaban lengkap LLM dan mengembalikannya untuk pertanyaan baru yang maknanya cukup dekat. Kedekatan diukur dengan _embedding_ dan ambang _cosine similarity_.]
#istilah([_Serverless_], bab-utama: 9)[Cara menjalankan kode tanpa mengurus server, dengan biaya per eksekusi. Bentuk paling umumnya adalah FaaS (_Function as a Service_), yang punya jeda _cold start_ saat salinan fungsi baru dinyalakan.]
#istilah([_Service-based architecture_], bab-utama: 9)[Gaya di antara _monolith_ dan _microservices_. Sistem dipecah menjadi sedikit _service_ besar, biasanya 4 sampai 12, dan masing-masing mencakup satu domain penuh.]
#istilah([_Service mesh_], bab-utama: 14)[Lapisan _sidecar_ di samping setiap _service_ yang mengurus koneksi antar-_service_. Contoh tugasnya adalah mTLS dengan sertifikat yang dirotasi otomatis dan aturan siapa boleh memanggil siapa.]
#istilah([_Sharding_], bab-utama: 12)[Memecah data ke beberapa mesin saat satu mesin tidak lagi sanggup menampung tulisan atau ukuran data. Setiap bagiannya disebut _shard_, dan kunci yang terlalu populer (_hot key_) bisa membuat satu _shard_ kewalahan.]
#istilah([Skenario kualitas], padanan: [_quality attribute scenario_], bab-utama: 2)[Cara menulis karakteristik arsitektur sebagai kalimat yang bisa dites. Satu skenario punya enam bagian: sumber, stimulus, artefak, lingkungan, respons, dan ukuran respons.]
#istilah([SLI], padanan: [_service level indicator_], bab-utama: 15)[Ukuran kualitas layanan dari sudut pandang pengguna, biasanya berupa proporsi kejadian baik dari semua kejadian. Contohnya proporsi permintaan checkout yang berhasil.]
#istilah([SLO], padanan: [_service level objective_], bab-utama: 15)[Target untuk SLI dalam satu jendela waktu, misalnya 99,9% permintaan checkout berhasil dalam 30 hari. SLA (_service level agreement_) berbeda: janji tertulis kepada pelanggan, biasanya dengan konsekuensi uang.]
#istilah([SOLID], bab-utama: 3)[Lima prinsip desain berorientasi objek yang dikumpulkan Robert C. Martin. Tiga yang paling berdampak ke arsitektur adalah _Single Responsibility_, _Open-Closed_, dan _Dependency Inversion_.]
#istilah([_Space-based architecture_], bab-utama: 9)[Gaya yang menghapus basis data dari jalur permintaan. Data disimpan di memori unit pemroses yang saling mereplikasi, lalu ditulis ke basis data belakangan oleh _data pump_.]
#istilah([SSE], padanan: [Server-Sent Events], bab-utama: 18)[Respons HTTP bertipe `text/event-stream` yang tidak langsung ditutup, sehingga server bisa mengirim jawaban sedikit demi sedikit (_streaming_). Arahnya hanya dari server ke klien.]
#istilah([Strangler Fig], bab-utama: 17)[Pola mengganti sistem lama secara bertahap. Sistem baru tumbuh di sekitarnya dan fitur dipindahkan satu per satu, sampai sistem lama tidak melayani apa pun dan bisa dimatikan.]
#istilah([STRIDE], bab-utama: 14)[Kerangka _threat modeling_ yang membagi ancaman menjadi enam jenis: _spoofing_, _tampering_, _repudiation_, _information disclosure_, _denial of service_, dan _elevation of privilege_.]

== T

#istilah([_Temperature_], bab-utama: 18)[Parameter yang mengatur seberapa acak model memilih token berikutnya. Nilai rendah cocok untuk ekstraksi data, tetapi _temperature_ 0 pun tidak menjamin jawaban yang sama.]
#istilah([Tes kontrak], padanan: [_contract testing_], bab-utama: 11)[Tes yang membuat setiap sisi menguji dirinya sendiri terhadap kontrak yang disepakati, tanpa menjalankan dua _service_ bersama. Pada _consumer-driven contract_, pemakai menulis harapannya, lalu tes itu dijalankan di _pipeline_ penyedia.]
#istilah([_Threat modeling_], bab-utama: 14)[Kegiatan terstruktur untuk mencari apa yang bisa salah pada sebuah desain, sebaiknya sebelum desain itu dibangun. Hasilnya berupa diagram aliran data dengan batas kepercayaan dan daftar ancaman.]
#istilah([_Throughput_], bab-utama: 2)[Jumlah pekerjaan yang selesai per satuan waktu, misalnya permintaan per detik. Untuk LLM, ukurannya biasanya token per detik.]
#istilah([_Timeout_], bab-utama: 10)[Batas waktu menunggu jawaban. _Timeout_ hanya memberi tahu kapan pemanggil berhenti menunggu, bukan apa yang terjadi, karena dependensi yang lambat dan yang mati terlihat sama.]
#istilah([Token], bab-utama: 18)[Potongan teks hasil pemecahan oleh _tokenizer_ milik model: kata utuh, sebagian kata, atau tanda baca. Biaya, latensi, dan batas jendela konteks LLM dihitung dalam token.]
#istilah([_Tool_], bab-utama: 20)[Fungsi aplikasi yang boleh diminta model untuk dijalankan, misalnya cek status pesanan. Model hanya meminta, sedangkan kode aplikasi yang menjalankannya, jadi hak akses dan validasi tetap dipegang aplikasi.]
#istilah([_Trace_], bab-utama: 15)[Catatan perjalanan satu permintaan, tersusun dari _span_ yang masing-masing mewakili satu unit kerja. Identitas _trace_ diteruskan antar-_service_ lewat _header_ seperti `traceparent`.]
#istilah([_Trade-off_], bab-utama: 1)[Pertukaran: setiap pilihan memberi sesuatu dan mengambil sesuatu. Menurut Mark Richards dan Neal Ford, semua hal dalam arsitektur perangkat lunak adalah _trade-off_.]
#istilah([Transactional Outbox], bab-utama: 12)[Pola yang menulis _event_ ke tabel `outbox` dalam transaksi yang sama dengan perubahan data. Proses _relay_ lalu mengirim isi tabel itu ke _message broker_, sehingga masalah _dual write_ tertutup.]
#istilah([TTFT], padanan: [_time to first token_], bab-utama: 18)[Waktu token pertama, yaitu jeda dari permintaan dikirim sampai token pertama jawaban keluar. Dengan _streaming_, angka inilah yang paling menentukan rasa cepat bagi pengguna.]

== U

#istilah([_Ubiquitous language_], padanan: [bahasa bersama], bab-utama: 6)[Kosakata yang sama untuk konsep yang sama, dipakai engineer dan orang bisnis, dan muncul juga di kode. Bahasa ini berlaku di dalam satu _bounded context_.]
#istilah([Utang teknis], padanan: [_technical debt_], bab-utama: 17)[Metafora Ward Cunningham untuk kode yang belum matang. Pokoknya adalah biaya memperbaiki sekali, sedangkan bunganya adalah biaya tambahan setiap kali kode itu disentuh.]

== V

#istilah([_Value object_], bab-utama: 6)[Objek yang ditentukan oleh nilainya, bukan identitasnya, misalnya `Uang`. Lawannya adalah _entity_, yang punya identitas tetap walaupun isinya berubah.]

== W

#istilah([_Workflow_], bab-utama: 20)[Sistem LLM yang alurnya ditulis di kode. LLM mengerjakan langkah tertentu, tetapi programmer yang menentukan urutannya, sehingga lebih mudah diuji dan biayanya bisa diperkirakan.]

== Z

#istilah([_Zero trust_], bab-utama: 14)[Prinsip bahwa tidak ada kepercayaan otomatis berdasarkan lokasi jaringan. Setiap permintaan diautentikasi dan diotorisasi setiap kali, dengan hak sekecil mungkin.]

# Kerangka Bab

Spesifikasi isi setiap bab. "Wajib" berarti harus dibahas. "Jangan" berarti topik itu milik bab lain; cukup sebut satu kalimat dan rujuk dengan `#bab(N)`. "Visual" adalah daftar minimal; boleh ditambah jika membantu. Semua bab sudah ditulis dan disunting (Desember 2026). Bab 1 dan Bab 19 adalah contoh gaya yang disetujui pemilik buku.

Sumber yang disebut di sini sudah nyata. Jika menambah sumber lain, pastikan judul, penulis, dan tahunnya benar. Jika ragu, jangan dikutip.

---

## Bagian I — Fondasi

### Bab 2 — Architecture Characteristics (`02-architecture-characteristics.typ`)
Wajib:
- Apa itu karakteristik arsitektur (sering disebut kebutuhan nonfungsional atau _quality attributes_). Kelompok operasional (ketersediaan, performa, skalabilitas, elastisitas, keandalan), struktural (kemudahan pemeliharaan, kemudahan diuji, kemudahan dirilis, kemudahan diperluas), dan lintas bidang (keamanan, privasi, observabilitas, biaya).
- Karakteristik eksplisit vs implisit. Mengapa memilih sedikit (3–5) karakteristik utama; mencoba memenuhi semua berarti tidak memenuhi apa pun (Richards & Ford, _Fundamentals of Software Architecture_, 2020).
- Skenario kualitas dari Bass, Clements, dan Kazman, _Software Architecture in Practice_: sumber, stimulus, artefak, lingkungan, respons, ukuran respons. Contoh lengkap: checkout Lumbung saat Panen Raya.
- Mengukur: ketersediaan dan "angka sembilan" (99% = 7,3 jam/bulan; 99,9% = 43,8 menit/bulan; 99,99% = 4,4 menit/bulan), persentil latensi (p50/p95/p99) dan mengapa rata-rata menyesatkan, *throughput*.
- Karakteristik saling bertabrakan (keamanan vs performa, konsistensi vs ketersediaan, biaya vs ketersediaan).
- _Fitness function_ pertama: contoh tes Python yang memeriksa anggaran latensi atau jumlah dependensi. Jangan mengulang tes impor dari Bab 1.
- AI Corner: karakteristik khas fitur AI: kualitas jawaban, biaya per permintaan, waktu token pertama, kepatuhan format.
Jangan: SLO dan error budget secara rinci (Bab 15), teknik skalabilitas (Bab 13).
Visual: diagram taksonomi karakteristik; grafik distribusi latensi berekor panjang dengan garis p50/p95/p99; tabel angka sembilan; diagram enam bagian skenario kualitas; tabel konflik antarkarakteristik.

### Bab 3 — Prinsip Desain: Modularity, Coupling, Cohesion (`03-prinsip-desain.typ`)
Wajib:
- Modularity dan _information hiding_ (David Parnas, "On the Criteria To Be Used in Decomposing Systems into Modules", 1972). Modul dalam (_deep module_) vs dangkal (John Ousterhout, _A Philosophy of Software Design_, 2018).
- Kohesi dan _coupling_; jenis-jenis _coupling_ yang relevan (data, stamp, control, common/global, content) dengan contoh Python.
- SOLID dengan contoh Python yang relevan untuk Lumbung; fokus pada SRP, OCP, dan DIP. Pakai `typing.Protocol`.
- _Connascence_ (Meilir Page-Jones; dipopulerkan Jim Weirich): statis vs dinamis, kekuatan, lokalitas, derajat. Aturan: makin jauh jaraknya, makin lemah seharusnya.
- DRY vs _coupling_: duplikasi kadang lebih murah daripada abstraksi bersama lintas tim.
- AI Corner: _prompt template_ yang disalin ke banyak tempat sebagai bentuk _coupling_; skema _tool_ sebagai kontrak.
Jangan: hexagonal/clean architecture (Bab 5), DDD (Bab 6).
Visual: kuadran kohesi × _coupling_; graf dependensi sebelum dan sesudah DIP; skala kekuatan _connascence_; ilustrasi modul dalam vs dangkal; tabel jenis _coupling_.

### Bab 4 — Mendokumentasikan Arsitektur (`04-dokumentasi-arsitektur.typ`)
Wajib:
- Untuk siapa dokumentasi ditulis; dokumentasi yang dibaca vs yang membusuk. _Docs-as-code_ di repo.
- Model C4 (Simon Brown): context, container, component, code. Gambar diagram context dan container Lumbung 2024 memakai helper diagram, dengan notasi yang konsisten.
- ADR (Michael Nygard, "Documenting Architecture Decisions", 2011): struktur, status, kapan menulis, contoh lengkap memakai `#adr`, cara menyimpan di repo (`docs/adr/0007-....md`).
- arc42: tabel ringkas 12 bagiannya dan kapan dipakai.
- Diagram-as-code: contoh singkat Structurizr DSL atau Mermaid (blok kode bahasa `text`, bukan `python`). Kelebihan dan kekurangannya.
- Proses: RFC/design doc, review arsitektur yang ringan.
- AI Corner: mencatat pilihan model, versi _prompt_, dan hasil evaluasi sebagai ADR; risiko memakai LLM untuk membuat dokumentasi dari kode.
Jangan: detail gaya arsitektur.
Visual: diagram C4 context Lumbung; diagram C4 container Lumbung; diagram empat level C4 (zoom); contoh ADR; tabel arc42.

## Bagian II — Gaya Arsitektur

### Bab 5 — Layered, Hexagonal, dan Clean Architecture (`05-layered-hexagonal-clean.typ`)
Wajib:
- Layered architecture: lapisan presentasi, bisnis, persistensi, basis data; lapisan tertutup vs terbuka; anti-pola _architecture sinkhole_. Kapan cukup.
- Hexagonal Architecture (Alistair Cockburn, 2005): port dan adapter, sisi penggerak (_driving_) dan sisi yang digerakkan (_driven_). Contoh Python lengkap untuk kasus `buat_pesanan`: port `RepositoriPesanan` dan `GerbangPembayaran` (Protocol), adapter SQLAlchemy, adapter HTTP, dan adapter palsu untuk tes.
- Clean Architecture (Robert C. Martin, 2017): aturan dependensi, entitas, _use case_, adapter. Persamaan dan perbedaannya dengan hexagonal.
- Tabel perbandingan ketiganya. Kapan hexagonal berlebihan (CRUD sederhana).
- Struktur folder Python untuk hexagonal.
- AI Corner: `LLMClient` sebagai port. Adapter per vendor dan adapter palsu untuk tes. Rujuk #bab(18) untuk definisi lengkap.
Jangan: DDD (Bab 6).
Visual: diagram lapisan; diagram heksagon dengan port dan adapter; diagram lingkaran clean architecture (pakai zona bersarang); diagram arah dependensi; pohon folder.

### Bab 6 — Domain-Driven Design dan Modular Monolith (`06-ddd-modular-monolith.typ`)
Wajib:
- DDD strategis (Eric Evans, _Domain-Driven Design_, 2003): _ubiquitous language_ (istilah domain Lumbung dalam bahasa Indonesia), subdomain inti/pendukung/generik, _bounded context_, _context map_ (customer-supplier, conformist, anticorruption layer, shared kernel, published language).
- DDD taktis: entity, value object, aggregate (invarian dan batas transaksi), domain event, repository. Contoh Python: aggregate `Pesanan` dengan invarian (mis. tidak bisa menambah item setelah dibayar) dan value object `Uang`.
- Event Storming (Alberto Brandolini) secara singkat sebagai cara menemukan batas.
- Modular monolith: modul per _bounded context_, API publik per modul, skema basis data terpisah per modul, komunikasi antarmodul (panggilan fungsi vs _event_ dalam proses). Cerita migrasi Lumbung 2023.
- Kapan modular monolith lebih baik daripada microservices.
Jangan: microservices (Bab 7), event sourcing (Bab 8).
Visual: _context map_ Lumbung; diagram aggregate Pesanan; struktur modular monolith; pohon folder; tabel subdomain.

### Bab 7 — Microservices (`07-microservices.typ`)
Wajib:
- Definisi (James Lewis dan Martin Fowler, "Microservices", 2014) dan ciri-cirinya. Prasyarat (Martin Fowler, "MicroservicePrerequisites", 2014).
- Kapan layak dan kapan tidak; biaya operasionalnya.
- Dekomposisi: berdasarkan kapabilitas bisnis dan _bounded context_; ukuran service; satu tim per service.
- Kepemilikan data: _database per service_; anti-pola basis data bersama; _distributed monolith_ dan gejalanya.
- Cerita Lumbung 2024: memisahkan Pembayaran dari monolith; apa yang berhasil dan apa yang sulit.
- Kerangka service Python (FastAPI): _health check_ (liveness/readiness), konfigurasi dari environment, _graceful shutdown_.
- Kebutuhan platform: CI/CD per service, observabilitas, service discovery.
Jangan: detail komunikasi/API (Bab 11), saga (Bab 12), resilience (Bab 13).
Visual: topologi Lumbung 2024; diagram _distributed monolith_; tabel monolith vs modular monolith vs microservices; grafik ilustratif produktivitas vs ukuran tim; diagram kepemilikan data.

### Bab 8 — Event-Driven Architecture, Event Sourcing, dan CQRS (`08-event-driven.typ`)
Wajib:
- _Event_ vs _command_ vs pesan. Topologi _broker_ vs _mediator_.
- Martin Fowler, "What do you mean by 'Event-Driven'?" (2017): event notification, event-carried state transfer, event sourcing, CQRS.
- Kafka secara konseptual: topik, partisi, _consumer group_, urutan per kunci, retensi.
- Pengiriman _at-least-once_ dan konsumen idempoten: kode Python konsumen yang mencatat `event_id` yang sudah diproses.
- Skema dan versi _event_ (kompatibilitas maju/mundur, schema registry).
- Event Sourcing: simpan _event_, bangun ulang state, _snapshot_. Contoh Python kecil untuk saldo dompet atau stok.
- CQRS: model tulis dan model baca terpisah; konsistensi akhir di UI.
- Kapan tidak memakai EDA (alur yang butuh jawaban langsung, debugging lebih sulit).
- AI Corner: _event_ sebagai pemicu _pipeline_ AI (ingestion ulang, ringkasan ulasan asinkron); konsumen yang memanggil LLM harus tahan _retry_ dan biaya ganda.
Jangan: outbox dan saga (Bab 12).
Visual: diagram pub/sub Lumbung; diagram partisi dan _consumer group_; garis waktu event sourcing; diagram CQRS; tabel jenis pola _event-driven_.

### Bab 9 — Gaya Lain dan Cara Memilih Gaya (`09-gaya-lain-dan-memilih.typ`)
Wajib:
- Service-based architecture (Richards & Ford) sebagai jalan tengah.
- Serverless/FaaS: model biaya, _cold start_, batas waktu eksekusi, cocok untuk beban tidak rata. Grafik biaya serverless vs kontainer terhadap volume permintaan (ilustratif).
- Microkernel (plugin): contoh aturan promo Lumbung sebagai plugin; mekanisme _entry points_ Python.
- Pipeline (pipes and filters): pemrosesan gambar produk atau impor katalog pemasok.
- Space-based architecture: singkat, konteks flash sale.
- Cara memilih: tabel penilaian gaya terhadap karakteristik (pakai skala teks ★), alur keputusan berdasarkan ukuran tim, karakteristik utama, dan kematangan operasional. Arsitektur campuran.
- AI Corner: _pipeline_ untuk ingestion dokumen; serverless untuk inferensi (batasan GPU dan waktu eksekusi).
Jangan: mengulang monolith/microservices/EDA secara rinci.
Visual: grafik biaya serverless vs kontainer; diagram microkernel; diagram pipeline; tabel penilaian gaya; pohon keputusan.

## Bagian III — Sistem Terdistribusi dan Data

### Bab 10 — Fundamental Sistem Terdistribusi (`10-sistem-terdistribusi.typ`)
Wajib:
- Delapan _fallacies of distributed computing_ (L. Peter Deutsch dan lainnya di Sun Microsystems). Kegagalan parsial.
- _Timeout_: memilih nilainya; tidak ada cara membedakan "lambat" dan "mati".
- CAP (Eric Brewer, 2000; dibuktikan Gilbert dan Lynch, 2002) dijelaskan dengan benar: pilihan hanya muncul saat ada partisi. PACELC (Daniel Abadi, 2012).
- Model konsistensi: linearizable, sequential, causal, eventual, read-your-writes, monotonic reads. Contoh nyata di Lumbung untuk tiap model.
- Waktu dan jam: _clock skew_, NTP, Lamport clock (Leslie Lamport, 1978), vector clock secara konseptual.
- Idempotensi dan _idempotency key_: kode FastAPI yang menyimpan kunci dan respons. Mitos _exactly-once_.
- Konsensus secara singkat (Raft, Diego Ongaro dan John Ousterhout, 2014): untuk apa, dan bahwa Anda hampir selalu memakainya lewat sistem yang sudah ada (etcd, Kafka KRaft).
Jangan: saga/outbox (Bab 12), retry/circuit breaker (Bab 13).
Visual: diagram skenario partisi jaringan; spektrum model konsistensi; urutan Lamport clock; sequence diagram _idempotency key_ dengan _retry_; tabel angka latensi (orde besaran, beri label perkiraan).

### Bab 11 — Komunikasi dan API (`11-komunikasi-api.typ`)
Wajib:
- Sinkron vs asinkron; kapan masing-masing.
- REST: desain resource, semantik metode HTTP, kode status, paginasi berbasis kursor, format error RFC 9457 (_Problem Details for HTTP APIs_), versi API, aturan kompatibilitas mundur. Contoh FastAPI + Pydantic.
- gRPC: Protocol Buffers, HTTP/2, _streaming_; kapan dipakai antar-service.
- GraphQL: kekuatan untuk klien beragam, masalah N+1, batas kompleksitas kueri.
- Webhook: tanda tangan HMAC, _retry_, idempotensi di penerima.
- Messaging: antrean vs pub/sub (rujuk #bab(8)).
- API gateway dan pola Backend for Frontend (Sam Newman).
- Kontrak: OpenAPI dari FastAPI; _contract testing_ secara singkat.
- AI Corner: _streaming_ jawaban LLM ke browser lewat Server-Sent Events; skema _tool_ sebagai kontrak API.
Jangan: autentikasi (Bab 14), rate limiting (Bab 13).
Visual: tabel REST vs gRPC vs GraphQL; diagram API gateway + BFF Lumbung; sequence diagram webhook dengan _retry_; ilustrasi paginasi kursor vs offset.

### Bab 12 — Arsitektur Data (`12-arsitektur-data.typ`)
Wajib:
- Jenis basis data (relasional, dokumen, key-value, wide-column, pencarian, graf, vektor, time-series) dan kapan dipakai; polyglot persistence dan biayanya.
- Replikasi leader-follower, _replication lag_, masalah read-your-writes dan cara mengatasinya.
- Partisi/_sharding_: berdasarkan rentang vs hash, _hot key_, _resharding_.
- _Caching_: cache-aside, write-through, TTL, invalidasi, _cache stampede_. Kode Python cache-aside dengan redis-py, TTL acak (_jitter_), dan kunci untuk mencegah stampede.
- Transactional Outbox: kode Python (SQLAlchemy) yang menulis pesanan dan _event_ dalam satu transaksi, plus _relay_.
- Saga: koreografi vs orkestrasi, kompensasi. Saga checkout Lumbung (pesanan → pembayaran → stok → pengiriman).
- Change Data Capture (mis. Debezium).
- OLTP vs OLAP, gudang data, dan kenapa analitik tidak boleh membaca basis data produksi.
Jangan: teori konsistensi (Bab 10), basis data vektor secara rinci (Bab 19).
Visual: tabel jenis basis data; diagram replikasi; diagram sharding; sequence diagram saga dengan kompensasi; diagram outbox + relay.

### Bab 13 — Resilience dan Scalability (`13-resilience-scalability.typ`)
Wajib:
- _Timeout_ berlapis; _retry_ dengan _exponential backoff_ dan _jitter_ (Marc Brooker, "Exponential Backoff And Jitter", AWS Architecture Blog, 2015); _retry storm_.
- Circuit Breaker (Michael Nygard, _Release It!_): diagram state, implementasi Python kecil.
- Bulkhead, _load shedding_, _backpressure_, _graceful degradation_ dan _fallback_.
- Rate limiting: _token bucket_ (kode Python), _sliding window_; di mana diterapkan.
- Skala vertikal vs horizontal; layanan tanpa state; _autoscaling_ dan jeda reaksinya; _load balancing_.
- Perencanaan kapasitas Panen Raya dengan Hukum Little (L = λW): hitungan langkah demi langkah.
- Chaos engineering secara singkat.
- AI Corner: penyedia LLM yang lambat atau mengembalikan HTTP 429; model cadangan; _timeout_ untuk _streaming_.
Jangan: idempotensi (Bab 10), SLO (Bab 15).
Visual: diagram state circuit breaker; grafik _retry storm_ (dengan vs tanpa jitter); ilustrasi token bucket; grafik jeda autoscaling; tabel perhitungan kapasitas.

## Bagian IV — Keamanan, Operasional, dan Evolusi

### Bab 14 — Security Architecture (`14-security.typ`)
Wajib:
- _Threat modeling_ dengan STRIDE pada alur checkout Lumbung (diagram aliran data + batas kepercayaan).
- Zero trust (NIST SP 800-207).
- Autentikasi vs otorisasi; OAuth 2.0 dan OpenID Connect; alur _authorization code_ + PKCE (sequence diagram); jebakan JWT (alg none, masa berlaku, pencabutan).
- Autentikasi antar-service: mTLS, identitas beban kerja.
- Model otorisasi: RBAC, ABAC, ReBAC (Google Zanzibar, 2019) secara singkat. Kode FastAPI: dependensi yang memverifikasi token dan memeriksa _scope_ (cek API PyJWT lewat Context7).
- Manajemen rahasia dan rotasi; enkripsi saat transit dan saat disimpan.
- Data pribadi: prinsip minimisasi; UU No. 27 Tahun 2022 tentang Pelindungan Data Pribadi (sebut secara umum, jangan menafsirkan pasal).
- Keamanan rantai pasok perangkat lunak: pemindaian dependensi, SBOM.
- AI Corner: _agent_ yang memegang kredensial; prinsip hak minimum untuk _tool_. Rujuk #bab(22).
Jangan: keamanan khusus LLM (Bab 22).
Visual: diagram aliran data dengan batas kepercayaan; tabel STRIDE; sequence diagram OAuth + PKCE; tabel model otorisasi; diagram zero trust.

### Bab 15 — Observability (`15-observability.typ`)
Wajib:
- Monitoring vs observabilitas. Log, metrik, _trace_ (dan _profile_).
- Log terstruktur (JSON) dengan pustaka standar `logging` atau structlog; korelasi lewat trace id.
- Jenis metrik (counter, gauge, histogram); metode RED (Tom Wilkie) dan USE (Brendan Gregg); biaya kardinalitas.
- _Distributed tracing_ dan propagasi konteks (W3C Trace Context). OpenTelemetry: kode Python untuk instrumentasi FastAPI dan span manual (cek API lewat Context7).
- SLI, SLO, _error budget_ (Google, _Site Reliability Engineering_, 2016; _The Site Reliability Workbook_, 2018). Alert berbasis _burn rate_ multi-jendela.
- Dasbor dan kelelahan alert.
- AI Corner: _trace_ untuk pemanggilan LLM (span retrieval, span LLM, jumlah token, biaya). Rujuk #bab(21).
Jangan: deployment (Bab 16).
Visual: diagram _waterfall trace_ checkout; grafik _burn_ error budget; tabel SLI/SLO Lumbung; diagram _pipeline_ OpenTelemetry (SDK → collector → backend); tabel RED vs USE.

### Bab 16 — Deployment dan Infrastruktur (`16-deployment-infrastruktur.typ`)
Wajib:
- Kontainer: Dockerfile Python yang baik (multi-stage, pengguna non-root) sebagai blok kode `dockerfile`.
- Kubernetes secara konseptual: Pod, Deployment, Service, Ingress, HPA, _probe_; contoh YAML singkat (blok `yaml`).
- Infrastructure as Code (Terraform/OpenTofu, Pulumi) secara konseptual.
- _Pipeline_ CI/CD: tahap-tahap, artefak yang tidak berubah, promosi antar-lingkungan.
- Strategi rilis: _rolling_, blue-green, canary, _feature flag_; kapan memakai masing-masing.
- Migrasi basis data dengan pola _expand and contract_.
- Konfigurasi dan The Twelve-Factor App (Adam Wiggins, 2011).
- Platform engineering dan _internal developer platform_; FinOps secara singkat.
- AI Corner: versi _prompt_ dan model sebagai konfigurasi; canary untuk perubahan _prompt_; node GPU.
Jangan: observabilitas (Bab 15), evolusi arsitektur (Bab 17).
Visual: diagram _pipeline_ CI/CD; diagram blue-green; grafik lalu lintas canary bertahap; diagram objek Kubernetes; garis waktu _expand and contract_.

### Bab 17 — Evolutionary Architecture (`17-evolutionary-architecture.typ`)
Wajib:
- Arsitektur evolusioner (Ford, Parsons, Kua, _Building Evolutionary Architectures_, 2017): _fitness function_ atomik vs holistik, dipicu vs berkelanjutan; contoh Python.
- Strangler Fig (Martin Fowler, 2004): memindahkan fitur dari monolith Lumbung langkah demi langkah; _branch by abstraction_; _parallel run_ dan _dark launch_.
- Utang teknis: metafora Ward Cunningham (1992), kuadran utang teknis Fowler; cara mencatat dan menganggarkan pembayaran utang.
- Strategi testing untuk arsitektur: piramida tes, tes kontrak, tes arsitektur.
- Kapan menulis ulang dan kapan tidak.
- AI Corner: evaluasi otomatis sebagai _fitness function_ saat mengganti model.
Jangan: CI/CD (Bab 16).
Visual: diagram fase Strangler Fig; kuadran utang teknis; piramida tes; tabel jenis _fitness function_; diagram _branch by abstraction_.

## Bagian V — Software Architecture for AI

### Bab 18 — Anatomi Aplikasi LLM (`18-anatomi-aplikasi-llm.typ`)
Wajib:
- Peran fullstack AI engineer: tabel keterampilan (produk, backend, frontend, data, evaluasi, operasional AI).
- Dasar LLM yang memengaruhi arsitektur: token, jendela konteks, _temperature_, ketidakdeterministikan, latensi (waktu token pertama, token per detik), biaya per token masukan dan keluaran.
- Arsitektur referensi aplikasi LLM: klien, API, orkestrasi, model _gateway_, retrieval, _tool_, memori/riwayat, _guardrail_, evaluasi dan observabilitas.
- Port `LLMClient` lengkap sesuai STYLE.md bagian 10, termasuk alasan desainnya. Satu adapter konkret ke satu SDK vendor (cek dokumentasi resmi SDK itu sebelum menulis; jika ragu, tulis adapter ke API HTTP yang kompatibel OpenAI memakai httpx).
- Model _gateway_ Lumbung: alias model, _routing_, _retry_ dan _fallback_, batas laju, pencatatan token dan biaya, kunci API terpusat.
- _Prompt_ sebagai artefak: disimpan di repo dengan versi, _template_, dites.
- _Structured output_: validasi dengan Pydantic dan _retry_ jika validasi gagal (kode).
- _Streaming_ dengan Server-Sent Events di FastAPI (kode).
- Menyimpan riwayat percakapan.
Jangan: RAG (Bab 19), agent (Bab 20), evaluasi (Bab 21), keamanan (Bab 22), biaya rinci (Bab 23).
Visual: diagram arsitektur referensi; diagram model _gateway_; sequence diagram _streaming_; grafik ilustratif biaya per permintaan vs panjang konteks; tabel keterampilan.

### Bab 20 — Arsitektur Agent (`20-arsitektur-agent.typ`)
Wajib:
- Workflow vs _agent_ (Anthropic, "Building effective agents", Desember 2024). Pola workflow: _prompt chaining_, _routing_, paralelisasi, _orchestrator-workers_, _evaluator-optimizer_.
- Loop _tool calling_: kode Python memakai `LLMClient` dan `ToolSpec`, dengan batas langkah dan anggaran token.
- ReAct (Shunyu Yao dkk., 2022). Perencanaan.
- Memori: jangka pendek (konteks), jangka panjang (penyimpanan), ringkasan.
- Multi-agent: _supervisor_, kapan layak dan kapan cuma menambah biaya.
- Model Context Protocol (MCP, diperkenalkan Anthropic, November 2024): host, client, server; _tools_, _resources_, _prompts_. Cek detail lewat Context7 atau dokumentasi resminya.
- _Durable execution_ untuk _agent_ yang berjalan lama: menyimpan state per langkah, melanjutkan setelah gagal.
- _Human-in-the-loop_ untuk aksi berisiko (persetujuan sebelum mengubah stok atau harga).
- Studi kasus: _agent_ pengelola stok untuk pemasok Lumbung.
- Cara gagal: loop tak berujung, biaya meledak, _tool_ dipanggil dengan argumen salah.
Jangan: keamanan _tool_ secara rinci (Bab 22).
Visual: diagram loop _agent_; spektrum workflow → _agent_; diagram arsitektur MCP; sequence diagram _human-in-the-loop_; diagram multi-agent.

### Bab 21 — LLMOps dan Evaluasi (`21-llmops-evaluasi.typ`)
Wajib:
- Mengapa evaluasi menggantikan tes biasa untuk komponen LLM.
- Membangun himpunan evaluasi (_golden set_) dari data nyata; ukuran; menjaga agar tidak bocor ke _prompt_.
- Evaluasi offline: pencocokan pasti, rubrik, LLM sebagai penilai (Lianmin Zheng dkk., "Judging LLM-as-a-Judge with MT-Bench and Chatbot Arena", 2023); bias penilai (posisi, panjang jawaban, preferensi diri); mengkalibrasi penilai terhadap penilaian manusia.
- Metrik RAG: _faithfulness_, relevansi jawaban, presisi konteks (konsep RAGAS, Shahul Es dkk., 2023).
- Evaluasi online: A/B test, umpan balik eksplisit dan implisit, tingkat eskalasi ke petugas.
- _Tracing_ LLM dan penyamaran data pribadi di log.
- Registri dan versi _prompt_; gerbang regresi di CI.
- Lingkaran umpan balik: kegagalan di produksi masuk ke himpunan evaluasi.
- Kode: _eval runner_ sederhana; penilai LLM dengan keluaran terstruktur.
Jangan: guardrail (Bab 22).
Visual: diagram lingkaran evaluasi; grafik kesepakatan penilai LLM vs manusia (ilustratif); diagram gerbang CI; tabel metrik; diagram _trace_ satu permintaan Tanya Lumbung.

### Bab 22 — Guardrails dan Keamanan AI (`22-guardrails-keamanan-ai.typ`)
Wajib:
- OWASP Top 10 for LLM Applications versi 2025 (cek daftar resminya): tabel sepuluh risiko dengan contoh di Lumbung.
- _Prompt injection_ langsung dan tidak langsung (Kai Greshake dkk., 2023).
- Pertahanan berlapis: pemisahan hak akses, pola _dual LLM_ (Simon Willison, 2023), _allowlist_ _tool_, konfirmasi manusia, pembatasan keluaran.
- Data pribadi: deteksi dan penyamaran (kode Python untuk NIK, nomor telepon, email); tidak mengirim data yang tidak perlu ke penyedia model.
- Validasi keluaran: skema Pydantic; meng-_escape_ keluaran sebelum dirender (XSS dari keluaran LLM).
- Konsumsi tanpa batas: batas token per pengguna, batas biaya.
- _Red teaming_ dan tes adversarial di himpunan evaluasi.
- Arsitektur _guardrail_ berlapis (masukan, retrieval, _tool_, keluaran).
Jangan: keamanan umum (Bab 14).
Visual: diagram lapisan _guardrail_; sequence diagram serangan _prompt injection_ tidak langsung; tabel OWASP; diagram batas kepercayaan aplikasi LLM.

### Bab 23 — Performa dan Biaya (`23-performa-biaya.typ`)
Wajib:
- Anatomi latensi: jaringan, antrean di penyedia, waktu token pertama, waktu per token keluaran.
- _Streaming_ dan persepsi kecepatan.
- _Prompt caching_ di sisi penyedia (konsep awalan yang sama), cara menyusun _prompt_ agar awalannya stabil.
- _Semantic cache_: kode Python dengan ambang kemiripan; risikonya (jawaban salah untuk pertanyaan yang mirip tetapi berbeda).
- _Model routing_ dan _cascade_: model kecil dulu, naik ke model besar jika perlu (kode).
- Batch untuk pekerjaan offline; paralelisasi.
- Anggaran token: memangkas riwayat, meringkas, membatasi panjang keluaran.
- Model biaya: hitungan per permintaan dan per bulan dengan harga ilustratif per alias model (beri label ilustratif); biaya per fitur dan per pelanggan; kuota.
Jangan: self-hosting (Bab 24).
Visual: grafik batang bertumpuk anatomi latensi; grafik biaya bulanan berbagai strategi _routing_; grafik _hit rate_ vs ambang kemiripan; diagram _router_; tabel perhitungan biaya.

### Bab 24 — Model Serving dan ML Platform (`24-model-serving.typ`)
Wajib:
- Kapan _self-host_ vs memakai API: tabel pertimbangan (volume, privasi, kontrol, kemampuan tim) dan grafik titik impas (ilustratif).
- Server inferensi: vLLM dan PagedAttention (Woosuk Kwon dkk., 2023), _continuous batching_; alternatif lain secara singkat.
- Dasar GPU: memori untuk bobot (jumlah parameter × byte per parameter), KV cache; kuantisasi. Kode Python menghitung kebutuhan memori.
- Arsitektur serving di Kubernetes: kelompok node GPU, _autoscaling_ berdasarkan antrean, _warm pool_.
- Memanggil server vLLM lewat API yang kompatibel OpenAI memakai httpx (cek dokumentasi vLLM).
- Registri model dan versinya (mis. MLflow).
- _Pipeline fine-tuning_: persiapan data, LoRA (Edward Hu dkk., 2021), evaluasi, rilis.
- ML klasik di Lumbung (prediksi waktu kirim, deteksi kecurangan): serving batch vs online, _feature store_ secara singkat.
Jangan: biaya API (Bab 23).
Visual: diagram arsitektur serving; grafik titik impas self-host vs API; diagram _pipeline fine-tuning_; grafik pembagian memori GPU; tabel pertimbangan.

### Bab 25 — Studi Kasus End-to-End: Tanya Lumbung (`25-studi-kasus-lumbung.typ`)
Wajib (bab ini merangkai bab-bab sebelumnya; rujuk dengan `#bab(N)`):
- Kebutuhan fungsional dan target kualitas (tabel).
- Karakteristik utama yang dipilih dan alasannya.
- Tiga ADR memakai `#adr`: pemilihan pgvector, model _gateway_ internal, _tool_ untuk data pesanan alih-alih RAG.
- Diagram C4 context dan container Tanya Lumbung v2.
- Alur utama: sequence diagram pertanyaan yang memakai RAG dan _tool_ sekaligus.
- Kerangka kode integrasi: endpoint FastAPI _streaming_ → orkestrator → retriever dan _tool_ → `LLMClient`. Pendek dan jelas.
- Topologi deployment; rencana evaluasi; dasbor observabilitas; kontrol keamanan; perkiraan biaya bulanan (ilustratif).
- Rencana rilis bertahap (5% → 25% → 100%) dengan kriteria lanjut atau mundur.
- Bulan pertama di produksi: dua insiden dan pelajarannya.
- Penutup buku: satu atau dua paragraf tentang cara terus belajar, tanpa nada menggurui dan tanpa ringkasan ulang seluruh buku.
Visual: C4 context; C4 container; sequence diagram alur utama; diagram deployment; tabel target kualitas; grafik rilis bertahap.

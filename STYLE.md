# Panduan Gaya Buku

Dokumen ini mengikat semua bab. Baca seluruhnya sebelum menulis. Jika ragu, pilih kalimat yang lebih pendek dan lebih konkret.

## 1. Pembaca

Pembaca buku ini adalah developer dengan pengalaman 1–4 tahun. Mereka sudah bisa membuat aplikasi web, menulis Python, dan memakai basis data relasional. Mereka ingin naik ke peran arsitek atau fullstack AI engineer.

Akibatnya:
- Jangan menjelaskan hal dasar seperti apa itu HTTP, fungsi, atau tabel SQL.
- Jelaskan setiap istilah arsitektur dan AI saat pertama muncul di bab itu, walaupun sudah dijelaskan di bab lain. Cukup satu kalimat jika sudah pernah dibahas, lalu rujuk babnya (`lihat @bab-08`).
- Tunjukkan *mengapa* dan *kapan*, bukan hanya *apa*. Dokumentasi resmi sudah menjelaskan sintaks. Buku ini menjelaskan keputusan.

## 2. Bahasa yang mudah dipahami

Ini prioritas utama. Pembaca harus bisa membaca satu paragraf sekali jalan tanpa mengulang.

1. **Kalimat pendek.** Rata-rata sekitar 15 kata. Kalimat di atas 25 kata dipecah. Satu kalimat membawa satu gagasan.
2. **Kalimat aktif, pelaku di depan.** Tulis "Service Pesanan mengirim event `PesananDibuat`", bukan "Event `PesananDibuat` dikirimkan oleh service Pesanan". Pasif boleh jika pelakunya memang tidak penting ("Data ini disimpan selama 30 hari").
3. **Poin utama di kalimat pertama paragraf.** Detail, alasan, dan contoh menyusul.
4. **Paragraf pendek**, 2–5 kalimat. Variasikan panjangnya; jangan semua paragraf tiga kalimat.
5. **Contoh dulu, nama pola belakangan.** Tunjukkan masalah konkret di Lumbung, lalu beri nama polanya.
6. **Istilah dijelaskan dengan bahasa sehari-hari dulu**, baru definisi teknis. Contoh: "*Cache* adalah salinan data yang disimpan dekat dengan pemakainya, supaya data itu tidak perlu diambil ulang dari tempat yang jauh atau lambat."
7. **Analogi secukupnya.** Satu analogi untuk satu konsep yang sulit (dapur restoran, antrean kasir, gudang, kantor pos). Setelah analogi, langsung kembali ke sistem nyata dan sebutkan di mana analogi itu tidak berlaku.
8. **Pakai kata yang biasa dipakai engineer Indonesia saat bicara.** Hindari kata kaku: "berkenaan dengan", "dalam hal ini", "adapun", "senantiasa", "guna" (pakai "untuk"), "melakukan pengecekan" (pakai "mengecek"), "melakukan implementasi" (pakai "menerapkan" atau "membuat").
9. **Nada**: seperti senior engineer yang menjelaskan ke rekan satu tim. Ramah, lugas, tidak menggurui, tidak memakai bahasa gaul ("banget", "gimana", "nggak").
10. **Sapaan**: "Anda" untuk pembaca. "Kita" saat menjalani contoh bersama ("Mari kita lihat" boleh sesekali, tetapi jangan jadi pembuka rutin).

### Contoh sebelum dan sesudah

> **Sebelum:** Dalam konteks pengembangan sistem yang terus berkembang, pemilihan arsitektur yang tepat memainkan peran yang sangat krusial dalam memastikan skalabilitas, keandalan, dan kemudahan pemeliharaan sistem di masa depan.
>
> **Sesudah:** Pilihan arsitektur menentukan seberapa mahal perubahan berikutnya. Di Lumbung, menambah metode pembayaran baru butuh dua hari pada 2021. Pada 2023 pekerjaan yang sama butuh tiga minggu, karena kode pembayaran sudah tersebar di sebelas modul.

> **Sebelum:** Circuit breaker merupakan sebuah pola desain yang digunakan untuk mencegah terjadinya kegagalan berantai pada sistem terdistribusi.
>
> **Sesudah:** Saat service Pengiriman lambat, service Pesanan ikut lambat karena menunggu jawabannya. Lama-lama semua *thread* habis dipakai menunggu, dan halaman checkout ikut mati. Circuit Breaker memutus panggilan ke service yang sedang bermasalah, sehingga pemanggilnya langsung mendapat jawaban gagal dan bisa memakai rencana cadangan.

## 3. Hindari pola "bahasa AI"

Pola di bawah membuat tulisan terdengar seperti keluaran chatbot. `tools/lint_style.py` mengecek sebagian besar secara otomatis, tetapi penulis tetap bertanggung jawab.

### Frasa terlarang
- memainkan peran penting / krusial / vital / kunci
- di era digital (saat ini), di era modern, di dunia yang semakin terhubung
- lanskap (sebagai kiasan), ekosistem yang terus berkembang, terus berevolusi
- menyelami, mari kita selami, mari kita bedah, mari kita jelajahi
- menavigasi kompleksitas / tantangan
- bukti nyata, menjadi saksi, tak dapat dipungkiri, tidak dapat disangkal
- penting untuk dicatat, perlu dicatat, patut dicatat, perlu diingat bahwa, perlu disadari bahwa
- pada dasarnya, pada hakikatnya, secara keseluruhan, kesimpulannya, sebagai kesimpulan, singkatnya, intinya
- komprehensif, holistik, transformatif, revolusioner, inovatif, mutakhir
- mulus, *seamless*, *robust* (pakai "andal", "tahan gangguan", atau sebutkan sifatnya)
- memanfaatkan (pakai "memakai" atau "menggunakan"), mengoptimalkan (sebutkan apa yang dipercepat atau dihemat)
- dalam hal ini, berkenaan dengan, adapun, sebagaimana diketahui
- "Bayangkan …" dan "Pernahkah Anda …" sebagai pembuka paragraf (maksimal sekali per bab)

### Pola struktur yang dihindari
- **"Tidak hanya X, tetapi juga Y"** dan **"bukan sekadar X, melainkan Y"**: maksimal sekali per bab.
- **Tiga serangkai**: deret tiga kata sifat atau tiga frasa ("cepat, andal, dan efisien") hanya jika memang ada tepat tiga hal yang penting.
- **Paragraf penutup yang mengulang** isi subbab. Akhiri subbab dengan poin terakhir yang baru, bukan rangkuman.
- **Klausa ekor tanpa isi**: "…, sehingga memastikan sistem tetap andal." Jika akibatnya penting, tulis sebagai kalimat sendiri dengan angka atau mekanisme.
- **Atribusi kabur**: "para ahli sepakat", "studi menunjukkan", "banyak perusahaan". Sebut sumbernya (nama orang, buku, makalah) atau tulis sebagai pendapat penulis.
- **Klaim besar tanpa isi**: ganti "sangat cepat" dengan angka ("p95 turun dari 900 ms ke 180 ms").
- **Pertanyaan retoris** berderet.
- **Simetri yang dibuat-buat** ("Di satu sisi … di sisi lain …") di setiap pembahasan trade-off. Lebih baik tabel atau daftar.

### Format
- Tidak ada tanda seru dan tidak ada lelucon.
- Tidak ada emoji.
- Tanda pisah panjang (—) maksimal dua per bab. Pakai koma, titik dua, atau kalimat baru.
- Huruf tebal tidak dipakai di tengah prosa. Penekanan cukup lewat susunan kalimat.
- Daftar berpoin hanya untuk hal yang memang berupa daftar (langkah, pilihan, syarat). Penjelasan konsep ditulis sebagai paragraf.

### Yang dicari pembaca
- Angka nyata dan satuan (ms, RPS, GB, rupiah per bulan, token).
- Nama mekanisme yang spesifik (*write-ahead log*, *two-phase commit*, *exponential backoff with jitter*).
- Cara gagal: apa yang rusak, gejalanya apa, bagaimana mendeteksinya.
- Pendapat penulis yang tegas beserta alasannya ("Untuk tim di bawah 15 orang, saya menyarankan modular monolith karena …").

## 4. Kaidah bahasa Indonesia

- Hindari: "adalah merupakan", "para … -para" (para pejabat-pejabat), "di mana" dan "yang mana" sebagai penghubung, "daripada" untuk kepemilikan, "disebabkan karena", "sangat … sekali", "agar supaya", "demi untuk", "saling … -meng-" yang berlebihan.
- Ejaan baku: analisis, sistem, objek, standar, kualitas, praktik, risiko, aktivitas, efektif, kategori, kompleks, metode, teknik, tim.
- Angka: desimal memakai koma (0,95), ribuan memakai titik (12.000). Satuan teknis tetap internasional (ms, GB, RPS). Persen ditulis 99,9%.
- Huruf miring (EYD): istilah asing yang belum diserap dicetak miring di setiap kemunculan dalam prosa, misalnya `_cache_`, `_service_`, `_event_`. Yang tidak dimiringkan:
  - nama diri, produk, dan teknologi: Kafka, PostgreSQL, FastAPI, Kubernetes, OpenTelemetry;
  - singkatan: API, CQRS, RAG, LLM, SLO, HTTP;
  - nama pola dan gaya arsitektur yang ditulis sebagai nama (huruf kapital di awal kata): Circuit Breaker, Saga, Outbox, Strangler Fig, Layered Architecture, Hexagonal Architecture, Event Sourcing;
  - kode (`raw`), nama kelas, nama fungsi;
  - kata yang sudah lazim atau sudah ada di KBBI (lihat daftar di bawah).
- Judul bab memakai huruf kapital di awal setiap kata kecuali kata tugas (dan, di, ke, dari, untuk, yang). Judul subbab hanya kapital di kata pertama dan nama diri.

### Daftar istilah baku buku ini

| Inggris | Dipakai di buku | Catatan |
|---|---|---|
| software architecture | arsitektur perangkat lunak | "software architecture" boleh di judul |
| database | basis data | "DB" boleh di diagram |
| server, data, aplikasi, sistem, modul, komponen, log, token, model, versi, status, protokol, format, fitur, klaster, kontainer | tegak (tidak miring) | sudah lazim |
| user | pengguna | |
| request / response | permintaan / respons | "*request*" boleh di konteks HTTP teknis |
| service | *service* | |
| microservices, monolith | *microservices*, *monolith* | |
| event, message | *event*, pesan | "message broker" → *message broker* |
| queue | antrean | "message queue" → antrean pesan |
| cache, caching | *cache*, *caching* | |
| endpoint, payload, header | *endpoint*, *payload*, *header* | |
| deploy, deployment | merilis / memasang; *deployment* | hindari "men-deploy" |
| release | rilis | |
| rollback | *rollback* | |
| latency | latensi | |
| throughput | *throughput* | |
| scalability / availability / reliability | skalabilitas / ketersediaan / keandalan | |
| maintainability | kemudahan pemeliharaan | |
| trade-off | *trade-off* | |
| coupling / cohesion | *coupling* / kohesi | |
| interface | antarmuka | "interface" Python/Protocol tetap ditulis sebagai kode |
| framework / library | *framework* / pustaka | |
| dependency | dependensi | |
| requirement | kebutuhan | |
| stakeholder | pemangku kepentingan | |
| timeout / retry | *timeout* / *retry* (coba ulang) | |
| error | *error* | jangan "galat" |
| gateway, API gateway | *gateway*, API *gateway* | "model *gateway*" untuk Bab 18 |
| browser, mobile | *browser*, *mobile* | |
| node, pod, repo | tegak | nama objek Kubernetes dan Git |
| engineer, checkout | tegak | sudah lazim di tim produk Indonesia |
| bug, debugging | *bug*, *debugging* | |
| metrics / trace / tracing | metrik / *trace* / *tracing* | |
| pipeline | *pipeline* | |
| prompt | *prompt* | |
| embedding | *embedding* | |
| chunk, chunking | potongan (*chunk*), *chunking* | |
| retrieval | pengambilan (*retrieval*) | |
| agent / tool | *agent* / *tool* | |
| fine-tuning | *fine-tuning* | |
| inference | inferensi | |
| vector database | basis data vektor | |
| guardrail | *guardrail* | |
| hallucination | halusinasi | |
| ground truth | *ground truth* | |
| throughput token | token per detik | |

## 5. Struktur setiap bab

Setiap bab berupa satu file `book/chapters/NN-nama.typ` dan mengikuti pola ini:

1. **Pembuka (tanpa subjudul, 2–4 paragraf).** Mulai dari masalah konkret di Lumbung. Akhiri dengan satu paragraf pendek tentang apa yang akan pembaca bisa lakukan setelah bab ini. Jangan menulis "Pada bab ini kita akan membahas …" sebagai kalimat pertama.
2. **Subbab konsep dan mekanisme** (`==`), 4–7 subbab. Setiap subbab menjelaskan satu ide sampai tuntas, dengan contoh.
3. **Alternatif dan trade-off**: tabel perbandingan atau kotak `#tradeoff`.
4. **Kode Python** yang menunjukkan ide, bukan aplikasi lengkap.
5. **Cara gagal di produksi**: minimal satu kotak `#insiden` atau subbab tentang kegagalan.
6. **`#ai-corner`** (bab 1–17): kaitkan topik bab dengan sistem AI. Minimal satu per bab, maksimal dua.
7. **`#daftar-periksa`**: 5–8 pertanyaan yang bisa dipakai saat review desain.
8. **`#latihan`**: 3–5 latihan. Campurkan latihan menggambar, menulis keputusan, dan membaca kode.

Tidak ada subbab "Ringkasan" atau "Kesimpulan".

Panjang target: 2.800–3.500 kata prosa per bab menurut hitungan `tools/lint_style.py` (sekitar 11–13 halaman termasuk gambar dan kode).

## 6. Visualisasi

Setiap bab punya 3–6 gambar atau tabel. Gambar dibuat sebagai kode Typst memakai helper di `book/diagrams.typ`:

- `arsitektur(...)` dengan node `svc`, `store`, `antrean`, `ext`, `llm`, `aktor`, `bahaya`, `kotak`, `keputusan`, dan `zona`. Panah: `edge(a, b, "-|>")`, label: `edge(a, b, [label], "-|>")`, putus-putus: `"--|>"`, dua arah: `"<|-|>"`.
  - Shape fletcher 0.6 ditulis sebagai string: `shape: "diamond"`, bukan fungsi.
  - Edge dengan label teks: tulis label sebagai *content* (`[teks]`), bukan string, supaya tidak dianggap tanda panah.
- `urutan(peserta, pesan)` untuk *sequence diagram*. `pesan` berupa array `("A", "B", "label")` atau `("B", "A", "label", "balas")`.
- `grafik(...)` (lilaq) untuk grafik data. Tambahkan `#ilustratif` di caption jika angkanya contoh.
- Tabel memakai `#figure(table(...), caption: [...])`.
- Bungkus gambar dengan `#gambar(isi, [caption], label: <gbr-NN-nama>)`.
- Rujuk gambar di prosa sebelum gambar muncul, misalnya `@gbr-07-topologi menunjukkan …`. Jangan menulis kata "Gambar" sebelum rujukan, karena Typst sudah menambahkannya.

Diagram harus terbaca di halaman 17×24 cm: maksimal sekitar 4 kolom dan 6 baris node, label node maksimal 3 kata ditambah keterangan kecil (`ket:`).

## 7. Kode

- Python 3.12, *type hints* lengkap, gaya PEP 8.
- Pustaka yang dipakai: FastAPI, Pydantic v2, SQLAlchemy 2.x (gaya `select()`), httpx, asyncio, tenacity, redis-py, OpenTelemetry SDK, numpy. Untuk bagian AI, kode memakai port `LLMClient` milik Lumbung (didefinisikan di Bab 18), bukan SDK vendor, kecuali satu contoh adapter yang API-nya sudah dicek ke dokumentasi resmi.
- Sebelum memakai API pustaka pihak ketiga yang spesifik, cek dokumentasinya lewat Context7. Jangan menebak nama fungsi.
- Panjang potongan kode maksimal sekitar 40 baris. Potong bagian yang tidak relevan dengan `...`.
- Setiap blok ```` ```python ```` harus lolos `python3 tools/check_code.py` (sintaks valid). Untuk potongan yang memakai nama dari potongan sebelumnya, cukup sintaksnya yang valid.
- Komentar kode dalam bahasa Indonesia, singkat. Nama variabel dan fungsi boleh bahasa Inggris atau Indonesia, tetapi konsisten dalam satu bab. Domain Lumbung memakai nama Indonesia: `Pesanan`, `Produk`, `Pemasok`, `buat_pesanan`.
- Bungkus kode yang dirujuk dengan `#figure(```python ... ```, caption: [...]) <kode-NN-nama>`.

## 8. Studi kasus: Lumbung

Lumbung adalah perusahaan fiktif. Semua bab memakai fakta yang sama.

- **Bisnis**: marketplace bahan pangan. Menghubungkan pemasok (petani, koperasi, distributor kecil) dengan pembeli (rumah tangga, warung, restoran kecil) di kota-kota di Jawa dan Sumatra. Produk: beras, sayur, buah, bumbu, telur, daging.
- **Linimasa**:
  - 2021: berdiri. 4 engineer, satu *monolith* FastAPI + PostgreSQL, sekitar 2.000 pesanan per hari.
  - 2023: 30 engineer dalam 5 tim. Sekitar 40.000 pesanan per hari. Kode mulai kusut; pindah ke *modular monolith*. Promo tahunan "Panen Raya" membuat lalu lintas naik 20 kali lipat selama 3 jam (promo dibuka pukul 20.00).
  - 2024: beberapa modul dipisah menjadi *service*: Pembayaran, Katalog & Pencarian, Pengiriman, Notifikasi. Kafka untuk *event*, Redis untuk *cache*. Berjalan di Kubernetes.
  - 2025–2026: fitur AI. "Tanya Lumbung" (asisten *customer support* berbasis RAG dan *tool calling*), pencarian produk semantik ("bumbu rendang untuk 10 orang"), ringkasan ulasan produk, dan *agent* yang membantu pemasok mengatur stok.
- **Skala 2026**: 1,2 juta pengguna aktif bulanan, 9.000 pemasok, 120.000 pesanan per hari, puncak 1.800 permintaan per detik di API publik.
- **Bounded context**: Katalog, Pesanan, Pembayaran, Pengiriman, Pemasok, Akun, Promo, Notifikasi, Dukungan Pelanggan.
- **Target kualitas**: checkout p95 < 800 ms, ketersediaan checkout 99,9% per 30 hari, jawaban Tanya Lumbung mulai muncul (token pertama) < 1,5 detik.
- **Orang** (dipakai sesekali): Rina (*tech lead* tim Pesanan), Bagas (pemimpin tim platform), Sari (*product manager* Dukungan Pelanggan), Dimas (*AI engineer*). Jangan beri mereka sifat berlebihan; mereka hanya pelaku dalam cerita.

## 9. Konvensi Typst

Kepala setiap file bab:

```typst
#import "../template.typ": *
#import "../components.typ": *
#import "../diagrams.typ": *

= Judul Bab <bab-NN>
```

- Subbab `==`, sub-subbab `===` (tidak bernomor, pakai seperlunya).
- Label: `<bab-NN>`, `<gbr-NN-nama>`, `<tbl-NN-nama>`, `<kode-NN-nama>`. NN dua digit.
- Rujukan bab lain: `@bab-05` (tampil "Bab 5").
- Istilah miring: `_cache_`. Kode sebaris: `` `nama_fungsi()` ``.
- Kotak: `#ai-corner(judul: [..])[..]`, `#tradeoff(judul: [..])[..]`, `#catatan[..]`, `#insiden(judul: [..])[..]`, `#definisi([_Istilah_])[..]`, `#adr(nomor: "0007", judul: "..", konteks: [..], keputusan: [..], konsekuensi: [..])`, `#daftar-periksa([..], [..])`, `#latihan([..], [..])`. Nomor ADR selalu 4 digit.
- Catatan kaki untuk sumber: `#footnote[Martin Fowler, "Microservices", 2014.]`. Hanya sumber yang benar-benar ada.
- Kompilasi satu bab untuk cek: `make bab N=07`.

## 10. Kontrak kode AI Lumbung

Semua bab di Bagian V (dan AI Corner di bab lain) memakai antarmuka yang sama. Bab 18 memperkenalkannya secara lengkap; bab lain cukup memakainya.

```python
from collections.abc import AsyncIterator
from typing import Any, Literal, Protocol

from pydantic import BaseModel


class Message(BaseModel):
    role: Literal["system", "user", "assistant", "tool"]
    content: str


class ToolSpec(BaseModel):
    name: str
    description: str
    parameters: dict[str, Any]  # JSON Schema


class ToolCall(BaseModel):
    id: str
    name: str
    arguments: dict[str, Any]


class LLMResponse(BaseModel):
    text: str
    tool_calls: list[ToolCall] = []
    input_tokens: int
    output_tokens: int
    model: str


class LLMClient(Protocol):
    async def generate(
        self,
        messages: list[Message],
        *,
        model: str,
        max_tokens: int = 1024,
        temperature: float = 0.2,
        tools: list[ToolSpec] | None = None,
    ) -> LLMResponse: ...

    def stream(
        self, messages: list[Message], *, model: str, max_tokens: int = 1024
    ) -> AsyncIterator[str]: ...


class EmbeddingClient(Protocol):
    async def embed(self, texts: list[str]) -> list[list[float]]: ...
```

Nama model di contoh memakai alias milik Lumbung, bukan nama produk vendor: `"lumbung-besar"` (model paling mampu, mahal), `"lumbung-sedang"`, `"lumbung-kecil"` (murah dan cepat), dan `"lumbung-lokal"` (model _open-weight_ yang di-_host_ sendiri, Bab 24; tanpa _fallback_ ke API luar karena alasan privasi). Penilai otomatis di evaluasi (Bab 21) memakai alias `"lumbung-penilai"`. Model *gateway* Lumbung (Bab 18) memetakan alias ini ke model vendor yang sedang dipakai. Dengan begitu buku ini tidak cepat usang saat nama model berganti.

## 11. Jebakan sintaks Typst

- `*kata*` di Typst berarti huruf **tebal**, bukan miring. Untuk miring selalu pakai `_kata_`.
- Tanda `@` di prosa dibaca sebagai rujukan. Tulis `Recall\@k`, `user\@example.com`.
- Tanda `#`, `$`, `<`, `>` di prosa juga bermakna khusus. Tulis `\#`, `\$`, atau masukkan ke dalam `` `kode` ``.
- Rujukan ke bab lain memakai `#bab(12)`, bukan `@bab-12`, supaya satu bab tetap bisa dikompilasi sendirian.
- Label teks pada `edge(...)` harus berupa content `[teks]`.

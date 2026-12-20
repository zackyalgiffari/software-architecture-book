#import "../template.typ": *
#import "../components.typ": *

#heading(level: 1, numbering: none)[Lampiran B: Templat ADR dan Daftar Periksa Review Arsitektur]
#set heading(numbering: none)

Lampiran ini berisi templat yang bisa Anda salin ke repo tim. Templat ADR mengikuti struktur yang diperkenalkan Michael Nygard dengan sedikit tambahan. Daftar periksa review menggabungkan daftar periksa dari setiap bab menjadi satu dokumen yang bisa dipakai saat meninjau desain baru.

== Templat ADR

Simpan setiap ADR sebagai satu berkas Markdown di folder `docs/adr/`, dengan nama berurutan seperti `0007-pakai-pgvector-untuk-tanya-lumbung.md`. ADR yang sudah diterima tidak diubah isinya. Jika keputusan berubah, tulis ADR baru dan ubah status ADR lama menjadi "Digantikan oleh ADR-00xx".

```text
# ADR-0007: <keputusan dalam satu kalimat pendek>

Status: Diusulkan | Diterima | Ditolak | Digantikan oleh ADR-00xx
Tanggal: 2026-03-14
Pengambil keputusan: <nama atau tim>
Terkait: ADR-0003, RFC-0012

## Konteks
Masalah apa yang sedang dihadapi? Batasan apa yang berlaku
(waktu, biaya, kemampuan tim, aturan)? Karakteristik arsitektur
mana yang paling penting di sini?

## Pilihan yang dipertimbangkan
1. <pilihan A>: keuntungan, kerugian
2. <pilihan B>: keuntungan, kerugian
3. Tidak melakukan apa-apa: apa akibatnya?

## Keputusan
Pilihan yang diambil dan alasan utamanya, dalam satu atau dua paragraf.

## Konsekuensi
Apa yang menjadi lebih mudah? Apa yang menjadi lebih sulit?
Pekerjaan tambahan apa yang muncul karena keputusan ini?

## Syarat peninjauan ulang
Kondisi terukur yang membuat keputusan ini perlu dibahas lagi,
misalnya "jumlah potongan dokumen > 10 juta" atau
"latensi p95 pencarian > 150 ms selama 7 hari".
```

Bagian "Syarat peninjauan ulang" bukan bagian dari templat asli Nygard, tetapi sangat berguna. Tanpa syarat ini, keputusan cenderung bertahan jauh setelah alasannya hilang, karena tidak ada yang merasa berwenang membukanya kembali.

== Daftar periksa review arsitektur

Daftar ini tidak perlu dijawab seluruhnya untuk setiap perubahan. Pilih bagian yang relevan. Untuk desain baru yang besar, jawab semua pertanyaan secara tertulis sebelum rapat review, supaya rapat dipakai untuk membahas jawaban yang meragukan, bukan untuk membaca dokumen bersama-sama.

=== Masalah dan batasan
#daftar-periksa(
  [Masalah bisnis apa yang diselesaikan, dan bagaimana kita tahu masalah itu sudah selesai?],
  [Tiga sampai lima karakteristik arsitektur mana yang paling penting, dan berapa target terukurnya?],
  [Apa batasan yang tidak bisa diubah: tenggat, anggaran, aturan, kemampuan tim?],
  [Pilihan apa yang sudah dipertimbangkan dan ditolak, beserta alasannya?],
)

=== Struktur dan kepemilikan
#daftar-periksa(
  [Tim mana yang memiliki setiap komponen baru? Apakah jumlah komponen masuk akal untuk jumlah tim?],
  [Data apa yang dimiliki setiap komponen? Apakah ada komponen yang membaca atau menulis data milik komponen lain?],
  [Apakah batas modul atau _service_ dijaga dengan pengecekan otomatis?],
  [Apakah ada dependensi baru ke sistem atau vendor luar? Apa rencana jika vendor itu berubah harga atau berhenti?],
)

=== Komunikasi dan data
#daftar-periksa(
  [Panggilan mana yang sinkron dan mana yang asinkron? Mengapa?],
  [Apa yang terjadi jika setiap dependensi lambat 10 kali lipat atau mati selama 10 menit?],
  [Apakah setiap operasi yang bisa diulang bersifat idempoten?],
  [Di mana konsistensi akhir (_eventual consistency_) terjadi, dan apakah pengguna akan melihatnya?],
  [Bagaimana skema data dan kontrak API berubah tanpa merusak klien lama?],
)

=== Keandalan dan skala
#daftar-periksa(
  [Berapa beban puncak yang diharapkan, dan dari mana angka itu berasal?],
  [Apakah setiap panggilan keluar punya _timeout_, dan apakah _retry_ memakai _backoff_ dengan _jitter_?],
  [Apa yang dimatikan lebih dulu saat sistem kelebihan beban?],
  [Apakah ada uji beban atau perhitungan kapasitas untuk acara puncak?],
)

=== Keamanan dan privasi
#daftar-periksa(
  [Di mana batas kepercayaan, dan apa yang diperiksa di setiap batas?],
  [Data pribadi apa yang disimpan atau dikirim ke pihak ketiga? Apakah semuanya memang dibutuhkan?],
  [Bagaimana rahasia disimpan dan dirotasi?],
  [Komponen mana yang memegang hak akses paling besar, dan apakah hak itu bisa dipersempit?],
)

=== Operasional
#daftar-periksa(
  [SLI dan SLO apa yang akan dipantau? Siapa yang menerima alert?],
  [Bisakah satu permintaan dilacak dari ujung ke ujung lewat _trace_?],
  [Bagaimana fitur ini dirilis bertahap dan dibatalkan jika bermasalah?],
  [Apakah migrasi basis data bisa berjalan tanpa menghentikan layanan?],
)

=== Khusus fitur AI
#daftar-periksa(
  [Apakah ada himpunan evaluasi yang mewakili pertanyaan nyata, dan berapa skor minimum untuk rilis?],
  [Apakah semua panggilan model lewat satu _gateway_ atau antarmuka, sehingga model bisa diganti di satu tempat?],
  [Data apa yang masuk ke _prompt_, dan apakah ada data pribadi yang tidak perlu?],
  [Apa yang bisa dilakukan model atau _agent_ tanpa persetujuan manusia? Apakah daftar itu sesempit mungkin?],
  [Bagaimana keluaran model divalidasi sebelum dipakai atau ditampilkan?],
  [Berapa perkiraan biaya per permintaan dan per bulan, dan apa batas biaya hariannya?],
  [Apa yang dilihat pengguna saat penyedia model lambat atau tidak tersedia?],
)

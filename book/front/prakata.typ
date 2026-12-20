#import "../template.typ": *
#import "../components.typ": *

#heading(level: 1, numbering: none)[Prakata]
#set heading(numbering: none)

Buku ini lahir dari pertanyaan yang sering muncul saat seorang engineer mulai dipercaya mengambil keputusan yang lebih besar: bagaimana saya tahu keputusan ini benar? Jawaban jujurnya, Anda jarang bisa tahu dengan pasti. Yang bisa Anda lakukan adalah memahami pilihan yang tersedia, menyebut harga dari setiap pilihan, dan mencatat alasan Anda supaya keputusan itu bisa dinilai ulang nanti. Buku ini mengajarkan cara melakukan ketiganya.

Ada alasan kedua. Dalam dua tahun terakhir, banyak engineer aplikasi tiba-tiba ikut membangun fitur berbasis model bahasa besar (LLM). Sebagian besar keputusan di fitur seperti itu tetap keputusan arsitektur biasa: di mana data disimpan, bagaimana komponen berkomunikasi, apa yang terjadi saat sebuah komponen lambat. Sebagian lagi benar-benar baru: komponen yang jawabannya tidak selalu sama, biaya yang dihitung per token, dan kualitas yang harus diukur dengan cara berbeda. Bagian V buku ini membahas keputusan-keputusan baru tersebut, dan bab-bab sebelumnya menyisipkan kaitannya lewat kotak AI Corner.

== Untuk siapa buku ini

Buku ini ditulis untuk developer dengan pengalaman satu sampai empat tahun yang sudah bisa membuat aplikasi web, menulis Python, dan memakai basis data relasional. Anda mungkin sedang bersiap menjadi _tech lead_, sedang diminta merancang sistem baru, atau sedang membangun fitur AI dan ingin tahu cara menaruhnya di dalam sistem yang sudah ada.

Buku ini tidak mengajarkan dasar pemrograman, HTTP, atau SQL. Buku ini juga bukan panduan satu _framework_ atau satu penyedia layanan awan. Nama produk muncul sebagai contoh, tetapi yang dibahas adalah alasan di balik pilihan, karena alasan lebih awet daripada produk.

== Cara membaca

Bab-bab disusun dari fondasi ke atas, dan sebagian besar bab bertumpu pada bab sebelumnya. Membaca berurutan adalah cara paling aman. Jika waktu Anda terbatas, berikut beberapa jalur yang masuk akal:

- Jika Anda engineer _backend_ yang ingin naik ke peran arsitek, baca Bagian I sampai IV, lalu Bab 18 dan Bab 25.
- Jika Anda sedang membangun fitur AI dan butuh hasil cepat, baca #bab(1), #bab(2), dan #bab(5), lalu langsung ke Bagian V. Kembali ke Bagian III saat Anda mulai menghadapi masalah sistem terdistribusi.
- Jika Anda sedang menyiapkan wawancara _system design_, Bagian III dan #bab(13) paling relevan.

Setiap bab diakhiri daftar periksa dan latihan. Daftar periksa bisa Anda pakai langsung saat meninjau desain di tempat kerja. Latihan sebaiknya dikerjakan dengan sistem yang sedang Anda tangani, bukan sistem khayalan.

== Studi kasus Lumbung

Hampir semua contoh di buku ini memakai satu perusahaan fiktif bernama Lumbung, sebuah _marketplace_ bahan pangan yang menghubungkan petani dan pemasok dengan rumah tangga, warung, dan restoran kecil. Lumbung berdiri pada 2021 dengan empat engineer dan satu aplikasi, lalu tumbuh menjadi puluhan engineer, beberapa _service_, dan sejumlah fitur AI. Mengikuti satu perusahaan dari bab ke bab membuat Anda bisa melihat bagaimana keputusan di satu tahap menjadi masalah, atau justru menyelamatkan, di tahap berikutnya.

Lumbung, orang-orangnya, dan semua insidennya adalah rekaan. Angka-angkanya dibuat masuk akal untuk perusahaan seukuran itu, tetapi bukan data perusahaan mana pun.

== Konvensi

Istilah asing yang belum diserap ke bahasa Indonesia dicetak miring, misalnya _cache_ dan _service_. Nama produk, singkatan, dan nama pola arsitektur seperti Circuit Breaker dan Saga tidak dimiringkan. Angka desimal memakai koma (99,9%), sesuai kaidah bahasa Indonesia.

Contoh kode ditulis dalam Python 3.12 dengan _type hints_. Kode di buku ini menunjukkan ide, bukan aplikasi lengkap yang siap dirilis; bagian yang tidak relevan dipotong dengan `...`. Grafik yang angkanya contoh diberi tanda _Angka ilustratif_.

Beberapa jenis kotak muncul berulang:

#ai-corner(judul: [Kaitan dengan sistem AI])[Menghubungkan topik bab dengan aplikasi berbasis LLM.]
#tradeoff(judul: [Untung dan rugi])[Menyebut apa yang Anda dapat dan apa yang Anda bayar dari sebuah pilihan.]
#insiden(judul: [Kejadian di produksi])[Cerita kegagalan di Lumbung beserta penyebab dan perbaikannya.]
#catatan[Pengecualian, peringatan, atau detail yang mudah terlewat.]

Contoh nama model di Bagian V memakai alias internal Lumbung, seperti `lumbung-besar` dan `lumbung-kecil`, bukan nama produk vendor. Nama model berganti setiap beberapa bulan, sedangkan keputusan arsitektur di sekitarnya tetap sama. Dengan alias, contoh di buku ini tidak cepat usang.

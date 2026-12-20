#import "../template.typ": *
#import "../components.typ": *
#import "../diagrams.typ": *

= Mendokumentasikan Arsitektur <bab-04>

Awal 2024, seorang engineer di tim Katalog mengusulkan OpenSearch, mesin pencari khusus, untuk pencarian produk. Pencarian teks PostgreSQL mulai kewalahan. Pembeli yang mengetik "bras" tidak menemukan beras, dan filter kategori serta harga makin lambat. Ia menghabiskan tiga minggu membuat _proof of concept_, lalu membawanya ke review desain.

Di tengah presentasi, Rina, _tech lead_ tim Pesanan, mengangkat tangan. "Kita pernah menolak ini pada 2022," katanya. "Ada alasannya, tetapi saya lupa." Tidak ada yang ingat. Engineer yang memimpin evaluasi 2022 sudah keluar dari Lumbung. Alasannya tersebar di utas Slack sepanjang 140 pesan dan satu rapat tanpa catatan.

Tim butuh dua minggu untuk menyusun ulang alasan itu. Hasilnya hanya dua poin. Pada 2022 Lumbung baru punya sekitar 40.000 produk, sehingga pencarian PostgreSQL masih cukup. Saat itu juga belum ada orang yang bisa mengurus klaster pencarian jika rusak tengah malam. Pada 2024 kedua alasan itu sudah tidak berlaku. Produk sudah 600.000, dan tim Platform sudah ada. Usulan OpenSearch akhirnya diterima.

Keputusan akhirnya benar. Yang mahal adalah jalan menuju ke sana. Dua minggu habis untuk menyusun ulang pengetahuan yang muat di satu halaman. Halaman itu cukup berisi keputusan 2022, alasannya, dan kondisi yang membuat keputusan itu perlu dibuka lagi.

Bab ini membahas cara menulis halaman seperti itu, juga dokumentasi arsitektur lain yang benar-benar dibaca. Setelah membaca bab ini, Anda akan bisa menggambar sistem dengan model C4, menulis _Architecture Decision Record_ (ADR), memilih bagian arc42 yang perlu, dan menyimpan semuanya di repo bersama kode.

== Dokumentasi untuk siapa

Dokumentasi arsitektur biasanya gagal karena salah satu dari dua alasan yang berlawanan. Ada tim yang tidak menulis apa pun, seperti Lumbung pada 2022. Ada juga tim yang menulis terlalu banyak. Wiki mereka berisi ratusan halaman, tetapi tidak ada yang tahu halaman mana yang masih benar.

Obat untuk keduanya sama: mulai dari pembaca. Setiap dokumen ditulis untuk orang tertentu yang punya pertanyaan tertentu. Jika Anda tidak bisa menyebut pembacanya, dokumen itu mungkin tidak perlu ditulis. @tbl-04-pembaca memetakan pembaca dokumentasi arsitektur di Lumbung.

#figure(
  table(
    columns: (1fr, 1.9fr, 1.3fr),
    [Pembaca], [Pertanyaannya], [Dokumen yang menjawab],
    [Engineer baru], [Sistem ini terdiri dari apa, dan saya bekerja di bagian mana?], [Diagram konteks dan kontainer],
    [Tim lain], [Siapa pemilik data ini, dan bagaimana cara memintanya?], [Diagram kontainer, kontrak API],
    [Engineer _on-call_], [Bagian ini rusak. Apa saja yang ikut terdampak?], [Diagram kontainer, _runbook_ (langkah penanganan gangguan)],
    [Auditor dan tim legal], [Data pribadi pembeli mengalir ke mana saja?], [Diagram konteks, catatan aliran data],
    [Engineer dua tahun lagi], [Mengapa sistem dibuat seperti ini?], [ADR],
  ),
  caption: [Pembaca dokumentasi arsitektur dan pertanyaan yang mereka bawa.],
) <tbl-04-pembaca>

Baris terakhir paling sering terlupa. Pembaca itu bisa jadi Anda sendiri. Dua tahun dari sekarang, Anda masih ingat _apa_ yang diputuskan. Anda tidak akan ingat pilihan lain yang ditolak dan alasannya.

=== Dokumen yang dibaca dan dokumen yang membusuk

Dokumentasi membusuk saat isinya tidak lagi sama dengan sistem. Pembusukan ini terjadi diam-diam. Tidak ada tes yang gagal saat diagram di wiki berbeda dengan kode.

Ada tiga tanda dokumen yang akan cepat membusuk. Pertama, isinya mengulang hal yang sudah terlihat di kode, misalnya daftar kelas dan nama fungsi. Kode berubah setiap hari, sehingga dokumen ikut tertinggal setiap hari. Kedua, dokumen disimpan jauh dari kode. Orang yang mengubah kode tidak pernah melihatnya. Ketiga, dokumen tidak punya pemilik.

Dokumen yang awet biasanya berisi hal yang jarang berubah tetapi mahal untuk ditemukan ulang. Contohnya batas sistem, pemilik setiap bagian, kontrak antarbagian, dan alasan di balik keputusan besar. Hal-hal ini juga yang paling sulit dibaca dari kode. Kode Katalog pada 2023 menunjukkan bahwa pencarian memakai PostgreSQL. Kode itu tidak menunjukkan bahwa salah satu alasannya adalah belum ada orang yang bisa mengurus klaster pencarian.

Ada cara murah untuk menguji dokumentasi. Minta engineer baru mengerjakan tugas pertamanya dengan bantuan dokumen saja. Setiap pertanyaan yang ia ajukan di Slack menunjukkan satu celah. Lumbung mencatat pertanyaan itu selama dua minggu pertama setiap engineer baru, lalu menambal dokumen yang kurang. Pertanyaan yang muncul dua kali berarti dokumennya wajib diperbaiki.

=== Docs-as-code

Cara paling efektif untuk mencegah pembusukan adalah menyimpan dokumentasi di repo yang sama dengan kode. Pendekatan ini disebut _docs-as-code_. Dokumen ditulis dalam Markdown, diubah lewat _pull request_, dan di-_review_ seperti kode. Perubahan kode dan perubahan dokumennya bisa masuk dalam satu _pull request_.

Setiap repo _service_ di Lumbung punya folder `docs/` seperti di bawah ini. Keputusan yang menyentuh lebih dari satu tim disimpan di repo khusus bernama `lumbung-arsitektur`, dengan susunan yang sama.

```text
katalog/
├── README.md
├── docs/
│   ├── adr/
│   │   ├── 0001-catat-keputusan-arsitektur-dengan-adr.md
│   │   ├── 0002-pencarian-memakai-postgresql.md
│   │   └── 0005-pencarian-produk-memakai-opensearch.md
│   ├── arsitektur/
│   │   └── workspace.dsl
│   └── runbook/
│       └── indeks-ulang-opensearch.md
├── src/katalog/
└── pyproject.toml
```

Pintu masuknya adalah `README.md` di akar repo. Isinya pendek: apa yang dikerjakan _service_ ini, tim pemiliknya, cara menjalankannya di laptop, dan tautan ke diagram, ADR, _runbook_, serta dasbor pemantauan. Engineer baru yang membuka repo cukup membaca satu halaman itu untuk tahu ke mana harus melangkah. Nama tim pemilik di README juga menjawab pertanyaan yang paling sering muncul saat insiden: siapa yang harus dihubungi.

== Model C4: peta dengan empat tingkat zoom

Diagram arsitektur yang paling umum adalah kotak dan panah di papan tulis. Masalahnya, setiap orang menggambar dengan aturan sendiri. Satu kotak bisa berarti _service_, modul, server, atau tim. Satu panah bisa berarti "memanggil", "mengirim data ke", atau "bergantung pada". Diagram seperti itu hanya dimengerti oleh orang yang ada di ruangan saat diagram dibuat.

Simon Brown membuat model C4 untuk masalah ini.#footnote[Simon Brown, model C4, c4model.com.] Idenya mirip peta digital. Saat melihat seluruh pulau, Anda tidak butuh nama jalan. Saat mencari alamat, Anda tidak butuh garis pantai. C4 memberi empat tingkat _zoom_, dan setiap tingkat ditujukan untuk pembaca yang berbeda (@gbr-04-zoom). Namanya berasal dari keempat tingkat itu: _Context_, _Container_, _Component_, dan _Code_.

#gambar(
  arsitektur(
    spacing: (7mm, 7mm),
    svc((0, 0), [1. Konteks sistem], ket: [untuk semua orang, \ termasuk nonteknis], name: <z1>),
    svc((1, 0), [2. Kontainer], ket: [untuk engineer \ dan tim operasi], name: <z2>),
    svc((2, 0), [3. Komponen], ket: [untuk tim pemilik \ kontainer], name: <z3>),
    svc((3, 0), [4. Kode], ket: [jarang digambar \ secara manual], name: <z4>),
    edge(<z1>, <z2>, "-|>"),
    edge(<z2>, <z3>, "-|>"),
    edge(<z3>, <z4>, "-|>"),
    kotak((0, 1), [Lumbung], ket: [pembeli, pemasok, \ mitra kurir], name: <c1>),
    kotak((1, 1), [Aplikasi inti], ket: [Katalog, Kafka, \ Pengiriman], name: <c2>),
    kotak((2, 1), [Modul Pesanan], ket: [Promo, Akun, \ Pemasok], name: <c3>),
    kotak((3, 1), [Kelas Pesanan], ket: [AturanPromo, \ HasilBayar], name: <c4>),
    edge(<z1>, <c1>, "..", stroke: 0.6pt + warna.abu),
    edge(<z2>, <c2>, "..", stroke: 0.6pt + warna.abu),
    edge(<z3>, <c3>, "..", stroke: 0.6pt + warna.abu),
    edge(<z4>, <c4>, "..", stroke: 0.6pt + warna.abu),
  ),
  [Empat tingkat zoom model C4. Baris atas adalah tingkatnya, baris bawah contoh isinya di Lumbung. Setiap tingkat memperbesar satu kotak dari tingkat sebelumnya.],
  label: <gbr-04-zoom>,
)

Tingkat pertama, konteks sistem, menggambar sistem Anda sebagai satu kotak. Di sekelilingnya ada orang yang memakainya dan sistem lain yang terhubung dengannya. Tidak ada detail teknologi. Diagram ini harus bisa dibaca oleh _product manager_, tim legal, dan engineer di hari pertamanya.

Tingkat kedua memecah kotak itu menjadi kontainer. Diagram ini paling sering dibuka oleh engineer dan tim operasi, karena menunjukkan bagian yang dirilis dan dipantau sendiri-sendiri.

#definisi([Kontainer dalam C4])[
  Bagian sistem yang berjalan atau menyimpan data secara terpisah, misalnya aplikasi web, aplikasi mobile, _service_ API, basis data, atau antrean pesan. Istilah ini tidak berhubungan dengan kontainer Docker.
]

Tingkat ketiga memecah satu kontainer menjadi komponen, yaitu modul di dalamnya. Untuk Aplikasi inti, komponennya adalah modul Pesanan, Pemasok, Akun, dan Promo. Diagram ini berguna bagi tim pemilik kontainer, terutama saat menjaga batas antarmodul (#bab(3)). Tingkat keempat adalah kelas dan fungsi. Tingkat ini jarang layak digambar dengan tangan, karena IDE bisa membuatnya langsung dari kode.

=== Konteks dan kontainer Lumbung

@gbr-04-konteks adalah diagram konteks Lumbung pada 2024. Ada tiga jenis pengguna dan tiga sistem luar. Perhatikan bahwa setiap panah punya label yang menjelaskan isi hubungannya.

#gambar(
  arsitektur(
    spacing: (22mm, 15mm),
    aktor((0, 0), [Pembeli], ket: [rumah tangga, warung, \ restoran kecil], name: <pb>),
    aktor((0, 1), [Pemasok], ket: [petani, koperasi, \ distributor kecil], name: <ps>),
    aktor((0, 2), [Petugas dukungan], ket: [tim Dukungan \ Pelanggan], name: <pd>),
    svc((1, 1), [Lumbung], ket: [marketplace \ bahan pangan], name: <l>),
    ext((2, 0), [Penyedia pembayaran], ket: [kartu, transfer, \ dompet digital], name: <pp>),
    ext((2, 1), [Mitra kurir], ket: [penjemputan dan \ pengantaran], name: <mk>),
    ext((2, 2), [Penyedia SMS \ dan email], name: <sms>),
    edge(<pb>, <l>, "-|>", [memesan dan \ membayar], label-side: right, label-pos: 0.35),
    edge(<ps>, <l>, "-|>", [mengelola \ produk dan stok], label-side: left, label-pos: 0.5),
    edge(<pd>, <l>, "-|>", [menangani \ keluhan], label-side: right, label-pos: 0.35),
    edge(<l>, <pp>, "-|>", [menagih \ pembayaran], label-side: left, label-pos: 0.65),
    edge(<l>, <mk>, "-|>", [memesan \ kurir], label-side: left, label-pos: 0.6),
    edge(<l>, <sms>, "-|>", [mengirim \ notifikasi], label-side: left, label-pos: 0.65),
  ),
  [Diagram konteks Lumbung pada 2024. Lumbung digambar sebagai satu kotak. Yang terlihat hanya siapa yang memakainya dan sistem luar apa yang dipanggilnya.],
  label: <gbr-04-konteks>,
)

@gbr-04-kontainer memperbesar kotak Lumbung. Di dalamnya ada dua aplikasi untuk pengguna, Aplikasi inti yang masih berbentuk _modular monolith_, empat _service_ yang dipisah pada 2024, dan Kafka sebagai jalur _event_.

#figure(
  muat(
    arsitektur(
      spacing: (10mm, 10mm),
      aktor((0, 0), [Pembeli], name: <pb>),
      aktor((1, 0), [Petugas dukungan], name: <pd>),
      aktor((2, 0), [Pemasok], name: <ps>),
      svc((0, 1), [Aplikasi pembeli], ket: [web dan mobile], name: <ap>),
      svc((2, 1), [Portal pemasok], ket: [web], name: <pt>),
      svc((0, 2), [Katalog & Pencarian], ket: [FastAPI, PostgreSQL, Redis], name: <kt>),
      svc((1, 2), [Aplikasi inti], ket: [_modular monolith_, FastAPI \ Pesanan, Pemasok, Akun, Promo], name: <inti>),
      svc((2, 2), [Pembayaran], ket: [FastAPI, PostgreSQL], name: <byr>),
      store((0, 3), [OpenSearch], ket: [indeks produk], name: <os>),
      antrean((1, 3), [Kafka], ket: [_event_ bisnis], name: <kf>),
      svc((0, 4), [Pengiriman], ket: [FastAPI, PostgreSQL], name: <krm>),
      svc((1, 4), [Notifikasi], ket: [FastAPI, PostgreSQL], name: <ntf>),
      zona((<ap>, <pt>, <kt>, <krm>, <ntf>, <byr>), [Lumbung], warna-garis: rgb("#2f6db3")),
      ext((0, 5), [Mitra kurir], name: <mk>),
      ext((1, 5), [Penyedia SMS dan email], name: <sms>),
      ext((2, 5), [Penyedia pembayaran], name: <pp>),
      edge(<pb>, <ap>, "-|>", [memakai], label-side: left, label-pos: 0.3),
      edge(<ps>, <pt>, "-|>", [memakai], label-side: right, label-pos: 0.3),
      edge(<pd>, <inti>, "-|>", [dasbor dukungan], label-side: left, label-pos: 0.55),
      edge(<ap>, <kt>, "-|>", [mencari \ produk], label-side: left),
      edge(<ap>, <inti>, "-|>", [memesan], label-side: left, label-pos: 0.6),
      edge(<pt>, <inti>, "-|>", [stok, pesanan], label-side: right),
      edge(<inti>, <byr>, "-|>", [menagih], label-side: left),
      edge(<kt>, <os>, "-|>", [mengindeks], label-side: right),
      edge(<inti>, <kf>, "-|>", [_event_ pesanan], label-side: left),
      edge(<byr>, <kf>, "-|>", [_event_ bayar], label-side: left),
      edge(<krm>, <kf>, "-|>", [membaca _event_], label-side: left),
      edge(<ntf>, <kf>, "-|>", [membaca _event_], label-side: right),
      edge(<krm>, <mk>, "-|>", [memesan kurir], label-side: right, label-pos: 0.75),
      edge(<ntf>, <sms>, "-|>", [mengirim pesan], label-side: right, label-pos: 0.75),
      edge(<byr>, <pp>, "-|>", [menagih], label-side: left),
    )
  ),
  caption: [Diagram kontainer Lumbung pada 2024. Semua panah sinkron memakai HTTPS dengan JSON. Basis data PostgreSQL setiap _service_ ditulis di keterangan kotak supaya diagram tetap terbaca.],
  kind: image,
  placement: auto,
) <gbr-04-kontainer>

Brown sengaja tidak menetapkan bentuk atau warna. Yang ia minta adalah diagram yang bisa dibaca tanpa penjelasan lisan. Lumbung menurunkannya menjadi empat aturan. Setiap kotak punya nama, jenis, dan teknologi. Setiap panah punya satu arah dan label kata kerja, misalnya "menagih", bukan "terhubung". Setiap diagram punya judul, tanggal, dan keterangan warna. Satu diagram hanya berisi satu tingkat _zoom_.

Aturan terakhir paling sering dilanggar. Diagram yang mencampur _service_ dengan nama kelas terlihat lengkap, tetapi tidak menjawab pertanyaan siapa pun. Pembaca nonteknis tersesat di detail, sedangkan engineer tidak menemukan gambaran besarnya.

=== Kesalahan yang sering muncul

Beberapa kesalahan muncul berulang kali saat tim mulai memakai C4. Kesalahan pertama adalah panah tanpa label. Panah dari Aplikasi inti ke Kafka bisa berarti menerbitkan _event_ atau membaca _event_. Keduanya punya akibat yang sangat berbeda saat Kafka bermasalah.

Kesalahan kedua adalah panah dua arah. Panah seperti ini biasanya menyembunyikan dua hubungan yang berbeda, misalnya "memesan kurir" dan "mengirim status pengiriman lewat _webhook_". Gambar keduanya sebagai dua panah dengan label masing-masing.

Kesalahan ketiga adalah lupa menggambar sistem luar. Di diagram kontainer, penyedia pembayaran dan mitra kurir sering hilang karena "bukan milik kita". Padahal banyak insiden yang sulit justru terjadi di batas itu, seperti sertifikat penyedia pembayaran yang kedaluwarsa di #bab(2). Kesalahan keempat adalah diagram tanpa tanggal. Pembaca tidak bisa menilai apakah gambar itu masih berlaku.

C4 juga punya diagram pelengkap. Diagram dinamis menunjukkan urutan panggilan untuk satu alur, misalnya checkout. Diagram _deployment_ memetakan kontainer ke infrastruktur, misalnya klaster Kubernetes dan basis data terkelola. Gambar keduanya hanya jika ada pertanyaan yang tidak terjawab oleh diagram konteks dan kontainer.

== ADR: mencatat alasan, bukan hanya hasil

Diagram C4 menjawab pertanyaan _apa_. Pertanyaan _mengapa_ butuh dokumen lain. Michael Nygard mengusulkan _Architecture Decision Record_ (ADR) pada 2011, yaitu dokumen pendek yang mencatat satu keputusan penting.#footnote[Michael Nygard, "Documenting Architecture Decisions", 2011.]

Nygard memberi ADR lima bagian. Judul berupa kalimat pendek tentang keputusannya. Status menunjukkan posisi keputusan saat ini. Konteks menjelaskan situasi, batasan, dan karakteristik arsitektur (#bab(2)) yang sedang dikejar. Keputusan ditulis dengan kalimat aktif, misalnya "Pencarian produk pindah ke OpenSearch". Konsekuensi mencatat semua akibatnya, termasuk yang buruk.

Lumbung menambah dua bagian, seperti templat di Lampiran B. Bagian pertama adalah pilihan yang dipertimbangkan. Tanpa bagian ini, pembaca tidak tahu apakah pilihan lain pernah dipikirkan. Bagian kedua adalah syarat peninjauan ulang, yaitu kondisi terukur yang membuat keputusan perlu dibuka lagi. Seandainya ADR seperti ini ada pada 2022, cerita di awal bab cukup selesai dalam satu rapat.

=== Menulis konteks yang jujur

Bagian konteks paling menentukan nilai sebuah ADR. Konteks yang buruk hanya membela keputusan, misalnya "OpenSearch dipilih karena merupakan mesin pencari terbaik". Kalimat itu tidak bisa diperiksa ulang. Dua tahun lagi, pembaca tidak tahu apakah kondisinya masih sama.

Konteks yang baik mencatat keadaan yang memaksa keputusan, termasuk keadaan nonteknis: jumlah produk saat itu, jumlah dan keahlian orang di tim, serta tenggat yang sedang dikejar. Keputusan 2022 untuk tetap memakai PostgreSQL masuk akal justru karena alasan nonteknis: belum ada orang yang bisa mengurus klaster baru. Tulis alasan seperti ini apa adanya. Alasan inilah yang paling cepat berubah, dan perubahannya yang menjadi syarat peninjauan ulang.

=== Status dan aturan tidak mengedit

Status ADR di Lumbung ada empat: Diusulkan, Diterima, Ditolak, dan Digantikan oleh ADR lain. ADR yang sudah diterima tidak diedit isinya. Jika keputusan berubah, tim menulis ADR baru, lalu mengubah status ADR lama menjadi "Digantikan oleh ADR-0005". Hanya baris status yang boleh berubah.

Aturan ini mirip buku besar akuntansi. Kesalahan tidak dihapus, tetapi dikoreksi dengan baris baru. Hasilnya, riwayat keputusan bisa dibaca seperti cerita. Pembaca melihat keputusan 2022, alasannya, keputusan 2024 yang menggantikannya, dan apa yang berubah di antara keduanya.

Kotak ADR-0005 berisi ADR pengganti dari cerita di awal bab. Di kotak ini, pilihan yang ditolak dan syarat peninjauan ulang digabung ke Keputusan dan Konsekuensi. Kepala berkas aslinya juga berisi tanggal, nama pengambil keputusan, dan tautan ke RFC, dokumen usulan yang dibahas di akhir bab ini.

#place(auto, float: true, clearance: 1.4em)[
  #set align(start)
  #adr(
    nomor: "0005",
    judul: "Pencarian produk memakai OpenSearch",
    status: "Diterima",
    konteks: [Sejak 2022 pencarian memakai _full-text search_ PostgreSQL (ADR-0002). Jumlah produk naik dari sekitar 40.000 menjadi 600.000. Pembeli butuh filter kategori, harga, dan kota pemasok, serta toleransi salah ketik. Saat Panen Raya 2023, pencarian dengan filter mencapai p95 1,9 detik (lihat #bab(2) tentang persentil). Tim Platform kini bisa mengoperasikan klaster baru.],
    keputusan: [Pencarian produk pindah ke OpenSearch. PostgreSQL tetap menjadi sumber kebenaran data produk, dan perubahannya dialirkan ke OpenSearch lewat CDC (_change data capture_, #bab(12)). Klaster dioperasikan tim Platform. Isi indeks dan relevansi hasil dimiliki tim Katalog. Pilihan yang ditolak: ekstensi `pg_trgm` di PostgreSQL (membantu salah ketik, tetapi filter tetap lambat dalam uji beban) dan tidak berubah sama sekali.],
    konsekuensi: [Dalam uji beban, pencarian dengan filter turun ke p95 120 ms. Ada satu sistem baru yang harus dipantau, dicadangkan, dan diperbarui. Hasil pencarian tertinggal beberapa detik dari PostgreSQL. Indeks harus dibangun ulang setiap kali struktur dokumen berubah. Ditinjau ulang jika biaya klaster melebihi 8% biaya infrastruktur bulanan, atau jeda sinkronisasi p95 melebihi 30 detik selama 7 hari.],
  )
]

ADR-0002 sendiri ditulis belakangan, dari hasil dua minggu penyusunan ulang tadi. Setelah ADR-0005 diterima, isinya tidak berubah sedikit pun. Yang berubah hanya baris statusnya, dari "Diterima" menjadi "Digantikan oleh ADR-0005". Pembaca yang membuka ADR lama langsung diarahkan ke keputusan yang berlaku.

=== Kapan menulis ADR

Tidak setiap keputusan butuh ADR. Tulis ADR jika keputusan itu mahal dibatalkan, menyentuh lebih dari satu tim, atau memilih di antara beberapa pilihan yang sama-sama masuk akal. Tanda lain yang berguna: keputusan itu akan membuat engineer baru bertanya "kenapa begini?" saat membaca kode. Keputusan yang bisa dibatalkan dalam satu sore tidak perlu ADR.

Tulis ADR saat keputusan diambil, bukan sebulan kemudian. Pilihan yang ditolak dan alasannya cepat hilang dari ingatan. Panjangnya cukup satu sampai dua halaman. ADR yang lebih panjang biasanya sedang berusaha menjadi dokumen desain.

Simpan ADR sebagai berkas Markdown bernomor di `docs/adr/`. Perkakas seperti adr-tools karya Nat Pryce bisa membuat berkas baru dengan nomor berikutnya. Templat MADR, yang sudah memuat bagian pilihan yang dipertimbangkan, juga populer sebagai titik awal. Lumbung memeriksa folder ADR di CI (_continuous integration_) dengan skrip pendek pada @kode-04-adr. Skrip ini menolak nama berkas yang salah pola, nomor ganda, status yang tidak dikenal, dan rujukan ke ADR yang tidak ada.

#figure(
  ```python
  import re
  import sys
  from pathlib import Path

  POLA_NAMA = re.compile(r"^(\d{4})-[a-z0-9-]+\.md$")
  POLA_STATUS = re.compile(
      r"^Status: (Diusulkan|Diterima|Ditolak"
      r"|Digantikan oleh ADR-(\d{4}))$",
      re.MULTILINE,
  )


  def cek_folder(folder: Path) -> list[str]:
      masalah: list[str] = []
      nomor_ada: set[str] = set()
      rujukan: list[tuple[str, str]] = []
      for berkas in sorted(folder.glob("*.md")):
          cocok = POLA_NAMA.match(berkas.name)
          if cocok is None:
              masalah.append(f"{berkas.name}: nama tidak sesuai pola")
              continue
          nomor = cocok.group(1)
          if nomor in nomor_ada:
              masalah.append(f"{berkas.name}: nomor {nomor} ganda")
          nomor_ada.add(nomor)
          teks = berkas.read_text(encoding="utf-8")
          status = POLA_STATUS.search(teks)
          if status is None:
              masalah.append(f"{berkas.name}: baris Status tidak dikenal")
          elif status.group(2):
              rujukan.append((berkas.name, status.group(2)))
      for nama, pengganti in rujukan:
          if pengganti not in nomor_ada:
              masalah.append(f"{nama}: ADR-{pengganti} tidak ditemukan")
      return masalah


  if __name__ == "__main__":
      folder = Path(sys.argv[1] if len(sys.argv) > 1 else "docs/adr")
      hasil = cek_folder(folder)
      for baris in hasil:
          print(baris)
      sys.exit(1 if hasil else 0)
  ```,
  placement: auto,
  caption: [Pemeriksa folder ADR yang dijalankan di CI. Hanya memakai pustaka standar Python.],
) <kode-04-adr>

#ai-corner(judul: [Pilihan model dan versi _prompt_ juga keputusan arsitektur])[
  Pada 2025, Dimas, _AI engineer_ Lumbung, memilih model bahasa untuk Tanya Lumbung, asisten AI yang menjawab pertanyaan pembeli. Keputusan itu dicatat sebagai ADR, sama seperti memilih basis data. Bedanya ada di isi konteks dan syarat peninjauan ulangnya.

  ADR untuk model berisi hal yang tidak ada di ADR biasa. Yang pertama adalah alias model, yaitu nama internal seperti `lumbung-sedang`, beserta versi model vendor yang dipatok di belakangnya. Sisanya adalah versi _prompt_ (instruksi teks untuk model), skor pada himpunan evaluasi (#bab(21)), biaya per 1.000 percakapan, dan latensi token pertama. Tanpa angka-angka itu, keputusan tidak bisa dibandingkan saat vendor merilis model baru.

  Keputusan seperti ini juga cepat basi. Vendor merilis versi baru setiap beberapa bulan dan menghentikan versi lama. Karena itu syarat peninjauan ulangnya harus konkret. Contohnya skor evaluasi turun lebih dari 3 poin, vendor mengumumkan tanggal penghentian versi, atau biaya per percakapan naik lebih dari 20%. Memperbaiki kalimat _prompt_ tidak butuh ADR, cukup dicatat di riwayat versi _prompt_ bersama skor evaluasinya. Memindahkan alias ke model lain butuh ADR.
]

== arc42: templat untuk dokumen yang lengkap

C4 dan ADR menjawab sebagian besar kebutuhan tim produk. Ada kalanya organisasi butuh satu dokumen yang lengkap. Contohnya saat sistem diserahkan ke tim lain, saat diaudit mitra, atau saat aturan industri mewajibkannya.

Untuk kebutuhan itu ada arc42, templat dokumentasi arsitektur dari Gernot Starke dan Peter Hruschka.#footnote[Gernot Starke dan Peter Hruschka, templat arc42, arc42.org.] Templat ini gratis dan terdiri atas 12 bagian (@tbl-04-arc42). Kekuatannya adalah urutan pertanyaan yang sudah teruji. Anda tidak perlu menebak apa saja yang harus ditulis.

Jangan mengisi kedua belas bagian sekaligus. Mulai dari bagian 1, 3, 4, 9, dan 11. Bagian lain diisi saat ada pertanyaan nyata yang membutuhkannya. arc42 juga tidak bersaing dengan C4 dan ADR. Diagram C4 masuk ke bagian 3 dan 5, sedangkan ADR menjadi isi bagian 9.

Lumbung hanya memakai arc42 untuk _service_ Pembayaran. Penyedia pembayaran mensyaratkan dokumentasi arsitektur yang lengkap saat audit tahunan, dan arc42 memberi susunan yang mudah diperiksa auditor. Untuk _service_ lain, diagram C4 dan folder ADR sudah cukup.

#figure(
  table(
    columns: (0.25fr, 1.3fr, 2fr),
    [No.], [Bagian], [Isinya],
    [1], [Pengantar dan tujuan \ _Introduction and Goals_], [Fungsi utama, tiga sampai lima tujuan kualitas, dan pemangku kepentingan.],
    [2], [Batasan \ _Constraints_], [Hal yang tidak bisa ditawar: regulasi, teknologi wajib, anggaran.],
    [3], [Konteks dan cakupan \ _Context and Scope_], [Batas sistem dan mitra luar. Tempat diagram konteks C4.],
    [4], [Strategi solusi \ _Solution Strategy_], [Ringkasan keputusan dasar: gaya arsitektur dan teknologi utama.],
    [5], [Tampilan blok bangunan \ _Building Block View_], [Struktur statis. Tempat diagram kontainer dan komponen C4.],
    [6], [Tampilan _runtime_ \ _Runtime View_], [Alur penting saat sistem berjalan, misalnya checkout.],
    [7], [Tampilan _deployment_ \ _Deployment View_], [Infrastruktur dan pemetaan kontainer ke klaster atau server.],
    [8], [Konsep lintas bidang \ _Cross-cutting Concepts_], [Aturan yang berlaku di banyak tempat: log, autentikasi, penanganan _error_.],
    [9], [Keputusan arsitektur \ _Architecture Decisions_], [Daftar ADR dan tautannya.],
    [10], [Kebutuhan kualitas \ _Quality Requirements_], [Skenario kualitas yang terukur (#bab(2)).],
    [11], [Risiko dan utang teknis \ _Risks and Technical Debts_], [Masalah yang sudah diketahui dan rencana menanganinya.],
    [12], [Glosarium \ _Glossary_], [Istilah domain dan artinya.],
  ),
  caption: [Dua belas bagian arc42 dan isinya.],
) <tbl-04-arc42>


== Diagram sebagai kode

Diagram yang dibuat di aplikasi gambar disimpan sebagai berkas gambar. Setiap diagram digambar terpisah. Jika satu _service_ muncul di tiga diagram, ketiganya harus diperbarui satu per satu. Perubahan gambar juga sulit di-_review_, karena _pull request_ hanya menunjukkan bahwa berkas berubah.

Diagram sebagai kode membalik cara kerjanya. Anda menulis model sistem dalam teks, lalu perkakas menggambarnya. Structurizr DSL, bahasa kecil khusus (_domain-specific language_) buatan Simon Brown untuk C4, memisahkan model dari tampilannya. Elemen dan hubungan ditulis sekali di bagian `model`. Bagian `views` hanya memilih apa yang ditampilkan. @kode-04-dsl adalah potongan model Lumbung.

#figure(
  ```text
  workspace "Lumbung" {
      model {
          pembeli = person "Pembeli"
          kurir = softwareSystem "Mitra kurir"
          lumbung = softwareSystem "Lumbung" {
              inti = container "Aplikasi inti" {
                  description "Pesanan, Pemasok, Akun, Promo"
                  technology "Python, FastAPI"
              }
              kafka = container "Kafka" {
                  technology "Apache Kafka"
                  tags "Antrean"
              }
              kirim = container "Pengiriman" {
                  technology "Python, FastAPI"
              }
          }
          pembeli -> inti "Memesan bahan pangan" "HTTPS/JSON"
          inti -> kafka "Menerbitkan event pesanan"
          kirim -> kafka "Membaca event pesanan"
          kirim -> kurir "Memesan kurir" "HTTPS"
      }
      views {
          systemContext lumbung "Konteks" {
              include *
              autoLayout lr
          }
          container lumbung "Kontainer" {
              include *
              autoLayout lr
          }
      }
  }
  ```,
  caption: [Potongan model Lumbung dalam Structurizr DSL. Satu model menghasilkan diagram konteks dan diagram kontainer.],
) <kode-04-dsl>

Perhatikan bahwa model ini tidak pernah menulis hubungan antara Pembeli dan Lumbung. Hubungan itu hanya ditulis ke kontainer Aplikasi inti. Structurizr menyimpulkan hubungan di tingkat sistem secara otomatis, sehingga diagram konteks tetap menampilkan panah dari Pembeli ke Lumbung. Ganti satu baris di model, dan semua tampilan ikut berubah.

Alternatif yang lebih ringan adalah Mermaid. GitHub dan GitLab bisa menampilkan diagram Mermaid langsung dari blok kode di berkas Markdown. Namun Mermaid tidak punya model bersama, sehingga setiap diagram berdiri sendiri. Untuk diagram alur atau diagram urutan kecil di README, Mermaid sudah cukup.

#tradeoff(judul: [Papan tulis atau kode])[
  Diagram sebagai kode bisa di-_review_, punya riwayat, dan tidak saling bertentangan karena berasal dari satu model. Harganya juga ada. Tata letak otomatis sering kurang rapi untuk diagram besar. Orang nonteknis tidak bisa mengubahnya sendiri. Menulis DSL juga terlalu lambat untuk berpikir bersama di rapat. Lumbung memakai keduanya: papan tulis untuk berpikir, kode untuk diagram yang disimpan.
]

Diagram tetap bisa basi, di wiki maupun di repo, jika tidak ada yang memeriksanya. Lumbung belajar hal ini dari sebuah insiden.

#insiden(judul: [Diagram yang berhenti di 2023])[
  Suatu malam pada akhir 2024, label pengiriman berhenti dibuat. Engineer _on-call_ membuka diagram arsitektur di wiki. Diagram itu masih menunjukkan modul Pesanan memanggil mitra kurir secara langsung, seperti sebelum Pengiriman dipisah.

  Ia menghabiskan 40 menit memeriksa klien kurir di Aplikasi inti, termasuk kredensial dan log-nya. Kode itu sebenarnya sudah tidak dipakai. Masalah sebenarnya ada di _service_ Pengiriman, yang berhenti membaca _event_ dari Kafka. Diagram yang salah ternyata lebih buruk daripada tidak ada diagram, karena orang memercayainya.
]

Setelah insiden itu, diagram di wiki dihapus dan diganti tautan ke `workspace.dsl` di repo. CI juga membandingkan daftar _Deployment_ di Kubernetes dengan daftar kontainer di model. Jika ada _service_ baru yang belum tergambar, _pipeline_ gagal. Pengecekan ini adalah _fitness function_ untuk dokumentasi: tes otomatis yang menjaga satu sifat sistem, sama seperti anggaran latensi di #bab(2).

== Proses: RFC dan review yang ringan

ADR mencatat keputusan yang sudah diambil. Sebelum keputusan itu, biasanya ada diskusi. Untuk perubahan besar, Lumbung memakai RFC (_Request for Comments_). Nama ini dipinjam dari dokumen standar internet. Nama lain untuk dokumen serupa adalah _design doc_.

RFC di Lumbung panjangnya dua sampai enam halaman. Isinya latar belakang masalah, tujuan dan bukan-tujuan, usulan, alternatif yang dipertimbangkan, risiko dan rencana migrasi, serta pertanyaan terbuka. Bagian bukan-tujuan paling sering diremehkan, padahal sangat berguna. Satu kalimat seperti "RFC ini tidak membahas pencarian semantik" bisa mencegah satu jam perdebatan yang melebar.

RFC wajib jika perubahan menyentuh lebih dari satu tim, menambah teknologi baru ke platform, mengubah kontrak API atau _event_, atau diperkirakan makan lebih dari dua minggu kerja. Alurnya digambarkan di @gbr-04-proses.

#gambar(
  arsitektur(
    spacing: (12mm, 10mm),
    kotak((0, 0), [Draf RFC], ket: [_pull request_ di repo \ lumbung-arsitektur], name: <rfc>),
    svc((1, 0), [Review asinkron], ket: [5 hari kerja, \ semua boleh berkomentar], name: <rev>),
    keputusan((2, 0), [Masih ada \ keberatan?], name: <tanya>),
    svc((2, 1), [Forum arsitektur], ket: [mingguan, 45 menit], name: <forum>),
    svc((1, 1), [Tech lead pemilik \ memutuskan], ket: [setelah mendengar saran], name: <putus>),
    kotak((0, 1), [ADR ditulis], ket: [menautkan RFC], name: <adr>),
    edge(<rfc>, <rev>, "-|>"),
    edge(<rev>, <tanya>, "-|>"),
    edge(<tanya>, <forum>, "-|>", [ya], label-side: left),
    edge(<tanya>, <putus>, "-|>", [tidak], label-side: right),
    edge(<forum>, <putus>, "-|>"),
    edge(<putus>, <adr>, "-|>"),
  ),
  [Alur RFC di Lumbung. Forum mingguan hanya membahas RFC yang masih diperdebatkan. Keputusan tetap di tangan tim pemilik.],
  label: <gbr-04-proses>,
)

Ada dua hal yang membuat proses ini ringan. Pertama, sebagian besar RFC selesai tanpa rapat. Forum arsitektur hanya membahas keberatan yang tidak selesai di komentar. Kedua, tidak ada dewan arsitektur yang memberi persetujuan. Keputusan diambil oleh _tech lead_ tim pemilik setelah mendengar saran dari tim yang terdampak dan dari orang yang paling paham masalahnya.

Proses ini adalah versi Lumbung dari _advice process_ yang dijelaskan Andrew Harmel-Law.#footnote[Andrew Harmel-Law, "Scaling the Practice of Architecture, Conversationally", martinfowler.com, 2021.] Dalam versi aslinya, siapa pun boleh mengambil keputusan arsitektur, asalkan ia meminta saran dari pihak yang terdampak dan pihak yang ahli. Ia tidak wajib mengikuti saran itu, tetapi wajib mendengarnya dan mencatat alasannya. ADR adalah tempat alasan itu dicatat.

Saat me-_review_ RFC, Lumbung memakai daftar periksa di Lampiran B. Pertanyaan yang paling sering muncul sebenarnya sedikit. Karakteristik arsitektur apa yang paling penting di sini, dan bagaimana mengukurnya? Siapa yang akan dibangunkan jika bagian baru ini rusak tengah malam? Data apa yang berpindah tangan, dan siapa pemiliknya? Bagaimana cara mundur jika usulan ini ternyata salah? RFC yang bisa menjawab empat pertanyaan itu biasanya sudah siap diputuskan.

#ai-corner(judul: [Dokumentasi yang ditulis LLM dari kode])[
  LLM (model bahasa besar) pandai merangkum kode. Dalam satu menit, Anda bisa mendapat penjelasan setiap modul yang rapi. Hasil ini berguna untuk mulai memahami kode asing. Namun ada tiga risiko jika hasilnya langsung disimpan sebagai dokumentasi.

  Pertama, LLM hanya bisa membaca _apa_ yang ada di kode. Alasan keputusan tidak ada di kode, sehingga bagian "mengapa" akan diisi tebakan yang terdengar meyakinkan. Kedua, LLM bisa salah dengan nada yang sama yakinnya. Di Lumbung, satu draf menulis bahwa Pengiriman mencoba ulang tiga kali dengan _backoff_ eksponensial. Kode itu sudah dihapus enam bulan sebelumnya, dan yang tersisa hanya komentarnya. Ketiga, kode Anda dikirim ke penyedia model, sehingga aturan data di #bab(22) ikut berlaku.

  Aturan Lumbung sederhana. LLM boleh membuat draf, tetapi pemilik modul membaca dan menyetujuinya di _pull request_. Bagian konteks dan alasan di ADR selalu ditulis manusia. Pemakaian yang paling berguna justru kebalikannya: minta LLM membandingkan `workspace.dsl` dengan kode, lalu mendaftar bagian yang tidak cocok.
]

#daftar-periksa(
  [Apakah setiap dokumen arsitektur punya pembaca yang jelas dan satu pemilik?],
  [Apakah dokumentasi disimpan di repo dan diubah lewat _pull request_ bersama kodenya?],
  [Apakah diagram konteks dan diagram kontainer sesuai dengan sistem saat ini?],
  [Apakah setiap kotak di diagram punya nama, jenis, dan teknologi, dan setiap panah punya arah dan label?],
  [Apakah keputusan yang mahal dibatalkan punya ADR, lengkap dengan pilihan yang ditolak dan syarat peninjauan ulang yang bisa diukur?],
  [Apakah ADR yang sudah diterima dibiarkan utuh, dan perubahan keputusan ditulis sebagai ADR baru?],
  [Apakah perubahan lintas tim melewati RFC dengan batas waktu review yang jelas?],
  [Apakah pilihan model dan versi _prompt_ untuk fitur AI tercatat bersama skor evaluasinya?],
)

#latihan(
  [Gambar diagram konteks C4 untuk sistem tempat Anda bekerja. Tunjukkan ke satu orang nonteknis di kantor Anda. Bagian mana yang tidak ia pahami tanpa penjelasan lisan?],
  [Pilih satu keputusan arsitektur di sistem Anda yang alasannya sudah tidak diingat siapa pun. Susun ulang alasannya dan tulis sebagai ADR, lengkap dengan syarat peninjauan ulang.],
  [Ubah @kode-04-adr agar juga menolak ADR yang tidak punya bagian "Syarat peninjauan ulang".],
  [Lengkapi @kode-04-dsl sampai mencakup semua kontainer di @gbr-04-kontainer. Tampilkan hasilnya dengan Structurizr, lalu bandingkan tata letak otomatisnya dengan gambar di buku.],
  [ADR-0005 punya dua syarat peninjauan ulang. Tambahkan satu syarat lagi yang berasal dari karakteristik arsitektur di #bab(2), lalu jelaskan cara mengukurnya.],
)

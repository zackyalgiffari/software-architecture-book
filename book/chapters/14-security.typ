#import "../template.typ": *
#import "../components.typ": *
#import "../diagrams.typ": *

= Security Architecture <bab-14>

Pada Oktober 2024, seorang peneliti keamanan mengirim email ke alamat pelaporan celah milik Lumbung. Ia bisa membaca pesanan milik siapa pun: nama penerima, alamat lengkap, nomor telepon, dan isi belanjaan. Caranya sederhana. Ia login dengan akunnya sendiri, membuka `/v1/pesanan/918273`, lalu mengganti angka di ujung URL.

Celah itu sudah ada sejak 2021. API memeriksa bahwa pemanggil sudah login, tetapi tidak memeriksa apakah pesanan itu miliknya. Semua tes otomatis memakai akun pemilik pesanan, sehingga celah itu tidak pernah terlihat. Rina dan timnya menutupnya dalam dua jam. Pertanyaan yang lebih sulit datang sesudahnya: berapa banyak celah serupa yang belum ditemukan, dan bagaimana menemukannya lebih dulu daripada orang lain?

Keamanan sering diperlakukan sebagai daftar alat: pasang _firewall_, aktifkan HTTPS, jalankan pemindai. Alat itu perlu, tetapi tidak menjawab pertanyaan tadi. Keamanan yang bertahan lama datang dari keputusan arsitektur. Keputusan itu menyangkut letak batas kepercayaan, siapa yang memeriksa identitas, di mana izin diputuskan, dan data apa yang benar-benar perlu disimpan.

Setelah bab ini, Anda akan bisa memetakan ancaman pada sebuah alur dengan STRIDE, memilih alur autentikasi untuk pengguna dan untuk _service_, merancang pemeriksaan izin yang tidak bocor, serta mengelola rahasia, data pribadi, dan dependensi dengan lebih disiplin.

== Mulai dari ancaman, bukan dari alat

_Threat modeling_ adalah kegiatan terstruktur untuk mencari apa yang bisa salah pada sebuah desain, sebaiknya sebelum desain itu dibangun. Adam Shostack merumuskannya menjadi empat pertanyaan: apa yang sedang kita bangun, apa yang bisa salah, apa yang akan kita lakukan, dan apakah hasilnya sudah cukup baik.#footnote[Adam Shostack, _Threat Modeling: Designing for Security_, Wiley, 2014.] Pertanyaan pertama dijawab dengan gambar. Pertanyaan kedua dijawab dengan daftar ancaman yang disusun secara sistematis.

Gambar yang biasa dipakai adalah diagram aliran data (_data flow diagram_, DFD). Isinya proses, penyimpanan data, pihak luar, dan aliran data di antara semuanya. Satu unsur lagi paling penting: batas kepercayaan (_trust boundary_). Batas kepercayaan adalah garis tempat tingkat kepercayaan berubah. Data yang melintasi garis ini tidak boleh dipercaya begitu saja dan harus diperiksa ulang oleh penerimanya.

@gbr-14-dfd menunjukkan alur checkout Lumbung dengan tiga batas kepercayaan. B1 memisahkan internet dari sistem Lumbung. Semua yang datang dari aplikasi pelanggan bisa saja dipalsukan, termasuk harga, jumlah barang, dan token. B2 mengelilingi zona Pembayaran, tempat data tagihan dan token pembayaran disimpan dengan aturan akses yang lebih ketat. B3 memisahkan Lumbung dari penyedia pembayaran, termasuk _webhook_ yang masuk dari sana.

#let garis-batas = (paint: rgb("#b42318"), thickness: 0.9pt, dash: "dashed")
#let label-batas(t) = text(fill: rgb("#b42318"), weight: "bold", t)

#gambar(
  arsitektur(
    spacing: (9mm, 9mm),
    aktor((0, 0), [Pelanggan], ket: [web & mobile]),
    svc((1, 0), [API Gateway], ket: [TLS, cek token]),
    svc((2, 0), [Pesanan]),
    store((2, 1.3), [DB Pesanan]),
    svc((3, 0), [Pembayaran]),
    store((3, 1.3), [DB Pembayaran]),
    ext((3, -1.9), [Penyedia pembayaran], ket: [QRIS, VA, kartu]),
    edge((0, 0), (1, 0), "-|>"),
    edge((1, 0), (2, 0), "-|>"),
    edge((2, 0), (2, 1.3), "<|-|>"),
    edge((2, 0), (3, 0), "-|>"),
    edge((3, 0), (3, 1.3), "<|-|>"),
    edge((3, 0), (3, -1.9), "-|>", [buat tagihan], bend: 30deg, label-pos: 0.6),
    edge((3, -1.9), (3, 0), "--|>", [_webhook_], bend: 30deg, label-pos: 0.4),
    edge((0.5, -2.4), (0.5, 1.9), stroke: garis-batas),
    edge((2.5, -0.5), (2.5, 1.9), stroke: garis-batas),
    edge((2.5, -0.5), (3.8, -0.5), stroke: garis-batas),
    node((0.5, -2.7), label-batas[B1]),
    node((2.5, 2.2), label-batas[B2]),
    node((4.05, -0.5), label-batas[B3]),
  ),
  [Diagram aliran data untuk checkout. Garis putus-putus merah adalah batas kepercayaan: B1 antara internet dan Lumbung, B2 di sekeliling zona Pembayaran, B3 antara Lumbung dan pihak ketiga.],
  label: <gbr-14-dfd>,
)

=== STRIDE: daftar ancaman yang sistematis

Tanpa kerangka, sesi _threat modeling_ cenderung berputar pada ancaman yang sedang ramai dibicarakan. STRIDE membantu supaya tidak ada kategori yang terlewat. Kerangka ini dibuat Loren Kohnfelder dan Praerit Garg di Microsoft pada 1999.#footnote[Loren Kohnfelder dan Praerit Garg, "The Threats to Our Products", Microsoft, 1999.] Setiap hurufnya mewakili satu jenis ancaman, dan setiap jenis melanggar satu sifat keamanan. @tbl-14-stride menerapkannya pada alur checkout.

#figure(
  table(
    columns: (1.15fr, 0.9fr, 1.9fr, 1.6fr),
    [Ancaman], [Sifat yang dilanggar], [Contoh di checkout Lumbung], [Kontrol],
    [_Spoofing_ (pemalsuan identitas)], [Autentikasi], [Penyerang memakai token curian untuk checkout atas nama orang lain. _Webhook_ palsu berbunyi "pembayaran berhasil".], [Token berumur pendek. Tanda tangan HMAC pada _webhook_.],
    [_Tampering_ (pengubahan data)], [Integritas], [Klien mengubah harga atau diskon di badan permintaan.], [Harga dihitung ulang di server. Klien hanya mengirim id produk dan jumlah.],
    [_Repudiation_ (penyangkalan)], [Nirsangkal], [Petugas mengubah status pembayaran secara manual, lalu menyangkal.], [Log audit yang tidak bisa diubah: siapa, apa, kapan.],
    [_Information disclosure_ (kebocoran)], [Kerahasiaan], [Pesanan orang lain terbaca dengan mengganti id. Pesan galat menampilkan isi kueri SQL.], [Cek kepemilikan objek. Pesan galat generik.],
    [_Denial of service_], [Ketersediaan], [Bot membuat ribuan keranjang dan menahan stok promo.], [Batas laju per akun (#bab(13)). Batas waktu penahanan stok.],
    [_Elevation of privilege_ (naik hak)], [Otorisasi], [Pengguna biasa memanggil _endpoint_ admin untuk pengembalian dana.], [Otorisasi di setiap _endpoint_, bukan hanya di UI.],
  ),
  caption: [STRIDE diterapkan pada alur checkout Lumbung.],
) <tbl-14-stride>

Cara Lumbung menjalankannya sederhana. Setiap desain yang menyentuh batas kepercayaan mendapat satu sesi 60 sampai 90 menit bersama satu orang dari tim keamanan. Tim menelusuri setiap aliran yang melintasi batas, lalu menanyakan keenam huruf STRIDE pada aliran itu. Hasilnya berupa daftar ancaman beserta keputusannya: diatasi, diterima dengan alasan tertulis, atau dialihkan ke pihak lain, misalnya penyedia pembayaran.

Tidak semua ancaman harus diatasi. Yang penting, risiko yang diterima dicatat dan disetujui pemilik produk, bukan dibiarkan karena tidak ada yang melihatnya. Celah pesanan di awal bab termasuk kategori _information disclosure_ pada aliran yang melintasi B1. Sesi pertama seperti ini kemungkinan besar akan menemukannya pada 2021.

Model ancaman juga bukan dokumen sekali jadi. Lumbung menyimpannya di repositori, di samping ADR (#bab(4)), dan membukanya lagi setiap kali ada aliran data baru yang melintasi batas kepercayaan. Contohnya adalah menambah penyedia pembayaran, membuka API untuk mitra, atau mengirim data pelanggan ke penyedia LLM. Perubahan di dalam satu zona, seperti menambah kolom di tabel Pesanan, biasanya tidak butuh sesi baru.

== Jaringan internal bukan zona aman

Selama bertahun-tahun, keamanan jaringan memakai model benteng dan parit. Semua yang ada di luar dicurigai. Semua yang sudah masuk ke jaringan internal dipercaya. Di Lumbung 2024, model ini berarti _service_ di dalam klaster Kubernetes saling memanggil tanpa autentikasi, dengan alasan "toh hanya bisa diakses dari dalam".

Masalahnya, "dari dalam" mencakup banyak hal: setiap pod, setiap pustaka pihak ketiga yang berjalan di pod itu, dan setiap engineer yang punya akses ke klaster. Begitu satu komponen jebol, penyerang bisa berpindah ke mana saja. Perpindahan ini disebut _lateral movement_. Ada juga cara bocor yang lebih membosankan, seperti insiden berikut.

#insiden(judul: [Endpoint internal yang ternyata publik])[
  _Service_ Pesanan punya _endpoint_ `/internal/pesanan/{id}` untuk dipakai _service_ Notifikasi. _Endpoint_ ini tidak memeriksa token sama sekali, karena dianggap hanya bisa dijangkau dari dalam klaster.

  Pada Agustus 2024, seorang engineer menyederhanakan aturan Ingress dengan satu pola yang meneruskan semua jalur ke Pesanan. Sejak saat itu `/internal/...` ikut terbuka ke internet. Selama sembilan hari tidak ada yang sadar. Bagas menemukannya saat memeriksa log Ingress dan melihat ribuan permintaan ke jalur `/internal` dari alamat IP luar.

  Perbaikan cepatnya adalah memblokir jalur itu di Ingress. Perbaikan sebenarnya butuh tiga bulan: setiap _service_ wajib memeriksa identitas pemanggil, termasuk pemanggil dari dalam klaster.
]

Prinsip yang dipakai Lumbung setelah insiden itu disebut _zero trust_. NIST merumuskannya dalam SP 800-207: tidak ada kepercayaan otomatis berdasarkan lokasi jaringan.#footnote[Scott Rose, Oliver Borchert, Stu Mitchell, dan Sean Connelly, _Zero Trust Architecture_, NIST Special Publication 800-207, 2020.] Setiap permintaan ke sumber daya diautentikasi dan diotorisasi, setiap kali, dengan hak sekecil mungkin. Permintaan dari pod sebelah diperlakukan sama curiganya dengan permintaan dari internet.

NIST memisahkan dua peran. _Policy Decision Point_ (PDP) memutuskan apakah sebuah permintaan boleh lewat. _Policy Enforcement Point_ (PEP) menjalankan keputusan itu, misalnya API gateway atau _sidecar_ yang berjalan di samping setiap _service_. @gbr-14-zero-trust menunjukkan hubungan keduanya.

#gambar(
  arsitektur(
    spacing: (18mm, 10mm),
    aktor((0, 0), [Pemanggil], ket: [pengguna atau _service_]),
    svc((1, 0), [PEP], ket: [_gateway_ / _sidecar_]),
    store((2, 0), [Sumber daya], ket: [API Pembayaran]),
    kotak((1, 1.4), [PDP], ket: [mesin kebijakan]),
    ext((0, 1.4), [Penyedia identitas], ket: [token, sertifikat]),
    ext((2, 1.4), [Sinyal konteks], ket: [perangkat, lokasi, risiko]),
    edge((0, 0), (1, 0), "-|>", [permintaan]),
    edge((1, 0), (2, 0), "-|>", [jika boleh]),
    edge((1, 0), (1, 1.4), "<|-|>", [boleh?]),
    edge((0, 1.4), (1, 1.4), "-|>"),
    edge((2, 1.4), (1, 1.4), "-|>"),
  ),
  [Komponen _zero trust_ menurut NIST SP 800-207. Setiap permintaan melewati PEP, dan PEP bertanya ke PDP. PDP memutuskan berdasarkan identitas, kebijakan, dan sinyal konteks.],
  label: <gbr-14-zero-trust>,
)

_Zero trust_ bukan produk yang dibeli. Ia arah yang dituju sedikit demi sedikit. Lumbung memulainya dari _service_ yang memegang data paling sensitif, yaitu Pembayaran dan Akun.

=== Identitas untuk service

Agar setiap panggilan antar-_service_ bisa diautentikasi, setiap _service_ butuh identitas. Alamat IP bukan identitas yang baik. Di Kubernetes, pod datang dan pergi, dan alamat IP-nya dipakai ulang oleh pod lain.

Solusi yang umum adalah identitas beban kerja (_workload identity_): identitas yang melekat pada _service_, bukan pada mesin atau alamatnya. Standar SPIFFE menuliskannya sebagai URI, misalnya `spiffe://lumbung.id/ns/produksi/sa/pesanan`. Identitas itu dibawa dalam sertifikat X.509 berumur pendek. Dengan mTLS (_mutual TLS_), kedua pihak saling menunjukkan sertifikat. Pembayaran tahu bahwa pemanggilnya benar-benar Pesanan, dan Pesanan tahu bahwa ia benar-benar bicara dengan Pembayaran.

Mengelola sertifikat untuk puluhan _service_ secara manual tidak realistis. Lumbung memakai _service mesh_ yang menerbitkan dan memutar sertifikat setiap 24 jam secara otomatis. Di atasnya dipasang aturan sederhana, misalnya Pembayaran hanya menerima panggilan dari Pesanan dan Promo. Harganya ada dua. Setiap lompatan antar-_service_ bertambah sekitar 1 sampai 2 ms di klaster Lumbung, dan tim platform harus mengoperasikan satu komponen besar lagi.

Identitas _service_ saja belum cukup. Saat Pesanan memanggil Pembayaran atas permintaan seorang pelanggan, Pembayaran juga perlu tahu pelanggan mana yang diwakili. Tanpa itu, Pesanan bisa menjadi _confused deputy_: _service_ berhak tinggi yang tertipu bertindak untuk pemanggil yang tidak berhak. Lumbung meneruskan token pengguna di setiap panggilan, sehingga Pembayaran memeriksa dua hal: _service_ mana yang memanggil, dan atas nama siapa.

== Autentikasi pengguna dengan OAuth 2.0 dan OpenID Connect

Autentikasi menjawab pertanyaan "siapa Anda?". Otorisasi menjawab "apa yang boleh Anda lakukan?". Keduanya sering tercampur dalam satu fungsi, padahal kegagalannya berbeda. Celah pesanan di awal bab bukan masalah autentikasi, karena pemanggilnya memang pengguna yang sah. Masalahnya ada di otorisasi.

OAuth 2.0 adalah kerangka untuk mendelegasikan akses.#footnote[Dick Hardt (ed.), "The OAuth 2.0 Authorization Framework", RFC 6749, 2012.] Aplikasi tidak pernah melihat kata sandi pengguna. Aplikasi menerima _access token_ dari server otorisasi, lalu memakai token itu untuk memanggil API. OAuth sendiri tidak memberi tahu aplikasi siapa penggunanya. Itu tugas OpenID Connect (OIDC), lapisan di atas OAuth yang menambahkan _ID token_ berisi identitas pengguna.

=== Authorization code dengan PKCE

Aplikasi mobile dan aplikasi yang berjalan di browser tidak bisa menyimpan rahasia. Siapa pun bisa membongkar aplikasi mobile dan membaca isinya. Karena itu, alur yang dianjurkan untuk aplikasi seperti ini adalah _authorization code_ dengan PKCE (_Proof Key for Code Exchange_).#footnote[Nat Sakimura, John Bradley, dan Naveen Agarwal, "Proof Key for Code Exchange by OAuth Public Clients", RFC 7636, 2015.] Pedoman keamanan OAuth terbaru bahkan menganjurkan PKCE untuk semua jenis klien.#footnote[Torsten Lodderstedt, John Bradley, Andrey Labunets, dan Daniel Fett, "Best Current Practice for OAuth 2.0 Security", RFC 9700, 2025.]

@gbr-14-pkce menunjukkan alurnya. Sebelum mulai, aplikasi membuat string acak bernama `code_verifier` dan menghitung _hash_-nya, yaitu `code_challenge`. Hanya `code_challenge` yang dikirim di awal. Saat menukar _authorization code_ dengan token, aplikasi mengirim `code_verifier`. Server otorisasi mencocokkan keduanya. Penyerang yang berhasil mencuri _authorization code_ di tengah jalan tidak bisa memakainya, karena ia tidak punya `code_verifier`.

#gambar(
  urutan(
    ("Pengguna", "Aplikasi", "API Lumbung", "Server OAuth"),
    (
      ("Pengguna", "Aplikasi", "tekan Masuk"),
      ("Aplikasi", "Server OAuth", "/authorize + code_challenge"),
      ("Server OAuth", "Pengguna", "halaman login", "balas"),
      ("Pengguna", "Server OAuth", "kata sandi + persetujuan"),
      ("Server OAuth", "Aplikasi", "redirect + authorization code", "balas"),
      ("Aplikasi", "Server OAuth", "/token + code + code_verifier"),
      ("Server OAuth", "Aplikasi", "access token + ID token", "balas"),
      ("Aplikasi", "API Lumbung", "permintaan + token"),
      ("API Lumbung", "Aplikasi", "data", "balas"),
    ),
    lebar-kolom: 32mm,
  ),
  [Alur _authorization code_ dengan PKCE. Kata sandi hanya pernah dilihat server otorisasi. _Authorization code_ yang dicuri tidak berguna tanpa `code_verifier`.],
  label: <gbr-14-pkce>,
)

Untuk aplikasi web, Lumbung tidak menyimpan token di browser sama sekali. Penukaran token dilakukan oleh _Backend for Frontend_ (#bab(11)), dan browser hanya memegang _cookie_ sesi `HttpOnly` yang tidak bisa dibaca JavaScript. Token yang disimpan di `localStorage` bisa dicuri hanya dengan satu celah XSS.

=== Jebakan JWT

_Access token_ Lumbung berbentuk JWT (_JSON Web Token_): tiga bagian yang dipisahkan titik, yaitu _header_, kumpulan klaim, dan tanda tangan. JWT ditandatangani, tetapi tidak dienkripsi. Siapa pun yang memegang token bisa membaca isinya, jadi jangan menaruh data rahasia di dalamnya. Beberapa jebakan lain yang sering ditemui:#footnote[Yaron Sheffer, Dick Hardt, dan Michael B. Jones, "JSON Web Token Best Current Practices", RFC 8725, 2020.]

- Membiarkan token memilih algoritmanya. Token dengan `"alg": "none"` tidak punya tanda tangan, dan pustaka yang naif akan menerimanya. Server harus menetapkan daftar algoritma yang boleh dan tidak membacanya dari token.
- Tidak memeriksa klaim `aud` dan `iss`. Akibatnya, token yang diterbitkan untuk aplikasi lain oleh penerbit yang sama ikut diterima.
- Masa berlaku terlalu panjang. JWT diperiksa secara lokal tanpa bertanya ke server otorisasi, sehingga token yang bocor tetap sah sampai kedaluwarsa. Lumbung memakai _access token_ 10 menit dan _refresh token_ yang diganti setiap kali dipakai.
- Tidak punya cara mencabut token. Untuk keadaan darurat, Lumbung menyimpan daftar `jti` (id token) yang dicabut di Redis. Daftar ini hanya diperiksa di _endpoint_ yang menyentuh uang, seperti pengembalian dana.

_Refresh token_ butuh perlakuan khusus, karena umurnya panjang, sekitar 30 hari di Lumbung. Setiap kali dipakai, server otorisasi menerbitkan _refresh token_ baru dan mematikan yang lama. Jika _refresh token_ lama dipakai lagi, hampir pasti ada dua pihak yang memegangnya: pengguna asli dan pencuri. Server lalu mencabut seluruh rantai token milik sesi itu, sehingga pengguna harus login ulang. Mekanisme ini disebut deteksi pemakaian ulang (_reuse detection_).

@kode-14-token menunjukkan dependensi FastAPI yang memeriksa token dan _scope_. _Scope_ adalah izin kasar yang melekat pada token, misalnya `pesanan:baca`.

#figure(
  ```python
  from typing import Annotated

  import jwt
  from fastapi import Depends, FastAPI, HTTPException, Security, status
  from fastapi.security import (
      HTTPAuthorizationCredentials, HTTPBearer, SecurityScopes,
  )
  from pydantic import BaseModel

  PENERBIT = "https://akun.lumbung.id"
  AUDIENS = "api.lumbung.id"
  # kunci publik diunduh sekali, lalu disimpan di cache
  jwks = jwt.PyJWKClient(f"{PENERBIT}/.well-known/jwks.json")
  bearer = HTTPBearer()
  app = FastAPI()


  class Identitas(BaseModel):
      id_pengguna: str
      scopes: set[str]


  def identitas(  # def biasa: FastAPI menjalankannya di thread pool
      wajib: SecurityScopes,
      kredensial: Annotated[HTTPAuthorizationCredentials, Depends(bearer)],
  ) -> Identitas:
      token = kredensial.credentials
      try:
          kunci = jwks.get_signing_key_from_jwt(token)
          klaim = jwt.decode(
              token,
              kunci.key,
              algorithms=["RS256"],  # daftar tetap, bukan dari token
              audience=AUDIENS,
              issuer=PENERBIT,
              options={"require": ["exp", "iat", "sub", "aud", "iss"]},
          )
      except jwt.PyJWTError:
          raise HTTPException(status.HTTP_401_UNAUTHORIZED) from None
      dimiliki = set(klaim.get("scope", "").split())
      if kurang := set(wajib.scopes) - dimiliki:
          raise HTTPException(status.HTTP_403_FORBIDDEN, str(kurang))
      return Identitas(id_pengguna=klaim["sub"], scopes=dimiliki)


  @app.get("/v1/pesanan/{id_pesanan}")
  async def lihat_pesanan(
      id_pesanan: int,
      siapa: Annotated[
          Identitas, Security(identitas, scopes=["pesanan:baca"])
      ],
  ) -> dict[str, object]: ...
  ```,
  caption: [Dependensi FastAPI yang memverifikasi JWT dengan kunci publik dari JWKS server otorisasi, lalu memeriksa _scope_ yang diminta _endpoint_.],
) <kode-14-token>

Ada dua detail yang sengaja dibuat. Pertama, `identitas()` ditulis sebagai fungsi biasa, bukan `async`. `PyJWKClient` mengunduh kunci publik secara sinkron saat _cache_ kosong, dan FastAPI menjalankan dependensi sinkron di _thread_ terpisah sehingga _event loop_ tidak tertahan. Kedua, kode status dibedakan. 401 berarti identitas pemanggil tidak bisa dipastikan, sehingga klien perlu login ulang. 403 berarti identitasnya jelas, tetapi izinnya kurang. Login ulang tidak akan menolong.

#tradeoff(judul: [JWT atau token buram])[
  JWT diperiksa secara lokal: cukup tanda tangan dan masa berlaku, tanpa panggilan jaringan. Harganya, token sulit dicabut sebelum kedaluwarsa. Token buram (_opaque token_) hanya berupa string acak. Setiap pemeriksaan harus bertanya ke server otorisasi lewat _introspection_. Pencabutan langsung berlaku, tetapi setiap permintaan menambah satu panggilan jaringan, dan server otorisasi menjadi dependensi kritis untuk semua _endpoint_. Lumbung memakai JWT berumur pendek untuk lalu lintas biasa dan memeriksa daftar pencabutan hanya di _endpoint_ yang menyentuh uang.
]

== Otorisasi: siapa boleh melakukan apa

Pemeriksaan _scope_ di @kode-14-token masih kasar. _Scope_ `pesanan:baca` berarti "boleh membaca pesanan". Ia tidak berarti "boleh membaca pesanan nomor 918273". Celah di awal bab berada tepat di antara dua kalimat itu. OWASP menempatkan kelemahan ini, _Broken Object Level Authorization_ (BOLA), di urutan pertama daftar risiko keamanan API edisi 2023.#footnote[OWASP, "OWASP API Security Top 10", edisi 2023.]

Ada tiga model otorisasi yang umum. @tbl-14-otorisasi membandingkannya dengan contoh dari Lumbung.

#figure(
  table(
    columns: (0.7fr, 1.2fr, 1.8fr, 1.6fr),
    [Model], [Keputusan berdasarkan], [Contoh di Lumbung], [Kelemahan],
    [RBAC], [Peran pengguna: admin, petugas CS, staf keuangan], [Petugas CS boleh melihat semua pesanan. Staf keuangan boleh mengembalikan dana.], [Peran beranak pinak ("CS Medan senior") saat aturan makin spesifik.],
    [ABAC], [Atribut pengguna, objek, dan lingkungan], [Pelanggan boleh membatalkan pesanan miliknya jika statusnya belum dikirim.], [Aturan mudah tersebar di banyak tempat dan sulit diaudit.],
    [ReBAC], [Hubungan antarobjek dalam sebuah graf], [Staf koperasi boleh mengubah stok semua toko yang dikelola koperasinya.], [Butuh penyimpanan relasi khusus dan sinkronisasi data.],
  ),
  caption: [Tiga model otorisasi.],
) <tbl-14-otorisasi>

RBAC (_role-based access control_) cocok untuk staf internal yang jumlah perannya sedikit. ABAC (_attribute-based access control_) dibutuhkan begitu aturan bergantung pada isi data, misalnya status pesanan. ReBAC (_relationship-based access control_) dipopulerkan oleh sistem Zanzibar milik Google.#footnote[Ruoming Pang dkk., "Zanzibar: Google's Consistent, Global Authorization System", _USENIX ATC_, 2019.] Zanzibar menyimpan izin sebagai hubungan, misalnya `koperasi:tani-makmur#pengelola@pengguna:871`, lalu menjawab pertanyaan izin dengan menelusuri graf hubungan itu. SpiceDB dan OpenFGA adalah implementasi terbuka dari ide yang sama.

Lumbung memakai ketiganya untuk kebutuhan yang berbeda. Pelanggan diperiksa berdasarkan kepemilikan data. Staf internal diperiksa berdasarkan peran. Pemasok diperiksa berdasarkan hubungan, karena satu koperasi bisa mengelola belasan toko dengan banyak staf.

=== Taruh pemeriksaan kepemilikan di kueri

Perbaikan celah pesanan bukan dengan menambah `if` setelah data diambil. Lumbung memasukkan syarat kepemilikan langsung ke kueri, seperti pada @kode-14-objek. Dengan cara ini, data yang tidak berhak dilihat tidak pernah keluar dari basis data.

#figure(
  ```python
  from fastapi import HTTPException, status
  from sqlalchemy import select
  from sqlalchemy.ext.asyncio import AsyncSession


  async def ambil_pesanan(
      sesi: AsyncSession, id_pesanan: int, siapa: Identitas
  ) -> Pesanan:
      kueri = select(Pesanan).where(Pesanan.id == id_pesanan)
      if "cs:baca-semua" not in siapa.scopes:
          # pelanggan hanya bisa melihat pesanannya sendiri
          kueri = kueri.where(Pesanan.id_pelanggan == siapa.id_pengguna)
      pesanan = await sesi.scalar(kueri)
      if pesanan is None:
          # jawaban sama untuk "tidak ada" dan "bukan milik Anda"
          raise HTTPException(status.HTTP_404_NOT_FOUND, "Tidak ditemukan")
      return pesanan
  ```,
  caption: [Syarat kepemilikan menjadi bagian dari kueri. Peran petugas CS diwakili _scope_ `cs:baca-semua`.],
) <kode-14-objek>

Jawaban 404, bukan 403, juga disengaja. Jawaban 403 memberi tahu penyerang bahwa pesanan dengan nomor itu memang ada, dan itu sudah informasi.

Lumbung juga mengubah keputusan ini menjadi tes otomatis. Untuk setiap _endpoint_ yang menerima id objek, tes membuat data dengan pengguna A, lalu memanggil _endpoint_ itu dengan token pengguna B. Tes gagal jika jawabannya bukan 404. Pada minggu pertama, tes ini menemukan tiga _endpoint_ lain dengan celah serupa.

=== Log audit untuk aksi sensitif

Otorisasi memutuskan apakah sebuah aksi boleh dilakukan. Log audit mencatat bahwa aksi itu memang dilakukan. Keduanya saling melengkapi, terutama untuk ancaman _repudiation_ di @tbl-14-stride. Saat petugas mengembalikan dana Rp2.400.000 ke sebuah akun, Lumbung harus bisa menjawab siapa yang melakukannya, kapan, terhadap pesanan mana, dan dengan alasan apa.

Log audit berbeda dari log aplikasi biasa. Isinya hanya aksi yang penting secara bisnis atau keamanan. Formatnya tetap. Penyimpanannya hanya bisa ditambah, tidak bisa diubah atau dihapus, bahkan oleh admin basis data Lumbung sendiri. Lumbung menulis log audit sebagai _event_ ke Kafka, lalu menyalinnya ke penyimpanan objek yang dikunci dari penghapusan selama tujuh tahun.

== Rahasia dan enkripsi

Rahasia adalah semua nilai yang memberi akses: kata sandi basis data, kunci API penyedia pembayaran, dan kunci untuk menandatangani token. Aturan pertama, rahasia tidak boleh ada di repositori atau di dalam _image_ kontainer. Pemindai seperti gitleaks dijalankan di setiap _pull request_ untuk mencegahnya. Rahasia disimpan di pengelola rahasia (_secret manager_), misalnya HashiCorp Vault atau layanan serupa dari penyedia _cloud_, lalu disuntikkan ke pod saat berjalan.

Aturan kedua, rahasia sebaiknya berumur pendek. Vault bisa membuat kredensial basis data khusus untuk setiap pod yang kedaluwarsa dalam satu jam. Kredensial yang bocor lewat log hari ini sudah tidak berguna besok.

Aturan ketiga, rotasi harus menjadi kegiatan rutin, bukan prosedur darurat. Rotasi yang hanya dilakukan saat ada kebocoran hampir pasti berantakan, karena tidak ada yang ingat langkahnya. Kuncinya adalah mendukung dua kunci aktif sekaligus selama masa peralihan. Untuk kunci yang menandatangani _webhook_, langkah Lumbung adalah:

1. Tambahkan kunci baru ke daftar kunci yang diterima pemeriksa. Kunci lama tetap diterima.
2. Ganti penanda tangan agar memakai kunci baru.
3. Setelah semua pesan bertanda tangan lama kedaluwarsa, misalnya 24 jam, hapus kunci lama dari daftar.

@kode-14-rotasi menunjukkan sisi pemeriksanya. Fungsinya pendek, tetapi tanpa daftar kunci seperti ini, setiap rotasi berarti beberapa menit _webhook_ yang ditolak.

#figure(
  ```python
  import hashlib
  import hmac


  def tanda_tangan_sah(
      badan: bytes, tanda: str, kunci_aktif: list[bytes]
  ) -> bool:
      """Selama rotasi, kunci_aktif berisi kunci baru dan kunci lama."""
      for kunci in kunci_aktif:
          harapan = hmac.new(kunci, badan, hashlib.sha256).hexdigest()
          # compare_digest mencegah serangan yang mengukur waktu
          if hmac.compare_digest(harapan, tanda):
              return True
      return False
  ```,
  caption: [Pemeriksaan tanda tangan _webhook_ yang menerima lebih dari satu kunci selama masa rotasi.],
) <kode-14-rotasi>

=== Enkripsi saat transit dan saat disimpan

Enkripsi saat transit berarti TLS di setiap koneksi, termasuk koneksi di dalam klaster. Dengan mTLS dari _service mesh_, bagian ini sebagian besar sudah tertangani. Enkripsi saat disimpan (_at rest_) biasanya sudah aktif di disk dan basis data terkelola. Namun, enkripsi disk hanya melindungi dari disk yang dicuri secara fisik. Siapa pun yang bisa menjalankan kueri tetap membaca data dalam bentuk aslinya.

Untuk data yang sangat sensitif, seperti NIK pemasok yang dipakai untuk verifikasi, Lumbung mengenkripsi kolomnya di tingkat aplikasi. Polanya disebut _envelope encryption_. Data dienkripsi dengan kunci data (DEK). DEK sendiri dienkripsi dengan kunci induk (KEK) yang tidak pernah keluar dari layanan manajemen kunci (KMS). Saat kunci induk dirotasi, hanya DEK yang perlu dienkripsi ulang, bukan jutaan baris data.

== Data pribadi: simpan sesedikit mungkin

Data pribadi yang paling aman adalah data yang tidak pernah disimpan. Prinsip ini disebut minimisasi data. Sebelum menambah kolom berisi data pribadi, tanyakan apakah fitur itu benar-benar membutuhkannya, dan untuk berapa lama.

Indonesia mengatur hal ini lewat Undang-Undang Nomor 27 Tahun 2022 tentang Pelindungan Data Pribadi. Undang-undang ini mengatur, antara lain, dasar pemrosesan data pribadi, hak subjek data, dan kewajiban saat terjadi kegagalan pelindungan data. Buku ini tidak menafsirkan pasalnya; untuk itu, libatkan tim hukum. Tugas arsitek adalah memastikan sistem mampu menjalankan kewajiban yang ditetapkan.

Dalam praktik, ada empat keputusan arsitektur yang paling berpengaruh:

1. Inventaris. Anda harus tahu ke mana saja data pribadi mengalir. DFD dari sesi _threat modeling_ adalah titik awal yang baik.
2. Masa simpan. Setiap jenis data punya batas waktu. Setelah lewat, data dihapus atau dianonimkan oleh proses terjadwal, bukan oleh ingatan seseorang.
3. Penyamaran. Data untuk analitik memakai pengenal samaran, bukan nomor telepon asli. Log tidak boleh berisi data pribadi utuh (#bab(15)).
4. Penghapusan menyeluruh. Permintaan penghapusan harus menjangkau semua salinan: basis data utama, gudang data, indeks pencarian, indeks vektor (#bab(19)), dan log percakapan dengan LLM.

Contoh kecil dari Lumbung: dasbor petugas layanan pelanggan dulu menampilkan nomor telepon pelanggan secara utuh. Sekarang nomor itu tampil sebagai `0812****7781`. Petugas bisa menekan tombol "tampilkan" jika benar-benar perlu, dan setiap tekanan tercatat di log audit beserta alasannya. Jumlah nomor yang dibuka turun 85% dalam sebulan, karena sebagian besar tiket ternyata tidak membutuhkannya.

== Rantai pasok perangkat lunak

Sebagian besar kode yang berjalan di produksi Lumbung tidak ditulis oleh engineer Lumbung. _Service_ Pesanan punya 14 dependensi langsung dan sekitar 120 dependensi tidak langsung. Setiap dependensi adalah kode orang lain yang berjalan dengan hak akses penuh di dalam proses Anda.

Serangan lewat rantai pasok datang dalam beberapa bentuk. Ada paket jahat dengan nama mirip paket populer di PyPI (_typosquatting_). Ada pengelola paket yang akunnya diambil alih, atau yang sengaja menyisipkan pintu belakang, seperti kasus XZ Utils yang terungkap pada Maret 2024. Ada juga dependensi biasa yang ternyata punya celah serius, seperti Log4Shell pada akhir 2021.

Kontrol yang dipakai Lumbung:

- _Lockfile_ dengan _hash_. Setiap dependensi dikunci ke versi dan _hash_ tertentu. Paket yang diganti diam-diam di registri akan ditolak saat instalasi.
- Pemindaian dependensi di CI, misalnya dengan pip-audit. Celah kritis wajib diperbaiki dalam tujuh hari.
- SBOM (_Software Bill of Materials_) untuk setiap _image_. SBOM adalah daftar lengkap komponen beserta versinya, dalam format standar seperti SPDX atau CycloneDX.
- Tanda tangan _image_ dengan Sigstore. Klaster hanya mau menjalankan _image_ yang tanda tangannya valid.

SBOM terdengar seperti dokumen administratif, tetapi manfaatnya terasa saat ada celah baru. Pada 2023, tim butuh dua hari untuk mencari tahu _service_ mana saja yang memakai pustaka yang terdampak. Dengan SBOM yang tersimpan untuk setiap _image_, pertanyaan yang sama terjawab dalam 15 menit lewat satu kueri.

Kontrol terakhir yang sering dilupakan adalah kebiasaan memperbarui. Dependensi yang tidak pernah diperbarui selama dua tahun sulit dinaikkan versinya saat celah kritis muncul, karena lompatannya terlalu jauh. Lumbung memakai bot yang membuka _pull request_ pembaruan setiap minggu, termasuk untuk _image_ dasar. Pembaruan kecil yang rutin jauh lebih murah daripada satu pembaruan besar yang dikerjakan dengan panik.

#ai-corner(judul: [Agent yang memegang kredensial])[
  _Agent_ pengelola stok untuk pemasok (#bab(20)) memanggil API Katalog dan Pemasok lewat _tool_. Cara paling mudah adalah memberinya akun _service_ dengan akses ke stok semua pemasok. Cara ini berbahaya. Satu _prompt_ yang dimanipulasi bisa membuat _agent_ mengubah stok pemasok lain.

  Lumbung menerapkan prinsip hak minimum di tiga tingkat. Pertama, _agent_ bertindak dengan token delegasi milik pemasok yang sedang memakainya, bukan dengan akun _service_ sendiri. Kedua, token itu hanya punya _scope_ `stok:baca` dan `stok:usul`; mengubah harga tidak termasuk. Ketiga, setiap _tool_ punya _scope_ sendiri, dan aksi yang mengubah data harus dikonfirmasi pemasok lebih dulu.

  Token juga tidak pernah masuk ke _prompt_. Model hanya memilih _tool_ dan argumennya. Kode di luar model yang menempelkan token saat memanggil API. #bab(22) membahas serangan _prompt injection_ yang membuat aturan ini wajib, bukan pilihan.
]

#daftar-periksa(
  [Apakah desain ini sudah melewati sesi _threat modeling_, dan apakah risiko yang diterima tercatat beserta pemiliknya?],
  [Di mana saja batas kepercayaan dalam alur ini, dan apa yang diperiksa ulang di setiap batas?],
  [Apakah setiap panggilan antar-_service_ membawa identitas _service_ pemanggil dan identitas pengguna yang diwakilinya?],
  [Apakah setiap _endpoint_ yang menerima id objek memeriksa kepemilikan atau hubungan, dan apakah ada tes yang memakai token pengguna lain?],
  [Apakah server menetapkan algoritma, penerbit, dan audiens token, serta memakai masa berlaku yang pendek?],
  [Apakah rahasia bisa dirotasi tanpa gangguan layanan, dan kapan rotasi terakhir dilakukan?],
  [Data pribadi apa yang disimpan, di mana saja salinannya, dan kapan data itu dihapus?],
  [Apakah setiap _image_ di produksi punya SBOM dan tanda tangan yang diperiksa klaster?],
)

#block(breakable: false, latihan(
  [Gambar DFD untuk satu alur di sistem Anda, misalnya login atau unggah berkas. Tandai batas kepercayaannya, lalu terapkan STRIDE pada setiap aliran yang melintasi batas. Tulis tiga ancaman teratas beserta keputusannya.],
  [Ubah @kode-14-token agar memeriksa daftar `jti` yang dicabut di Redis, tetapi hanya untuk _endpoint_ yang meminta _scope_ `dana:kembalikan`. Di mana pemeriksaan itu sebaiknya diletakkan?],
  [Rancang model izin ReBAC untuk koperasi yang mengelola beberapa toko, dengan peran pemilik, pengelola, dan staf gudang. Tulis relasinya sebagai tupel bergaya Zanzibar.],
  [Tulis ADR untuk pilihan antara JWT berumur pendek dan token buram dengan _introspection_ di API publik Anda. Sertakan perkiraan latensi tambahan dan skenario pencabutan token.],
))

# Software Architecture: Dari Fondasi hingga Sistem AI

Buku berbahasa Indonesia tentang arsitektur perangkat lunak untuk fullstack AI engineer, ditulis dengan [Typst](https://typst.app).

## Membangun PDF

Butuh Typst 0.15 atau lebih baru (`brew install typst`). Paket Typst (fletcher, lilaq) diunduh otomatis saat kompilasi pertama.

```sh
make pdf            # dist/software-architecture-for-ai-engineers.pdf
make bab N=07       # satu bab saja -> dist/bab-07.pdf
make png N=07       # render halaman bab ke PNG untuk dicek
make lint           # cek gaya bahasa (STYLE.md)
make code           # cek sintaks semua contoh kode Python
```

## Struktur

- `book/main.typ` — sampul, prakata, daftar isi, dan urutan bab
- `book/chapters/` — satu berkas per bab
- `book/appendix/` — glosarium, templat, bacaan lanjut
- `book/template.typ`, `book/components.typ`, `book/diagrams.typ` — tata letak, kotak, dan helper diagram
- `STYLE.md` — panduan gaya bahasa dan konvensi
- `OUTLINE.md` — spesifikasi isi setiap bab
- `tools/` — pengecek gaya bahasa dan kode
- `fonts/` — Source Serif 4, Inter, JetBrains Mono (lisensi SIL OFL, lihat berkas LICENSE di folder itu)

Nama penulis di sampul diatur lewat variabel `penulis` di `book/main.typ`.

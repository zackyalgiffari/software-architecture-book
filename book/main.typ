#import "template.typ": *

// Ubah nama penulis di sini. Kosongkan (none) jika tidak ingin ditampilkan di sampul.
#let penulis = none

#sampul(
  [Software\ Architecture],
  [Dari fondasi hingga sistem AI],
  penulis: penulis,
  tahun: [Edisi 2026],
)

#show: buku
#set page(numbering: "i")
#counter(page).update(1)

#include "front/prakata.typ"
#daftar-isi()

#set page(numbering: "1")
#counter(page).update(1)

#halaman-bagian("I", "Fondasi", [Empat bab pertama membangun bahasa yang dipakai sepanjang buku: apa yang dimaksud dengan arsitektur, bagaimana kita menilai sebuah arsitektur, prinsip desain yang membuat sistem mudah diubah, dan cara menuliskan keputusan supaya tim lain bisa mengikutinya.])
#include "chapters/01-apa-itu-arsitektur.typ"
#include "chapters/02-architecture-characteristics.typ"
#include "chapters/03-prinsip-desain.typ"
#include "chapters/04-dokumentasi-arsitektur.typ"

#halaman-bagian("II", "Gaya Arsitektur", [Gaya arsitektur adalah pola besar yang menentukan bentuk sistem. Bagian ini membahas gaya yang paling sering Anda temui, dari layered dan hexagonal sampai microservices dan event-driven, beserta cara memilih di antaranya.])
#include "chapters/05-layered-hexagonal-clean.typ"
#include "chapters/06-ddd-modular-monolith.typ"
#include "chapters/07-microservices.typ"
#include "chapters/08-event-driven.typ"
#include "chapters/09-gaya-lain-dan-memilih.typ"

#halaman-bagian("III", "Sistem Terdistribusi dan Data", [Begitu sistem terdiri atas lebih dari satu proses, jaringan dan data menjadi sumber masalah utama. Bagian ini membahas cara sistem terdistribusi gagal, cara service saling berkomunikasi, cara mengelola data yang tersebar, dan cara membuat sistem tetap berdiri saat sebagian komponennya jatuh.])
#include "chapters/10-sistem-terdistribusi.typ"
#include "chapters/11-komunikasi-api.typ"
#include "chapters/12-arsitektur-data.typ"
#include "chapters/13-resilience-scalability.typ"

#halaman-bagian("IV", "Keamanan, Operasional, dan Evolusi", [Arsitektur tidak selesai saat diagram digambar. Bagian ini membahas cara mengamankan sistem, melihat apa yang terjadi di produksi, merilis perubahan dengan aman, dan mengubah arsitektur sedikit demi sedikit tanpa menghentikan bisnis.])
#include "chapters/14-security.typ"
#include "chapters/15-observability.typ"
#include "chapters/16-deployment-infrastruktur.typ"
#include "chapters/17-evolutionary-architecture.typ"

#halaman-bagian("V", "Software Architecture for AI", [Model bahasa besar (LLM) membawa jenis komponen baru: hasilnya tidak selalu sama, biayanya dihitung per token, dan kualitasnya harus diukur dengan cara baru. Bagian ini membahas arsitektur aplikasi AI dari sudut pandang fullstack AI engineer, dari RAG dan agent sampai evaluasi, keamanan, biaya, dan serving model.])
#include "chapters/18-anatomi-aplikasi-llm.typ"
#include "chapters/19-arsitektur-rag.typ"
#include "chapters/20-arsitektur-agent.typ"
#include "chapters/21-llmops-evaluasi.typ"
#include "chapters/22-guardrails-keamanan-ai.typ"
#include "chapters/23-performa-biaya.typ"
#include "chapters/24-model-serving.typ"
#include "chapters/25-studi-kasus-lumbung.typ"

#halaman-bagian("", "Lampiran", [Glosarium istilah, templat dokumen arsitektur, dan daftar bacaan lanjutan.])
#include "appendix/a-glosarium.typ"
#include "appendix/b-template-adr-checklist.typ"
#include "appendix/c-bacaan-lanjut.typ"

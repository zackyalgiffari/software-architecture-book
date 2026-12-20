// PDF sampel untuk menilai gaya: sampul + Bab 1 + Bab 19.
#import "template.typ": *
#sampul([Software\ Architecture], [Dari fondasi hingga sistem AI], tahun: [Edisi 2026 · Sampel])
#show: buku
#set page(numbering: "1")
#counter(page).update(1)
#halaman-bagian("I", "Fondasi", [Empat bab pertama membangun bahasa yang dipakai sepanjang buku: apa yang dimaksud dengan arsitektur, bagaimana kita menilai sebuah arsitektur, prinsip desain yang membuat sistem mudah diubah, dan cara menuliskan keputusan supaya tim lain bisa mengikutinya.])
#include "chapters/01-apa-itu-arsitektur.typ"
#halaman-bagian("V", "Software Architecture for AI", [Model bahasa besar (LLM) membawa jenis komponen baru: hasilnya tidak selalu sama, biayanya dihitung per token, dan kualitasnya harus diukur dengan cara baru. Bagian ini membahas arsitektur aplikasi AI dari sudut pandang fullstack AI engineer.])
#counter(heading).update(18)
#include "chapters/19-arsitektur-rag.typ"

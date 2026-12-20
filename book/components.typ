// Kotak-kotak khusus yang dipakai di semua bab.
#import "template.typ": warna, font-sans, font-serif

#let _kotak(label, warna-garis, warna-latar, judul, body) = block(
  width: 100%,
  // Kotak panjang boleh terpotong antarhalaman; label dan judul menempel pada isi (sticky).
  breakable: true,
  above: 1.4em,
  below: 1.4em,
  inset: (x: 11pt, top: 9pt, bottom: 10pt),
  radius: 2pt,
  fill: warna-latar,
  stroke: (left: 2.5pt + warna-garis),
)[
  #set par(spacing: 0.85em)
  #block(sticky: true, above: 0pt, below: 0.75em)[
    #set par(spacing: 0.5em)
    #text(font: font-sans, size: 7.6pt, weight: "bold", tracking: 1.5pt, fill: warna-garis)[#upper(label)]
    #if judul != none {
      parbreak()
      text(font: font-sans, size: 9.6pt, weight: "semibold")[#judul]
    }
  ]
  #set text(size: 9.8pt)
  #body
]

/// Sisipan yang mengaitkan topik bab umum dengan sistem AI.
#let ai-corner(judul: none, body) = _kotak("AI Corner", rgb("#6b3fc4"), rgb("#f4f0fc"), judul, body)

/// Pertimbangan untung-rugi sebuah keputusan.
#let tradeoff(judul: none, body) = _kotak("Trade-off", rgb("#b4610f"), rgb("#fdf5ea"), judul, body)

/// Catatan pendek, peringatan, atau pengecualian.
#let catatan(judul: none, body) = _kotak("Catatan", rgb("#4a5568"), rgb("#f3f5f8"), judul, body)

/// Kejadian di produksi pada studi kasus Lumbung (fiktif).
#let insiden(judul: none, body) = _kotak("Insiden di Lumbung", rgb("#b42318"), rgb("#fdf1f0"), judul, body)

/// Definisi istilah yang baru diperkenalkan.
#let definisi(istilah, body) = _kotak("Istilah", warna.aksen, warna.aksen-muda, istilah, body)

/// Daftar periksa keputusan di akhir bab.
#let daftar-periksa(..butir) = {
  v(0.6em)
  block(width: 100%, breakable: false, inset: (x: 11pt, y: 10pt), radius: 2pt, stroke: 0.6pt + warna.garis)[
    #text(font: font-sans, size: 7.6pt, weight: "bold", tracking: 1.5pt, fill: warna.aksen)[DAFTAR PERIKSA]
    #v(0.2em)
    #set text(size: 9.6pt)
    #set par(spacing: 0.7em, justify: false)
    #for b in butir.pos() {
      grid(columns: (1.3em, 1fr), gutter: 0pt,
        box(width: 0.75em, height: 0.75em, stroke: 0.7pt + warna.abu, baseline: 0.05em),
        b)
    }
  ]
}

/// Latihan di akhir bab.
#let latihan(..butir) = {
  v(0.6em)
  block(sticky: true, below: 0.5em,
    text(font: font-sans, size: 7.6pt, weight: "bold", tracking: 1.5pt, fill: warna.aksen)[LATIHAN])
  set text(size: 9.8pt)
  enum(..butir.pos())
}

/// Penanda angka yang bersifat ilustratif pada grafik.
#let ilustratif = text(font: font-sans, size: 7pt, fill: warna.abu, style: "italic")[Angka ilustratif]

/// Contoh Architecture Decision Record.
#let adr(nomor: none, judul: "", status: "Diterima", konteks: [], keputusan: [], konsekuensi: []) = block(
  width: 100%, breakable: true, inset: 0pt, radius: 2pt, stroke: 0.6pt + warna.garis, clip: true,
)[
  #block(width: 100%, fill: warna.tinta, inset: (x: 11pt, y: 7pt), below: 0pt)[
    #set text(font: font-sans, fill: white, size: 9pt)
    #text(weight: "bold")[ADR-#nomor: #judul] #h(1fr) #text(size: 7.5pt, fill: rgb("#8fd3dd"))[#upper(status)]
  ]
  #block(inset: (x: 11pt, y: 9pt), above: 0pt)[
    #set text(size: 9.4pt)
    #set par(spacing: 0.8em)
    #let sub(t) = text(font: font-sans, size: 7.6pt, weight: "bold", tracking: 1pt, fill: warna.aksen)[#upper(t)]
    #block(below: 0.4em, sub("Konteks"))
    #konteks
    #block(above: 0.9em, below: 0.4em, sub("Keputusan"))
    #keputusan
    #block(above: 0.9em, below: 0.4em, sub("Konsekuensi"))
    #konsekuensi
  ]
]

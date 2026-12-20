// Template buku: tata letak halaman, tipografi, judul bab, dan penomoran.

#let warna = (
  tinta: rgb("#1c2433"),
  abu: rgb("#5b6577"),
  garis: rgb("#d5dbe3"),
  aksen: rgb("#0e6e7e"),
  aksen-muda: rgb("#e3f2f4"),
  kode-bg: rgb("#f5f7fa"),
)

#let font-serif = ("Source Serif 4", "Libertinus Serif")
#let font-sans = ("Inter", "DejaVu Sans")
#let font-mono = ("JetBrains Mono", "DejaVu Sans Mono")

// Judul bab yang sedang aktif, untuk header halaman.
#let judul-aktif() = {
  let sebelum = query(heading.where(level: 1).before(here()))
  let sesudah = query(heading.where(level: 1).after(here()))
  // Halaman pembuka bab tidak diberi header.
  if sesudah.len() > 0 and sesudah.first().location().page() == here().page() {
    return none
  }
  if sebelum.len() == 0 { return none }
  let hd = sebelum.last()
  if hd.numbering == none {
    if hd.supplement == [Bagian Buku] { return none }
    return hd.body
  }
  let n = counter(heading).at(hd.location()).first()
  [Bab #n #h(0.6em)·#h(0.6em) #hd.body]
}

#let halaman-bagian(nomor, judul, uraian) = {
  pagebreak(weak: true)
  set page(header: none, footer: none, fill: warna.tinta)
  v(1fr)
  set text(fill: white)
  if nomor != "" {
    text(font: font-sans, size: 11pt, tracking: 3pt, weight: "medium", fill: rgb("#8fd3dd"))[BAGIAN #nomor]
    v(0.6em)
  }
  heading(level: 1, numbering: none, supplement: [Bagian Buku], outlined: true, bookmarked: true)[#judul]
  v(1.2em)
  line(length: 30%, stroke: 1.5pt + rgb("#8fd3dd"))
  v(1.2em)
  block(width: 85%, text(font: font-serif, size: 11.5pt, fill: rgb("#dfe6ee"))[#uraian])
  v(2fr)
  pagebreak()
}

#let buku(body) = {
  set document(title: "Software Architecture: Dari Fondasi hingga Sistem AI")
  set text(font: font-serif, size: 10.5pt, lang: "id", fill: warna.tinta, hyphenate: false)
  set par(justify: false, linebreaks: "optimized", leading: 0.72em, spacing: 1.05em, first-line-indent: 0pt)
  set page(
    width: 170mm,
    height: 240mm,
    margin: (inside: 22mm, outside: 18mm, top: 24mm, bottom: 22mm),
    header: context {
      let j = judul-aktif()
      if j != none {
        set text(font: font-sans, size: 7.5pt, fill: warna.abu)
        let p = here().page()
        if calc.even(p) [#counter(page).display() #h(1fr) #j] else [#j #h(1fr) #counter(page).display()]
        v(-0.4em)
        line(length: 100%, stroke: 0.4pt + warna.garis)
      }
    },
    footer: context {
      let sesudah = query(heading.where(level: 1).after(here()))
      if sesudah.len() > 0 and sesudah.first().location().page() == here().page() and sesudah.first().numbering != none {
        set text(font: font-sans, size: 7.5pt, fill: warna.abu)
        align(center, counter(page).display())
      }
    },
  )

  // Heading
  set heading(numbering: (..n) => {
    let n = n.pos()
    if n.len() <= 2 { numbering("1.1", ..n) }
  })
  set heading(supplement: [Bab])
  show heading.where(level: 2): set heading(supplement: [Subbab])
  show heading.where(level: 3): set heading(supplement: [Subbab])
  show heading: set text(font: font-sans, fill: warna.tinta)

  show heading.where(level: 1): it => {
    if it.supplement == [Bagian Buku] {
      return block(text(font: font-sans, size: 30pt, weight: "bold", fill: white, it.body))
    }
    pagebreak(weak: true)
    counter(figure.where(kind: image)).update(0)
    counter(figure.where(kind: table)).update(0)
    counter(figure.where(kind: raw)).update(0)
    v(18mm)
    if it.numbering != none {
      text(font: font-sans, size: 10pt, weight: "semibold", tracking: 2.5pt, fill: warna.aksen)[BAB #counter(heading).display("1")]
      v(0.3em)
    }
    block(text(size: 23pt, weight: "bold", hyphenate: false)[#it.body])
    v(0.4em)
    line(length: 100%, stroke: 0.8pt + warna.tinta)
    v(1.6em)
  }
  show heading.where(level: 2): it => {
    v(1.1em)
    block(sticky: true, text(size: 13pt, weight: "bold", hyphenate: false)[
      #if it.numbering != none [#text(fill: warna.aksen)[#counter(heading).display()]#h(0.7em)]#it.body
    ])
    v(0.35em)
  }
  show heading.where(level: 3): it => {
    v(0.7em)
    block(sticky: true, text(size: 10.8pt, weight: "semibold", hyphenate: false)[#it.body])
    v(0.15em)
  }

  // Gambar, tabel, kode bernomor per bab
  set figure(numbering: n => {
    let bab = counter(heading).get().first()
    numbering("1.1", bab, n)
  })
  show figure.where(kind: image): set figure(supplement: [Gambar])
  show figure.where(kind: table): set figure(supplement: [Tabel])
  show figure.where(kind: raw): set figure(supplement: [Kode])
  show figure.where(kind: table): set figure.caption(position: top)
  show figure.caption: it => {
    set text(font: font-sans, size: 8.3pt, fill: warna.abu)
    set par(justify: false)
    block(width: 100%, inset: (x: 4mm))[
      #text(weight: "semibold", fill: warna.tinta)[#it.supplement #context it.counter.display(it.numbering).]
      #it.body
    ]
  }
  set figure(gap: 0.9em)
  // Kode panjang boleh terpotong ke halaman berikutnya agar tidak ada halaman setengah kosong.
  show figure.where(kind: raw): set block(breakable: true)
  show figure: set block(spacing: 1.6em)

  // Tabel
  set table(
    stroke: (x, y) => (
      top: if y == 0 { 1pt + warna.tinta } else if y == 1 { 0.6pt + warna.tinta } else { 0.3pt + warna.garis },
      bottom: 1pt + warna.tinta,
    ),
    inset: (x: 6pt, y: 5pt),
    align: left + horizon,
  )
  show table: set text(size: 8.6pt, font: font-sans)
  show table: set par(justify: false, leading: 0.55em)
  show table.cell.where(y: 0): set text(weight: "semibold")

  // Kode
  // Matikan ligatur JetBrains Mono supaya -> dan != tetap tampil apa adanya.
  show raw: set text(font: font-mono, ligatures: false, features: (calt: 0))
  show raw.where(block: false): it => box(
    fill: warna.kode-bg, inset: (x: 2.5pt), outset: (y: 2.5pt), radius: 2pt,
    text(size: 0.88em, it),
  )
  show raw.where(block: true): it => {
    set text(size: 7.9pt)
    set par(justify: false, leading: 0.58em)
    block(
      width: 100%, fill: warna.kode-bg, inset: (x: 9pt, y: 8pt), radius: 2pt,
      stroke: (left: 2pt + warna.aksen),
      align(left, it),
    )
  }

  // Daftar dan lain-lain
  set list(indent: 0.6em, body-indent: 0.5em, marker: ([•], [–]))
  set enum(indent: 0.6em, body-indent: 0.5em)
  show link: set text(fill: warna.aksen)
  set footnote.entry(separator: line(length: 25%, stroke: 0.4pt))
  show footnote.entry: set text(size: 8pt)
  set quote(block: true)
  show quote.where(block: true): it => block(
    inset: (left: 10pt, y: 4pt), stroke: (left: 1.5pt + warna.garis),
    text(style: "italic", it.body),
  )

  body
}

// Daftar isi
#let daftar-isi() = {
  pagebreak(weak: true)
  heading(level: 1, numbering: none, outlined: false, bookmarked: true)[Daftar Isi]
  show outline.entry: it => {
    let el = it.element
    if it.level == 1 and el.supplement == [Bagian Buku] {
      v(1.0em)
      link(el.location(), block(below: 0.5em, text(font: font-sans, size: 8pt, weight: "bold", tracking: 1.8pt, fill: warna.aksen)[#upper(it.body())]))
    } else if it.level == 1 {
      v(0.45em)
      let nomor = if el.numbering != none [#numbering("1", ..counter(heading).at(el.location()))] else []
      link(el.location(), grid(
        columns: (2.2em, 1fr, auto), gutter: 0pt,
        text(font: font-sans, weight: "bold", fill: warna.aksen)[#nomor],
        text(font: font-sans, weight: "semibold")[#it.body()],
        text(font: font-sans, weight: "semibold")[#it.page()],
      ))
    } else {
      link(el.location(), grid(
        columns: (2.2em, 2.4em, 1fr, auto), gutter: 0pt,
        [], text(size: 9pt, fill: warna.abu)[#it.prefix()],
        text(size: 9.4pt)[#it.body() #box(width: 1fr, repeat[#h(3pt).#h(3pt)])],
        text(size: 9.4pt, fill: warna.abu)[#it.page()],
      ))
    }
  }
  set par(spacing: 0.38em)
  outline(title: none, depth: 2)
}

// Sampul
#let sampul(judul, subjudul, penulis: none, tahun: none) = {
  set page(fill: warna.tinta, margin: 0pt, header: none, footer: none)
  // Motif: grid node dan garis yang samar.
  place(top + left, {
    let warna-titik = rgb("#2b3a52")
    for i in range(0, 9) {
      for j in range(0, 13) {
        place(dx: 12mm + i * 19mm, dy: 10mm + j * 19mm,
          box(width: 7mm, height: 4.5mm, radius: 1pt, stroke: 0.6pt + warna-titik))
      }
    }
  })
  place(top + left, dx: 12mm + 6 * 19mm, dy: 10mm + 2 * 19mm,
    box(width: 7mm, height: 4.5mm, radius: 1pt, fill: rgb("#8fd3dd")))
  place(top + left, dx: 12mm + 7 * 19mm, dy: 10mm + 3 * 19mm,
    box(width: 7mm, height: 4.5mm, radius: 1pt, fill: rgb("#b69cf0")))
  place(top + left, dx: 12mm + 5 * 19mm, dy: 10mm + 4 * 19mm,
    box(width: 7mm, height: 4.5mm, radius: 1pt, stroke: 1pt + rgb("#8fd3dd")))
  place(bottom + left, dx: 18mm, dy: -26mm, block(width: 135mm, fill: warna.tinta, inset: (y: 6mm))[
    #set par(justify: false, leading: 0.5em)
    #text(font: font-sans, size: 9pt, weight: "medium", tracking: 3pt, fill: rgb("#8fd3dd"))[PANDUAN UNTUK FULLSTACK AI ENGINEER]
    #v(5mm)
    #text(font: font-sans, size: 38pt, weight: "black", fill: white)[#judul]
    #v(4mm)
    #text(font: font-sans, size: 15pt, weight: "regular", fill: rgb("#dfe6ee"))[#subjudul]
    #v(10mm)
    #line(length: 25mm, stroke: 2pt + rgb("#8fd3dd"))
    #if penulis != none [
      #v(4mm)
      #text(font: font-sans, size: 11pt, weight: "semibold", fill: white)[#penulis]
    ]
    #if tahun != none [
      #v(1mm)
      #text(font: font-sans, size: 9pt, fill: rgb("#98a2b3"))[#tahun]
    ]
  ])
}

// Rujukan ke bab lain: #bab(12) -> "Bab 12", ditautkan jika bab itu ada di dokumen.
#let bab(n) = context {
  let l = label("bab-" + if n < 10 { "0" + str(n) } else { str(n) })
  if query(l).len() > 0 { link(l)[Bab #n] } else [Bab #n]
}

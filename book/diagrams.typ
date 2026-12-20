// Helper diagram supaya semua gambar di buku memakai gaya yang sama.
// Diagram: fletcher 0.6 (nama shape berupa string, mis. "cylinder").
// Grafik: lilaq.
#import "@preview/fletcher:0.6.0" as fletcher: diagram, node, edge
#import "@preview/lilaq:0.6.0" as lq
#import "@preview/zero:0.6.1" as zero
#import "template.typ": warna, font-sans

#let palet = (
  service: (fill: rgb("#e8f1fb"), stroke: rgb("#2f6db3")),
  data: (fill: rgb("#fdf3e6"), stroke: rgb("#b8661a")),
  antrean: (fill: rgb("#e6f6f3"), stroke: rgb("#16806f")),
  eksternal: (fill: rgb("#f2f4f7"), stroke: rgb("#667085")),
  ai: (fill: rgb("#f2ecfd"), stroke: rgb("#6b3fc4")),
  pengguna: (fill: rgb("#ffffff"), stroke: rgb("#1c2433")),
  bahaya: (fill: rgb("#fdecea"), stroke: rgb("#b42318")),
  netral: (fill: rgb("#ffffff"), stroke: rgb("#98a2b3")),
)

// Isi node: judul tebal + keterangan kecil opsional.
#let _isi(judul, ket) = {
  set par(justify: false, leading: 0.45em)
  align(center)[
    #text(weight: "semibold")[#judul]
    #if ket != none [\ #text(size: 0.82em, fill: warna.abu)[#ket]]
  ]
}

#let _node(jenis, pos, judul, ket: none, ..args) = node(
  pos, _isi(judul, ket),
  fill: palet.at(jenis).fill,
  stroke: 0.8pt + palet.at(jenis).stroke,
  corner-radius: 3pt,
  inset: 7pt,
  ..args,
)

#let svc(pos, judul, ket: none, ..args) = _node("service", pos, judul, ket: ket, ..args)
#let store(pos, judul, ket: none, ..args) = _node("data", pos, judul, ket: ket, shape: "cylinder", ..args)
#let antrean(pos, judul, ket: none, ..args) = _node("antrean", pos, judul, ket: ket, shape: "pill", ..args)
#let ext(pos, judul, ket: none, ..args) = _node("eksternal", pos, judul, ket: ket, ..args)
#let llm(pos, judul, ket: none, ..args) = _node("ai", pos, judul, ket: ket, ..args)
#let aktor(pos, judul, ket: none, ..args) = _node("pengguna", pos, judul, ket: ket, shape: "pill", ..args)
#let bahaya(pos, judul, ket: none, ..args) = _node("bahaya", pos, judul, ket: ket, ..args)
#let kotak(pos, judul, ket: none, ..args) = _node("netral", pos, judul, ket: ket, ..args)
#let keputusan(pos, judul, ..args) = node(
  pos, {
    set par(justify: false, leading: 0.45em)
    align(center, text(weight: "semibold", judul))
  },
  fill: rgb("#fffbea"), stroke: 0.8pt + rgb("#a37a00"), corner-radius: 9pt, inset: 7pt, ..args,
)

// Batas sistem / zona: kotak putus-putus yang mengelilingi beberapa node.
#let zona(enclose, label, warna-garis: rgb("#98a2b3"), ..args) = node(
  enclose: enclose,
  place(top + left, dx: -6pt, dy: -21pt, box(fill: white, inset: (x: 2pt),
    text(size: 0.8em, weight: "semibold", fill: warna-garis)[#label])),
  stroke: (paint: warna-garis, thickness: 0.7pt, dash: "dashed"),
  fill: none, corner-radius: 5pt, inset: 11pt, snap: false, layer: -1,
  ..args,
)

// Kanvas diagram dengan gaya default buku.
#let arsitektur(spacing: (14mm, 9mm), ..args) = {
  set text(font: font-sans, size: 7.6pt)
  diagram(
    spacing: spacing,
    edge-stroke: 0.75pt + rgb("#475467"),
    mark-scale: 80%,
    ..args,
  )
}

// Figur standar. `isi` biasanya hasil arsitektur(...) atau grafik(...).
// Diagram yang lebih lebar dari kolom teks diperkecil otomatis.
#let muat(isi) = layout(ukuran => {
  let m = measure(isi)
  if m.width > ukuran.width {
    scale(ukuran.width / m.width * 100%, reflow: true, isi)
  } else { isi }
})

// placement: none (di tempat), auto, top, atau bottom (mengapung).
#let gambar(isi, caption, label: none, placement: none) = {
  let f = figure(muat(isi), caption: caption, kind: image, placement: placement)
  if label == none { f } else [#f #label]
}

// Sequence diagram sederhana.
// peserta: array nama; pesan: array (dari, ke, label) atau (dari, ke, label, "balas").
#let urutan(peserta, pesan, lebar-kolom: 30mm, tinggi-baris: 7.5mm) = {
  // lebar-kolom = jarak antarsumbu peserta; node selebar 70%, sisanya celah.
  set text(font: font-sans, size: 7.4pt)
  let n = pesan.len()
  diagram(
    spacing: (lebar-kolom * 0.3, tinggi-baris),
    edge-stroke: 0.75pt + rgb("#475467"),
    mark-scale: 80%,
    ..peserta.enumerate().map(((i, p)) => node(
      (i, 0), text(weight: "semibold", p),
      fill: palet.service.fill, stroke: 0.8pt + palet.service.stroke,
      corner-radius: 3pt, inset: 6pt, width: lebar-kolom * 0.7,
    )),
    ..peserta.enumerate().map(((i, p)) => edge(
      (i, 0), (i, n + 1), stroke: (paint: rgb("#98a2b3"), thickness: 0.6pt, dash: "dashed"),
    )),
    ..pesan.enumerate().map(((j, m)) => {
      let (a, b, lbl) = (m.at(0), m.at(1), m.at(2))
      let balas = m.len() > 3 and m.at(3) == "balas"
      let ia = peserta.position(x => x == a)
      let ib = peserta.position(x => x == b)
      let sisi = right
      edge(
        (ia, j + 1), (ib, j + 1),
        label: [#lbl],
        marks: if balas { "--|>" } else { "-|>" },
        label-side: sisi, label-sep: 2pt,
      )
    }),
  )
}

// Grafik dengan gaya buku.
#let grafik(..args, width: 9cm, height: 4.6cm) = {
  set text(font: font-sans, size: 7.4pt)
  zero.set-num(math: false, decimal-separator: ",")
  lq.diagram(
    width: width, height: height,
    cycle: (rgb("#2f6db3"), rgb("#b8661a"), rgb("#6b3fc4"), rgb("#16806f"), rgb("#b42318")),
    ..args,
  )
}

#!/usr/bin/env python3
"""Cek gaya bahasa naskah Typst terhadap STYLE.md.

Pemakaian:
    python3 tools/lint_style.py book/chapters/07-microservices.typ
    python3 tools/lint_style.py book/            # semua file .typ

Keluar dengan kode 1 jika ada pelanggaran berat (frasa terlarang, tanda seru,
kaidah kalimat, atau keterbacaan di bawah ambang).
"""
from __future__ import annotations

import re
import sys
from dataclasses import dataclass, field
from pathlib import Path

FRASA_TERLARANG = [
    r"memainkan peran (yang )?(sangat )?(penting|krusial|vital|kunci|utama)",
    r"peran (yang )?(sangat )?(krusial|vital)",
    r"di era digital", r"di era modern", r"semakin terhubung",
    r"\blanskap\b", r"terus berevolusi", r"ekosistem yang terus",
    r"\bmenyelami\b", r"mari kita (selami|bedah|jelajahi)",
    r"menavigasi (kompleksitas|tantangan)",
    r"bukti nyata", r"menjadi saksi", r"tak dapat dipungkiri", r"tidak dapat (dipungkiri|disangkal)",
    r"penting untuk dicatat", r"perlu dicatat", r"patut dicatat", r"perlu diingat bahwa", r"perlu disadari",
    r"pada dasarnya", r"pada hakikatnya", r"secara keseluruhan", r"\bkesimpulannya\b",
    r"sebagai kesimpulan", r"\bsingkatnya\b", r"\bintinya\b",
    r"\bkomprehensif\b", r"\bholistik\b", r"\btransformatif\b", r"\brevolusioner\b", r"\bmutakhir\b",
    r"\bmulus\b", r"\bseamless\b", r"\brobust\b",
    r"\bmemanfaatkan\b", r"\bdimanfaatkan\b",
    r"dalam hal ini", r"berkenaan dengan", r"\badapun\b", r"sebagaimana (diketahui|kita ketahui)",
    r"para ahli", r"studi menunjukkan", r"penelitian menunjukkan",
    r"adalah merupakan", r"disebabkan karena", r"agar supaya", r"demi untuk",
    r"\bsangat \w+ sekali\b", r"\bpara \w+-\w+",
    r"\byang mana\b", r"\bguna\b(?! (kata|ulang))", r"melakukan (pengecekan|implementasi|pengujian)",
    r"\bsenantiasa\b", r"\bsistim\b", r"\banalisa\b", r"\bobyek\b", r"\bstandard\b", r"\bresiko\b",
    r"\bpraktek\b", r"\bkwalitas\b", r"\bproject\b",
]
# Boleh muncul, tetapi dibatasi per file.
FRASA_TERBATAS = {
    r"tidak hanya\b.*\btetapi juga": 1,
    r"bukan sekadar\b.*\bmelainkan": 1,
    r"^Bayangkan\b": 1,
    r"^Pernahkah Anda": 1,
    r"\bdi satu sisi\b": 1,
    r"\bselain itu\b": 4,
    r"\boleh karena itu\b": 4,
    r"\bdengan demikian\b": 2,
}

KATA_DI_BUKAN_PASIF = {
    "dia", "diri", "dinamis", "digital", "diagram", "diskon", "distribusi", "disk", "dimensi",
    "dinding", "dingin", "dini", "direktori", "diskusi", "dimas", "dimas,", "dinas", "dikotomi",
    "diagnosis", "dialog", "dividen", "divisi", "diet", "dinamika", "diploma", "disiplin",
    "distribusikan", "dirilis",  # tetap dihitung? 'dirilis' memang pasif; dibiarkan agar tak terlalu ketat
    "direct", "digest", "dict", "diff", "disaster", "distributed", "discovery",
}


@dataclass
class Hasil:
    path: Path
    berat: list[str] = field(default_factory=list)
    info: list[str] = field(default_factory=list)


def ambil_prosa(teks: str) -> list[str]:
    """Kembalikan daftar paragraf prosa (kode, diagram, dan komentar dibuang)."""
    teks = re.sub(r"```.*?```", "\n", teks, flags=re.S)
    teks = re.sub(r"#footnote\[[^\]]*\]", "", teks)
    baris_prosa: list[str] = []
    for baris in teks.splitlines():
        b = baris.strip()
        if not b or b.startswith("//"):
            baris_prosa.append("")
            continue
        if b.startswith("#import") or b.startswith("=") or b.startswith("["):
            baris_prosa.append("")
            continue
        # baris yang jelas kode Typst (panggilan diagram, argumen, penutup)
        if re.match(r"^[#)\]}]", b) and not re.match(r"^#(ai-corner|tradeoff|catatan|insiden|definisi)\b", b):
            if not re.search(r"\][^\]]*[a-z]{4,} [a-z]{3,}", b):
                baris_prosa.append("")
                continue
        if re.match(r"^[a-z\-]+\(", b) or re.match(r"^[a-z][\w\-]*:\s", b) or b.endswith(("(", ",")) and "[" not in b:
            baris_prosa.append("")
            continue
        baris_prosa.append(b)
    paragraf: list[str] = []
    buf: list[str] = []
    for b in baris_prosa:
        if b:
            buf.append(b)
        elif buf:
            paragraf.append(" ".join(buf))
            buf = []
    if buf:
        paragraf.append(" ".join(buf))
    bersih = []
    for p in paragraf:
        p = re.sub(r"#\w[\w\-]*(\([^)]*\))?\[", "", p)  # #ai-corner(judul: ..)[
        p = re.sub(r"`[^`]*`", "kode", p)
        p = re.sub(r"[_*\[\]]", "", p)
        p = re.sub(r"@[\w\-]+", "rujukan", p)
        p = re.sub(r"<[\w\-]+>", "", p)
        p = re.sub(r"\s+", " ", p).strip()
        if len(p.split()) >= 4:
            bersih.append(p)
    return bersih


def pecah_kalimat(paragraf: str) -> list[str]:
    p = re.sub(r"\b(mis|dll|dsb|yaitu|dkk|No|hlm|e\.g|i\.e)\.", r"\1", paragraf)
    p = re.sub(r"(\d)\.(\d)", r"\1\2", p)
    bagian = re.split(r"(?<=[.?!:])\s+(?=[A-Z0-9\"“(])", p)
    return [k.strip() for k in bagian if len(k.split()) >= 2]


def cek_file(path: Path) -> Hasil:
    hasil = Hasil(path)
    mentah = path.read_text(encoding="utf-8")
    paragraf = ambil_prosa(mentah)
    teks = "\n".join(paragraf)
    teks_kecil = teks.lower()

    for pola in FRASA_TERLARANG:
        for m in re.finditer(pola, teks_kecil, flags=re.M):
            awal = max(0, m.start() - 40)
            hasil.berat.append(f"frasa terlarang '{m.group(0)}': …{teks[awal:m.end() + 30]}…")
    for pola, batas in FRASA_TERBATAS.items():
        jumlah = sum(len(re.findall(pola, p, flags=re.I | re.M)) for p in paragraf)
        if jumlah > batas:
            hasil.berat.append(f"'{pola}' muncul {jumlah} kali (batas {batas})")
    if "!" in teks.replace("!=", "").replace("Release It!", ""):
        hasil.berat.append(f"tanda seru di prosa: {teks.replace('Release It!', '').count('!')}")
    em = mentah.count("—")
    if em > 2:
        hasil.berat.append(f"tanda pisah panjang (—) {em} kali (batas 2)")
    tebal = len(re.findall(r"(?<![\w*])\*[^*\n]+\*(?![\w*])", "\n".join(paragraf)))
    if tebal > 2:
        hasil.info.append(f"huruf tebal di prosa: {tebal}")

    kalimat = [k for p in paragraf for k in pecah_kalimat(p)]
    if kalimat:
        panjang = [len(k.split()) for k in kalimat]
        rata = sum(panjang) / len(panjang)
        persen_panjang = 100 * sum(1 for n in panjang if n > 25) / len(panjang)
        kata = re.findall(r"\b\w+\b", teks_kecil)
        pasif = [w for w in kata if re.fullmatch(r"di[a-z]{3,}(kan|i)?", w) and w not in KATA_DI_BUKAN_PASIF]
        persen_pasif = 100 * len(pasif) / max(1, len(kalimat))
        hasil.info.append(
            f"{len(kata)} kata prosa, {len(kalimat)} kalimat, rata-rata {rata:.1f} kata/kalimat, "
            f"{persen_panjang:.1f}% kalimat > 25 kata, kata kerja di- per kalimat {persen_pasif:.0f}%"
        )
        if rata > 18:
            hasil.berat.append(f"rata-rata kalimat {rata:.1f} kata (batas 18)")
        if persen_panjang >= 10:
            hasil.berat.append(f"{persen_panjang:.1f}% kalimat lebih dari 25 kata (batas < 10%)")
        terpanjang = sorted(zip(panjang, kalimat), reverse=True)[:3]
        for n, k in terpanjang:
            if n > 30:
                hasil.info.append(f"kalimat {n} kata: {k[:140]}…")
        # keseragaman panjang paragraf
        pj = [len(p.split()) for p in paragraf if len(p.split()) > 15]
        if len(pj) > 8:
            rata_p = sum(pj) / len(pj)
            var = (sum((x - rata_p) ** 2 for x in pj) / len(pj)) ** 0.5
            if var / rata_p < 0.25:
                hasil.info.append(f"panjang paragraf terlalu seragam (CV {var / rata_p:.2f})")
    return hasil


def main(argv: list[str]) -> int:
    target = [Path(a) for a in argv[1:]] or [Path("book")]
    files: list[Path] = []
    for t in target:
        files += sorted(t.rglob("*.typ")) if t.is_dir() else [t]
    files = [f for f in files if f.parent.name in {"chapters", "appendix", "front"} or f.suffix == ".typ" and f.parent.name not in {"book"}]
    ada_berat = False
    for f in files:
        h = cek_file(f)
        status = "GAGAL" if h.berat else "ok"
        print(f"[{status}] {f}")
        for i in h.info:
            print(f"    · {i}")
        for b in h.berat:
            print(f"    ✗ {b}")
        ada_berat |= bool(h.berat)
    return 1 if ada_berat else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))

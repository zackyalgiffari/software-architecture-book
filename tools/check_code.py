#!/usr/bin/env python3
"""Ekstrak setiap blok ```python dari naskah Typst dan cek sintaksnya."""
from __future__ import annotations

import re
import sys
import textwrap
from pathlib import Path


def main(argv: list[str]) -> int:
    target = [Path(a) for a in argv[1:]] or [Path("book")]
    files: list[Path] = []
    for t in target:
        files += sorted(t.rglob("*.typ")) if t.is_dir() else [t]
    total = gagal = 0
    for f in files:
        teks = f.read_text(encoding="utf-8")
        for m in re.finditer(r"```python\n(.*?)```", teks, flags=re.S):
            total += 1
            baris = teks[: m.start()].count("\n") + 2
            kode = textwrap.dedent(m.group(1))
            try:
                compile(kode, f"{f}:{baris}", "exec")
            except SyntaxError as e:
                gagal += 1
                print(f"✗ {f}:{baris + (e.lineno or 1) - 1}: {e.msg}")
                if e.text:
                    print(f"    {e.text.rstrip()}")
    print(f"{total} blok Python dicek, {gagal} gagal")
    return 1 if gagal else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))

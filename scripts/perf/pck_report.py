"""Laporkan komposisi berkas di dalam PCK ekspor Godot 4 dan simulasikan filter ekspor.

Dipakai di Phase 12 untuk memutuskan apa yang perlu dikeluarkan dari PCK Web.
Format: header di awal (GDPC), data berkas mulai di `file_base`, direktori di akhir
(tiap entri: flags u32, panjang path u32, path pad-4, offset u64, ukuran u64, md5 16).
"""
from __future__ import annotations

import argparse
import struct
import sys
from collections import Counter


def _read_entries(data: bytes, start: int) -> list[tuple[str, int, int]] | None:
    """Coba parse direktori dari `start` sampai tepat EOF; None bila tidak cocok.

    Format entri Godot 4: panjang path u32, path (pad 4), offset u64, ukuran u64, md5 16.
    """
    off = start
    entries: list[tuple[str, int, int]] = []
    n = len(data)
    while off < n:
        if off + 4 > n:
            return None
        plen = struct.unpack_from("<I", data, off)[0]
        off += 4
        if plen == 0 or plen > 512 or off + plen > n:
            return None
        raw = data[off:off + plen]
        off += (plen + 3) & ~3
        text = raw.rstrip(b"\x00")
        if not text or any(b < 32 or b > 126 for b in text):
            return None
        name = text.decode("ascii")
        if off + 36 > n:
            return None
        ofs, size = struct.unpack_from("<QQ", data, off)
        off += 16 + 16  # offset+size, md5
        flags = struct.unpack_from("<I", data, off)[0]
        off += 4
        if flags > 7 or ofs + size > n:
            return None
        entries.append((name, ofs, size))
    return entries


def parse_pck(path: str) -> tuple[list[tuple[str, int, int]], dict]:
    data = open(path, "rb").read()
    if data[:4] != b"GDPC":
        raise SystemExit("bukan PCK Godot: " + path)
    fmt, major, minor, patch, flags = struct.unpack_from("<IIIII", data, 4)
    file_base = struct.unpack_from("<Q", data, 24)[0]
    header = {
        "format": fmt, "godot": f"{major}.{minor}.{patch}", "flags": flags,
        "file_base": file_base, "file_size": len(data),
    }
    # Direktori ada di akhir berkas; cari awal yang menghasilkan parse valid.
    # Entri terkecil ~ 4+4+32 = 40 bita; jendela 1 MB lebih dari cukup.
    start_min = max(header["file_base"], len(data) - 1_000_000)
    for start in range(start_min, len(data) - 40):
        entries = _read_entries(data, start)
        if entries and min(e[1] for e in entries) >= header["file_base"]:
            return entries, header
    raise SystemExit("direktori PCK tidak ditemukan")


def sim_filter(entries, patterns: list[str]) -> tuple[int, list[tuple[str, int]]]:
    kept, dropped = 0, []
    for name, _ofs, size in entries:
        if any(name.startswith(p.rstrip("*")) for p in patterns):
            dropped.append((name, size))
        else:
            kept += size
    return kept, dropped


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("pck")
    ap.add_argument("--exclude", action="append", default=[],
                    help="prefix yang disimulasikan dikeluarkan, mis. tests/ (boleh diulang)")
    ap.add_argument("--top", type=int, default=25)
    ap.add_argument("--largest", type=int, default=20)
    args = ap.parse_args()

    entries, header = parse_pck(args.pck)
    total = sum(e[2] for e in entries)
    print(f"PCK {args.pck}")
    print(f"  Godot {header['godot']}  format {header['format']}  berkas {len(entries)}  total {total} bita")
    by_top: Counter[str] = Counter()
    for name, _ofs, size in entries:
        by_top[name.split("/")[0] if "/" in name else "(root)"] += size
    print(f"  --- komposisi per direktori teratas (top {args.top}) ---")
    for name, size in by_top.most_common(args.top):
        print(f"  {size:12d}  {name}")
    print(f"  --- {args.largest} berkas terbesar ---")
    for name, _ofs, size in sorted(entries, key=lambda e: -e[2])[:args.largest]:
        print(f"  {size:12d}  {name}")
    if args.exclude:
        kept, dropped = sim_filter(entries, args.exclude)
        drop_total = sum(s for _n, s in dropped)
        print(f"  --- simulasi exclude {args.exclude} ---")
        print(f"  berkas dikeluarkan: {len(dropped)} ({drop_total} bita)")
        print(f"  PCK setelah filter: {kept} bita (dari {total}, hemat {drop_total})")
        for name, size in sorted(dropped, key=lambda e: -e[1])[:10]:
            print(f"  {size:12d}  {name}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

"""Validasi paket desain environment_hd (manifest JSON + sheet PNG + master Aseprite).

Memeriksa bahwa setiap tema:
  - punya master .aseprite, sheet PNG horizontal, dan manifest JSON;
  - sheet: tinggi 32, lebar kelipatan 32, jumlah frame cocok manifest;
  - semua piksel opak memakai warna dari vector_valley.gpl;
  - tiap frame berisi (bukan kosong), nama item unik, rentang tag menutup semua frame;
  - (--deep) master .aseprite bisa dibuka Aseprite CLI, lapisan standar lengkap,
    tag sama dengan manifest, dan ekspor ulang menghasilkan sheet identik ukurannya.

Pemakaian:
    python tools/validate_env_pack.py
    python tools/validate_env_pack.py --theme ruins --theme harbor
    python tools/validate_env_pack.py --deep
    python tools/validate_env_pack.py --root C:/tmp/env_example
"""

import argparse
import json
import os
import shutil
import subprocess
import sys
import tempfile
from typing import Any

from PIL import Image

BASE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(BASE)
DEFAULT_PACK = os.path.join(ROOT, "asset_pack", "environment_hd")
GPL = os.path.join(ROOT, "asset_pack", "art_direction", "vector_valley.gpl")
ASEPRITE = os.environ.get(
    "ASEPRITE_PATH", "G:/SteamLibrary/steamapps/common/Aseprite/aseprite.exe"
)
LAYERS = ["base", "shade", "highlight", "detail", "outline"]
FRAME = 32


def load_palette(path=None):
    colors = set()
    with open(path or GPL, "r", encoding="utf-8") as fh:
        for line in fh:
            parts = line.split()
            if len(parts) >= 3 and parts[0].isdigit():
                colors.add((int(parts[0]), int(parts[1]), int(parts[2])))
    return colors


def check_theme(theme_dir, palette, deep):
    name = os.path.basename(theme_dir)
    errors, warnings, stats = [], [], {}

    man_path = os.path.join(theme_dir, name + "_manifest.json")
    ap_path = os.path.join(theme_dir, name + "_environment.aseprite")
    sh_path = os.path.join(theme_dir, name + "_environment_sheet.png")

    for path in (man_path, ap_path, sh_path):
        if not os.path.isfile(path):
            errors.append("berkas hilang: " + os.path.relpath(path, ROOT))

    if not os.path.isfile(man_path):
        return {"theme": name, "ok": False, "errors": errors, "warnings": warnings, "stats": stats}

    try:
        with open(man_path, "r", encoding="utf-8") as fh:
            man = json.load(fh)
    except (OSError, ValueError) as exc:
        errors.append("manifest tidak bisa dibaca: %s" % exc)
        return {"theme": name, "ok": False, "errors": errors, "warnings": warnings, "stats": stats}

    if man.get("theme") != name:
        errors.append("manifest.theme %r != nama folder %r" % (man.get("theme"), name))
    if man.get("frame_width") != FRAME or man.get("frame_height") != FRAME:
        errors.append("ukuran frame manifest bukan 32x32")

    items = man.get("items") or []
    if not items:
        errors.append("manifest tanpa item")
    stats["items"] = len(items)

    if os.path.isfile(sh_path):
        try:
            im = Image.open(sh_path).convert("RGBA")
        except OSError as exc:
            errors.append("sheet tidak bisa dibaca: %s" % exc)
            im = None
        if im is not None:
            if im.height != FRAME:
                errors.append("tinggi sheet %d != 32" % im.height)
            if im.width % FRAME:
                errors.append("lebar sheet %d bukan kelipatan 32" % im.width)
            frames = im.width // FRAME
            stats["frames"] = frames
            if man.get("frame_count") != frames:
                errors.append("manifest.frame_count %r != %d frame di sheet" % (man.get("frame_count"), frames))
            px: Any = im.load()
            bad = {}
            empty = []
            for f in range(frames):
                opaque = 0
                for y in range(im.height):
                    for x in range(f * FRAME, (f + 1) * FRAME):
                        r, g, b, a = px[x, y]
                        if a == 0:
                            continue
                        opaque += 1
                        if (r, g, b) not in palette:
                            bad[(r, g, b)] = bad.get((r, g, b), 0) + 1
                if opaque < 16:
                    empty.append(f + 1)
            if bad:
                desc = ", ".join("#%02X%02X%02X x%d" % (r, g, b, n) for (r, g, b), n in sorted(bad.items()))
                errors.append("warna di luar palet: " + desc)
            if empty:
                errors.append("frame kosong/terlalu tipis: " + ", ".join(map(str, empty)))
            stats["unique_colors"] = len({px[x, y][:3] for y in range(im.height) for x in range(im.width) if px[x, y][3]})

    # rentang tag harus menutup 1..frame_count berurutan
    expect = 1
    for it in items:
        if it.get("tag_from") != expect:
            errors.append("item %r mulai di %r, harusnya %d" % (it.get("name"), it.get("tag_from"), expect))
        expect = (it.get("tag_to") or 0) + 1
    if items and expect - 1 != man.get("frame_count"):
        errors.append("akhir tag %d != frame_count %r" % (expect - 1, man.get("frame_count")))

    if deep:
        if not os.path.isfile(ASEPRITE):
            warnings.append("Aseprite CLI tidak ditemukan, lewati pemeriksaan master: " + ASEPRITE)
        elif os.path.isfile(ap_path):
            def run(*args):
                return subprocess.run([ASEPRITE, "-b"] + list(args), capture_output=True, text=True, timeout=120)

            layers = run("--list-layers", ap_path)
            tags = run("--list-tags", ap_path)
            if layers.returncode != 0:
                errors.append("master gagal dibuka Aseprite: " + (layers.stderr or "").strip()[:200])
            else:
                got = [l for l in layers.stdout.splitlines() if l.strip()]
                if got != LAYERS:
                    errors.append("lapisan master %r != %r" % (got, LAYERS))
            if tags.returncode == 0:
                got = [t for t in tags.stdout.splitlines() if t.strip()]
                want = [it.get("name") for it in items]
                if got != want:
                    errors.append("tag master %r != manifest %r" % (got, want))
            tmp = tempfile.mkdtemp(prefix="envcheck_")
            try:
                out = os.path.join(tmp, "export.png")
                exp = run(ap_path, "--sheet", out, "--sheet-type", "horizontal")
                if exp.returncode != 0 or not os.path.isfile(out):
                    errors.append("master gagal diekspor ulang: " + (exp.stderr or "").strip()[:200])
                elif os.path.isfile(sh_path):
                    with Image.open(out) as a, Image.open(sh_path) as b:
                        if a.size != b.size:
                            errors.append("ekspor ulang %r != sheet %r" % (a.size, b.size))
            finally:
                shutil.rmtree(tmp, ignore_errors=True)

    return {"theme": name, "ok": not errors, "errors": errors, "warnings": warnings, "stats": stats}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", default=DEFAULT_PACK, help="folder paket (default asset_pack/environment_hd)")
    ap.add_argument("--theme", action="append", help="batasi ke tema tertentu (bisa diulang)")
    ap.add_argument("--deep", action="store_true", help="buka master .aseprite lewat Aseprite CLI")
    ap.add_argument("--json", action="store_true", help="cetak laporan JSON lengkap")
    args = ap.parse_args()

    root = args.root
    if not os.path.isdir(root):
        print("folder tidak ada:", root, file=sys.stderr)
        return 2

    palette = load_palette()
    themes = []
    for entry in sorted(os.listdir(root)):
        d = os.path.join(root, entry)
        if not os.path.isdir(d) or entry.startswith("."):
            continue
        if args.theme and entry not in args.theme:
            continue
        if os.path.isfile(os.path.join(d, entry + "_manifest.json")):
            themes.append(d)

    if not themes:
        print("tidak ada tema dengan manifest di", root, file=sys.stderr)
        return 2

    results = [check_theme(d, palette, args.deep) for d in themes]

    names = {}
    for res, d in zip(results, themes):
        man_path = os.path.join(d, res["theme"] + "_manifest.json")
        try:
            with open(man_path, "r", encoding="utf-8") as fh:
                for it in json.load(fh).get("items", []):
                    n = it.get("name")
                    if n in names:
                        res["errors"].append("nama item %r juga dipakai di %s" % (n, names[n]))
                        res["ok"] = False
                    else:
                        names[n] = res["theme"]
        except (OSError, ValueError):
            pass

    try:
        root_label = os.path.relpath(os.path.abspath(root), ROOT).replace("\\", "/")
    except ValueError:
        root_label = os.path.abspath(root).replace("\\", "/")
    report = {
        "root": root_label,
        "deep": bool(args.deep),
        "themes": results,
        "ok": all(r["ok"] for r in results),
    }

    if not args.theme and os.path.abspath(root) == os.path.abspath(DEFAULT_PACK):
        with open(os.path.join(root, "validation_report.json"), "w", encoding="utf-8") as fh:
            json.dump(report, fh, indent=2)
            fh.write("\n")

    if args.json:
        print(json.dumps(report, indent=2))
    else:
        for r in results:
            mark = "OK  " if r["ok"] else "GAGAL"
            st = r["stats"]
            print("%s %-14s %s frame, %s item, %s warna unik" % (
                mark, r["theme"], st.get("frames", "?"), st.get("items", "?"), st.get("unique_colors", "?")))
            for e in r["errors"]:
                print("      -", e)
            for w in r["warnings"]:
                print("      ~", w)
        total = sum(r["stats"].get("frames", 0) for r in results)
        print("\n%d tema, %d frame desain, status: %s" % (len(results), total, "LULUS" if report["ok"] else "GAGAL"))
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    sys.exit(main())

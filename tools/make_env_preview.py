"""Susun pratinjau kontak-sheet semua tema environment_hd menjadi satu PNG.

Pemakaian:
    python tools/make_env_preview.py
    python tools/make_env_preview.py --root C:/tmp/pack --out C:/tmp/preview.png
"""

import argparse
import json
import os
from typing import Any

from PIL import Image

BASE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(BASE)
DEFAULT_PACK = os.path.join(ROOT, "asset_pack", "environment_hd")
SCALE = 3
GAP = 8
LABEL_H = 0  # tanpa teks: paket ini tidak menyertakan font bitmap
NEAREST: Any = getattr(getattr(Image, "Resampling", Image), "NEAREST", 0)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", default=DEFAULT_PACK)
    ap.add_argument("--out", default=None)
    ap.add_argument("--scale", type=int, default=SCALE)
    args = ap.parse_args()

    themes = []
    for entry in sorted(os.listdir(args.root)):
        d = os.path.join(args.root, entry)
        sheet = os.path.join(d, entry + "_environment_sheet.png")
        if os.path.isdir(d) and os.path.isfile(sheet):
            themes.append((entry, sheet))
    if not themes:
        raise SystemExit("tidak ada sheet di " + args.root)

    images = [(name, Image.open(p).convert("RGBA")) for name, p in themes]
    cell_w = max(im.width for _, im in images)
    rows = []
    total_frames = 0
    for name, im in images:
        total_frames += im.width // 32
        rows.append(im)

    width = cell_w
    height = sum(im.height + GAP for im in rows) - GAP
    canvas = Image.new("RGBA", (width, height), (32, 34, 44, 255))
    y = 0
    for im in rows:
        canvas.alpha_composite(im, (0, y))
        y += im.height + GAP
    if args.scale != 1:
        canvas = canvas.resize((canvas.width * args.scale, canvas.height * args.scale), NEAREST)

    out = args.out or os.path.join(args.root, "preview_all.png")
    canvas.save(out)
    print(json.dumps({
        "out": out.replace(os.sep, "/"),
        "themes": [n for n, _ in themes],
        "frames": total_frames,
        "size": list(canvas.size),
    }, indent=2))


if __name__ == "__main__":
    main()

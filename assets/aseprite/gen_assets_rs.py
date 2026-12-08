"""Konversi PNG hasil Aseprite menjadi game_wasm/src/assets.rs.

Jalankan setelah assets/aseprite/redraw_assets.py:
    python assets/aseprite/gen_assets_rs.py

Ukuran frame dibaca dari tinggi gambar (32px). Grid genap aset 32px identik
dengan desain 16px lama; lihat refine() di redraw_assets.py.
"""

import os

from PIL import Image

BASE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(BASE, "..", "..", "game_wasm", "src", "assets.rs"))


def frame_pixels(path, frame, size):
    im = Image.open(path).convert("RGBA")
    ox = frame * size
    vals = []
    for y in range(size):
        for x in range(size):
            r, g, b, a = im.getpixel((ox + x, y))
            vals.append(0 if a == 0 else (a << 24) | (r << 16) | (g << 8) | b)
    return vals


def array(vals, indent="    "):
    lines = []
    for i in range(0, len(vals), 8):
        chunk = vals[i:i + 8]
        lines.append(indent + ", ".join(f"0x{int(v):08x}" for v in chunk) + ",")
    return "\n".join(lines)


parts = ["//! Pixel art yang dibuat di Aseprite. Jangan diedit manual.", ""]

for name, count in [("PLAYER", 4), ("TRAINER", 4)]:
    path = os.path.join(BASE, name.lower() + ".png")
    size = Image.open(path).height
    parts.append(f"pub const {name}: [[u32; {size * size}]; {count}] = [")
    for f in range(count):
        parts.append("  [")
        parts.append(array(frame_pixels(path, f, size)))
        parts.append("  ],")
    parts.append("];")
    parts.append("")

tiles_path = os.path.join(BASE, "tiles.png")
tile_size = Image.open(tiles_path).height
tile_frames = Image.open(tiles_path).width // tile_size
parts.append(f"pub const TILES: [[u32; {tile_size * tile_size}]; {tile_frames}] = [")
for f in range(tile_frames):
    parts.append("  [")
    parts.append(array(frame_pixels(tiles_path, f, tile_size)))
    parts.append("  ],")
parts.append("];")
parts.append("")

with open(OUT, "w", encoding="utf-8") as fh:
    fh.write("\n".join(parts))
print("wrote", OUT)

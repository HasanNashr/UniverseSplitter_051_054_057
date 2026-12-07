"""Konversi PNG hasil Aseprite menjadi game_wasm/src/assets.rs.

Jalankan setelah assets/aseprite/generate.lua:
    python assets/aseprite/gen_assets_rs.py
"""

import os

from PIL import Image

BASE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(BASE, "..", "..", "game_wasm", "src", "assets.rs"))


def frame_pixels(path, frame, size=16):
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
    parts.append(f"pub const {name}: [[u32; 256]; {count}] = [")
    for f in range(count):
        parts.append("  [")
        parts.append(array(frame_pixels(path, f)))
        parts.append("  ],")
    parts.append("];")
    parts.append("")

tile_frames = Image.open(os.path.join(BASE, "tiles.png")).width // 16
parts.append(f"pub const TILES: [[u32; 256]; {tile_frames}] = [")
for f in range(tile_frames):
    parts.append("  [")
    parts.append(array(frame_pixels(os.path.join(BASE, "tiles.png"), f)))
    parts.append("  ],")
parts.append("];")
parts.append("")

with open(OUT, "w", encoding="utf-8") as fh:
    fh.write("\n".join(parts))
print("wrote", OUT)

"""Ikon job 16x16 untuk menu ekspedisi.

Ditulis dengan Pillow agar bisa dijalankan ulang tanpa Aseprite:
    python assets/aseprite/make_job_icons.py
Hasil: public/icons/job_<nama>.png (satu berkas per job).
"""

import os

from PIL import Image

BASE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(BASE, "..", "..", "public", "icons"))
T = (0, 0, 0, 0)

PALETTE = {
    "Penebas": {"main": (230, 120, 90), "light": (255, 176, 140), "dark": (150, 60, 44)},
    "Penyihir": {"main": (180, 110, 230), "light": (222, 178, 255), "dark": (108, 58, 150)},
    "Penjaga": {"main": (90, 200, 120), "light": (150, 235, 168), "dark": (44, 122, 66)},
    "Penyembuh": {"main": (80, 200, 210), "light": (150, 240, 246), "dark": (36, 116, 124)},
}

SWORD = [
    ".............#..",
    "............###.",
    "...........##L#.",
    "..........##L#..",
    ".........##L#...",
    "........##L#....",
    ".......##L#.....",
    "......##L#......",
    ".....##L#.......",
    "..g.##L#........",
    "..gg#L#.........",
    "...gg#..........",
    "..g.gg..........",
    ".g...gg.........",
    "......g.........",
    "................",
]

FLAME = [
    "................",
    ".......#........",
    "......#L#.......",
    ".....#LLL#......",
    "....#LLMLL#.....",
    "...##LMMMLL#....",
    "..#LLMMMMMLL#...",
    "..#LMMMMMMML#...",
    ".#LLMMM#MMMLL#..",
    ".#LMMMM#MMMML#..",
    ".#LMMM##MMM ML#.",
    ".#LMMMM#MMMML#..",
    "..#LMMMMMMMM#...",
    "...#LLMMMMLL#...",
    ".....#LLLL#.....",
    "................",
]

SHIELD = [
    "................",
    "...##########...",
    "..#LLLLLLLLLL#..",
    "..#LMMMMMMMML#..",
    "..#LMMM##MMML#..",
    "..#LMM####MML#..",
    "..#LMM####MML#..",
    "..#LMMM##MMML#..",
    "..#LMMMMMMMML#..",
    "...#LMMMMMML#...",
    "....#LMMMML#....",
    ".....#LMML#.....",
    "......#LL#......",
    ".......##.......",
    "................",
    "................",
]

CROSS = [
    "................",
    ".......##.......",
    "......#LL#......",
    "......#LL#......",
    "...##########...",
    "..#LLLLLLLLLL#..",
    "..#LMMMMMMMML#..",
    "..#LMM####MML#..",
    "..#LMM####MML#..",
    "..#LMMMMMMMML#..",
    "..#LLLLLLLLLL#..",
    "...##########...",
    "......#LL#......",
    "......#LL#......",
    ".......##.......",
    "................",
]

SHAPES = {"Penebas": SWORD, "Penyihir": FLAME, "Penjaga": SHIELD, "Penyembuh": CROSS}

PATH_PALETTE = {
    "Selidik": {"main": (120, 200, 240), "light": (200, 240, 255), "dark": (44, 104, 140)},
    "Kutil": {"main": (220, 180, 90), "light": (255, 224, 150), "dark": (140, 104, 40)},
    "Pulihkan": {"main": (120, 220, 140), "light": (190, 250, 200), "dark": (44, 122, 66)},
}

EYE = [
    "................",
    "................",
    "................",
    ".....######.....",
    "...##LLLLLL##...",
    "..#LLMMMMMMLL#..",
    ".#LLMM####MMLL#.",
    ".#LMM##MM##MML#.",
    ".#LMM##MM##MML#.",
    ".#LLMM####MMLL#.",
    "..#LLMMMMMMLL#..",
    "...##LLLLLL##...",
    ".....######.....",
    "................",
    "................",
    "................",
]

POUCH = [
    "................",
    "................",
    "......####......",
    ".....#LLLL#.....",
    "....#L#..#L#....",
    "....#L#..#L#....",
    "...#LLLLLLLL#...",
    "..#LMMMMMMMML#..",
    "..#LMMMMMMMML#..",
    "..#LMMMMMMMML#..",
    "..#LMMMMMMMML#..",
    "..#LMMMMMMMML#..",
    "...#LMMMMMML#...",
    "....########....",
    "................",
    "................",
]

LEAF = [
    "................",
    ".........#####..",
    ".......##LLLL#..",
    "......#LLLLLL#..",
    ".....#LLLLLL#...",
    "....#LLLLLL#....",
    "...#LLLLLL#.....",
    "..#LLLLLL#......",
    "..#LLLLL#.......",
    "..#LLLL#........",
    "...#LLL#........",
    "....#L#.........",
    "....#L#.........",
    "...#L#..........",
    "...#............",
    "................",
]

PATH_SHAPES = {"Selidik": EYE, "Kutil": POUCH, "Pulihkan": LEAF}


def draw(name: str, shape) -> Image.Image:
    colors = PALETTE.get(name) or PATH_PALETTE[name]
    lookup = {
        "#": (26, 26, 46, 255),
        "M": (*colors["main"], 255),
        "L": (*colors["light"], 255),
        "g": (*colors["dark"], 255),
    }
    im = Image.new("RGBA", (16, 16), T)
    px = im.load()
    assert px is not None
    for y, row in enumerate(shape):
        for x, ch in enumerate(row[:16]):
            if ch in lookup:
                px[x, y] = lookup[ch]
    return im


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, shape in SHAPES.items():
        path = os.path.join(OUT, f"job_{name.lower()}.png")
        draw(name, shape).save(path)
        print("wrote", path)
    for name, shape in PATH_SHAPES.items():
        path = os.path.join(OUT, f"path_{name.lower()}.png")
        draw(name, shape).save(path)
        print("wrote", path)

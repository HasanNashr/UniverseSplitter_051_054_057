"""Properti lingkungan dan efek animasi Vector Valley HD.

Memakai legenda lingkungan yang sama dengan art_tiles.py supaya satu huruf
selalu berarti satu warna di seluruh paket.
"""

import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
import art_tiles  # noqa: F401  (mendefinisikan legenda lingkungan)
import vvlib as V


def grid(rows):
    return [list(r) for r in rows]


def speckle(g, chars, seed, n=20, only=None):
    rnd = random.Random(seed)
    h, w = len(g), len(g[0])
    for _ in range(n):
        x, y = rnd.randrange(w - 1), rnd.randrange(h)
        if only and g[y][x] not in only:
            continue
        ch = rnd.choice(chars)
        g[y][x] = ch
        g[y][x + 1] = ch
    return g


# ------------------------------------------------------------------ bangunan


def house(seed=1):
    g = V.canvas(32, 32)
    V.rect(g, 1, 2, 30, 12, "x")
    for y in range(2, 14):
        if y % 5 == 4:
            for x in range(1, 31):
                g[y][x] = "X"
        elif (y // 5) % 2:
            for x in range(4, 31, 6):
                g[y][x] = "X"
        else:
            for x in range(1, 31, 6):
                g[y][x] = "X"
    V.rect(g, 1, 2, 30, 1, "R")
    V.rect(g, 0, 13, 32, 2, "W")
    V.rect(g, 2, 15, 28, 17, "i")
    for x in (2, 14, 28):
        V.rect(g, x, 15, 2, 17, "w")
    V.rect(g, 2, 15, 28, 1, "w")
    V.rect(g, 6, 19, 8, 13, "W")
    V.rect(g, 7, 20, 6, 12, "w")
    V.rect(g, 7, 20, 1, 12, "q")
    V.put(g, 12, 26, "y")
    V.rect(g, 19, 18, 8, 8, "W")
    V.rect(g, 20, 19, 6, 6, "b")
    V.put(g, 23, 21, "v")
    V.put(g, 24, 21, "v")
    speckle(g, ["I"], seed, 8, only=["i"])
    V.outline(g)
    return V.rows(g)


def stall(seed=2):
    g = V.canvas(32, 32)
    # kanopi bergaris
    V.rect(g, 1, 4, 30, 8, "i")
    for x in range(1, 31, 6):
        V.rect(g, x, 4, 3, 8, "r")
        V.rect(g, x, 4, 1, 8, "R")
    for x in range(1, 31):
        if (x // 6) % 2 == 0:
            g[11][x] = "R"
    # tiang
    for x in (2, 27):
        V.rect(g, x, 12, 2, 18, "w")
        V.rect(g, x, 12, 1, 18, "q")
    # meja
    V.rect(g, 3, 20, 26, 4, "w")
    V.rect(g, 3, 20, 26, 1, "q")
    V.rect(g, 3, 23, 26, 1, "W")
    V.rect(g, 5, 24, 3, 6, "W")
    V.rect(g, 24, 24, 3, 6, "W")
    # barang dagangan
    V.ellipse(g, 6, 16, 6, 5, "r")
    V.ellipse(g, 14, 17, 6, 4, "y")
    V.ellipse(g, 22, 16, 6, 5, "a")
    speckle(g, ["Y"], seed, 3, only=["y"])
    V.outline(g)
    return V.rows(g)


def gate(seed=3):
    g = V.canvas(32, 32)
    for x in (1, 26):
        V.rect(g, x, 6, 5, 25, "s")
        V.rect(g, x, 6, 1, 25, "Z")
        V.rect(g, x + 4, 6, 1, 25, "z")
        V.rect(g, x, 6, 5, 2, "Z")
    V.rect(g, 0, 0, 32, 6, "w")
    V.rect(g, 0, 0, 32, 2, "q")
    V.rect(g, 0, 5, 32, 1, "W")
    V.rect(g, 6, 3, 20, 2, "y")
    V.outline(g)
    return V.rows(g)


def tower(seed=4):
    g = V.canvas(32, 32)
    V.rect(g, 6, 8, 20, 23, "s")
    V.rect(g, 6, 8, 1, 23, "Z")
    V.rect(g, 25, 8, 1, 23, "z")
    for y in range(10, 31, 5):
        V.rect(g, 6, y, 20, 1, "S")
    V.rect(g, 4, 6, 24, 3, "Z")
    V.ellipse(g, 8, -6, 16, 14, "x")
    V.ellipse(g, 12, -2, 8, 8, "X")
    V.rect(g, 13, 18, 6, 13, "o")
    V.rect(g, 14, 19, 4, 12, "w")
    V.rect(g, 15, 22, 2, 4, "y")
    V.outline(g)
    return V.rows(g)


# ------------------------------------------------------------------ vegetasi


def autumn_tree(seed=5):
    g = V.canvas(32, 32)
    V.rect(g, 14, 20, 4, 10, "w")
    V.rect(g, 14, 20, 1, 10, "q")
    V.ellipse(g, 5, 3, 22, 16, "x")
    V.ellipse(g, 2, 9, 12, 11, "x")
    V.ellipse(g, 18, 9, 12, 11, "x")
    V.ellipse(g, 8, 1, 16, 10, "y")
    from art_tiles import shade_silhouette  # noqa: E402

    shade_silhouette(g, "x", "y", "X")
    speckle(g, ["X", "y"], seed, 20, only=["x"])
    V.outline(g)
    return V.rows(g)


def pine(seed=6):
    g = V.canvas(32, 32)
    V.rect(g, 14, 24, 4, 8, "w")
    for i, y in enumerate((2, 8, 14, 20)):
        half = 6 + i * 4
        V.ellipse(g, 16 - half, y, half * 2, 9, "m")
        V.ellipse(g, 16 - half + 2, y, half * 2 - 4, 5, "M")
    from art_tiles import shade_silhouette  # noqa: E402

    shade_silhouette(g, "m", "M", "M")
    V.outline(g)
    return V.rows(g)


def flower_bush(seed=7):
    from art_tiles import bush  # noqa: E402

    g = grid(bush(seed))
    speckle(g, ["p", "y"], seed, 14, only=["M", "m"])
    return V.rows(g)


def flower_pot():
    g = V.canvas(32, 32)
    V.ellipse(g, 10, 6, 12, 10, "m")
    speckle(g, ["p", "y"], 9, 8, only=["m"])
    V.rect(g, 11, 16, 10, 2, "X")
    V.ellipse(g, 9, 18, 14, 12, "x")
    V.ellipse(g, 11, 20, 10, 8, "X")
    V.outline(g)
    return V.rows(g)


# ------------------------------------------------------------------ perabot


def bench():
    g = V.canvas(32, 32)
    V.rect(g, 2, 14, 28, 4, "w")
    V.rect(g, 2, 14, 28, 1, "q")
    V.rect(g, 2, 17, 28, 1, "W")
    for x in (4, 25):
        V.rect(g, x, 18, 3, 10, "W")
        V.rect(g, x, 18, 1, 10, "w")
    V.rect(g, 6, 22, 20, 2, "w")
    V.outline(g)
    return V.rows(g)


def table():
    g = V.canvas(32, 32)
    V.ellipse(g, 4, 10, 24, 10, "w")
    V.ellipse(g, 6, 11, 20, 6, "q")
    V.rect(g, 8, 18, 3, 11, "W")
    V.rect(g, 21, 18, 3, 11, "W")
    V.put(g, 14, 13, "i")
    V.put(g, 17, 12, "y")
    V.outline(g)
    return V.rows(g)


def chair():
    g = V.canvas(32, 32)
    V.rect(g, 8, 6, 16, 4, "w")
    V.rect(g, 8, 6, 16, 1, "q")
    for x in (8, 22):
        V.rect(g, x, 10, 2, 8, "W")
    V.rect(g, 6, 16, 20, 4, "w")
    V.rect(g, 6, 16, 20, 1, "q")
    for x in (7, 23):
        V.rect(g, x, 20, 3, 9, "W")
    V.outline(g)
    return V.rows(g)


def chest():
    g = V.canvas(32, 32)
    V.rect(g, 4, 10, 24, 8, "w")
    V.rect(g, 4, 10, 24, 2, "q")
    V.rect(g, 4, 18, 24, 10, "w")
    V.rect(g, 4, 18, 24, 2, "W")
    V.rect(g, 4, 10, 2, 18, "q")
    V.rect(g, 26, 10, 2, 18, "W")
    V.rect(g, 13, 14, 6, 8, "g")
    V.rect(g, 14, 16, 4, 4, "G")
    V.put(g, 15, 18, "y")
    V.outline(g)
    return V.rows(g)


# ------------------------------------------------------------------ dekorasi


def sign():
    g = V.canvas(32, 32)
    V.rect(g, 14, 16, 4, 14, "w")
    V.rect(g, 14, 16, 1, 14, "q")
    V.rect(g, 3, 6, 26, 12, "W")
    V.rect(g, 4, 7, 24, 10, "w")
    for y in (9, 12):
        V.rect(g, 7, y, 18, 1, "q")
    V.outline(g)
    return V.rows(g)


def lantern():
    g = V.canvas(32, 32)
    V.rect(g, 14, 10, 4, 21, "w")
    V.rect(g, 14, 10, 1, 21, "q")
    V.rect(g, 12, 30, 8, 2, "W")
    V.rect(g, 9, 0, 14, 10, "y")
    V.rect(g, 10, 1, 12, 8, "Y")
    V.rect(g, 12, 3, 8, 4, "y")
    V.rect(g, 14, 4, 4, 2, "i")
    V.outline(g)
    return V.rows(g)


def statue():
    g = V.canvas(32, 32)
    V.rect(g, 6, 26, 20, 6, "S")
    V.rect(g, 8, 24, 16, 3, "s")
    V.ellipse(g, 11, 2, 10, 10, "s")
    V.rect(g, 12, 11, 8, 14, "s")
    V.rect(g, 10, 13, 3, 10, "s")
    V.rect(g, 19, 13, 3, 10, "s")
    V.rect(g, 12, 11, 1, 14, "Z")
    V.ellipse(g, 13, 4, 6, 5, "Z")
    V.outline(g)
    return V.rows(g)


def boulder(seed=8):
    from art_tiles import rock  # noqa: E402

    return rock(seed, 28, 16, 15)


# ------------------------------------------------------------------ efek


def water_anim(n=6):
    frames = []
    for i in range(n):
        g = V.canvas(32, 32, "u")
        for k in range(4):
            y = (k * 8 + i * 2) % 32
            V.rect(g, (i * 3 + k * 5) % 20, y, 8, 1, "v")
            V.rect(g, (i * 3 + k * 5 + 3) % 20, y + 1, 4, 1, "U")
        frames.append(V.rows(g))
    return frames


def grass_sway(n=4):
    frames = []
    for i in range(n):
        g = V.canvas(32, 32)
        lean = [0, 1, 2, 1][i % 4]
        for bx in (4, 10, 16, 22, 28):
            V.rect(g, bx, 12, 2, 20, "j")
            V.rect(g, bx, 12, 1, 20, "g")
            for k in range(4):
                V.put(g, bx + lean, 14 + k * 4, "G")
                V.put(g, bx + 1 + lean // 2, 12 + k * 4, "j")
        frames.append(V.rows(g))
    return frames


def lamp_flicker(n=4):
    frames = []
    for i in range(n):
        g = grid(lantern())
        glow = [(9, 4), (10, 5), (11, 3), (12, 5)][i % 4]
        for (x, y) in (glow, (glow[0] + 3, glow[1] + 1)):
            if g[y][x] == ".":
                g[y][x] = "Y" if i % 2 == 0 else "y"
        frames.append(V.rows(g))
    return frames


def crystal_glow(n=4):
    from art_tiles import crystal  # noqa: E402

    base = grid(crystal(glow=True))
    frames = []
    for i in range(n):
        g = [row[:] for row in base]
        rnd = random.Random(i)
        for _ in range(6 + i * 2):
            x, y = rnd.randrange(32), rnd.randrange(32)
            if g[y][x] == "!":
                g[y][x] = "c" if i % 2 else "!"
            elif g[y][x] == "c" and rnd.random() < 0.4:
                g[y][x] = "!"
        frames.append(V.rows(g))
    return frames


def falling_leaf(n=4):
    frames = []
    for i in range(n):
        g = V.canvas(32, 32)
        x = 22 - i * 3
        y = 4 + i * 6
        V.put(g, x, y, "y")
        V.put(g, x + 1, y, "Y")
        V.put(g, x, y + 1, "x")
        V.put(g, x + 2, y + 1, "X")
        frames.append(V.rows(g))
    return frames


# ------------------------------------------------------------------ rakitan


def build_props():
    jobs = [
        ("buildings", "buildings", [house(), stall(), gate(), tower()], "asset_pack/props/buildings/buildings.aseprite"),
        ("vegetation", "vegetation", [autumn_tree(), pine(), flower_bush(), flower_pot()], "asset_pack/props/vegetation/vegetation.aseprite"),
        ("furniture", "furniture", [bench(), table(), chair(), chest()], "asset_pack/props/furniture/furniture.aseprite"),
        ("decorations", "decorations", [sign(), lantern(), statue(), boulder()], "asset_pack/props/decorations/decorations.aseprite"),
    ]
    for name, tag, frames, out in jobs:
        V.write_animset("asset_pack/build/props", name, [{"tag": tag, "fps": 1, "loop": False, "frames": frames}], out)


def build_effects():
    jobs = [
        ("water_anim", "water", water_anim(), "asset_pack/effects/water/water_anim.aseprite", 8),
        ("grass_sway", "vegetation", grass_sway(), "asset_pack/effects/vegetation/grass_sway.aseprite", 6),
        ("lamp_flicker", "lighting", lamp_flicker(), "asset_pack/effects/lighting/lamp_flicker.aseprite", 8),
        ("crystal_glow", "lighting", crystal_glow(), "asset_pack/effects/lighting/crystal_glow.aseprite", 6),
        ("falling_leaf", "particles", falling_leaf(), "asset_pack/effects/particles/falling_leaf.aseprite", 8),
    ]
    for name, tag, frames, out, fps in jobs:
        V.write_animset("asset_pack/build/effects", name, [{"tag": tag, "fps": fps, "loop": True, "frames": frames}], out)


if __name__ == "__main__":
    build_props()
    build_effects()

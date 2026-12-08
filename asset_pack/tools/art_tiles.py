"""Tileset lingkungan Vector Valley HD.

Satu petak = 32x32 piksel aset (16x16 logis). Setiap tileset ditulis sebagai
deretan petak (satu petak = satu frame) dengan tag per kategori, lalu dibangun
menjadi .aseprite berlapis lewat assemble.lua.
"""

import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
import vvlib as V

V.legend(
    {
        "o": "ink", "O": "ink_soft",
        "g": "grass", "G": "grass_s", "j": "grass_d", "J": "grass_h",
        "d": "dirt", "D": "dirt_s", "f": "dirt_d", "F": "dirt_h",
        "s": "stone", "S": "stone_s", "z": "stone_d", "Z": "stone_h",
        "w": "wood", "W": "wood_s", "q": "wood_h",
        "x": "orange", "X": "orange_s", "r": "red", "R": "red_s",
        "y": "yellow", "Y": "yellow_h",
        "a": "teal", "A": "teal_s",
        "c": "crys", "C": "crys_s",
        "u": "water", "U": "water_s", "v": "water_h",
        "i": "ivory", "I": "ivory_s",
        "p": "pink", "P": "pink_s",
        "m": "moss", "M": "moss_d", "n": "moss",
        "b": "blue", "B": "blue_s",
        "l": "slate", "L": "slate_s",
        "!": "rune", "~": "lava", "^": "lava_s",
    }
)


def grid(rows):
    return [list(r) for r in rows]


def speckle(g, chars, seed, n=40, only=None):
    """Taburkan variasi warna di dalam area tertentu (deterministik), selalu
    berpasangan 2 px supaya tidak ada piksel menyendiri."""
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


def shade_silhouette(g, fill, light, dark, deep=None):
    """Terangkan tepi kiri-atas, gelapkan tepi kanan-bawah siluet."""
    h, w = len(g), len(g[0])
    for y in range(h):
        for x in range(w):
            if g[y][x] != fill:
                continue
            up = g[y - 1][x] if y > 0 else None
            left = g[y][x - 1] if x > 0 else None
            down = g[y + 1][x] if y + 1 < h else None
            right = g[y][x + 1] if x + 1 < w else None
            if up not in (fill, light, dark) or left not in (fill, light, dark):
                g[y][x] = light
            elif down not in (fill, light, dark) or right not in (fill, light, dark):
                g[y][x] = dark
    if deep:
        h2, w2 = len(g), len(g[0])
        for y in range(h2):
            for x in range(w2):
                if g[y][x] != dark:
                    continue
                if (y + 1 < h2 and g[y + 1][x] not in (fill, light, dark, deep)) or (
                    x + 1 < w2 and g[y][x + 1] not in (fill, light, dark, deep)
                ):
                    g[y][x] = deep
    return g


# ------------------------------------------------------------------ kampung


def tree(seed=7):
    g = V.canvas(32, 32)
    # batang + akar
    V.rect(g, 14, 18, 4, 12, "w")
    V.rect(g, 14, 18, 1, 12, "q")
    V.rect(g, 17, 18, 1, 12, "W")
    V.put(g, 13, 28, "w")
    V.put(g, 12, 29, "W")
    V.put(g, 18, 28, "W")
    V.put(g, 19, 29, "w")
    # tajuk: beberapa elips bertumpuk
    V.ellipse(g, 4, 2, 24, 15, "m")
    V.ellipse(g, 2, 7, 13, 12, "m")
    V.ellipse(g, 17, 7, 13, 12, "m")
    V.ellipse(g, 8, 0, 16, 10, "m")
    shade_silhouette(g, "m", "M", "M")
    # bintik daun
    speckle(g, ["M"], seed, 26, only=["m"])
    speckle(g, ["m"], seed + 1, 18, only=["M"])
    V.outline(g)
    return V.rows(g)


def bush(seed=11):
    g = V.canvas(32, 32)
    V.ellipse(g, 8, 14, 16, 12, "m")
    V.ellipse(g, 4, 18, 12, 10, "m")
    V.ellipse(g, 16, 18, 12, 10, "m")
    shade_silhouette(g, "m", "M", "M")
    speckle(g, ["p"], seed, 4, only=["M"])
    V.outline(g)
    return V.rows(g)


def fence():
    g = V.canvas(32, 32)
    for px in (2, 14, 26):
        V.rect(g, px, 10, 4, 18, "w")
        V.rect(g, px, 10, 1, 18, "q")
        V.rect(g, px + 3, 10, 1, 18, "W")
    V.rect(g, 0, 14, 32, 3, "w")
    V.rect(g, 0, 14, 32, 1, "q")
    V.rect(g, 0, 16, 32, 1, "W")
    V.rect(g, 0, 22, 32, 3, "w")
    V.rect(g, 0, 22, 32, 1, "q")
    V.rect(g, 0, 24, 32, 1, "W")
    V.outline(g)
    return V.rows(g)


def roof():
    g = V.canvas(32, 32, "x")
    for y in range(32):
        row = (y // 6) % 2
        g[y][0] = "X"
        for x in range(32):
            if y % 6 == 5:
                g[y][x] = "X"
            elif (x + (4 if row else 0)) % 8 == 0:
                g[y][x] = "X"
            elif y % 6 == 0:
                g[y][x] = "r"
    # rusuk atap gelap di kanan
    for y in range(32):
        g[y][31] = "R"
        g[y][30] = "X" if y % 6 not in (0, 5) else g[y][30]
    return V.rows(g)


def house_wall():
    g = V.canvas(32, 32, "i")
    # rangka kayu
    for x in (0, 1, 15, 16, 30, 31):
        for y in range(32):
            g[y][x] = "w"
    for y in (0, 1, 14, 15, 30, 31):
        for x in range(32):
            g[y][x] = "w"
    g[0][0] = g[0][31] = g[31][0] = g[31][31] = "o"
    # pintu di kiri, jendela di kanan
    V.rect(g, 4, 12, 10, 20, "W")
    V.rect(g, 5, 13, 8, 18, "w")
    V.rect(g, 5, 13, 1, 18, "q")
    V.put(g, 11, 22, "y")
    V.rect(g, 19, 5, 9, 9, "W")
    V.rect(g, 20, 6, 7, 7, "b")
    V.rect(g, 20, 6, 7, 1, "B")
    V.put(g, 23, 9, "v")
    V.put(g, 24, 9, "v")
    return V.rows(g)


def well():
    g = V.canvas(32, 32)
    # atap kecil
    V.ellipse(g, 6, 2, 20, 8, "x")
    V.rect(g, 7, 8, 18, 2, "X")
    for px in (7, 22):
        V.rect(g, px, 8, 3, 10, "w")
        V.rect(g, px, 8, 1, 10, "q")
    # dinding sumur
    V.ellipse(g, 5, 17, 22, 12, "s")
    for y in range(18, 30):
        for x in range(5, 27):
            if g[y][x] == "s" and (y % 4 == 0 or (x + (2 if (y // 4) % 2 else 0)) % 6 == 0):
                g[y][x] = "S"
    V.ellipse(g, 8, 16, 16, 6, "u")
    V.ellipse(g, 10, 16, 8, 3, "v")
    shade_silhouette(g, "s", "Z", "z")
    V.outline(g)
    return V.rows(g)


def lamp():
    g = V.canvas(32, 32)
    V.rect(g, 14, 6, 4, 24, "w")
    V.rect(g, 14, 6, 1, 24, "q")
    V.rect(g, 17, 6, 1, 24, "W")
    V.rect(g, 13, 28, 6, 3, "W")
    # lentera
    V.rect(g, 11, 0, 10, 8, "y")
    V.rect(g, 12, 1, 8, 6, "Y")
    V.rect(g, 13, 2, 6, 4, "y")
    V.put(g, 15, 3, "i")
    V.put(g, 16, 3, "i")
    V.outline(g)
    return V.rows(g)


def village():
    rnd = random.Random(3)
    tiles = [
        ("_", "rumput_a", V.ground("g", ["G", "j"], 1, 14)),
        ("_", "rumput_b", V.ground("g", ["G", "j", "J"], 2, 24)),
        ("_", "rumput_bunga", speckle(grid(V.ground("g", ["G", "j"], 3, 16)), ["p", "y"], 31, 10, only=["g"])),
        ("_", "jalan_tanah", V.ground("d", ["D", "f"], 4, 18)),
        ("_", "jalan_atas", None),
        ("_", "jalan_bawah", None),
        ("_", "jalan_kiri", None),
        ("_", "jalan_kanan", None),
        ("_", "batu_jalan", None),
        ("_", "pohon", tree()),
        ("_", "semak", bush()),
        ("_", "pagar", fence()),
        ("_", "atap_rumah", roof()),
        ("_", "dinding_rumah", house_wall()),
        ("_", "sumur", well()),
        ("_", "lampu", lamp()),
    ]
    # transisi jalan: tanah dengan pita rumput tidak rata di satu sisi
    for idx, side in ((4, "n"), (5, "s"), (6, "w"), (7, "e")):
        g = grid(V.ground("d", ["D", "f"], idx, 12))
        r2 = random.Random(idx)
        depth = [3 + r2.choice([0, 0, 1, 1, 2]) for _ in range(32)]
        for i, dp in enumerate(depth):
            for k in range(dp):
                if side == "n":
                    g[k][i] = "g"
                elif side == "s":
                    g[31 - k][i] = "g"
                elif side == "w":
                    g[i][k] = "g"
                else:
                    g[i][31 - k] = "g"
        # garis tepi rumput
        for i, dp in enumerate(depth):
            for k in (dp - 1, dp):
                if side == "n":
                    g[k][i] = "G"
                elif side == "s":
                    g[31 - k][i] = "G"
                elif side == "w":
                    g[i][k] = "G"
                else:
                    g[i][31 - k] = "G"
        tiles[idx] = (tiles[idx][0], tiles[idx][1], V.rows(g))
    # batu jalan (cobblestone)
    g = V.canvas(32, 32, "s")
    for y in range(32):
        for x in range(32):
            if y % 8 == 0 or (x + (4 if (y // 8) % 2 else 0)) % 8 == 0:
                g[y][x] = "S"
            elif y % 8 == 1:
                g[y][x] = "Z"
            elif y % 8 == 7:
                g[y][x] = "z"
    speckle(g, ["S", "Z"], 9, 30, only=["s"])
    tiles[8] = ("_", "batu_jalan", V.rows(g))

    frames = [t[2] for t in tiles]
    anims = [
        {"tag": "terrain", "fps": 1, "loop": False, "frames": frames[0:9]},
        {"tag": "objects", "fps": 1, "loop": False, "frames": frames[9:16]},
    ]
    return V.write_animset(
        "asset_pack/build/tilesets",
        "village_tileset",
        anims,
        "asset_pack/tilesets/village/village_tileset.aseprite",
    )


# ------------------------------------------------------------------ hutan


def small_tree(seed=5):
    g = V.canvas(32, 32)
    V.rect(g, 15, 20, 3, 10, "w")
    V.rect(g, 15, 20, 1, 10, "q")
    V.ellipse(g, 8, 8, 17, 14, "m")
    V.ellipse(g, 5, 14, 10, 9, "m")
    V.ellipse(g, 18, 14, 10, 9, "m")
    shade_silhouette(g, "m", "M", "M")
    speckle(g, ["M"], seed, 16, only=["m"])
    V.outline(g)
    return V.rows(g)


def rock(seed=6, w=24, h=14, y=18):
    g = V.canvas(32, 32)
    V.ellipse(g, (32 - w) // 2, y, w, h, "s")
    V.ellipse(g, (32 - w) // 2 + 4, y - 2, w - 8, h - 4, "s")
    shade_silhouette(g, "s", "Z", "z", deep="j")
    speckle(g, ["S"], seed, 12, only=["s"])
    V.outline(g)
    return V.rows(g)


def mushroom(seed=2):
    g = V.canvas(32, 32)
    V.rect(g, 14, 18, 4, 8, "I")
    V.rect(g, 14, 18, 1, 8, "i")
    V.ellipse(g, 7, 8, 18, 12, "r")
    V.ellipse(g, 9, 8, 14, 8, "R")
    speckle(g, ["i"], seed, 8, only=["R"])
    V.ellipse(g, 20, 22, 8, 5, "r")
    V.ellipse(g, 21, 22, 6, 3, "R")
    V.rect(g, 22, 26, 3, 4, "I")
    V.outline(g)
    return V.rows(g)


def log():
    g = V.canvas(32, 32)
    V.rect(g, 2, 16, 28, 10, "w")
    V.rect(g, 2, 16, 28, 3, "q")
    V.rect(g, 2, 24, 28, 2, "W")
    V.ellipse(g, 26, 16, 6, 10, "W")
    V.ellipse(g, 27, 18, 4, 6, "q")
    for x in range(4, 26, 5):
        V.rect(g, x, 19, 3, 1, "W")
    speckle(g, ["M"], 8, 6, only=["q"])
    V.outline(g)
    return V.rows(g)


def forest():
    floor = V.ground("n", ["M", "m"], 21, 22)
    floor2 = speckle(grid(V.ground("n", ["M", "m"], 22, 18)), ["p", "y"], 23, 3, only=["m"])
    path = V.ground("d", ["D", "f"], 24, 16)
    roots = V.canvas(32, 32, "n")
    for (x0, y0, w0) in ((5, 4, 24), (2, 12, 28), (7, 20, 22)):
        V.ellipse(roots, x0, y0, w0, 7, "w")
        V.ellipse(roots, x0 + 2, y0 + 1, w0 - 4, 4, "W")
    shade_silhouette(roots, "w", "q", "W")
    V.outline(roots)
    canopy = V.canvas(32, 32)
    V.ellipse(canopy, 0, 0, 32, 12, "M")
    for x in range(0, 32, 6):
        V.ellipse(canopy, x, 8, 8, 6, "M")
    V.outline(canopy, ch="O")

    tiles = [
        floor, floor2, V.rows(roots), tree(4), small_tree(), bush(12),
        mushroom(), log(), rock(6, 26, 14, 18), path,
        speckle(grid(V.ground("n", ["M"], 25, 10)), ["p", "y"], 26, 8, only=["n"]),
        V.rows(canopy),
    ]
    anims = [
        {"tag": "terrain", "fps": 1, "loop": False, "frames": tiles[0:3] + [tiles[8]] + [tiles[9]]},
        {"tag": "objects", "fps": 1, "loop": False, "frames": [tiles[3], tiles[4], tiles[5], tiles[6], tiles[7], tiles[10], tiles[11]]},
    ]
    return V.write_animset(
        "asset_pack/build/tilesets", "forest_tileset", anims,
        "asset_pack/tilesets/forest/forest_tileset.aseprite",
    )


# ------------------------------------------------------------------ danau


def reeds(seed=3):
    g = V.canvas(32, 32)
    rnd = random.Random(seed)
    for bx in (6, 12, 18, 24):
        h = rnd.randint(14, 24)
        V.rect(g, bx, 30 - h, 1, h, "m")
        V.rect(g, bx + 1, 32 - h, 1, h - 2, "M")
        V.ellipse(g, bx - 1, 28 - h, 4, 5, "w")
        V.ellipse(g, bx, 29 - h, 2, 3, "q")
        for k in range(3):
            V.put(g, bx + (k % 2), 30 - h + 4 + k * 3, "m")
    V.outline(g)
    return V.rows(g)


def lilypad():
    g = V.canvas(32, 32)
    V.ellipse(g, 6, 14, 20, 12, "m")
    V.ellipse(g, 8, 15, 16, 9, "M")
    V.rect(g, 15, 14, 3, 6, None)
    V.put(g, 16, 20, "p")
    V.put(g, 17, 19, "p")
    V.put(g, 16, 19, "y")
    V.outline(g)
    return V.rows(g)


def dock():
    g = V.canvas(32, 32, "u")
    for y in range(0, 32, 6):
        V.rect(g, 0, y, 32, 4, "w")
        V.rect(g, 0, y, 32, 1, "q")
        V.rect(g, 0, y + 3, 32, 1, "W")
    V.rect(g, 2, 0, 2, 32, "W")
    V.rect(g, 28, 0, 2, 32, "W")
    return V.rows(g)


def bridge():
    g = V.canvas(32, 32)
    for y in range(4, 28, 5):
        V.rect(g, 0, y, 32, 4, "w")
        V.rect(g, 0, y, 32, 1, "q")
    for x in (1, 30):
        V.rect(g, x, 2, 1, 28, "W")
        V.rect(g, x + (0 if x == 1 else -1), 2, 1, 28, "q")
    V.outline(g)
    return V.rows(g)


def water_tile(seed, foam=False):
    g = V.canvas(32, 32, "u")
    rnd = random.Random(seed)
    for _ in range(9):
        x, y = rnd.randrange(30), rnd.randrange(32)
        L = rnd.randint(3, 7)
        V.rect(g, x, y, L, 1, "v")
        V.rect(g, x + 1, y + 1, max(1, L - 2), 1, "U")
    if foam:
        V.rect(g, 0, 0, 32, 2, "v")
    return V.rows(g)


def lake():
    sand = V.ground("d", ["D", "F"], 41, 18)
    shore_n = grid(sand)
    for x in range(32):
        for y in range(0, 24):
            shore_n[y][x] = "u" if y > 3 else None
    shore_s = grid(sand)
    for x in range(32):
        for y in range(8, 32):
            shore_s[y][x] = "u" if y < 28 else None
    tiles = [
        sand, water_tile(1), water_tile(2), V.rows(shore_n), V.rows(shore_s),
        reeds(), lilypad(), rock(9, 20, 10, 22), dock(), bridge(),
        V.rows(grid(V.canvas(32, 32, "d"))), water_tile(3, foam=True),
    ]
    anims = [
        {"tag": "terrain", "fps": 1, "loop": False, "frames": [tiles[0], tiles[1], tiles[2], tiles[3], tiles[4], tiles[11]]},
        {"tag": "objects", "fps": 1, "loop": False, "frames": [tiles[5], tiles[6], tiles[7], tiles[8], tiles[9], tiles[10]]},
    ]
    return V.write_animset(
        "asset_pack/build/tilesets", "lake_tileset", anims,
        "asset_pack/tilesets/lake/lake_tileset.aseprite",
    )


# ------------------------------------------------------------------ gua


def cave_floor(seed):
    g = V.canvas(32, 32, "z")
    rnd = random.Random(seed)
    for _ in range(16):
        x, y = rnd.randrange(30), rnd.randrange(30)
        V.rect(g, x, y, rnd.randint(2, 5), 1, "S")
        V.put(g, x + 1, y + 1, "Z")
    return V.rows(g)


def cave_wall(seed=4):
    g = V.canvas(32, 32, "j")
    V.ellipse(g, 0, 0, 20, 14, "z")
    V.ellipse(g, 12, 6, 20, 16, "z")
    V.ellipse(g, 2, 16, 24, 16, "z")
    shade_silhouette(g, "z", "S", "j", deep="o")
    speckle(g, ["S"], seed, 10, only=["z"])
    V.outline(g)
    return V.rows(g)


def stalagmite(glow=False):
    g = V.canvas(32, 32)
    V.ellipse(g, 10, 18, 12, 13, "s")
    V.ellipse(g, 13, 6, 6, 14, "s")
    V.ellipse(g, 6, 24, 20, 7, "s")
    shade_silhouette(g, "s", "Z", "z", deep="j")
    V.rect(g, 2, 30, 28, 2, "j")
    V.outline(g)
    return V.rows(g)


def stalactite():
    g = V.canvas(32, 32)
    V.ellipse(g, 8, 0, 16, 10, "s")
    V.ellipse(g, 13, 0, 6, 16, "s")
    V.ellipse(g, 4, 0, 24, 6, "s")
    shade_silhouette(g, "s", "Z", "z", deep="j")
    V.outline(g)
    return V.rows(g)


def crystal(glow=False):
    g = V.canvas(32, 32)
    base, light, dark = ("c", "Y", "C") if not glow else ("c", "!", "C")
    V.ellipse(g, 12, 8, 8, 22, base)
    V.ellipse(g, 6, 16, 6, 14, base)
    V.ellipse(g, 20, 14, 6, 16, base)
    V.rect(g, 15, 10, 2, 18, light)
    shade_silhouette(g, base, light, dark)
    if glow:
        speckle(g, ["!"], 5, 8, only=[base])
    V.outline(g)
    return V.rows(g)


def pillar():
    g = V.canvas(32, 32)
    V.rect(g, 10, 2, 12, 28, "s")
    for y in range(2, 30, 5):
        V.rect(g, 10, y, 12, 1, "S")
    V.rect(g, 8, 0, 16, 4, "s")
    V.rect(g, 8, 28, 16, 4, "s")
    V.rect(g, 10, 2, 1, 28, "Z")
    V.rect(g, 21, 2, 1, 28, "z")
    V.rect(g, 8, 0, 1, 4, "Z")
    V.rect(g, 23, 0, 1, 4, "z")
    V.rect(g, 8, 28, 1, 4, "Z")
    V.rect(g, 23, 28, 1, 4, "z")
    V.outline(g)
    return V.rows(g)


def pit():
    g = V.canvas(32, 32, "z")
    V.ellipse(g, 3, 6, 26, 20, "o")
    V.ellipse(g, 5, 8, 22, 16, "j")
    V.ellipse(g, 8, 11, 16, 10, "o")
    return V.rows(g)


def glow_mushroom():
    g = V.canvas(32, 32)
    for (x, y, s) in ((6, 20, 1), (16, 14, 2), (24, 22, 1)):
        V.rect(g, x + 2, y + 4, 2, 6, "I")
        V.ellipse(g, x, y, 6 * s, 4 * s, "a")
        V.ellipse(g, x + 1, y, 4 * s, 2 * s, "A")
        V.put(g, x + 2, y + 1, "!")
    V.outline(g)
    return V.rows(g)


def lava_crack(seed=13):
    g = grid(cave_floor(seed))
    rnd = random.Random(seed)
    x = 4
    for y in range(0, 32):
        x = max(2, min(29, x + rnd.choice((-1, 0, 0, 1, 1))))
        g[y][x] = "~"
        g[y][x + 1] = "~"
        if y % 5 == 0:
            g[y][x - 1] = "^"
            g[y][x + 2] = "^"
    return V.rows(g)


def cave():
    tiles = [
        cave_floor(1), cave_floor(2), rock(14, 18, 10, 22), cave_wall(),
        stalagmite(), stalactite(), crystal(), crystal(glow=True),
        pillar(), pit(), glow_mushroom(), lava_crack(),
    ]
    anims = [
        {"tag": "terrain", "fps": 1, "loop": False, "frames": [tiles[0], tiles[1], tiles[2], tiles[3], tiles[9], tiles[11]]},
        {"tag": "objects", "fps": 1, "loop": False, "frames": [tiles[4], tiles[5], tiles[6], tiles[7], tiles[8], tiles[10]]},
    ]
    return V.write_animset(
        "asset_pack/build/tilesets", "cave_tileset", anims,
        "asset_pack/tilesets/cave/cave_tileset.aseprite",
    )


if __name__ == "__main__":
    village()
    forest()
    lake()
    cave()

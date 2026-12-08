"""Properti lingkungan hutan Vector Valley HD.

Enam properti 32x32 untuk menghias peta hutan di atas forest_tileset:
pohon tua berlubang, tunggul berakar, jamur merah besar, jamur biru
menyala, batu berlumut, dan akar melengkung di tanah.

Alur: grid teks 32x32 -> helper vvlib -> write_animset (strip PNG per
lapisan + plan.json + pratinjau). Perakitan ke .aseprite dilakukan
assemble.lua di luar berkas ini.
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
import art_tiles  # noqa: F401  (legenda lingkungan bersama)
import vvlib as V

# Huruf tambahan yang belum dipakai art_tiles.py; tiap material tetap
# maksimal tiga tingkat nilai (terang / dasar / gelap).
V.legend(
    {
        "N": "moss_s",
        "e": "blue_h",
        "E": "red_h",
        "H": "ivory_h",
    }
)

EMPTY = (None, ".")


def speckle(g, chars, seed, n=20, only=None):
    """Taburkan variasi warna deterministik, selalu berpasangan 2 px."""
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


def shade_mat(g, fill, light, dark, deep=None):
    """Terangkan tepi kiri-atas, gelapkan tepi kanan-bawah satu material.

    Material lain yang bersebelahan dianggap bagian dalam siluet, jadi
    bayangan tetap mengikuti bentuk gabungan, bukan tiap bahan terpisah.
    """
    h, w = len(g), len(g[0])
    for y in range(h):
        for x in range(w):
            if g[y][x] != fill:
                continue
            up = g[y - 1][x] if y > 0 else None
            left = g[y][x - 1] if x > 0 else None
            down = g[y + 1][x] if y + 1 < h else None
            right = g[y][x + 1] if x + 1 < w else None
            if up in EMPTY or left in EMPTY:
                g[y][x] = light
            elif down in EMPTY or right in EMPTY:
                g[y][x] = dark
    if deep:
        for y in range(h):
            for x in range(w):
                if g[y][x] != dark:
                    continue
                down = g[y + 1][x] if y + 1 < h else None
                right = g[y][x + 1] if x + 1 < w else None
                if down in EMPTY or right in EMPTY:
                    g[y][x] = deep
    return g


def finish(g, name):
    """Outline 1 px, lalu validasi lebar semua baris sebelum dikembalikan."""
    V.outline(g)
    return V.check(V.rows(g), V.W, name=name)


# ------------------------------------------------------------------ pohon


def pohon_berlubang(seed=31):
    """Pohon tua: batang berongga, akar melebar, dahan berdaun jarang."""
    g = V.canvas()
    # akar melebar dengan jari-jari terpisah
    V.rect(g, 7, 27, 19, 3, "w")
    V.rect(g, 4, 29, 6, 2, "w")
    V.rect(g, 14, 29, 5, 2, "w")
    V.rect(g, 23, 29, 6, 2, "w")
    # batang menebal ke bawah
    V.rect(g, 10, 18, 13, 10, "w")
    V.rect(g, 11, 11, 11, 8, "w")
    V.rect(g, 12, 6, 9, 6, "w")
    # dahan kiri dan kanan
    V.rect(g, 7, 10, 5, 2, "w")
    V.rect(g, 4, 8, 4, 2, "w")
    V.rect(g, 20, 9, 5, 2, "w")
    V.rect(g, 24, 7, 4, 2, "w")
    # tajuk jarang di kedua sudut atas
    V.ellipse(g, 1, 1, 8, 7, "m")
    V.ellipse(g, 24, 0, 7, 7, "m")
    # lumut menempel di batang
    V.ellipse(g, 10, 20, 4, 4, "m")
    V.ellipse(g, 20, 13, 4, 5, "m")
    shade_mat(g, "w", "q", "W")
    shade_mat(g, "m", "N", "M")
    # mata kayu kecil di atas lubang
    V.put(g, 16, 12, "o")
    V.put(g, 17, 12, "o")
    # lubang besar: cincin ink dengan rongga gelap
    V.ellipse(g, 13, 15, 7, 10, "o")
    V.ellipse(g, 14, 16, 5, 8, "O")
    return finish(g, "pohon_berlubang")


# ------------------------------------------------------------------ tunggul


def tunggul(seed=32):
    """Tunggul berakar dengan permukaan potongan bercincin."""
    g = V.canvas()
    # akar menjalar keluar
    V.rect(g, 5, 24, 5, 4, "w")
    V.rect(g, 2, 27, 5, 3, "w")
    V.rect(g, 22, 24, 5, 4, "w")
    V.rect(g, 25, 27, 5, 3, "w")
    V.rect(g, 11, 27, 4, 4, "w")
    V.rect(g, 18, 27, 4, 4, "w")
    # badan tunggul
    V.rect(g, 7, 14, 19, 14, "w")
    # serpihan kulit pecah di tepi atas
    V.rect(g, 8, 11, 2, 4, "w")
    V.rect(g, 22, 12, 2, 3, "w")
    shade_mat(g, "w", "q", "W")
    # permukaan potongan: cincin kayu
    V.ellipse(g, 5, 8, 23, 10, "W")
    V.ellipse(g, 7, 9, 19, 8, "q")
    V.ellipse(g, 11, 10, 11, 5, "w")
    V.put(g, 15, 11, "W")
    V.put(g, 16, 12, "W")
    V.rect(g, 16, 11, 1, 3, "W")
    # serat kulit di badan
    for y in range(18, 26, 3):
        V.put(g, 9, y, "W")
        V.put(g, 20, y + 1, "q")
    # mata kayu
    V.ellipse(g, 11, 18, 4, 5, "o")
    V.ellipse(g, 12, 19, 2, 3, "O")
    # lumut di tepi potongan
    V.ellipse(g, 5, 8, 6, 5, "m")
    V.ellipse(g, 22, 9, 6, 4, "m")
    shade_mat(g, "m", "N", "M")
    return finish(g, "tunggul")


# ------------------------------------------------------------------ jamur


def jamur_merah(seed=33):
    """Jamur merah besar: tudung lebar berbintik putih, batang tebal."""
    g = V.canvas()
    # batang tebal
    V.rect(g, 12, 14, 9, 16, "i")
    # tudung lebar
    V.ellipse(g, 2, 2, 28, 16, "r")
    # bintik putih
    V.ellipse(g, 4, 6, 5, 4, "i")
    V.ellipse(g, 13, 4, 5, 3, "i")
    V.ellipse(g, 22, 7, 5, 4, "i")
    V.ellipse(g, 9, 11, 3, 2, "i")
    V.ellipse(g, 19, 12, 3, 2, "i")
    V.ellipse(g, 25, 12, 3, 2, "i")
    # rok batang (cincin), batang digambar ulang di atasnya
    V.ellipse(g, 9, 19, 15, 6, "I")
    V.rect(g, 12, 19, 9, 6, "i")
    shade_mat(g, "r", "E", "R")
    shade_mat(g, "i", "H", "I")
    # rumput di kaki batang
    V.rect(g, 6, 27, 2, 5, "g")
    V.rect(g, 25, 28, 2, 4, "g")
    V.put(g, 8, 29, "G")
    V.put(g, 24, 30, "G")
    return finish(g, "jamur_merah")


def jamur_biru(seed=34):
    """Rumpun jamur biru menyala dengan percikan cahaya."""
    g = V.canvas()
    # jamur tengah (paling besar)
    V.rect(g, 14, 12, 4, 15, "i")
    V.ellipse(g, 10, 3, 13, 10, "b")
    # jamur kiri
    V.rect(g, 4, 20, 3, 9, "i")
    V.ellipse(g, 1, 14, 9, 7, "b")
    # jamur kanan
    V.rect(g, 24, 22, 3, 8, "i")
    V.ellipse(g, 22, 16, 9, 7, "b")
    # titik cahaya di tudung
    for x, y in ((12, 6), (18, 5), (15, 9), (4, 16), (7, 15), (25, 18), (28, 17)):
        V.put(g, x, y, "!")
    shade_mat(g, "b", "e", "B")
    shade_mat(g, "i", "H", "I")
    V.outline(g)
    # percikan cahaya di luar siluet (tanpa outline)
    for x, y in ((8, 11), (19, 1), (2, 12), (29, 14), (12, 29), (21, 29)):
        V.put(g, x, y, "!")
    for x, y in ((9, 30), (10, 31), (20, 30), (19, 31)):
        V.put(g, x, y, "a")
    return V.check(V.rows(g), V.W, name="jamur_biru")


# ------------------------------------------------------------------ batu


def batu_berlumut(seed=35):
    """Batu besar berlumut dengan retakan dan rerumputan di kaki."""
    g = V.canvas()
    # siluet batu tidak beraturan, baris demi baris: (y, x0, x1)
    span = [
        (12, 10, 22), (13, 8, 24), (14, 7, 25), (15, 6, 26), (16, 5, 27),
        (17, 4, 27), (18, 4, 28), (19, 3, 28), (20, 3, 29), (21, 2, 29),
        (22, 2, 29), (23, 2, 29), (24, 2, 29), (25, 3, 28), (26, 3, 28),
        (27, 5, 27), (28, 7, 26), (29, 10, 23),
    ]
    for y, x0, x1 in span:
        V.rect(g, x0, y, x1 - x0 + 1, 1, "s")
    # lumut menutup punggung kiri-atas
    for y, x0, x1 in span:
        if y <= 16:
            lebar = max(2, (x1 - x0 + 1) // 2)
            V.rect(g, x0, y, lebar, 1, "m")
    # lumut menjuntai di sisi kiri
    V.rect(g, 2, 20, 3, 3, "m")
    V.rect(g, 3, 23, 2, 2, "m")
    # retakan
    V.rect(g, 18, 14, 1, 6, "z")
    V.rect(g, 17, 19, 2, 1, "z")
    V.rect(g, 12, 20, 1, 4, "z")
    shade_mat(g, "s", "Z", "z")
    shade_mat(g, "m", "N", "M")
    # rumput di kaki
    V.rect(g, 8, 28, 2, 4, "g")
    V.rect(g, 22, 28, 2, 4, "g")
    return finish(g, "batu_berlumut")


# ------------------------------------------------------------------ akar


def akar_melengkung(seed=36):
    """Akar tebal melengkung: keluar dari tanah, melengkung, menanam lagi."""
    g = V.canvas()
    # pita akar: sumbu melengkung dengan tebal mengecil di puncak
    n = 29
    for i in range(n):
        x = 2 + i
        t = i / float(n - 1)
        y = 25 - int(round(17 * math.sin(math.pi * t)))
        th = 4 + int(round(3 * abs(math.cos(math.pi * t))))
        top = y - th // 2
        V.rect(g, x, top, 1, th, "w")
        # lumut menempel di punggung akar
        if 4 <= i <= 12 or 20 <= i <= 24:
            V.put(g, x, top, "m")
            if i % 3 == 0:
                V.put(g, x, top + 1, "m")
        # serat kayu di sisi bawah
        if i % 4 == 2:
            V.put(g, x, y + 1, "W")
    # akar kecil bercabang di kaki
    V.rect(g, 1, 23, 3, 3, "w")
    V.rect(g, 28, 22, 3, 4, "w")
    shade_mat(g, "w", "q", "W")
    shade_mat(g, "m", "N", "M")
    # gundukan tanah menutup ujung akar
    V.ellipse(g, 0, 25, 13, 8, "d")
    V.ellipse(g, 19, 25, 13, 8, "d")
    V.ellipse(g, 0, 27, 32, 6, "d")
    speckle(g, ["D", "f"], seed, 8, only=["d"])
    shade_mat(g, "d", "F", "f")
    return finish(g, "akar_melengkung")


# ------------------------------------------------------------------ rakitan

PROPERTIES = [
    ("pohon_berlubang", pohon_berlubang),
    ("tunggul", tunggul),
    ("jamur_merah", jamur_merah),
    ("jamur_biru", jamur_biru),
    ("batu_berlumut", batu_berlumut),
    ("akar_melengkung", akar_melengkung),
]


def build_forest():
    anims = [
        {"tag": name, "fps": 1, "loop": False, "frames": [make()]}
        for name, make in PROPERTIES
    ]
    return V.write_animset(
        "asset_pack/build/environment",
        "forest_environment",
        anims,
        "asset_pack/environment/forest/forest_environment.aseprite",
    )


if __name__ == "__main__":
    build_forest()

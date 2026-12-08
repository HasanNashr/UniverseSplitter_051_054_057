"""Properti lingkungan gua Vector Valley HD.

Enam properti 32x32 dibangun lewat pipeline vvlib menjadi
cave_environment.aseprite berlapis: stalagmit besar, tiang kristal, jamur
menyala, puing batu, altar kecil, dan kolam lava. Berbeda dari objek di
cave_tileset yang berupa petak kecil berulang, properti di sini adalah satu
objek besar yang berdiri sendiri di atas lantai gua.
"""

import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
import art_tiles  # noqa: F401  (mendaftarkan legenda lingkungan bersama)
import vvlib as V

# Huruf tambahan yang belum dipakai art_tiles.py.
V.legend(
    {
        "&": "crys_h",  # kristal terang
        "%": "crys_d",  # kristal gelap
        "e": "ember",   # percikan api lilin
        "h": "lava_h",  # lava paling panas
    }
)


def speckle(g, chars, seed, n=20, only=None):
    """Taburkan bintik deterministik berpasangan 2 px (tanpa piksel menyendiri)."""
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


def finish(g, name):
    """Kanvas -> baris teks; check memastikan semua baris sama panjang."""
    return V.check(V.rows(g), name=name)


# ------------------------------------------------------------------ gua


def stalagmit_besar(seed=31):
    """Stalagmit menjulang: menara batu tinggi dengan pundak dan dasar puing."""
    g = V.canvas(32, 32)
    # dasar puing yang lebar
    V.ellipse(g, 1, 24, 30, 8, "s")
    # menara utama meruncing ke atas
    for y in range(1, 30):
        half = 1 + (y - 1) * 6 // 28
        V.rect(g, 16 - half, y, half * 2 + 1, 1, "s")
    # pundak batu di kiri dan kanan (menempel menara supaya tak ada celah outline)
    V.ellipse(g, 5, 18, 10, 11, "s")
    V.ellipse(g, 18, 20, 10, 9, "s")
    # terang kiri-atas, gelap kanan-bawah
    art_tiles.shade_silhouette(g, "s", "Z", "z")
    # lapisan pertumbuhan mendatar
    for y in range(7, 27, 6):
        half = 1 + (y - 1) * 6 // 28
        for x in range(16 - half + 1, 16 + half, 3):
            V.put(g, x, y, "z")
    # bintik batu dan lumut di dasar
    speckle(g, ["Z"], seed, 8, only=["s"])
    for x, y in ((5, 28), (6, 29), (25, 28), (26, 29), (10, 30)):
        V.put(g, x, y, "m")
    V.outline(g)
    return finish(g, "stalagmit_besar")


def tiang_kristal(seed=32):
    """Tiang kristal ungu: pilar berfaset dengan serpihan di alasnya."""
    g = V.canvas(32, 32)
    # alas batu
    V.ellipse(g, 1, 25, 30, 7, "s")
    V.ellipse(g, 5, 25, 16, 3, "Z")
    V.ellipse(g, 6, 29, 16, 3, "z")
    # badan pilar
    V.rect(g, 11, 4, 10, 23, "c")
    # puncak meruncing
    for i, y in enumerate(range(0, 4)):
        w = 2 + i * 2
        V.rect(g, 16 - w // 2, y, w, 1, "c")
    # faset: terang di kiri, gelap di kanan
    V.rect(g, 12, 5, 2, 21, "&")
    V.rect(g, 19, 6, 2, 20, "%")
    # serpihan kristal menyilang di alas
    V.ellipse(g, 4, 16, 5, 11, "c")
    V.ellipse(g, 23, 15, 5, 13, "c")
    V.rect(g, 5, 18, 1, 7, "&")
    V.rect(g, 26, 17, 1, 9, "%")
    # kilau kecil pada faset
    for x, y in ((14, 7), (16, 11), (18, 23), (25, 18)):
        V.put(g, x, y, "&")
    V.outline(g)
    return finish(g, "tiang_kristal")


def jamur_menyala(seed=33):
    """Rumpun jamur bercahaya: tiga tudung berbeda ukuran di atas lumut."""
    g = V.canvas(32, 32)
    # hamparan lumut
    V.ellipse(g, 1, 27, 30, 5, "m")
    speckle(g, ["M"], seed, 14, only=["m"])
    # jamur kecil kiri
    V.rect(g, 5, 24, 2, 5, "I")
    V.rect(g, 5, 24, 1, 5, "i")
    V.ellipse(g, 2, 19, 9, 6, "a")
    V.ellipse(g, 3, 23, 7, 2, "A")
    V.put(g, 5, 20, "!")
    # jamur sedang kanan
    V.rect(g, 25, 20, 3, 9, "I")
    V.rect(g, 25, 20, 1, 9, "i")
    V.ellipse(g, 23, 16, 8, 6, "a")
    V.ellipse(g, 24, 20, 6, 2, "A")
    V.put(g, 25, 17, "!")
    V.put(g, 28, 18, "!")
    # jamur besar tengah
    V.rect(g, 13, 14, 4, 15, "I")
    V.rect(g, 13, 14, 1, 15, "i")
    V.ellipse(g, 7, 3, 17, 12, "a")
    V.ellipse(g, 8, 11, 15, 4, "A")
    for x, y in ((10, 5), (14, 4), (18, 6), (12, 8), (16, 8)):
        V.put(g, x, y, "!")
    V.outline(g)
    # spora melayang: titik cahaya, sengaja tanpa outline
    for x, y in ((3, 9), (20, 6), (28, 11), (6, 15), (30, 13)):
        V.put(g, x, y, "!")
    return finish(g, "jamur_menyala")


def puing_batu(seed=34):
    """Tumpukan puing: bongkahan bersudut, pecahan kecil, dan lumut di celah."""
    g = V.canvas(32, 32)
    # bongkahan belakang kiri
    V.ellipse(g, 2, 14, 16, 13, "s")
    # bongkahan kanan
    V.ellipse(g, 14, 18, 16, 12, "s")
    # bongkahan atas
    V.ellipse(g, 9, 7, 13, 12, "s")
    # pecahan kecil di kaki tumpukan
    V.ellipse(g, 1, 24, 10, 7, "s")
    V.ellipse(g, 17, 12, 11, 9, "s")
    V.ellipse(g, 5, 5, 8, 7, "s")
    # terang kiri-atas, gelap kanan-bawah
    art_tiles.shade_silhouette(g, "s", "Z", "z")
    # retakan pemisah bongkahan
    for x, y0, y1 in ((8, 15, 23), (19, 16, 26), (14, 9, 15)):
        V.rect(g, x, y0, 1, y1 - y0, "z")
    # bintik batu dan lumut
    speckle(g, ["Z"], seed, 10, only=["s"])
    for x, y in ((3, 26), (4, 27), (22, 24), (23, 25), (15, 8)):
        V.put(g, x, y, "m")
    V.outline(g)
    return finish(g, "puing_batu")


def altar_kecil(seed=35):
    """Altar batu kecil berukir: alas bertingkat, meja, dan rune bercahaya."""
    g = V.canvas(32, 32)
    # alas bawah
    V.rect(g, 3, 26, 26, 5, "s")
    V.rect(g, 3, 26, 26, 1, "Z")
    V.rect(g, 3, 30, 26, 1, "z")
    # tingkat tengah
    V.rect(g, 6, 21, 20, 5, "s")
    V.rect(g, 6, 21, 20, 1, "Z")
    V.rect(g, 6, 25, 20, 1, "z")
    # badan meja
    V.rect(g, 5, 15, 22, 6, "s")
    V.rect(g, 5, 15, 22, 1, "Z")
    V.rect(g, 5, 20, 22, 1, "z")
    # permukaan atas (proyeksi 3/4)
    V.ellipse(g, 5, 10, 22, 8, "s")
    V.ellipse(g, 6, 11, 17, 4, "Z")
    V.ellipse(g, 13, 13, 10, 2, "z")
    # panel ukir di depan
    V.rect(g, 10, 16, 12, 4, "z")
    for x, y in ((13, 17), (14, 18), (15, 17), (16, 18), (17, 17), (15, 19)):
        V.put(g, x, y, "!")
    # lilin kecil di kedua ujung permukaan
    for x in (7, 24):
        V.rect(g, x, 8, 2, 4, "s")
        V.put(g, x, 8, "Z")
        V.put(g, x, 7, "e")
    # bintik batu
    speckle(g, ["Z"], seed, 8, only=["s"])
    V.outline(g)
    return finish(g, "altar_kecil")


def kolam_lava(seed=36):
    """Kolam lava retak: bingkai batu, lelehan panas, dan retakan bercahaya."""
    g = V.canvas(32, 32)
    # bingkai batu
    V.ellipse(g, 1, 4, 30, 23, "s")
    # bibir terang di kiri-atas
    V.ellipse(g, 0, 3, 26, 19, "Z")
    # bibir dalam yang gelap
    V.ellipse(g, 3, 6, 26, 19, "z")
    # lelehan lava: tepi gelap -> panas -> inti terang
    V.ellipse(g, 4, 7, 24, 17, "^")
    V.ellipse(g, 6, 9, 20, 13, "~")
    V.ellipse(g, 9, 11, 13, 8, "h")
    # gelembung lava
    for x, y in ((8, 13), (20, 15), (14, 20), (18, 21), (11, 18), (23, 12)):
        V.put(g, x, y, "h")
    # retakan bercahaya di bingkai batu
    for pts in (
        ((2, 11), (2, 12), (3, 13)),
        ((29, 18), (28, 19), (28, 20)),
        ((12, 4), (13, 5), (14, 6)),
        ((17, 26), (17, 25), (16, 24)),
    ):
        for i, (x, y) in enumerate(pts):
            V.put(g, x, y, "^" if i < 2 else "z")
    # bintik batu (gelap, supaya tak ada sorot di tepi bawah yang gelap)
    speckle(g, ["z"], seed, 10, only=["s"])
    V.outline(g)
    return finish(g, "kolam_lava")


# ------------------------------------------------------------------ rakitan


def cave_environment():
    frames = [
        stalagmit_besar(),
        tiang_kristal(),
        jamur_menyala(),
        puing_batu(),
        altar_kecil(),
        kolam_lava(),
    ]
    anims = [{"tag": "environment", "fps": 1, "loop": False, "frames": frames}]
    return V.write_animset(
        "asset_pack/build/environment",
        "cave_environment",
        anims,
        "asset_pack/environment/cave/cave_environment.aseprite",
    )


if __name__ == '__main__':
    cave_environment()

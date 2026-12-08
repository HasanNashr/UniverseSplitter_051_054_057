"""Properti lingkungan danau Vector Valley HD.

Enam properti dekorasi 32x32 untuk tepi danau, dibangun dengan pipeline
vvlib yang sama seperti art_tiles.py/art_props.py:
grid teks 32x32 -> helper vvlib -> write_animset (strip PNG per lapisan +
plan.json + pratinjau). Perakitan ke .aseprite dilakukan orkestrator.

Dibedakan dari objek lake_tileset (gelagah, teratai, batu, dermaga, jembatan):
  - dermaga_panjang : ujung dermaga berpancang, bukan petak papan penuh
  - tiang_perahu    : tiang tambatan perahu dengan tali lilit dan pelampung
  - jaring_ikan     : jaring tergantung di antara dua tonggak
  - teratai_besar   : daun lebar berbunga besar, bukan teratai kecil
  - gelagah_rapat   : rumpun gelagah rapat, bukan empat batang jarang
  - batu_tepian     : batu pipih berlumut di garis air
"""

import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
import vvlib as V
from art_tiles import shade_silhouette, speckle  # noqa: F401  (legenda lingkungan ikut terdaftar)

# Huruf tambahan yang belum dipakai legenda art_tiles.
V.legend(
    {
        "e": "water_d",   # air dalam
        "h": "moss_s",    # lumut sedang
        "t": "leaf_d",    # daun gelap
        "H": "pink_h",    # kelopak terang
    }
)


# ------------------------------------------------------------------ dermaga


def dermaga_panjang(seed=21):
    """Ujung dermaga: dek papan memanjang ke bawah dengan dua tiang pancang."""
    g = V.canvas(32, 32)
    # dek papan 3 px per papan: terang - kayu - sambungan
    V.rect(g, 7, 10, 18, 22, "w")
    for x in range(7, 25, 3):
        V.rect(g, x, 10, 1, 22, "q")
        V.rect(g, x + 2, 10, 1, 22, "W")
    speckle(g, ["W"], seed, 6, only=["w"])
    # balok ujung melintang
    V.rect(g, 5, 8, 22, 3, "q")
    V.rect(g, 5, 10, 22, 1, "W")
    # tiang pancang kiri-kanan, menonjol melewati dek
    for x in (3, 25):
        V.rect(g, x, 2, 4, 30, "w")
        V.rect(g, x, 2, 1, 30, "q")
        V.rect(g, x + 3, 2, 1, 30, "W")
        V.rect(g, x - 1, 0, 6, 3, "q")
        V.rect(g, x - 1, 0, 6, 1, "W")
    # tali tambatan melingkar di dek
    V.ellipse(g, 12, 19, 8, 6, "i")
    V.ellipse(g, 13, 20, 6, 4, "I")
    V.put(g, 15, 21, "i")
    V.outline(g)
    # riak air di ujung dermaga (tanpa outline supaya tetap tipis)
    for (x, y, w) in ((10, 3, 5), (17, 4, 4), (12, 5, 6)):
        V.rect(g, x, y, w, 1, "v")
        V.put(g, x + 1, y + 1, "u")
    return V.rows(g)


# ------------------------------------------------------------------ tambatan


def tiang_perahu():
    """Tiang tambatan perahu: tiang kayu dengan tali lilit dan pelampung."""
    g = V.canvas(32, 32)
    # tiang
    V.rect(g, 13, 5, 5, 24, "w")
    V.rect(g, 13, 5, 1, 24, "q")
    V.rect(g, 17, 5, 1, 24, "W")
    # kepala tiang
    V.rect(g, 12, 3, 7, 3, "q")
    V.rect(g, 12, 3, 7, 1, "W")
    V.put(g, 15, 2, "q")
    # tali lilit
    for y in (10, 14):
        V.rect(g, 11, y, 9, 2, "i")
        V.rect(g, 11, y, 9, 1, "I")
    # ujung tali menjuntai ke pelampung
    V.rect(g, 19, 16, 2, 4, "i")
    V.put(g, 20, 17, "I")
    # pelampung kuning
    V.ellipse(g, 19, 19, 7, 6, "y")
    V.ellipse(g, 20, 20, 4, 3, "Y")
    V.put(g, 20, 22, "y")
    V.outline(g)
    # riak air di kaki tiang
    for x in (6, 20):
        V.rect(g, x, 28, 6, 1, "v")
        V.rect(g, x + 1, 29, 4, 1, "u")
        V.put(g, x + 2, 30, "e")
    return V.rows(g)


# ------------------------------------------------------------------ jaring


def jaring_ikan():
    """Jaring ikan tergantung di antara dua tonggak kayu."""
    g = V.canvas(32, 32)
    # tonggak kiri dan kanan
    for x in (1, 27):
        V.rect(g, x, 6, 4, 26, "w")
        V.rect(g, x, 6, 1, 26, "q")
        V.rect(g, x + 3, 6, 1, 26, "W")
        V.rect(g, x - 1, 4, 6, 3, "q")
        V.rect(g, x - 1, 4, 6, 1, "W")
    # tali atas
    V.rect(g, 4, 7, 24, 2, "i")
    V.rect(g, 4, 7, 24, 1, "I")
    # tali bawah + pelampung
    V.rect(g, 5, 26, 22, 1, "I")
    for x in range(6, 26, 5):
        V.ellipse(g, x, 27, 3, 3, "y")
        V.put(g, x + 1, 27, "Y")
    V.outline(g)
    # anyaman jaring: garis diagonal membentuk lubang berlian
    for y in range(10, 26):
        for x in range(6, 26):
            if (x + y) % 5 == 0 or (x - y) % 5 == 0:
                V.put(g, x, y, "i" if (x * 3 + y) % 4 == 0 else "I")
    # ikan tertangkap: badan, ekor bercabang, mata
    V.ellipse(g, 14, 15, 6, 4, "a")
    V.put(g, 18, 16, "o")
    V.put(g, 13, 16, "a")
    V.put(g, 12, 15, "A")
    V.put(g, 12, 17, "A")
    V.put(g, 11, 14, "A")
    V.put(g, 11, 18, "A")
    # ikan kecil tersangkut di bawah
    V.ellipse(g, 20, 20, 6, 3, "A")
    V.put(g, 24, 21, "o")
    return V.rows(g)


# ------------------------------------------------------------------ teratai


def teratai_besar():
    """Teratai besar: dua daun lebar dan satu bunga mekar."""
    g = V.canvas(32, 32)
    # daun belakang
    V.ellipse(g, 0, 17, 20, 12, "m")
    V.ellipse(g, 3, 19, 14, 7, "M")
    # daun depan
    V.ellipse(g, 10, 18, 21, 13, "m")
    V.ellipse(g, 12, 20, 17, 9, "M")
    V.rect(g, 19, 18, 3, 6, None)  # celah daun
    # urat daun
    for (x, y) in ((16, 24), (17, 26), (14, 27), (22, 25), (23, 27), (12, 25)):
        V.put(g, x, y, "M")
    # bunga: kelopak bawah-kanan (bayangan) dulu
    V.ellipse(g, 16, 9, 9, 8, "P")
    V.ellipse(g, 7, 10, 8, 7, "P")
    # kelopak utama
    V.ellipse(g, 12, 0, 9, 9, "p")
    V.ellipse(g, 4, 4, 9, 8, "p")
    V.ellipse(g, 17, 3, 9, 8, "p")
    V.ellipse(g, 8, 6, 9, 8, "p")
    V.ellipse(g, 14, 5, 9, 8, "p")
    # rim terang di sisi kiri-atas
    V.ellipse(g, 6, 4, 5, 4, "H")
    V.ellipse(g, 12, 1, 5, 3, "H")
    # garis pemisah kelopak
    for (x, y) in ((10, 3), (9, 4), (8, 5), (16, 2), (17, 3), (7, 8), (6, 9),
                   (19, 7), (20, 8), (11, 11), (12, 12), (16, 11), (17, 12)):
        V.put(g, x, y, "P")
    # inti bunga
    V.ellipse(g, 12, 7, 7, 5, "y")
    V.put(g, 13, 7, "Y")
    V.put(g, 14, 8, "Y")
    V.outline(g)
    return V.rows(g)


# ------------------------------------------------------------------ gelagah


def gelagah_rapat(seed=5):
    """Rumpun gelagah rapat dengan daun menyilang dan beberapa kepala."""
    g = V.canvas(32, 32)
    rnd = random.Random(seed)
    # pangkal rumpun
    V.ellipse(g, 2, 27, 28, 5, "M")
    V.ellipse(g, 5, 28, 22, 3, "m")
    for i, x in enumerate(range(5, 28, 3)):
        h = rnd.randint(13, 25)
        top = 31 - h
        # batang
        V.rect(g, x, top, 1, h, "m")
        if i % 2:
            V.rect(g, x + 1, top + 3, 1, h - 5, "M")
        # daun menyilang pendek
        for _ in range(rnd.randint(1, 2)):
            y = rnd.randint(top + 2, 29)
            d = rnd.choice((-1, 1))
            V.put(g, x + d, y, "g")
            V.put(g, x + 2 * d, y - 1, "J" if d < 0 else "t")
            V.put(g, x + 3 * d, y - 1, "j")
        # kepala gelagah di beberapa batang
        if i in (1, 4, 7):
            V.ellipse(g, x - 1, top - 3, 4, 6, "w")
            V.rect(g, x, top - 2, 1, 4, "q")
    V.outline(g)
    return V.rows(g)


# ------------------------------------------------------------------ batu tepian


def batu_tepian(seed=6):
    """Batu pipih berlumut di garis air danau."""
    # air dulu; batu digambar di kanvas terpisah supaya outline hanya
    # mengurung batu, bukan mengurung genangan air.
    water = V.canvas(32, 32)
    V.ellipse(water, 0, 24, 32, 8, "u")
    V.rect(water, 3, 26, 9, 1, "v")
    V.rect(water, 18, 28, 10, 1, "v")
    V.rect(water, 8, 30, 12, 1, "e")

    g = V.canvas(32, 32)
    # batu utama pipih
    V.ellipse(g, 1, 8, 29, 17, "s")
    V.ellipse(g, 5, 4, 20, 12, "s")
    V.ellipse(g, 8, 6, 14, 6, "Z")
    # kerikil di sisi
    V.ellipse(g, 25, 21, 6, 5, "s")
    V.ellipse(g, 1, 22, 5, 4, "s")
    shade_silhouette(g, "s", "Z", "z")
    speckle(g, ["S"], seed, 10, only=["s"])
    # lumut di punggung batu
    V.ellipse(g, 6, 9, 12, 6, "m")
    V.ellipse(g, 8, 10, 8, 3, "h")
    V.ellipse(g, 18, 13, 7, 4, "m")
    V.put(g, 19, 14, "M")
    V.outline(g)
    # tempel batu di atas air
    for y in range(32):
        for x in range(32):
            if g[y][x] is not None:
                water[y][x] = g[y][x]
    # buih tipis di luar garis batu
    for (x, y) in ((2, 24), (3, 25), (23, 25), (24, 26), (13, 26), (14, 27)):
        if water[y][x] == "u":
            water[y][x] = "v"
    return V.rows(water)


# ------------------------------------------------------------------ rakitan


PROPS = [
    ("dermaga_panjang", dermaga_panjang),
    ("tiang_perahu", tiang_perahu),
    ("jaring_ikan", jaring_ikan),
    ("teratai_besar", teratai_besar),
    ("gelagah_rapat", gelagah_rapat),
    ("batu_tepian", batu_tepian),
]


def build_environment():
    """Bangun lake_environment: 6 properti, satu frame per properti."""
    anims = []
    for name, fn in PROPS:
        frame = fn()
        V.check(frame, name=name)  # semua baris harus 32 karakter
        anims.append({"tag": name, "fps": 1, "loop": False, "frames": [frame]})
    return V.write_animset(
        "asset_pack/build/environment",
        "lake_environment",
        anims,
        "asset_pack/environment/lake/lake_environment.aseprite",
    )


if __name__ == "__main__":
    build_environment()

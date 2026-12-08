"""Lingkungan kampung Vector Valley HD - enam properti 32x32.

Properti: balai desa, toko obat, papan pengumuman, keranjang buah, kolam ikan,
dan ayunan taman. Semua digambar di kanvas 32x32 dengan pembantu vvlib, lalu
ditulis sebagai strip PNG per lapisan + plan.json; perakitan menjadi
asset_pack/environment/village/village_environment.aseprite dilakukan
assemble.lua (bukan di berkas ini).

Jalankan dari akar repo:
    python asset_pack/tools/env_village.py
"""

import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import art_tiles  # noqa: F401  (mendefinisikan legenda lingkungan)
import vvlib as V

# Huruf tambahan yang belum dipakai art_tiles.py: ramp emas, highlight ivory,
# dan highlight merah untuk dudukan ayunan.
V.legend(
    {
        "k": "gold", "K": "gold_s", "e": "gold_h",
        "E": "ivory_h",
        "h": "red_h",
    }
)


def line(g, x0, y0, x1, y1, ch):
    """Garis Bresenham 1 px (dipakai untuk kaki ayunan dan alu lumpang)."""
    dx, dy = abs(x1 - x0), abs(y1 - y0)
    sx = 1 if x0 < x1 else -1
    sy = 1 if y0 < y1 else -1
    err = dx - dy
    while True:
        V.put(g, x0, y0, ch)
        if x0 == x1 and y0 == y1:
            return
        e2 = 2 * err
        if e2 > -dy:
            err -= dy
            x0 += sx
        if e2 < dx:
            err += dx
            y0 += sy


# ------------------------------------------------------------------ bangunan


def balai_desa():
    """Aula desa: atap terakota berfinial emas, tiang kayu, panggung batu."""
    g = V.canvas(32, 32)

    # atap terakota: trapesium 11 baris dengan alur genteng
    for i in range(11):                       # y = 2..12
        y = 2 + i
        x0, x1 = 13 - i, 18 + i
        V.rect(g, x0, y, x1 - x0 + 1, 1, "x")
        if i % 3 == 2:                       # alur mendatar
            V.rect(g, x0, y, x1 - x0 + 1, 1, "X")
        else:                                # rusuk vertikal selang-seling
            for x in range(x0 + 2 + (i % 2), x1, 4):
                V.put(g, x, y, "X")
    V.rect(g, 13, 2, 6, 1, "R")               # bubungan
    V.rect(g, 2, 13, 28, 1, "X")              # tepi atap menjorok
    V.put(g, 15, 0, "e")                      # finial emas
    V.put(g, 16, 0, "k")
    V.put(g, 15, 1, "k")
    V.put(g, 16, 1, "K")

    # balok bawah atap
    V.rect(g, 2, 14, 28, 2, "w")
    V.rect(g, 2, 14, 28, 1, "q")
    V.rect(g, 2, 15, 28, 1, "W")

    # papan nama emas bergantung di balok
    V.put(g, 13, 15, "K")
    V.put(g, 18, 15, "K")
    V.rect(g, 12, 16, 8, 5, "K")
    V.rect(g, 13, 17, 6, 3, "k")
    V.put(g, 14, 18, "e")
    V.put(g, 15, 18, "K")
    V.put(g, 16, 18, "e")
    V.put(g, 17, 18, "K")

    # tiang depan
    for px in (4, 25):
        V.rect(g, px, 16, 3, 12, "w")
        V.rect(g, px, 16, 1, 12, "q")
        V.rect(g, px + 2, 16, 1, 12, "W")

    # pagar pembatas
    V.rect(g, 7, 24, 18, 2, "w")
    V.rect(g, 7, 24, 18, 1, "q")
    V.rect(g, 7, 25, 18, 1, "W")
    for x in (8, 13, 18, 23):
        V.rect(g, x, 22, 2, 6, "W")

    # panggung batu
    V.rect(g, 1, 28, 30, 3, "s")
    V.rect(g, 1, 28, 30, 1, "Z")
    V.rect(g, 1, 30, 30, 1, "z")
    for x in (6, 12, 18, 24):
        V.put(g, x, 29, "z")

    V.outline(g)
    return V.rows(g)


def botol(g, x, y, h, isi, gelap, terang, sumbat="w"):
    """Botol ramuan 3 px: isi, tepi kiri terang, tepi kanan gelap, sumbat."""
    V.rect(g, x, y, 3, h, isi)
    V.rect(g, x, y, 1, h, terang)
    V.rect(g, x + 2, y, 1, h, gelap)
    V.put(g, x + 1, y - 1, sumbat)


def toko_obat():
    """Lapak obat: kanopi teal, lemari botol ramuan, meja dan lumpang batu."""
    g = V.canvas(32, 32)

    # kanopi teal bergaris ivory dengan tepi bergerigi
    V.rect(g, 1, 2, 30, 6, "a")
    for x in range(2, 30, 6):
        V.rect(g, x, 2, 3, 6, "i")
    for x in range(1, 31):
        g[7][x] = "I" if x % 6 in (2, 3, 4) else "A"

    # tiang kanopi
    for px in (2, 28):
        V.rect(g, px, 7, 2, 21, "w")
        V.rect(g, px, 7, 1, 21, "q")
        V.rect(g, px + 1, 7, 1, 21, "W")

    # lemari ramuan
    V.rect(g, 5, 8, 16, 16, "w")              # rangka y=8..23
    V.rect(g, 6, 9, 14, 14, "W")              # interior
    V.rect(g, 6, 9, 14, 1, "q")
    V.rect(g, 6, 14, 14, 1, "q")              # rak atas
    V.rect(g, 6, 19, 14, 1, "q")              # rak bawah
    for x, isi, gelap in ((7, "r", "R"), (11, "a", "A"), (15, "c", "C")):
        botol(g, x, 11, 3, isi, gelap, "i")
    for x in (7, 11, 15):
        botol(g, x, 16, 3, "a", "A", "i")
    botol(g, 7, 16, 3, "y", "x", "Y")
    botol(g, 11, 16, 3, "c", "C", "i")

    # papan gantung bulat (emas) dengan lambang botol
    V.put(g, 24, 7, "K")                      # tali
    V.ellipse(g, 21, 8, 7, 7, "k")
    V.ellipse(g, 22, 9, 5, 5, "K")
    V.rect(g, 23, 10, 2, 3, "r")
    V.put(g, 23, 9, "w")
    V.put(g, 23, 10, "i")
    V.put(g, 24, 12, "R")

    # lumpang batu di meja
    V.ellipse(g, 21, 19, 6, 5, "s")
    V.ellipse(g, 22, 20, 4, 3, "S")
    line(g, 25, 16, 23, 20, "Z")

    # meja depan
    V.rect(g, 1, 24, 30, 3, "w")
    V.rect(g, 1, 24, 30, 1, "q")
    V.rect(g, 1, 26, 30, 1, "W")
    for px in (4, 25):
        V.rect(g, px, 27, 3, 4, "W")
        V.rect(g, px, 27, 1, 4, "w")

    V.outline(g)
    return V.rows(g)


# ------------------------------------------------------------------ dekorasi


def papan_pengumuman():
    """Papan pengumuman kayu besar: tiang, papan, dan kertas terpaku."""
    g = V.canvas(32, 32)

    # tiang
    for px in (5, 24):
        V.rect(g, px, 10, 3, 20, "w")         # y=10..29
        V.rect(g, px, 10, 1, 20, "q")
        V.rect(g, px + 2, 10, 1, 20, "W")

    # balok atas dan papan
    V.rect(g, 1, 1, 30, 3, "w")
    V.rect(g, 1, 1, 30, 1, "q")
    V.rect(g, 1, 3, 30, 1, "W")
    V.rect(g, 2, 4, 28, 18, "W")              # rangka papan y=4..21
    V.rect(g, 3, 5, 26, 16, "w")              # bidang papan
    V.rect(g, 3, 5, 26, 1, "q")

    # kertas terpaku: (x, y, lebar, tinggi)
    kertas = [(5, 7, 7, 8), (14, 6, 8, 7), (23, 8, 4, 9), (14, 15, 7, 5)]
    for (x, y, w, h) in kertas:
        V.rect(g, x, y, w, h, "i")
        V.rect(g, x, y, w, 1, "E")            # tepi atas terang
        V.rect(g, x, y, 1, h, "E")            # tepi kiri terang
        V.rect(g, x + w - 1, y, 1, h, "I")    # tepi kanan gelap
        V.rect(g, x, y + h - 1, w, 1, "I")    # tepi bawah gelap
        for ty in range(y + 3, y + h - 2, 2):  # baris tulisan
            V.rect(g, x + 2, ty, max(1, w - 4), 1, "I")
        V.put(g, x + w // 2, y - 1, "y")      # paku

    # segel lilin merah di kertas tengah
    V.rect(g, 19, 10, 2, 2, "r")
    V.put(g, 20, 11, "R")

    V.outline(g)
    return V.rows(g)


def keranjang_buah():
    """Keranjang anyaman berisi buah dengan pegangan melengkung."""
    g = V.canvas(32, 32)

    # pegangan anyaman (cincin) di belakang
    V.ellipse(g, 7, 2, 18, 16, "D")
    V.ellipse(g, 10, 5, 12, 13, None)
    art_tiles.shade_silhouette(g, "D", "d", "f")

    # buah di belakang bibir keranjang
    V.ellipse(g, 7, 9, 6, 7, "r")             # apel merah
    V.put(g, 8, 10, "i")
    V.put(g, 9, 8, "w")
    V.ellipse(g, 13, 10, 6, 6, "x")           # jeruk
    V.put(g, 14, 11, "y")
    V.ellipse(g, 19, 9, 6, 7, "y")            # pir kuning
    V.put(g, 20, 10, "Y")
    V.ellipse(g, 24, 10, 5, 6, "c")           # anggur
    V.put(g, 25, 11, "C")

    # badan keranjang: trapesium dengan anyaman kotak-kotak
    for y in range(16, 29):
        half = 12 - (y - 16) * 4 // 13
        x0, x1 = 16 - half, 15 + half
        for x in range(x0, x1 + 1):
            g[y][x] = "D" if ((x // 2) + (y // 2)) % 2 == 0 else "d"
    # bibir anyaman
    for x in range(4, 28):
        g[16][x] = "d" if (x // 2) % 2 else "D"
    V.rect(g, 4, 17, 24, 1, "D")
    # bayangan sisi kanan dan dasar
    for y in range(18, 28):
        half = 12 - (y - 16) * 4 // 13
        V.put(g, 15 + half, y, "f")
    V.rect(g, 7, 28, 18, 1, "f")

    V.outline(g)
    return V.rows(g)


def kolam_ikan():
    """Kolam batu kecil: bibir batu, air biru, ikan mas dan daun teratai."""
    g = V.canvas(32, 32)

    # bibir batu
    V.ellipse(g, 1, 7, 30, 23, "s")
    art_tiles.shade_silhouette(g, "s", "Z", "z")

    # air
    V.ellipse(g, 4, 10, 24, 17, "u")
    # bayangan air di tepi kanan-bawah
    for y in range(9, 28):
        for x in range(3, 29):
            if g[y][x] == "u":
                if (y + 1 < 32 and g[y + 1][x] not in ("u", "v", "U")) or (
                    x + 1 < 32 and g[y][x + 1] not in ("u", "v", "U")
                ):
                    g[y][x] = "U"

    # riak air
    V.rect(g, 8, 14, 4, 1, "v")
    V.rect(g, 17, 12, 3, 1, "v")
    V.rect(g, 12, 23, 5, 1, "v")
    V.put(g, 22, 20, "v")

    # ikan mas oranye
    V.ellipse(g, 11, 16, 7, 4, "x")
    V.rect(g, 8, 17, 3, 2, "X")               # ekor
    V.put(g, 13, 15, "X")                     # sirip
    V.put(g, 16, 17, "o")                     # mata
    V.put(g, 13, 17, "y")                     # sisik

    # ikan kecil kuning
    V.ellipse(g, 18, 21, 5, 3, "y")
    V.rect(g, 16, 22, 2, 1, "Y")
    V.put(g, 21, 22, "o")

    # daun teratai
    V.ellipse(g, 6, 20, 6, 4, "m")
    V.put(g, 8, 21, "p")
    V.put(g, 9, 22, "M")

    # bintik batu di bibir (deterministik)
    for y in range(32):
        for x in range(32):
            if g[y][x] == "s":
                if (x * 7 + y * 3) % 17 == 0:
                    g[y][x] = "S"
                elif (x * 5 + y * 11) % 19 == 0:
                    g[y][x] = "z"

    V.outline(g)
    return V.rows(g)


def ayunan():
    """Ayunan taman: rangka A kayu, dudukan merah, rantai bergantian."""
    g = V.canvas(32, 32)

    # balok atas
    V.rect(g, 3, 4, 26, 3, "w")
    V.rect(g, 3, 4, 26, 1, "q")
    V.rect(g, 3, 6, 26, 1, "W")

    # kaki A (2 px: kiri terang, kanan gelap)
    for (x0, y0, x1, y1) in ((7, 7, 2, 30), (7, 7, 12, 30), (24, 7, 19, 30), (24, 7, 28, 30)):
        line(g, x0, y0, x1, y1, "q")
        line(g, x0 + 1, y0, x1 + 1, y1, "W")

    # rantai
    for x in (11, 20):
        for y in range(7, 20, 2):
            V.put(g, x, y, "i")
            V.put(g, x, y + 1, "I")

    # dudukan
    V.rect(g, 8, 20, 16, 3, "r")
    V.rect(g, 8, 20, 16, 1, "h")
    V.rect(g, 8, 22, 16, 1, "R")

    V.outline(g)
    return V.rows(g)


# ------------------------------------------------------------------ rakitan


def village_environment():
    """Bangun keenam properti menjadi satu lembar lingkungan kampung."""
    frames = [
        balai_desa(),
        toko_obat(),
        papan_pengumuman(),
        keranjang_buah(),
        kolam_ikan(),
        ayunan(),
    ]
    for i, f in enumerate(frames):
        V.check(f, 32, name="village_%d" % i)
    anims = [{"tag": "environment", "fps": 1, "loop": False, "frames": frames}]
    return V.write_animset(
        "asset_pack/build/environment",
        "village_environment",
        anims,
        "asset_pack/environment/village/village_environment.aseprite",
    )


if __name__ == "__main__":
    village_environment()

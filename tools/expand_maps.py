"""Perluas peta Vector Valley selain kampung, dengan inti lama 15x10 tetap utuh.

Setiap peta diperbesar ke ukuran baru; inti lama ditempel di (0,0) apa adanya
sehingga semua koordinat NPC, portal, peti, gerbang, dan tes lama tetap valid.
Wilayah baru dirancang per region (hutan, danau, gua, reruntuhan, menara,
pasar, pelabuhan) dan disambung lewat celah di tepi inti lama.

Pemakaian:
    python tools/expand_maps.py                 # pratinjau ASCII semua peta
    python tools/expand_maps.py --map 1         # satu peta
    python tools/expand_maps.py --apply         # tulis ke game_wasm/src/world.rs

Setelah --apply wajib menjalankan:
    python tools/validate_maps.py
    cd game_wasm && cargo test
"""

import argparse
import os
import random
import re
import sys

BASE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(BASE)
WORLD = os.path.join(ROOT, "game_wasm", "src", "world.rs")

# Tile: 0 rumput, 1 pohon/dinding, 2 es, 3 angin, 4 rumput tinggi, 5 jalan,
# 6 air, 7 bunga, 8 lantai reruntuhan, 9 lapak, 10 dermaga, 11 pasir.
LEGEND = {0: ".", 1: "#", 2: "*", 3: "~", 4: ",", 5: "=", 6: "w", 7: "f", 8: ":", 9: "S", 10: "D", 11: "s"}

# Ukuran baru per peta (inti lama 15x10 tetap di pojok kiri atas).
SIZES = {1: (64, 48), 2: (64, 48), 3: (64, 48), 4: (64, 48), 5: (40, 32), 6: (48, 32), 7: (48, 32)}


class Canvas:
    def __init__(self, w, h, fill):
        self.w, self.h = w, h
        self.g = [[fill for _ in range(w)] for _ in range(h)]

    def set(self, x, y, v):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.g[y][x] = v

    def get(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.g[y][x]
        return 1

    def rect(self, x, y, w, h, v):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.set(xx, yy, v)

    def ellipse(self, cx, cy, rx, ry, v):
        for yy in range(cy - ry, cy + ry + 1):
            for xx in range(cx - rx, cx + rx + 1):
                dx = (xx - cx) / max(rx, 1)
                dy = (yy - cy) / max(ry, 1)
                if dx * dx + dy * dy <= 1.0:
                    self.set(xx, yy, v)

    def ring(self, cx, cy, rx, ry, v, thick=1):
        for _ in range(thick):
            for yy in range(cy - ry, cy + ry + 1):
                for xx in range(cx - rx, cx + rx + 1):
                    dx = (xx - cx) / max(rx, 1)
                    dy = (yy - cy) / max(ry, 1)
                    d = dx * dx + dy * dy
                    if 0.72 <= d <= 1.0:
                        self.set(xx, yy, v)
            rx += 1
            ry += 1

    def line(self, x0, y0, x1, y1, v, width=1):
        dx, dy = abs(x1 - x0), -abs(y1 - y0)
        sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
        err = dx + dy
        x, y = x0, y0
        half = width // 2
        while True:
            self.rect(x - half, y - half, width, width, v)
            if x == x1 and y == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x += sx
            if e2 <= dx:
                err += dx
                y += sy

    def polyline(self, points, v, width=1):
        for (x0, y0), (x1, y1) in zip(points, points[1:]):
            self.line(x0, y0, x1, y1, v, width)

    def scatter(self, rng, x, y, w, h, v, n, allowed=None):
        for _ in range(n):
            xx = rng.randrange(x, x + w)
            yy = rng.randrange(y, y + h)
            if allowed is None or self.get(xx, yy) in allowed:
                self.set(xx, yy, v)

    def frame(self, v=1):
        for x in range(self.w):
            self.set(x, 0, v)
            self.set(x, self.h - 1, v)
        for y in range(self.h):
            self.set(0, y, v)
            self.set(self.w - 1, y, v)

    def frame_extension(self, core_w=15, core_h=10, v=1):
        """Tutup hanya tepi wilayah baru; tepi inti lama (portal) tidak disentuh."""
        for x in range(core_w, self.w):
            self.set(x, 0, v)
        for y in range(core_h, self.h):
            self.set(0, y, v)
        for x in range(self.w):
            self.set(x, self.h - 1, v)
        for y in range(self.h):
            self.set(self.w - 1, y, v)


def paste_core(cv, core):
    for y, row in enumerate(core):
        for x, v in enumerate(row):
            cv.set(x, y, v)


def open_border(cv, side, start, end, tile):
    """Buka tepi inti lama (baris/kolom ke-9/14) agar menyambung ke wilayah baru."""
    for i in range(start, end + 1):
        if side == "south":
            cv.set(i, 9, tile)
        elif side == "east":
            cv.set(14, i, tile)


def dims_of(core):
    return len(core[0]), len(core)


# --------------------------------------------------------------------- peta

def build_forest(core, w, h, rng):
    cv = Canvas(w, h, 0)
    paste_core(cv, core)

    # Jalan utama dari kampung menyusuri hutan lalu berputar ke timur.
    cv.polyline([(7, 10), (7, 15), (13, 18), (22, 21), (26, 27), (20, 32), (12, 35), (10, 42)], 5, 2)
    cv.polyline([(22, 21), (32, 19), (40, 22), (46, 28), (48, 36), (40, 41), (30, 40), (26, 33)], 5, 2)
    # Jalur utara (strip timur) yang turun menyambung ke hutan selatan.
    cv.polyline([(15, 5), (24, 6), (33, 4), (42, 7), (49, 5)], 5, 2)
    cv.polyline([(33, 4), (34, 10), (32, 13), (30, 17)], 5, 2)

    # Rumpun pohon besar dengan celah alami.
    for (cx, cy, rx, ry) in [(24, 8, 6, 3), (6, 24, 4, 5), (36, 30, 6, 4), (55, 20, 5, 6),
                            (18, 42, 6, 4), (52, 44, 7, 3), (44, 13, 5, 4), (58, 34, 5, 5)]:
        cv.ellipse(cx, cy, rx, ry, 1)
    # Kolam kecil dengan gelagah.
    cv.ellipse(48, 16, 6, 4, 6)
    cv.ring(48, 16, 7, 5, 4)
    # Padang bunga di tengah barat.
    cv.ellipse(14, 26, 4, 3, 7)
    cv.ellipse(14, 26, 2, 1, 0)
    # Reruntuhan batu di selatan, pintu masuk dari jalan.
    cv.rect(28, 36, 8, 6, 1)
    cv.rect(29, 37, 6, 4, 8)
    cv.rect(31, 41, 2, 1, 8)
    # Rumput tinggi menyebar di tepi jalur.
    cv.scatter(rng, 2, 10, w - 4, h - 12, 4, 140, allowed=(0,))
    cv.scatter(rng, 2, 10, w - 4, h - 12, 7, 40, allowed=(0,))
    open_border(cv, "south", 6, 7, 0)
    open_border(cv, "east", 4, 5, 0)
    cv.frame_extension()
    return cv


def build_lake(core, w, h, rng):
    cv = Canvas(w, h, 2)
    paste_core(cv, core)

    # Padang es dengan bercak rumput dan retakan.
    for _ in range(36):
        cx, cy = rng.randrange(16, w - 2), rng.randrange(2, h - 2)
        cv.ellipse(cx, cy, rng.randrange(1, 4), rng.randrange(1, 3), 0)
    # Danau besar dengan pulau es dan pesisir berumput.
    cv.ellipse(36, 30, 20, 13, 6)
    cv.ellipse(22, 22, 10, 7, 2)
    cv.ellipse(44, 20, 7, 5, 2)
    cv.ellipse(30, 38, 8, 5, 2)
    cv.ellipse(52, 36, 6, 4, 2)
    # Jalan pesisir yang mengelilingi danau.
    cv.polyline([(10, 10), (14, 16), (20, 19), (24, 14), (32, 12), (42, 13), (48, 16), (52, 22)], 5, 2)
    cv.polyline([(52, 22), (52, 30), (48, 38), (40, 41), (30, 44), (20, 42), (12, 38)], 5, 2)
    cv.polyline([(12, 38), (8, 30), (8, 18), (10, 10)], 5, 2)
    # Jembatan es di atas air.
    cv.line(20, 19, 28, 25, 5, 2)
    cv.line(44, 26, 48, 32, 5, 2)
    # Pulau kecil bertabur bunga.
    cv.ellipse(34, 24, 3, 2, 0)
    cv.ellipse(34, 24, 1, 1, 7)
    # Pesisir gelagah dan bunga.
    cv.ring(36, 30, 21, 14, 4)
    cv.scatter(rng, 16, 2, w - 18, h - 4, 7, 70, allowed=(2, 0))
    cv.scatter(rng, 16, 2, w - 18, h - 4, 4, 60, allowed=(2, 0))
    # Rumpun pohon jarang di tepi es.
    for (cx, cy, rx, ry) in [(52, 10, 4, 3), (20, 6, 3, 2), (54, 44, 4, 2), (12, 44, 3, 2)]:
        cv.ellipse(cx, cy, rx, ry, 1)
        cv.ellipse(cx, cy, max(rx - 1, 1), max(ry - 1, 1), 0)
    open_border(cv, "south", 10, 11, 2)
    open_border(cv, "east", 5, 6, 0)
    cv.frame_extension()
    return cv


def build_cave(core, w, h, rng):
    cv = Canvas(w, h, 1)
    paste_core(cv, core)

    # Ruang-ruang gua diukir dari dinding, disambung lorong.
    for (cx, cy, rx, ry) in [(10, 22, 7, 5), (24, 18, 6, 4), (36, 26, 9, 6), (50, 20, 7, 5),
                            (22, 36, 8, 5), (40, 38, 7, 4), (54, 34, 6, 5), (30, 44, 10, 3)]:
        cv.ellipse(cx, cy, rx, ry, 2)
    cv.polyline([(3, 10), (3, 18), (10, 22), (18, 20), (24, 18), (32, 24), (36, 26), (44, 22), (50, 20)], 2, 3)
    cv.polyline([(36, 26), (34, 32), (28, 36), (22, 36), (18, 40), (26, 44)], 2, 3)
    cv.polyline([(36, 26), (44, 30), (50, 32), (54, 34), (52, 38), (44, 38)], 2, 3)
    cv.polyline([(15, 6), (22, 8), (28, 12), (24, 18)], 2, 3)
    # Kolam bawah tanah dan dinding lembap.
    cv.ellipse(46, 28, 4, 2, 6)
    cv.ellipse(16, 38, 3, 2, 6)
    # Kristal (bunga) di ruang tengah dan zona angin sempit.
    cv.scatter(rng, 2, 10, w - 4, h - 12, 7, 50, allowed=(2,))
    cv.scatter(rng, 2, 10, w - 4, h - 12, 8, 26, allowed=(2,))
    cv.scatter(rng, 2, 10, w - 4, h - 12, 3, 30, allowed=(2,))
    open_border(cv, "south", 3, 4, 0)
    open_border(cv, "east", 6, 7, 2)
    cv.frame_extension()
    return cv


def build_ruins(core, w, h, rng):
    cv = Canvas(w, h, 1)
    paste_core(cv, core)

    # Ruang-ruang batu acak yang tidak bertumpuk, lalu lorong penghubung.
    rooms = []
    for _ in range(900):
        rw, rh = rng.randrange(4, 10), rng.randrange(3, 8)
        x, y = rng.randrange(17, w - rw - 2), rng.randrange(2, h - rh - 2)
        if any(not (x + rw + 1 < rx or rx + rrw + 1 < x or y + rh + 1 < ry or ry + rrh + 1 < y)
               for (rx, ry, rrw, rrh) in rooms):
            continue
        rooms.append((x, y, rw, rh))
        if len(rooms) >= 16:
            break
    for (x, y, rw, rh) in rooms:
        cv.rect(x, y, rw, rh, 8)
    centers = [(x + rw // 2, y + rh // 2) for (x, y, rw, rh) in rooms]
    for i in range(1, len(centers)):
        (ax, ay), (bx, by) = centers[i - 1], centers[i]
        cv.line(ax, ay, bx, ay, 5, 2)
        cv.line(bx, ay, bx, by, 5, 2)
    # Beberapa lingkaran tambahan supaya tidak hanya satu rantai.
    for _ in range(6):
        (ax, ay), (bx, by) = rng.choice(centers), rng.choice(centers)
        cv.line(ax, ay, bx, ay, 5, 2)
        cv.line(bx, ay, bx, by, 5, 2)
    # Sambung bukaan inti lama ke ruang terdekat.
    for (ox, oy) in [(11, 10), (15, 7)]:
        nx, ny = min(centers, key=lambda p: abs(p[0] - ox) + abs(p[1] - oy))
        cv.line(ox, oy, nx, oy, 5, 2)
        cv.line(nx, oy, nx, ny, 5, 2)
    # Saluran air dan pilar di ruang besar.
    for (x, y, rw, rh) in rooms:
        if rw >= 7:
            cv.line(x + 1, y + rh - 2, x + rw - 2, y + rh - 2, 6, 1)
        if rw >= 6 and rh >= 5:
            for (px, py) in [(x + 2, y + 2), (x + rw - 3, y + 2), (x + 2, y + rh - 3), (x + rw - 3, y + rh - 3)]:
                cv.set(px, py, 1)
    cv.scatter(rng, 17, 2, w - 19, h - 4, 7, 80, allowed=(8,))
    cv.scatter(rng, 17, 2, w - 19, h - 4, 5, 40, allowed=(8,))
    open_border(cv, "south", 11, 12, 5)
    open_border(cv, "east", 7, 7, 5)
    cv.frame_extension()
    return cv


def build_tower(core, w, h, rng):
    cv = Canvas(w, h, 8)
    paste_core(cv, core)

    # Aula prisma: dinding melingkar dengan empat celah.
    cv.ellipse(26, 20, 11, 8, 1)
    cv.ellipse(26, 20, 9, 6, 8)
    for (x, y, ww, hh) in [(25, 12, 2, 2), (25, 26, 2, 2), (15, 19, 2, 2), (37, 19, 2, 2)]:
        cv.rect(x, y, ww, hh, 8)
    # Kamar samping dengan pintu.
    for (x, y, rw, rh) in [(16, 4, 6, 4), (32, 4, 5, 4), (16, 28, 6, 3), (32, 28, 5, 3)]:
        cv.rect(x, y, rw, rh, 8)
        cv.rect(x, y, rw, 1, 1)
        cv.rect(x, y + rh - 1, rw, 1, 1)
        cv.rect(x, y, 1, rh, 1)
        cv.rect(x + rw - 1, y, 1, rh, 1)
        cv.set(x + rw // 2, y + rh - 1, 8)
    # Taman prisma: kolam cermin dan kristal.
    cv.ellipse(26, 20, 3, 2, 6)
    cv.ellipse(9, 24, 4, 3, 6)
    cv.ellipse(35, 8, 3, 2, 6)
    cv.polyline([(5, 11), (5, 20), (12, 24), (19, 21), (23, 18)], 5, 2)
    cv.polyline([(33, 16), (36, 20), (34, 26), (26, 27)], 5, 2)
    cv.polyline([(20, 6), (26, 6), (26, 12)], 5, 2)
    cv.scatter(rng, 16, 2, w - 18, h - 4, 7, 50, allowed=(8,))
    cv.scatter(rng, 16, 2, w - 18, h - 4, 1, 40, allowed=(8,))
    open_border(cv, "south", 5, 6, 8)
    open_border(cv, "east", 5, 5, 8)
    cv.frame_extension()
    return cv


def build_market(core, w, h, rng):
    cv = Canvas(w, h, 0)
    paste_core(cv, core)

    # Taman timur laut: kolam hias, rumpun pohon, dan jalur dari pasar lama.
    cv.ellipse(28, 4, 4, 2, 6)
    cv.ring(28, 4, 5, 3, 7)
    for (cx, cy) in [(38, 3), (44, 7), (20, 4), (34, 8)]:
        cv.ellipse(cx, cy, 2, 2, 1)
        cv.ellipse(cx, cy, 1, 1, 0)
    cv.polyline([(15, 8), (20, 6), (26, 7), (32, 5), (38, 6), (44, 8)], 5, 2)
    cv.polyline([(32, 5), (32, 10), (30, 12)], 5, 2)
    # Alun-alun pasar besar dengan deretan lapak.
    cv.rect(18, 12, 24, 14, 5)
    cv.rect(21, 15, 18, 8, 0)
    for x in range(20, 40, 4):
        cv.rect(x, 13, 2, 2, 9)
        cv.rect(x, 23, 2, 2, 9)
    # Kolam hias dan taman.
    cv.ellipse(34, 28, 5, 3, 6)
    cv.ring(34, 28, 6, 4, 7)
    cv.ellipse(24, 28, 4, 2, 7)
    # Rumah/hedge di pinggir.
    cv.rect(6, 18, 6, 4, 1)
    cv.rect(40, 16, 5, 4, 1)
    cv.rect(10, 28, 5, 3, 1)
    cv.polyline([(8, 10), (12, 14), (18, 12), (18, 20), (12, 24), (16, 30)], 5, 2)
    cv.polyline([(42, 12), (42, 22), (40, 26), (38, 28)], 5, 2)
    cv.scatter(rng, 16, 2, w - 18, h - 4, 7, 50, allowed=(0,))
    open_border(cv, "south", 2, 3, 0)
    open_border(cv, "east", 8, 8, 0)
    cv.frame_extension()
    return cv


def build_harbor(core, w, h, rng):
    cv = Canvas(w, h, 11)
    paste_core(cv, core)

    # Bukit pasir dan pohon palem di timur laut.
    for (cx, cy) in [(22, 3), (30, 6), (40, 4), (45, 8), (26, 9)]:
        cv.ellipse(cx, cy + 2, 3, 1, 0)
        cv.rect(cx, cy, 1, 3, 1)
        cv.ellipse(cx, cy - 1, 2, 1, 1)
    # Teluk dengan dermaga lurus menjorok dari pesisir.
    cv.ellipse(36, 24, 14, 7, 6)
    for yy in (18, 22, 26):
        cv.rect(20, yy, 18, 1, 10)
    cv.rect(16, 12, 5, 3, 1)
    cv.rect(42, 12, 4, 3, 1)
    # Jalan pesisir dari pasar lama ke dermaga.
    cv.polyline([(15, 8), (18, 12), (20, 16), (20, 18)], 5, 2)
    cv.polyline([(20, 22), (16, 26), (12, 28)], 5, 2)
    cv.polyline([(38, 18), (42, 16), (44, 22)], 5, 2)
    cv.ellipse(12, 20, 4, 3, 0)
    cv.scatter(rng, 16, 2, w - 18, 10, 7, 30, allowed=(11, 0))
    open_border(cv, "south", 2, 3, 11)
    open_border(cv, "east", 8, 8, 0)
    cv.frame_extension()
    return cv


BUILDERS = {
    1: build_forest,
    2: build_lake,
    3: build_cave,
    4: build_ruins,
    5: build_tower,
    6: build_market,
    7: build_harbor,
}

NAMES = {1: "Hutan Titik", 2: "Danau Titik", 3: "Gua Proyeksi", 4: "Reruntuhan Resonansi",
         5: "Menara Prisma", 6: "Pasar Titik", 7: "Pelabuhan Titik"}


# ------------------------------------------------------------ parse world.rs

def parse_core_grids(text):
    """Ambil grid tiap MapDef dari world.rs tanpa mengubah berkas."""
    maps = {}
    maps_at = text.index("pub static MAPS")
    for name in NAMES.values():
        start = text.index(f'name: "{name}"', maps_at)
        gstart = text.index("grid: &[", start)
        gend = text.index("\r\n        ],", gstart)
        block = text[gstart + len("grid: &["):gend]
        rows = []
        for line in block.splitlines():
            line = line.strip()
            if not line.startswith("&["):
                continue
            nums = re.findall(r"\d+", line)
            if nums:
                rows.append([int(n) for n in nums])
        maps[name] = rows
    return maps


def replace_map(text, name, grid, w, h):
    start = text.index(f'name: "{name}"', text.index("pub static MAPS"))
    gstart = text.index("grid: &[", start)
    wstart = text.index("w: ", gstart)
    # Pertahankan awalan sampai `grid: &[`, ganti isi grid dan baris w/h.
    head = text[:gstart] + "grid: &[\r\n"
    rows = "".join("            &[" + ", ".join(str(v) for v in row) + "],\r\n" for row in grid)
    tail_start = text.index("\r\n", text.index("h: ", wstart))
    tail = text[tail_start:]
    return head + rows + "        ],\r\n        w: " + str(w) + ",\r\n        h: " + str(h) + "," + tail


def preview(cv, title):
    print(f"== {title} ({cv.w}x{cv.h}) ==")
    for row in cv.g:
        line = "".join(LEGEND.get(v, "?") for v in row)
        print(line)
    print()


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--map", type=int, action="append", help="indeks peta (boleh berulang)")
    ap.add_argument("--apply", action="store_true", help="tulis ke world.rs")
    args = ap.parse_args(argv)

    with open(WORLD, "r", encoding="utf-8", newline="") as fh:
        text = fh.read()
    cores = parse_core_grids(text)
    targets = args.map or sorted(BUILDERS)

    built = {}
    for idx in targets:
        if idx not in BUILDERS:
            print(f"peta {idx} tidak punya perancang", file=sys.stderr)
            return 2
        core = cores[NAMES[idx]]
        w, h = SIZES[idx]
        cv = Canvas(w, h, 0)
        rng = random.Random(1000 + idx)
        cv = BUILDERS[idx](core, w, h, rng)
        built[idx] = cv
        preview(cv, f"{idx} {NAMES[idx]}")

    if args.apply:
        for idx, cv in built.items():
            text = replace_map(text, NAMES[idx], cv.g, cv.w, cv.h)
        with open(WORLD, "w", encoding="utf-8", newline="") as fh:
            fh.write(text)
        print("world.rs diperbarui:", ", ".join(NAMES[i] for i in built))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

"""Perluas peta Vector Valley selain kampung, di atas inti lama yang tetap utuh.

Setiap peta diperbesar ke ukuran target; isi lama ditempel di (0,0) dan
DILINDUNGI, sehingga semua koordinat NPC, portal, peti, gerbang, dan tes lama
tetap valid. Wilayah baru dirancang per region dan disambung lewat celah baru
di tepi inti yang bersebelahan dengan petak berjalan.

Pemakaian:
    python tools/expand_maps.py                 # pratinjau ASCII semua peta
    python tools/expand_maps.py --map 1 --zoom 2
    python tools/expand_maps.py --apply         # tulis ke game_wasm/src/world.rs

Setelah --apply wajib menjalankan:
    python tools/validate_maps.py
    cd game_wasm && cargo test
"""

import argparse
from collections import deque
import os
import random
import re
import subprocess
import sys

BASE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(BASE)
WORLD = os.path.join(ROOT, "game_wasm", "src", "world.rs")

# Tile: 0 rumput, 1 pohon/dinding, 2 es, 3 angin, 4 rumput tinggi, 5 jalan,
# 6 air, 7 bunga, 8 lantai reruntuhan, 9 lapak, 10 dermaga, 11 pasir.
LEGEND = {0: ".", 1: "#", 2: "*", 3: "~", 4: ",", 5: "=", 6: "w", 7: "f", 8: ":", 9: "S", 10: "D", 11: "s"}

# Ukuran target mengikuti tabel dimensi master prompt (petak 16 px).
# Isi lama tetap di pojok kiri atas.
SIZES = {
    1: (160, 160),  # hutan: 160x160 (target 160-256)
    2: (96, 96),    # danau: rute eksplorasi besar
    3: (96, 96),    # gua: lantai dungeon 96-128
    4: (96, 96),    # reruntuhan: lantai dungeon
    5: (96, 96),    # menara: lantai dungeon
    6: (96, 96),    # pasar: kampung besar
    7: (96, 96),    # pelabuhan: kampung besar
}


class Canvas:
    def __init__(self, w, h, fill):
        self.w, self.h = w, h
        self.g = [[fill for _ in range(w)] for _ in range(h)]
        self.protected = set()
        self.core_w = 0
        self.core_h = 0

    def set(self, x, y, v, force=False):
        if 0 <= x < self.w and 0 <= y < self.h and (force or (x, y) not in self.protected):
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

    def frame_extension(self, v=1):
        """Tutup hanya tepi wilayah baru; tepi inti lama (portal) tidak disentuh."""
        for x in range(self.core_w, self.w):
            self.set(x, 0, v)
        for y in range(self.core_h, self.h):
            self.set(0, y, v)
        for x in range(self.w):
            self.set(x, self.h - 1, v)
        for y in range(self.h):
            self.set(self.w - 1, y, v)


def paste_core(cv, core):
    for y, row in enumerate(core):
        for x, v in enumerate(row):
            cv.g[y][x] = v
            cv.protected.add((x, y))
    cv.core_h = len(core)
    cv.core_w = len(core[0])


def nearest(cv, x, y, wanted):
    best, best_d = None, None
    for yy in range(1, cv.h - 1):
        row = cv.g[yy]
        for xx in range(1, cv.w - 1):
            if row[xx] in wanted:
                d = abs(xx - x) + abs(yy - y)
                if best_d is None or d < best_d:
                    best, best_d = (xx, yy), d
    return best


DIRS = ((1, 0), (-1, 0), (0, 1), (0, -1))


def safe_corridor(cv, a, b, v, width=2):
    """L-corridor yang tidak pernah memotong inti lama yang dilindungi."""
    ax, ay = a
    bx, by = b
    cy = max(ay, by)
    if min(ax, bx) < cv.core_w and cy < cv.core_h:
        cy = cv.core_h + 2
    cv.line(ax, ay, ax, cy, v, width)
    cv.line(ax, cy, bx, cy, v, width)
    cv.line(bx, cy, bx, by, v, width)


def repair_connectivity(cv, seeds, corridor, min_size=16, rounds=40):
    """Sambungkan komponen wilayah baru yang terputus ke jaringan bukaan."""
    walk = lambda v: v not in (1, 6)
    for _ in range(rounds):
        reached = set(seeds)
        q = deque(seeds)
        while q:
            x, y = q.popleft()
            for dx, dy in DIRS:
                n = (x + dx, y + dy)
                if n in reached or n in cv.protected:
                    continue
                if not (0 <= n[0] < cv.w and 0 <= n[1] < cv.h) or not walk(cv.g[n[1]][n[0]]):
                    continue
                reached.add(n)
                q.append(n)
        visited = set()
        comp = None
        for y in range(1, cv.h - 1):
            for x in range(1, cv.w - 1):
                if (x, y) in reached or (x, y) in visited or (x, y) in cv.protected or not walk(cv.g[y][x]):
                    continue
                cells = []
                dq = deque([(x, y)])
                visited.add((x, y))
                while dq:
                    p = dq.popleft()
                    cells.append(p)
                    for dx, dy in DIRS:
                        n = (p[0] + dx, p[1] + dy)
                        if n in visited or n in reached or n in cv.protected:
                            continue
                        if 0 <= n[0] < cv.w and 0 <= n[1] < cv.h and walk(cv.g[n[1]][n[0]]):
                            visited.add(n)
                            dq.append(n)
                if len(cells) >= min_size and (comp is None or len(cells) > len(comp)):
                    comp = cells
        if comp is None:
            return
        target = set(comp)
        parent = {p: None for p in reached}
        q = deque(reached)
        hit = None
        while q and hit is None:
            p = q.popleft()
            for dx, dy in DIRS:
                n = (p[0] + dx, p[1] + dy)
                if n in parent:
                    continue
                if not (0 <= n[0] < cv.w and 0 <= n[1] < cv.h) or n in cv.protected:
                    continue
                parent[n] = p
                if n in target:
                    hit = n
                    break
                q.append(n)
        if hit is None:
            return
        src = hit
        while parent[src] is not None:
            src = parent[src]
        safe_corridor(cv, src, hit, corridor)


def _side_openings(cv, side, max_depth=4):
    """Cari celah di tepi inti: (kedalaman, bx, by, ox, oy, target dalam inti)."""
    out = []
    if side == "south":
        y = cv.core_h - 1
        for x in range(2, cv.core_w - 2):
            for d in range(1, max_depth + 1):
                if cv.get(x, y - d) not in (1, 6):
                    out.append((d, x, y, x, y + 1, (x, y - d)))
                    break
    else:
        x = cv.core_w - 1
        for y in range(2, cv.core_h - 2):
            for d in range(1, max_depth + 1):
                if cv.get(x - d, y) not in (1, 6):
                    out.append((d, x, y, x + 1, y, (x - d, y)))
                    break
    return out


def connect_core(cv, floor, link):
    """Buka celah di tepi inti lalu sambungkan ke jaringan utama.

    `floor` = tile yang dipakai di celah, `link` = tile jaringan yang dituju.
    Komponen wilayah baru yang terputus diperbaiki setelahnya.
    """
    seeds = []
    for side in ("south", "east"):
        cands = _side_openings(cv, side)
        if not cands:
            continue
        best = min(c[0] for c in cands)
        shallow = [c for c in cands if c[0] == best]
        picks = [shallow[len(shallow) // 3]]
        if len(shallow) > 2:
            picks.append(shallow[(2 * len(shallow)) // 3])
        for (_, bx, by, ox, oy, tgt) in picks:
            cv.set(bx, by, floor, force=True)
            # Ukir pintu masuk sampai sel berjalan pertama di dalam inti.
            step = (0, -1) if side == "south" else (-1, 0)
            cx, cy = bx, by
            while (cx, cy) != tgt:
                cx += step[0]
                cy += step[1]
                cv.set(cx, cy, floor, force=True)
            seeds.append((ox, oy))
            target = nearest(cv, ox, oy, {link})
            if target:
                safe_corridor(cv, (ox, oy), target, link)
            else:
                cv.rect(ox - 1, oy - 1, 4, 4, floor)
    repair_connectivity(cv, seeds, link)


def hubs(cv, rng, count, margin=8):
    return [(rng.randrange(margin, cv.w - margin), rng.randrange(margin, cv.h - margin)) for _ in range(count)]


# --------------------------------------------------------------------- peta

def build_forest(core, w, h, rng):
    cv = Canvas(w, h, 0)
    paste_core(cv, core)
    area = w * h

    for _ in range(area // 260):
        cx, cy = rng.randrange(4, w - 4), rng.randrange(4, h - 4)
        cv.ellipse(cx, cy, rng.randrange(3, 9), rng.randrange(2, 6), 1)
    for _ in range(max(3, area // 2000)):
        cx, cy = rng.randrange(8, w - 8), rng.randrange(8, h - 8)
        rx, ry = rng.randrange(3, 7), rng.randrange(2, 5)
        cv.ellipse(cx, cy, rx, ry, 6)
        cv.ring(cx, cy, rx + 1, ry + 1, 4)
    for _ in range(max(2, area // 1800)):
        cx, cy = rng.randrange(6, w - 6), rng.randrange(6, h - 6)
        cv.ellipse(cx, cy, rng.randrange(2, 5), rng.randrange(1, 4), 7)
    for _ in range(max(1, area // 5000)):
        x, y = rng.randrange(10, w - 12), rng.randrange(10, h - 10)
        cv.rect(x, y, 8, 6, 1)
        cv.rect(x + 1, y + 1, 6, 4, 8)
        cv.rect(x + 3, y + 5, 2, 1, 8)

    # Jaringan jalan di atas terrain supaya tidak tertutup rumpun pohon.
    pts = [(cv.core_w + 6, cv.core_h // 2)] + hubs(cv, rng, max(6, area // 1600))
    cv.polyline(pts, 5, 2)
    for _ in range(max(3, area // 1200)):
        ax, ay = rng.choice(pts)
        bx, by = rng.randrange(6, w - 6), rng.randrange(6, h - 6)
        cv.line(ax, ay, bx, ay, 5, 2)
        cv.line(bx, ay, bx, by, 5, 2)

    cv.scatter(rng, 2, 2, w - 4, h - 4, 4, area // 24, allowed=(0,))
    cv.scatter(rng, 2, 2, w - 4, h - 4, 7, area // 90, allowed=(0,))
    connect_core(cv, 0, 5)
    cv.frame_extension()
    return cv


def build_lake(core, w, h, rng):
    cv = Canvas(w, h, 2)
    paste_core(cv, core)
    area = w * h

    for _ in range(area // 300):
        cx, cy = rng.randrange(4, w - 4), rng.randrange(4, h - 4)
        cv.ellipse(cx, cy, rng.randrange(1, 4), rng.randrange(1, 3), 0)
    lakes = []
    for _ in range(max(2, area // 3500)):
        cx, cy = rng.randrange(14, w - 14), rng.randrange(10, h - 10)
        rx, ry = rng.randrange(9, 20), rng.randrange(5, 12)
        lakes.append((cx, cy, rx, ry))
        cv.ellipse(cx, cy, rx, ry, 6)
    for (cx, cy, rx, ry) in lakes:
        for _ in range(rng.randrange(1, 4)):
            ix, iy = cx + rng.randrange(-rx // 2, rx // 2 + 1), cy + rng.randrange(-ry // 2, ry // 2 + 1)
            cv.ellipse(ix, iy, rng.randrange(2, 5), rng.randrange(1, 3), 2)
        cv.ring(cx, cy, rx + 1, ry + 1, 4)

    pts = [(cv.core_w + 4, cv.core_h // 2)] + hubs(cv, rng, max(6, area // 1200))
    cv.polyline(pts, 5, 2)
    for _ in range(max(2, area // 1500)):
        ax, ay = rng.choice(pts)
        bx, by = rng.randrange(6, w - 6), rng.randrange(6, h - 6)
        cv.line(ax, ay, bx, ay, 5, 2)
        cv.line(bx, ay, bx, by, 5, 2)
    cv.scatter(rng, 2, 2, w - 4, h - 4, 7, area // 80, allowed=(2, 0))
    cv.scatter(rng, 2, 2, w - 4, h - 4, 4, area // 80, allowed=(2, 0))
    for _ in range(area // 3000):
        cx, cy = rng.randrange(6, w - 6), rng.randrange(6, h - 6)
        cv.ellipse(cx, cy, rng.randrange(2, 5), rng.randrange(1, 4), 1)
        cv.ellipse(cx, cy, rng.randrange(1, 3), rng.randrange(1, 2), 0)
    connect_core(cv, 2, 5)
    cv.frame_extension()
    return cv


def build_cave(core, w, h, rng):
    cv = Canvas(w, h, 1)
    paste_core(cv, core)
    area = w * h

    caverns = []
    for _ in range(max(8, area // 500)):
        caverns.append((rng.randrange(10, w - 10), rng.randrange(6, h - 8),
                        rng.randrange(4, 12), rng.randrange(3, 8)))
    for (cx, cy, rx, ry) in caverns:
        cv.ellipse(cx, cy, rx, ry, 2)
    for a, b in zip(caverns, caverns[1:]):
        cv.line(a[0], a[1], b[0], a[1], 2, 3)
        cv.line(b[0], a[1], b[0], b[1], 2, 3)
    for _ in range(area // 1500):
        a, b = rng.choice(caverns), rng.choice(caverns)
        cv.line(a[0], a[1], b[0], a[1], 2, 2)
        cv.line(b[0], a[1], b[0], b[1], 2, 2)
    for _ in range(area // 2500):
        cx, cy = rng.randrange(8, w - 8), rng.randrange(6, h - 6)
        cv.ellipse(cx, cy, rng.randrange(2, 5), rng.randrange(1, 3), 6)
    cv.scatter(rng, 2, 2, w - 4, h - 4, 7, area // 120, allowed=(2,))
    cv.scatter(rng, 2, 2, w - 4, h - 4, 8, area // 200, allowed=(2,))
    cv.scatter(rng, 2, 2, w - 4, h - 4, 3, area // 180, allowed=(2,))
    connect_core(cv, 2, 2)
    cv.frame_extension()
    return cv


def build_ruins(core, w, h, rng):
    cv = Canvas(w, h, 1)
    paste_core(cv, core)

    rooms = []
    for _ in range(4000):
        rw, rh = rng.randrange(4, 10), rng.randrange(3, 8)
        x, y = rng.randrange(2, w - rw - 2), rng.randrange(2, h - rh - 2)
        if x < cv.core_w and y < cv.core_h:
            continue
        if any(not (x + rw + 1 < rx or rx + rrw + 1 < x or y + rh + 1 < ry or ry + rrh + 1 < y)
               for (rx, ry, rrw, rrh) in rooms):
            continue
        rooms.append((x, y, rw, rh))
        if len(rooms) >= max(14, w * h // 500):
            break
    for (x, y, rw, rh) in rooms:
        cv.rect(x, y, rw, rh, 8)
    centers = [(x + rw // 2, y + rh // 2) for (x, y, rw, rh) in rooms]
    for i in range(1, len(centers)):
        (ax, ay), (bx, by) = centers[i - 1], centers[i]
        cv.line(ax, ay, bx, ay, 5, 2)
        cv.line(bx, ay, bx, by, 5, 2)
    for _ in range(len(centers) // 2):
        (ax, ay), (bx, by) = rng.choice(centers), rng.choice(centers)
        cv.line(ax, ay, bx, ay, 5, 2)
        cv.line(bx, ay, bx, by, 5, 2)
    for (x, y, rw, rh) in rooms:
        if rw >= 7:
            cv.line(x + 1, y + rh - 2, x + rw - 2, y + rh - 2, 6, 1)
        if rw >= 6 and rh >= 5:
            for (px, py) in [(x + 2, y + 2), (x + rw - 3, y + 2), (x + 2, y + rh - 3), (x + rw - 3, y + rh - 3)]:
                cv.set(px, py, 1)
    cv.scatter(rng, 2, 2, w - 4, h - 4, 7, w * h // 100, allowed=(8,))
    cv.scatter(rng, 2, 2, w - 4, h - 4, 5, w * h // 260, allowed=(8,))
    connect_core(cv, 5, 5)
    cv.frame_extension()
    return cv


def build_tower(core, w, h, rng):
    cv = Canvas(w, h, 8)
    paste_core(cv, core)
    area = w * h

    halls = []
    for _ in range(max(6, area // 700)):
        cx, cy = rng.randrange(cv.core_w + 10, w - 10), rng.randrange(10, h - 10)
        rx, ry = rng.randrange(4, 10), rng.randrange(3, 7)
        halls.append((cx, cy, rx, ry))
    for (cx, cy, rx, ry) in halls:
        cv.ellipse(cx, cy, rx, ry, 1)
        cv.ellipse(cx, cy, max(rx - 2, 1), max(ry - 2, 1), 8)
        cv.ellipse(cx, cy, max(rx // 3, 1), max(ry // 3, 1), 6)
        for _ in range(3):
            cv.set(cx + rng.randrange(-rx + 1, rx - 1), cy + rng.randrange(-ry + 1, ry - 1), 7)
    for a, b in zip(halls, halls[1:]):
        cv.line(a[0], a[1], b[0], a[1], 5, 2)
        cv.line(b[0], a[1], b[0], b[1], 5, 2)
    for _ in range(area // 1200):
        a, b = rng.choice(halls), rng.choice(halls)
        cv.line(a[0], a[1], b[0], a[1], 5, 2)
        cv.line(b[0], a[1], b[0], b[1], 5, 2)
    cv.scatter(rng, 2, 2, w - 4, h - 4, 7, area // 160, allowed=(8,))
    cv.scatter(rng, 2, 2, w - 4, h - 4, 1, area // 140, allowed=(8,))
    connect_core(cv, 8, 5)
    cv.frame_extension()
    return cv


def town(cv, rng, kind):
    step = 12
    for gx in range(1, cv.w // step + 1):
        cv.rect(gx * step, 1, 2, cv.h - 2, 5)
    for gy in range(1, cv.h // step + 1):
        cv.rect(1, gy * step, cv.w - 2, 2, 5)
    for gx in range(1, cv.w // step):
        for gy in range(1, cv.h // step):
            bx, by = gx * step + 2, gy * step + 2
            bw, bh = step - 3, step - 3
            if bx < cv.core_w and by < cv.core_h:
                continue
            r = rng.random()
            if kind == "harbor" and r > 0.55 and bx > cv.w * 0.45 and by > cv.h * 0.45:
                cv.rect(bx, by, bw, bh, 6)
                cv.rect(bx + bw // 2, by, 1, bh, 10)
            elif r < 0.30:
                hw, hh = rng.randrange(3, 6), rng.randrange(2, 4)
                cv.rect(bx + 1, by + 1, hw, hh, 1)
                cv.rect(bx + 1, by + hh + 1, hw, 1, 5)
            elif r < 0.50:
                cv.ellipse(bx + bw // 2, by + bh // 2, rng.randrange(2, 4), rng.randrange(1, 3), 7)
            elif r < 0.62:
                cv.ellipse(bx + bw // 2, by + bh // 2, 2, 2, 6)
            elif r < 0.78:
                cv.rect(bx + 2, by + 2, 2, 2, 9)
            else:
                cv.ellipse(bx + bw // 2, by + bh // 2, 2, 1, 4)
            if rng.random() < 0.4:
                cv.ellipse(bx + bw - 1, by + 1, 1, 1, 1)


def build_market(core, w, h, rng):
    cv = Canvas(w, h, 0)
    paste_core(cv, core)
    town(cv, rng, "market")
    cv.rect(20, 14, 18, 10, 5)
    cv.rect(24, 17, 10, 4, 7)
    cv.ellipse(30, 30, 5, 3, 6)
    cv.scatter(rng, 2, 2, w - 4, h - 4, 7, w * h // 150, allowed=(0,))
    connect_core(cv, 0, 5)
    cv.frame_extension()
    return cv


def build_harbor(core, w, h, rng):
    cv = Canvas(w, h, 11)
    paste_core(cv, core)
    town(cv, rng, "harbor")
    # Teluk besar di tenggara dengan dermaga.
    cv.ellipse(int(w * 0.72), int(h * 0.72), int(w * 0.24), int(h * 0.18), 6)
    for yy in range(int(h * 0.5), int(h * 0.9), 6):
        cv.rect(int(w * 0.45), yy, int(w * 0.3), 1, 10)
    cv.scatter(rng, 2, 2, w - 4, h - 4, 7, w * h // 200, allowed=(11, 0))
    connect_core(cv, 11, 5)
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
        rows = []
        for line in text[gstart + len("grid: &["):].splitlines():
            line = line.strip()
            if line == "],":
                break
            if line.startswith("&["):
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


def preview(cv, title, zoom=1):
    print(f"== {title} ({cv.w}x{cv.h}) ==")
    for y in range(0, cv.h, zoom):
        print("".join(LEGEND.get(cv.g[y][x], "?") for x in range(0, cv.w, zoom)))
    print()


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--map", type=int, action="append", help="indeks peta (boleh berulang)")
    ap.add_argument("--apply", action="store_true", help="tulis ke world.rs")
    ap.add_argument("--zoom", type=int, default=1, help="lewati setiap N baris/kolom saat pratinjau")
    ap.add_argument("--base-rev", help="ambil inti dari revisi git (mis. 71588d2) untuk regenerasi peta")
    args = ap.parse_args(argv)

    with open(WORLD, "r", encoding="utf-8", newline="") as fh:
        text = fh.read()
    base_text = text
    if args.base_rev:
        base_text = subprocess.check_output(
            ["git", "-C", ROOT, "show", f"{args.base_rev}:game_wasm/src/world.rs"], text=True)
    cores = parse_core_grids(base_text)
    targets = args.map or sorted(BUILDERS)

    built = {}
    for idx in targets:
        if idx not in BUILDERS:
            print(f"peta {idx} tidak punya perancang", file=sys.stderr)
            return 2
        core = cores[NAMES[idx]]
        w, h = SIZES[idx]
        if w < len(core[0]) or h < len(core):
            print(f"peta {idx}: ukuran target lebih kecil dari inti", file=sys.stderr)
            return 2
        rng = random.Random(1000 + idx)
        cv = BUILDERS[idx](core, w, h, rng)
        built[idx] = cv
        preview(cv, f"{idx} {NAMES[idx]}", args.zoom)

    if args.apply:
        for idx, cv in built.items():
            text = replace_map(text, NAMES[idx], cv.g, cv.w, cv.h)
        with open(WORLD, "w", encoding="utf-8", newline="") as fh:
            fh.write(text)
        print("world.rs diperbarui:", ", ".join(NAMES[i] for i in built))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

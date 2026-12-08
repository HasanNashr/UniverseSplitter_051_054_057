#!/usr/bin/env python3
"""Generator peta prosedural -> literal Rust siap tempel (format baru MapDef).

Format baru yang dihasilkan (perhatikan `&` di depan tiap baris grid):

    MapDef {
        name: "Grassland s42",
        grid: &[
            // template=grassland seed=42 w=15 h=10
            &[1, 1, 1, ...],
            &[1, 0, 0, ...],
            ...
        ],
        w: 15,
        h: 10,
        spawn: (120.0, 88.0),
        npcs: &[],
        ...
        enemies: &[],
    },

Pemakaian:
    # 1 peta ke stdout (tempel ke `static MAPS` di world.rs)
    python tools/genmap.py --template grassland --w 15 --h 10 --seed 42

    # ke file
    python tools/genmap.py --template lake --seed 7 --out /tmp/lake.rs

    # jamin sel tepi terbuka di sisi tertentu (mis. untuk menyambung portal)
    python tools/genmap.py --template forest --seed 3 --koneksi NORTH:5 --koneksi EAST:0

    # tulis 1 peta contoh per template ke tools/generated/<template>.rs
    python tools/genmap.py --demo

Template:
    grassland : jalan setapak (5) melengkung menghubungkan sisi/portal di tepi,
                blok rumah (7) yang berjarak, pepohonan (1) acak terkontrol
                di luar jalur, sisanya rumput (0).
    forest    : bercak hutan (4) padat dengan celah jalan (0), plus jalur
                setapak (5) yang melengkung.
    lake      : badan air (6) di tengah, tepi jalan (5) mengelilinginya,
                dan tanjakan = strip lantai es (2) menempel di tepi jalan.

Sifat:
    - deterministik: `--seed` yang sama + parameter sama = byte identik
      (semua keputusan memakai random.Random(seed)).
    - border selalu solid (1) kecuali sel yang dibuka lewat --koneksi.
    - hanya stdlib Python, tanpa pip install.

Exit code: 0 = sukses, 2 = argumen/generasi gagal.
"""

from __future__ import annotations

import argparse
import os
import random
import sys
from collections import deque

TILE = 16
SOLID_TILES = (1, 6)
VALID_TILES = range(0, 8)
SIDES = ("NORTH", "SOUTH", "EAST", "WEST")
TEMPLATES = ("grassland", "forest", "lake")
ENTITY_FIELDS = (
    "npcs",
    "trainers",
    "portals",
    "signs",
    "chests",
    "crates",
    "plates",
    "gates",
    "enemies",
)

DEFAULT_DEMO_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "generated")
DEFAULT_SEED = 42


class GenError(Exception):
    pass


# --------------------------------------------------------------------------- #
# Util grid
# --------------------------------------------------------------------------- #
def inside(w: int, h: int, x: int, y: int) -> bool:
    return 0 <= x < w and 0 <= y < h


def interior(w: int, h: int, x: int, y: int) -> bool:
    """Sel interior (border dikeluarkan)."""
    return 1 <= x <= w - 2 and 1 <= y <= h - 2


def neighbors4(w: int, h: int, x: int, y: int, only_interior: bool = True):
    for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
        if only_interior:
            if interior(w, h, nx, ny):
                yield nx, ny
        elif inside(w, h, nx, ny):
            yield nx, ny


def cheb(a, b) -> int:
    return max(abs(a[0] - b[0]), abs(a[1] - b[1]))


# --------------------------------------------------------------------------- #
# Jalur melengkung (DFS ber-bias tujuan, deterministik per seed)
# --------------------------------------------------------------------------- #
def bfs_dist(goal, w: int, h: int) -> dict:
    dist = {goal: 0}
    q = deque([goal])
    while q:
        cur = q.popleft()
        for n in neighbors4(w, h, *cur):
            if n not in dist:
                dist[n] = dist[cur] + 1
                q.append(n)
    return dist


def carve_path(rng: random.Random, start, goal, w: int, h: int) -> set:
    """DFS dari start ke goal di interior; kembalikan semua sel yang dilalui.

    Urutan tetangga diacak lalu diberi bias menuju tujuan, sehingga jalurnya
    berkelok tetapi selalu sampai (grid interior terhubung).
    """
    if start == goal:
        return {start}
    dist = bfs_dist(goal, w, h)
    visited = {start}
    stack = [start]
    while stack:
        cur = stack[-1]
        if cur == goal:
            break
        nbrs = [n for n in neighbors4(w, h, *cur) if n not in visited]
        if not nbrs:
            stack.pop()
            continue
        rng.shuffle(nbrs)
        d_cur = dist.get(cur, 10 ** 9)
        closer = [n for n in nbrs if dist.get(n, 10 ** 9) < d_cur]
        if closer and rng.random() < 0.55:
            pick = closer[0]
        else:
            pick = nbrs[0]
        visited.add(pick)
        stack.append(pick)
    if goal not in visited:
        raise GenError(f"gagal membangun jalur {start} -> {goal}")
    return visited


def bfs_route(start, targets: set, w: int, h: int, blocked: set):
    """Rute 4-arah terpendek dari start ke sel target terdekat (deterministik)."""
    if start in targets:
        return [start]
    prev = {start: None}
    q = deque([start])
    while q:
        cur = q.popleft()
        for n in neighbors4(w, h, *cur):
            if n in prev or n in blocked:
                continue
            prev[n] = cur
            if n in targets:
                route = [n]
                parent = prev[route[-1]]
                while parent is not None:
                    route.append(parent)
                    parent = prev[parent]
                route.reverse()
                return route
            q.append(n)
    return None


# --------------------------------------------------------------------------- #
# Koneksi tepi
# --------------------------------------------------------------------------- #
def side_cell(side: str, w: int, h: int):
    """Sel border + sel interior tetangganya untuk satu sisi."""
    if side == "NORTH":
        return (w // 2, 0), (w // 2, 1)
    if side == "SOUTH":
        return (w // 2, h - 1), (w // 2, h - 2)
    if side == "WEST":
        return (0, h // 2), (1, h // 2)
    if side == "EAST":
        return (w - 1, h // 2), (w - 2, h // 2)
    raise GenError(f"sisi tidak dikenal: {side}")


def parse_koneksi(items) -> dict:
    out = {}
    for raw in items or []:
        if ":" not in raw:
            raise GenError(f"--koneksi harus bentuk SIDE:TILE, dapat {raw!r}")
        side, _, tile_s = raw.partition(":")
        side = side.strip().upper()
        if side not in SIDES:
            raise GenError(
                f"sisi --koneksi {side!r} bukan salah satu dari {', '.join(SIDES)}"
            )
        if side in out:
            raise GenError(f"sisi {side} diberikan lebih dari sekali")
        if not tile_s.strip().lstrip("-").isdigit():
            raise GenError(f"nilai --koneksi {raw!r} bukan integer")
        tile = int(tile_s)
        if tile not in VALID_TILES:
            raise GenError(f"nilai --koneksi {raw!r} di luar 0..=7")
        if tile in SOLID_TILES:
            raise GenError(
                f"nilai --koneksi {raw!r} = {tile} solid (1/6); harus non-solid"
            )
        out[side] = tile
    return out


def anchors_for(koneksi: dict, w: int, h: int) -> list:
    """Titik awal jalur di interior, satu per sisi koneksi (urutan argumen)."""
    anchors = [side_cell(side, w, h)[1] for side in koneksi]
    if not anchors:
        anchors = [(1, h // 2), (w - 2, h // 2)]
    elif len(anchors) == 1:
        (ax, ay) = anchors[0]
        # pasangan berlawanan agar jalur tetap membelah peta
        if ay == 1:
            anchors.append((ax, h - 2))
        elif ay == h - 2:
            anchors.append((ax, 1))
        elif ax == 1:
            anchors.append((w - 2, ay))
        else:
            anchors.append((1, ay))
    return anchors


def build_path(rng: random.Random, anchors: list, w: int, h: int) -> set:
    path: set = set()
    for i in range(len(anchors) - 1):
        path |= carve_path(rng, anchors[i], anchors[i + 1], w, h)
    return path


def open_koneksi(grid, koneksi: dict, path: set, w: int, h: int, blocked: set) -> set:
    """Buka sel border tiap sisi + jalur penghubung ke path (tile 5)."""
    for side, tile in koneksi.items():
        border, neighbor = side_cell(side, w, h)
        route = bfs_route(neighbor, path, w, h, blocked)
        if route is None:
            raise GenError(f"tidak ada jalur dari sisi {side} ke jalur utama")
        for cell in route:
            grid[cell[1]][cell[0]] = 5
            path.add(cell)
        grid[border[1]][border[0]] = tile
    return path


# --------------------------------------------------------------------------- #
# Template
# --------------------------------------------------------------------------- #
def new_grid(w: int, h: int, fill: int = 0) -> list:
    return [[fill] * w for _ in range(h)]


def fill_border(grid, w: int, h: int, tile: int = 1) -> None:
    for x in range(w):
        grid[0][x] = tile
        grid[h - 1][x] = tile
    for y in range(h):
        grid[y][0] = tile
        grid[y][w - 1] = tile


def pick_spawn(path: set, w: int, h: int):
    cx, cy = (w - 1) / 2.0, (h - 1) / 2.0
    return min(
        sorted(path),
        key=lambda t: (abs(t[0] - cx) + abs(t[1] - cy), t[1], t[0]),
    )


def gen_grassland(rng, w, h, koneksi):
    grid = new_grid(w, h, 0)
    path = build_path(rng, anchors_for(koneksi, w, h), w, h)
    path = open_koneksi(grid, koneksi, path, w, h, blocked=set())
    # Gambar jalur utama sebagai jalan setapak (5).
    for cell in path:
        grid[cell[1]][cell[0]] = 5

    # Blok rumah 2x2 (tile 7) menempel di jalur, berjarak satu dari lain.
    reserved = set(path)
    for cell in path:
        for n in neighbors4(w, h, *cell):
            reserved.add(n)
    houses: list = []
    house_count = max(1, min(6, (w * h) // 45))
    path_sorted = sorted(path)
    attempts = 0
    while len(houses) < house_count and attempts < 400:
        attempts += 1
        px, py = path_sorted[rng.randrange(len(path_sorted))]
        dx, dy = rng.choice(
            ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1))
        )
        x0, y0 = px + dx, py + dy
        cells = [(x0 + ix, y0 + iy) for iy in (0, 1) for ix in (0, 1)]
        if not all(interior(w, h, *c) for c in cells):
            continue
        if any(c in path for c in cells):
            continue
        if any(cheb(c, hc) <= 2 for c in cells for house in houses for hc in house):
            continue
        # Sekurangnya satu sisi rumah menyentuh jalur (8-arah) agar terjangkau.
        if not any(cheb(c, p) <= 1 for c in cells for p in path_sorted):
            continue
        for c in cells:
            grid[c[1]][c[0]] = 7
            reserved.add(c)
        houses.append(cells)

    # Pepohonan (1) acak terkontrol: hanya di luar koridor jalur.
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if (x, y) in reserved:
                continue
            if rng.random() < 0.32:
                grid[y][x] = 1
                reserved.add((x, y))

    fill_border(grid, w, h, 1)
    for side, tile in koneksi.items():
        bx, by = side_cell(side, w, h)[0]
        grid[by][bx] = tile

    spawn_tile = pick_spawn(path, w, h)
    return grid, spawn_tile


def gen_forest(rng, w, h, koneksi):
    grid = new_grid(w, h, 0)
    # Bercak hutan (4) padat dengan celah jalan (0); keduanya tetap jalan.
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            grid[y][x] = 4 if rng.random() < 0.72 else 0

    path = build_path(rng, anchors_for(koneksi, w, h), w, h)
    for cell in path:
        grid[cell[1]][cell[0]] = 5
    path = open_koneksi(grid, koneksi, path, w, h, blocked=set())

    fill_border(grid, w, h, 1)
    for side, tile in koneksi.items():
        bx, by = side_cell(side, w, h)[0]
        grid[by][bx] = tile

    spawn_tile = pick_spawn(path, w, h)
    return grid, spawn_tile


def gen_lake(rng, w, h, koneksi):
    grid = new_grid(w, h, 0)

    # Badan air (6): elips di tengah + jitter acak, selalu di interior.
    cx, cy = (w - 1) / 2.0, (h - 1) / 2.0
    rx = min(max(2.0, w * 0.26), (w - 3) / 2.0)
    ry = min(max(2.0, h * 0.30), (h - 3) / 2.0)
    water = set()
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            nx = (x - cx) / rx
            ny = (y - cy) / ry
            jitter = (rng.random() - 0.5) * 0.3
            if nx * nx + ny * ny < 1.0 + jitter:
                water.add((x, y))
    if not water:
        water.add((int(round(cx)), int(round(cy))))
    for x, y in water:
        grid[y][x] = 6

    # Tepi jalan (5): sel 8-tetangga air yang masih interior.
    ring = set()
    for x, y in sorted(water):
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                n = (x + dx, y + dy)
                if dx == 0 and dy == 0:
                    continue
                if interior(w, h, *n) and n not in water:
                    ring.add(n)
    if not ring:
        raise GenError("danau tidak menghasilkan tepi jalan")
    for x, y in ring:
        grid[y][x] = 5

    # Penghubung dari sisi koneksi ke tepi jalan (tile 5).
    path = set(ring)
    path = open_koneksi(grid, koneksi, path, w, h, blocked=water)

    # Tanjakan: strip lantai es (2) menempel di tepi jalan, menjauh ke tepi luar.
    ring_only = set(ring)
    ramp_spots = sorted(ring_only)
    n_ramps = 3 if len(ramp_spots) >= 3 else len(ramp_spots)
    picks = rng.sample(ramp_spots, n_ramps)
    for rx0, ry0 in picks:
        dx = 1 if rx0 >= cx else -1
        dy = 1 if ry0 >= cy else -1
        # arah dominan: sumbu dengan jarak pusat terbesar
        if abs(rx0 - cx) >= abs(ry0 - cy):
            step, other = (dx, 0), (0, dy)
        else:
            step, other = (0, dy), (dx, 0)
        length = 2 + (1 if rng.random() < 0.5 else 0)
        x, y = rx0, ry0
        placed = 0
        for _ in range(length):
            x += step[0]
            y += step[1]
            if not interior(w, h, x, y) or (x, y) in water or (x, y) in ring_only:
                # coba arah lain (menyamping) sekali
                x2, y2 = x + other[0], y + other[1]
                if (
                    interior(w, h, x2, y2)
                    and (x2, y2) not in water
                    and (x2, y2) not in ring_only
                    and grid[y2][x2] == 0
                ):
                    x, y = x2, y2
                else:
                    break
            if grid[y][x] != 0:
                break
            grid[y][x] = 2
            placed += 1
        if placed == 0:
            continue

    fill_border(grid, w, h, 1)
    for side, tile in koneksi.items():
        bx, by = side_cell(side, w, h)[0]
        grid[by][bx] = tile

    spawn_tile = min(
        sorted(path),
        key=lambda t: (t[0], abs(t[1] - h // 2)),
    )
    return grid, spawn_tile


GENERATORS = {
    "grassland": gen_grassland,
    "forest": gen_forest,
    "lake": gen_lake,
}


# --------------------------------------------------------------------------- #
# Emit literal Rust
# --------------------------------------------------------------------------- #
def emit_map(name: str, template: str, seed: int, w: int, h: int, grid, spawn_tile) -> str:
    sx = spawn_tile[0] * TILE + 8
    sy = spawn_tile[1] * TILE + 8
    lines = []
    lines.append("MapDef {")
    lines.append(f'    name: "{name}",')
    lines.append("    grid: &[")
    lines.append(f"        // template={template} seed={seed} w={w} h={h}")
    for row in grid:
        lines.append("        &[" + ", ".join(str(v) for v in row) + "],")
    lines.append("    ],")
    lines.append(f"    w: {w},")
    lines.append(f"    h: {h},")
    lines.append(f"    spawn: ({sx:.1f}, {sy:.1f}),")
    for field in ENTITY_FIELDS:
        lines.append(f"    {field}: &[],")
    lines.append("},")
    return "\n".join(lines) + "\n"


def generate(template: str, w: int, h: int, seed: int, koneksi: dict):
    if template not in GENERATORS:
        raise GenError(f"template tidak dikenal: {template}")
    if w < 5 or h < 5:
        raise GenError(f"--w/--h minimal 5 (dapat {w}x{h})")
    rng = random.Random(seed)
    grid, spawn_tile = GENERATORS[template](rng, w, h, koneksi)
    if len(grid) != h or any(len(r) != w for r in grid):
        raise GenError("generator menghasilkan grid berukuran salah")
    name = f"{template.capitalize()} s{seed}"
    return emit_map(name, template, seed, w, h, grid, spawn_tile)


# --------------------------------------------------------------------------- #
# CLI
# --------------------------------------------------------------------------- #
def main(argv=None) -> int:
    ap = argparse.ArgumentParser(
        description="Generator peta prosedural -> literal Rust MapDef (format baru).",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog=(
            "Contoh:\n"
            "  python tools/genmap.py --template grassland --seed 42\n"
            "  python tools/genmap.py --template lake --w 20 --h 14 --seed 7 "
            "--koneksi NORTH:5 --out lake.rs\n"
            "  python tools/genmap.py --demo\n"
        ),
    )
    ap.add_argument(
        "--template",
        choices=TEMPLATES,
        help="template peta (wajib kecuali untuk --demo)",
    )
    ap.add_argument("--w", type=int, default=15, help="lebar peta dalam petak (min 5)")
    ap.add_argument("--h", type=int, default=10, help="tinggi peta dalam petak (min 5)")
    ap.add_argument("--seed", type=int, default=DEFAULT_SEED, help="seed deterministik")
    ap.add_argument(
        "--koneksi",
        action="append",
        metavar="SIDE:TILE",
        help="buka sel tepi NORTH/SOUTH/EAST/WEST:<tile non-solid>, boleh berulang",
    )
    ap.add_argument("--out", help="tulis literal ke file ini (default: stdout)")
    ap.add_argument(
        "--demo",
        action="store_true",
        help="tulis 1 peta contoh per template ke tools/generated/<template>.rs",
    )
    args = ap.parse_args(argv)

    try:
        koneksi = parse_koneksi(args.koneksi)
        if args.demo:
            os.makedirs(DEFAULT_DEMO_DIR, exist_ok=True)
            written = []
            for template in TEMPLATES:
                literal = generate(template, args.w, args.h, args.seed, koneksi)
                path = os.path.join(DEFAULT_DEMO_DIR, f"{template}.rs")
                with open(path, "w", encoding="utf-8", newline="\n") as fh:
                    fh.write(
                        f"// Contoh hasil tools/genmap.py --template {template} "
                        f"--seed {args.seed} --w {args.w} --h {args.h}\n"
                        "// File contoh: tempel literal MapDef di bawah ini ke\n"
                        "// `pub static MAPS: &[MapDef]` di world.rs.\n"
                        "pub static MAPS: &[MapDef] = &[\n"
                        + literal
                        + "];\n"
                    )
                written.append(path)
            for path in written:
                print(f"ditulis: {path}", file=sys.stderr)
            return 0

        if not args.template:
            ap.error("--template wajib diisi (atau pakai --demo)")
        literal = generate(args.template, args.w, args.h, args.seed, koneksi)
        if args.out:
            with open(args.out, "w", encoding="utf-8", newline="\n") as fh:
                fh.write(literal)
            print(f"ditulis: {args.out}", file=sys.stderr)
        else:
            sys.stdout.write(literal)
        return 0
    except GenError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2
    except OSError as exc:
        print(f"ERROR: tidak bisa menulis file: {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())

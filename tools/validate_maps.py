#!/usr/bin/env python3
"""Validator peta untuk game_wasm/src/world.rs (format lama & baru).

Mem-parse literal `static MAPS: &[MapDef]` lalu memeriksa:

  1. E_DIM    : jumlah baris grid == h, dan tiap baris panjang == w
                (format lama tanpa field w/h memakai MAP_W/MAP_H, default 15x10)
  2. E_TILE   : semua entri grid integer dan berada di 0..=11
  3. E_SPAWN  : spawn tiap peta di dalam peta (piksel) dan jatuh di tile non-solid
  4. E_PORTAL : target < jumlah peta; spawn tujuan di dalam peta & non-solid;
                rect portal (x, y, w, h) di dalam batas peta piksel
  5. E_REACH  : BFS 4-arah dari spawn lewat tile non-solid (bukan 1/6; gerbang
                dianggap terbuka). Semua portal, sign, chest, crate, plate, gate,
                npcs, trainers, dan enemies di peta itu harus terjangkau.
  6. E_DUP    : tidak ada dua entitas (npc/trainer/enemy/chest/crate/plate/sign)
                di tile yang sama
  7. E_GATE   : id GateDef unik dalam satu peta; rect gate di dalam peta (koordinat tile)
  8. E_NAME   : nama peta unik

Koordinat:
  - piksel (tile = floor(piksel/16)) : spawn, npc.x/y, trainer p1/p2,
    enemy.x/y, rect portal
  - tile                             : sign, chest, crate, plate, rect gate

Pemakaian:
    python tools/validate_maps.py [path/ke/world.rs] [--json] [--allow-legacy-tiles]

Default file: game_wasm/src/world.rs di relatif terhadap root repo (induk tools/).
`--allow-legacy-tiles`: tile di luar 0..=11 (di luar sprite assets::TILES)
dilaporkan sebagai WARNING agar gerbang konektivitas tetap bisa dipakai selama
refactor; mode default tetap ketat (ERROR).

Exit code: 0 = lulus, 1 = ada error, 2 = gagal parse / argumen salah.
"""

from __future__ import annotations

import argparse
import json
import math
import os
import re
import sys
from collections import deque

TILE = 16
SOLID = frozenset({1, 6})
# Rentang mengikuti assets::TILES (12 sprite:0..=11);8=lantai reruntuhan,
# 9=lapak pasar, 10=dermaga dipakai peta yang ada.
MIN_TILE, MAX_TILE = 0, 11

# field MapDef -> (nama entitas, tipe struct)
ENTITY_FIELDS = [
    ("npcs", "npc", "NpcDef"),
    ("trainers", "trainer", "TrainerDef"),
    ("portals", "portal", "Portal"),
    ("signs", "sign", "SignDef"),
    ("chests", "chest", "ChestDef"),
    ("crates", "crate", "CrateDef"),
    ("plates", "plate", "PlateDef"),
    ("gates", "gate", "GateDef"),
    ("enemies", "enemy", "EnemyDef"),
]

DEFAULT_PATH = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "game_wasm",
    "src",
    "world.rs",
)


class ParseError(Exception):
    """Sumber Rust tidak bisa diparse."""


# --------------------------------------------------------------------------- #
# Pemroses sumber Rust (ringan, stdlib saja)
# --------------------------------------------------------------------------- #
def strip_comments(src: str) -> str:
    """Hapus komentar `//` di luar string literal."""
    out = []
    i, n = 0, len(src)
    in_str = False
    while i < n:
        c = src[i]
        if in_str:
            out.append(c)
            if c == "\\" and i + 1 < n:
                out.append(src[i + 1])
                i += 2
                continue
            if c == '"':
                in_str = False
            i += 1
            continue
        if c == '"':
            in_str = True
            out.append(c)
            i += 1
            continue
        if c == "/" and i + 1 < n and src[i + 1] == "/":
            while i < n and src[i] != "\n":
                i += 1
            continue
        out.append(c)
        i += 1
    return "".join(out)


def match_block(s: str, i: int) -> tuple[int, int]:
    """s[i] wajib '(' '[' atau '{'. Kembalikan (i, indeks pasangan tutup)."""
    pairs = {")": "(", "]": "[", "}": "{"}
    stack = []
    in_str = False
    j = i
    n = len(s)
    while j < n:
        c = s[j]
        if in_str:
            if c == "\\":
                j += 2
                continue
            if c == '"':
                in_str = False
            j += 1
            continue
        if c == '"':
            in_str = True
            j += 1
            continue
        if c in "([{":
            stack.append(c)
        elif c in ")]}":
            if not stack or stack[-1] != pairs[c]:
                raise ParseError(f"bracket tidak seimbang pada indeks {j}")
            stack.pop()
            if not stack:
                return i, j
        j += 1
    raise ParseError(f"bracket tidak tertutup pada indeks {i}")


def split_top(s: str) -> list[str]:
    """Pecah pada koma di kedalaman 0 (di luar string & bracket bersarang)."""
    parts: list[str] = []
    buf: list[str] = []
    depth = 0
    in_str = False
    i = 0
    n = len(s)
    while i < n:
        c = s[i]
        if in_str:
            buf.append(c)
            if c == "\\" and i + 1 < n:
                buf.append(s[i + 1])
                i += 2
                continue
            if c == '"':
                in_str = False
            i += 1
            continue
        if c == '"':
            in_str = True
            buf.append(c)
            i += 1
            continue
        if c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
        if c == "," and depth == 0:
            parts.append("".join(buf))
            buf = []
        else:
            buf.append(c)
        i += 1
    tail = "".join(buf).strip()
    if tail:
        parts.append(tail)
    return parts


def parse_fields(inner: str) -> dict:
    """'key: value, key: value' -> dict (string dipotong sesuai bidang yang dibutuhkan)."""
    fields: dict = {}
    for part in split_top(inner):
        part = part.strip()
        if not part or ":" not in part:
            continue
        key, val = part.split(":", 1)
        key = key.strip()
        if not re.fullmatch(r"[A-Za-z_]\w*", key):
            continue
        fields[key] = val.strip()
    return fields


def iter_struct(text: str, type_name: str) -> list[dict]:
    """Kumpulkan semua `Type { .. }` di dalam text."""
    out = []
    for m in re.finditer(r"\b" + re.escape(type_name) + r"\s*\{", text):
        open_i = m.end() - 1
        _, close = match_block(text, open_i)
        out.append(parse_fields(text[open_i + 1 : close]))
    return out


def parse_number(tok: str, consts: dict, ctx: str) -> float:
    tok = tok.strip()
    if re.fullmatch(r"-?\d+\.\d*", tok) or re.fullmatch(r"-?\d+", tok):
        return float(tok) if "." in tok else int(tok)  # type: ignore[return-value]
    if tok in consts:
        return consts[tok]
    raise ParseError(f"nilai numerik tidak dikenal {tok!r} pada {ctx}")


def parse_int(tok: str, consts: dict, ctx: str) -> int:
    return int(round(float(parse_number(tok, consts, ctx))))


def parse_string(tok: str) -> str:
    m = re.search(r'"((?:[^"\\]|\\.)*)"', tok)
    if not m:
        raise ParseError(f"string literal tidak ditemukan pada {tok.strip()[:40]!r}")
    return m.group(1)


def parse_tuple2(tok: str, consts: dict, ctx: str) -> tuple[float, float]:
    tok = tok.strip()
    if not (tok.startswith("(") and tok.endswith(")")):
        raise ParseError(f"tuple 2 elemen diharapkan pada {ctx}: {tok[:40]!r}")
    parts = split_top(tok[1:-1])
    if len(parts) != 2:
        raise ParseError(f"tuple harus 2 elemen pada {ctx}")
    return (
        float(parse_number(parts[0], consts, ctx)),
        float(parse_number(parts[1], consts, ctx)),
    )


def parse_consts(src: str) -> dict:
    consts: dict = {}
    for m in re.finditer(
        r"\bconst\s+(\w+)\s*:\s*[^=;]*?=\s*(-?\d+(?:\.\d+)?)\s*;", src
    ):
        raw = m.group(2)
        consts[m.group(1)] = float(raw) if "." in raw else int(raw)
    return consts


def parse_entity_value(
    val: str, type_name: str, statics: dict, consts: dict, ctx: str
) -> list[dict]:
    """Nilai field entitas: `&[]`, `NAMA_STATIC`, atau `&[Type { .. }, ..]`."""
    v = val.strip()
    if v in ("&[]", "[]"):
        return []
    if re.fullmatch(r"&?\w+", v):
        key = v.lstrip("&")
        if key not in statics:
            raise ParseError(f"static {key!r} tidak ditemukan ({ctx})")
        stype, items = statics[key]
        if stype != type_name:
            raise ParseError(
                f"static {key} bertipe {stype}, diharapkan {type_name} ({ctx})"
            )
        return items
    v2 = v.lstrip("&").strip()
    if v2.startswith("["):
        open_i = v2.index("[")
        _, close = match_block(v2, open_i)
        return iter_struct(v2[open_i + 1 : close], type_name)
    raise ParseError(f"nilai entitas tidak dikenal pada {ctx}: {v[:40]!r}")


def parse_grid(val: str, consts: dict, ctx: str) -> list[list[int]]:
    """Grid lama `[[..],[..]]` atau baru `&[&[..], ..]` -> list of rows."""
    v = val.strip().lstrip("&").strip()
    if not v.startswith("["):
        raise ParseError(f"grid bukan array pada {ctx}")
    open_i = v.index("[")
    _, close = match_block(v, open_i)
    inner = v[open_i + 1 : close]
    rows: list[list[int]] = []
    for part in split_top(inner):
        part = part.strip().lstrip("&").strip()
        if not part:
            continue
        if not part.startswith("["):
            raise ParseError(f"baris grid bukan array pada {ctx}: {part[:30]!r}")
        open_r = part.index("[")
        _, close_r = match_block(part, open_r)
        cells_raw = split_top(part[open_r + 1 : close_r])
        row = []
        for c in cells_raw:
            c = c.strip()
            if not c:
                continue
            if not re.fullmatch(r"-?\d+", c):
                raise ParseError(f"entri grid bukan integer pada {ctx}: {c!r}")
            row.append(int(c))
        rows.append(row)
    return rows


# --------------------------------------------------------------------------- #
# Model
# --------------------------------------------------------------------------- #
def norm_entities(kind: str, type_name: str, items: list[dict], consts: dict, ctx: str):
    out = []
    for i, f in enumerate(items):
        try:
            if kind == "npc":
                out.append(
                    {
                        "kind": kind,
                        "label": f'npc "{parse_string(f.get("name", ""))}"',
                        "x": float(parse_number(f["x"], consts, ctx)),
                        "y": float(parse_number(f["y"], consts, ctx)),
                    }
                )
            elif kind == "trainer":
                p1 = parse_tuple2(f["p1"], consts, ctx)
                p2 = parse_tuple2(f["p2"], consts, ctx)
                out.append({"kind": kind, "label": f"trainer#{i}", "points": [p1, p2]})
            elif kind == "enemy":
                out.append(
                    {
                        "kind": kind,
                        "label": f"enemy#{i}",
                        "x": float(parse_number(f["x"], consts, ctx)),
                        "y": float(parse_number(f["y"], consts, ctx)),
                    }
                )
            elif kind == "portal":
                out.append(
                    {
                        "kind": kind,
                        "label": f"portal#{i}",
                        "x": parse_int(f["x"], consts, ctx),
                        "y": parse_int(f["y"], consts, ctx),
                        "w": parse_int(f["w"], consts, ctx),
                        "h": parse_int(f["h"], consts, ctx),
                        "target": parse_int(f["target"], consts, ctx),
                        "spawn": parse_tuple2(f["spawn"], consts, ctx),
                    }
                )
            elif kind == "gate":
                out.append(
                    {
                        "kind": kind,
                        "label": f"gate#{i}",
                        "x": parse_int(f["x"], consts, ctx),
                        "y": parse_int(f["y"], consts, ctx),
                        "w": parse_int(f["w"], consts, ctx),
                        "h": parse_int(f["h"], consts, ctx),
                        "id": parse_int(f["id"], consts, ctx),
                    }
                )
            else:  # sign / chest / crate / plate -> koordinat tile
                item = {
                    "kind": kind,
                    "label": f"{kind}#{i}",
                    "x": parse_int(f["x"], consts, ctx),
                    "y": parse_int(f["y"], consts, ctx),
                }
                out.append(item)
        except KeyError as exc:
            raise ParseError(f"field {exc} hilang pada {kind}#{i} ({ctx})") from exc
    return out


def parse_source(text: str) -> tuple[list[dict], dict]:
    src = strip_comments(text)
    consts = parse_consts(src)
    default_w = int(consts.get("MAP_W", 15))
    default_h = int(consts.get("MAP_H", 10))

    statics: dict = {}
    for m in re.finditer(r"\bstatic\s+(\w+)\s*:\s*&\[(\w+)\]\s*=\s*&\[", src):
        name, typ = m.group(1), m.group(2)
        if typ == "MapDef":
            continue
        open_i = m.end() - 1
        _, close = match_block(src, open_i)
        statics[name] = (typ, iter_struct(src[open_i + 1 : close], typ))

    m = re.search(r"\bstatic\s+MAPS\s*:\s*&\[MapDef\]\s*=\s*&\[", src)
    if not m:
        raise ParseError("literal `static MAPS: &[MapDef] = &[` tidak ditemukan")
    open_i = m.end() - 1
    _, close = match_block(src, open_i)
    map_blocks = iter_struct(src[open_i + 1 : close], "MapDef")
    if not map_blocks:
        raise ParseError("MAPS kosong")

    maps = []
    for idx, f in enumerate(map_blocks):
        ctx = f"MAPS[{idx}]"
        if "name" not in f:
            raise ParseError(f"{ctx}: field `name` hilang")
        if "grid" not in f:
            raise ParseError(f"{ctx}: field `grid` hilang")
        w = parse_int(f["w"], consts, ctx) if "w" in f else default_w
        h = parse_int(f["h"], consts, ctx) if "h" in f else default_h
        grid = parse_grid(f["grid"], consts, ctx)
        if "spawn" not in f:
            raise ParseError(f"{ctx}: field `spawn` hilang")
        spawn = parse_tuple2(f["spawn"], consts, ctx)
        entities = {}
        for field, kind, type_name in ENTITY_FIELDS:
            if field in f:
                raw = parse_entity_value(
                    f[field], type_name, statics, consts, f"{ctx}.{field}"
                )
                entities[kind] = norm_entities(
                    kind, type_name, raw, consts, f"{ctx}.{field}"
                )
            else:
                entities[kind] = []
        maps.append(
            {
                "index": idx,
                "name": parse_string(f["name"]),
                "w": w,
                "h": h,
                "grid": grid,
                "spawn": spawn,
                "entities": entities,
            }
        )
    return maps, consts


# --------------------------------------------------------------------------- #
# Util peta
# --------------------------------------------------------------------------- #
def cell(grid, tx: int, ty: int):
    if 0 <= ty < len(grid) and 0 <= tx < len(grid[ty]):
        return grid[ty][tx]
    return None


def walkable(grid, tx: int, ty: int) -> bool:
    v = cell(grid, tx, ty)
    return isinstance(v, int) and v not in SOLID


def bfs(grid, start: tuple[int, int]) -> set:
    seen = {start}
    q = deque([start])
    while q:
        x, y = q.popleft()
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if (nx, ny) in seen:
                continue
            if walkable(grid, nx, ny):
                seen.add((nx, ny))
                q.append((nx, ny))
    return seen


def px_to_tile(x: float, y: float) -> tuple[int, int]:
    return math.floor(x / TILE), math.floor(y / TILE)


def rect_pixel_tiles(x: int, y: int, w: int, h: int):
    if w <= 0 or h <= 0:
        return []
    tx0, ty0 = px_to_tile(x, y)
    tx1, ty1 = px_to_tile(x + w - 1, y + h - 1)
    return [
        (tx, ty) for ty in range(ty0, ty1 + 1) for tx in range(tx0, tx1 + 1)
    ]


def rect_tile_tiles(x: int, y: int, w: int, h: int):
    if w <= 0 or h <= 0:
        return []
    return [
        (tx, ty)
        for ty in range(y, y + h)
        for tx in range(x, x + w)
    ]


# --------------------------------------------------------------------------- #
# Pemeriksaan
# --------------------------------------------------------------------------- #
def run_checks(maps: list[dict], strict_tiles: bool = True) -> tuple[list, list]:
    errors: list[dict] = []
    warnings: list[dict] = []

    def err(code: str, where: str, msg: str) -> None:
        errors.append({"code": code, "where": where, "msg": msg})

    def warn(code: str, where: str, msg: str) -> None:
        warnings.append({"code": code, "where": where, "msg": msg})

    # 8. nama unik
    seen_names: dict = {}
    for m in maps:
        if m["name"] in seen_names:
            err(
                "E_NAME",
                loc(m),
                f'nama duplikat dengan MAPS[{seen_names[m["name"]]}] '
                f'("{m["name"]}")',
            )
        else:
            seen_names[m["name"]] = m["index"]

    n_maps = len(maps)
    for m in maps:
        where = loc(m)
        w, h, grid = m["w"], m["h"], m["grid"]

        # 1. dimensi
        if len(grid) != h:
            err("E_DIM", where, f"jumlah baris grid = {len(grid)}, h = {h}")
        for r, row in enumerate(grid):
            if len(row) != w:
                err(
                    "E_DIM",
                    where,
                    f"baris {r} berisi {len(row)} kolom, w = {w}",
                )

        # 2. rentang tile
        for r, row in enumerate(grid):
            bad_nonint = [
                (c, v) for c, v in enumerate(row) if not isinstance(v, int)
            ]
            bad_range = [
                (c, v)
                for c, v in enumerate(row)
                if isinstance(v, int) and not (MIN_TILE <= v <= MAX_TILE)
            ]
            for kind, bad, code in (
                ("entri bukan integer", bad_nonint, "E_TILE"),
                ("entri di luar 0..=11", bad_range, "E_TILE"),
            ):
                if not bad:
                    continue
                cols = ", ".join(str(c) for c, _ in bad)
                vals = ", ".join(repr(v) for _, v in bad)
                msg = f"baris {r}: {kind} pada kolom [{cols}] = [{vals}]"
                if code == "E_TILE" and bad_range and not strict_tiles and not bad_nonint:
                    warn(code, where, msg + " (diizinkan oleh --allow-legacy-tiles)")
                else:
                    err(code, where, msg)

        # 3. spawn
        sx, sy = m["spawn"]
        spawn_ok = False
        spawn_tile = None
        W, H = w * TILE, h * TILE
        if not (0.0 <= sx < W and 0.0 <= sy < H):
            err(
                "E_SPAWN",
                where,
                f"spawn ({sx:g}, {sy:g}) di luar peta {W}x{H} piksel",
            )
        else:
            tx, ty = px_to_tile(sx, sy)
            v = cell(grid, tx, ty)
            if v is None:
                err("E_SPAWN", where, f"spawn ({sx:g}, {sy:g}) di luar grid")
            elif not isinstance(v, int):
                err(
                    "E_SPAWN",
                    where,
                    f"spawn ({sx:g}, {sy:g}) di tile non-integer ({tx}, {ty})",
                )
            elif v in SOLID:
                err(
                    "E_SPAWN",
                    where,
                    f"spawn ({sx:g}, {sy:g}) jatuh di tile solid {v} "
                    f"({tx}, {ty})",
                )
            else:
                spawn_ok = True
                spawn_tile = (tx, ty)

        reachable: set = set()
        if spawn_ok and spawn_tile is not None:
            reachable = bfs(grid, spawn_tile)

        def check_point(kind: str, label: str, px: float, py: float):
            """Untuk entitas berkoordinat piksel. Kembalikan tile (atau None)."""
            tx, ty = px_to_tile(px, py)
            if cell(grid, tx, ty) is None:
                err(
                    "E_REACH",
                    where,
                    f"{label} di ({px:g}, {py:g}) = tile ({tx}, {ty}) di luar peta",
                )
                return None
            if not walkable(grid, tx, ty):
                err(
                    "E_REACH",
                    where,
                    f"{label} di ({px:g}, {py:g}) menempel di tile solid "
                    f"{cell(grid, tx, ty)} ({tx}, {ty})",
                )
                return None
            if spawn_ok and (tx, ty) not in reachable:
                err(
                    "E_REACH",
                    where,
                    f"{label} terisolasi: tile ({tx}, {ty}) tidak terjangkau "
                    f"dari spawn {spawn_tile} lewat jalur non-solid",
                )
            return (tx, ty)

        def check_tiles(label: str, tiles, extra: str = "") -> None:
            if not tiles:
                err("E_REACH", where, f"{label}: rect tidak menyentuh satu pun tile")
                return
            inside = [t for t in tiles if cell(grid, t[0], t[1]) is not None]
            if not inside:
                err("E_REACH", where, f"{label}: rect di luar peta{extra}")
                return
            stand = [t for t in inside if walkable(grid, t[0], t[1])]
            if not stand:
                err(
                    "E_REACH",
                    where,
                    f"{label}: rect hanya menutupi tile solid "
                    f"{[cell(grid, t[0], t[1]) for t in inside]}",
                )
                return
            if spawn_ok and not any(t in reachable for t in stand):
                err(
                    "E_REACH",
                    where,
                    f"{label} terisolasi: tidak ada tile non-solid pada rect yang "
                    f"terjangkau dari spawn {spawn_tile}",
                )

        ents = m["entities"]

        # 4. portal (target & spawn tujuan & rect) + 5. jangkauan
        for p in ents["portal"]:
            label = p["label"]
            tgt = p["target"]
            if not (0 <= tgt < n_maps):
                err(
                    "E_PORTAL",
                    where,
                    f"{label}: target = {tgt}, jumlah peta = {n_maps}",
                )
            else:
                t = maps[tgt]
                tx0, ty0 = t["spawn"]
                TW, TH = t["w"] * TILE, t["h"] * TILE
                if not (0.0 <= tx0 < TW and 0.0 <= ty0 < TH):
                    err(
                        "E_PORTAL",
                        where,
                        f"{label}: spawn tujuan ({tx0:g}, {ty0:g}) di luar peta "
                        f'[{tgt}] "{t["name"]}" {TW}x{TH}',
                    )
                else:
                    gx, gy = px_to_tile(tx0, ty0)
                    v = cell(t["grid"], gx, gy)
                    if v is None or not isinstance(v, int) or v in SOLID:
                        err(
                            "E_PORTAL",
                            where,
                            f"{label}: spawn tujuan ({tx0:g}, {ty0:g}) jatuh di "
                            f"tile {v} ({gx}, {gy}) pada peta [{tgt}] "
                            f'"{t["name"]}"',
                        )
            if p["w"] <= 0 or p["h"] <= 0:
                err(
                    "E_PORTAL",
                    where,
                    f"{label}: ukuran rect {p['w']}x{p['h']} tidak positif",
                )
            elif p["x"] < 0 or p["y"] < 0 or p["x"] + p["w"] > W or p["y"] + p["h"] > H:
                err(
                    "E_PORTAL",
                    where,
                    f"{label}: rect ({p['x']}, {p['y']}, {p['w']}, {p['h']}) "
                    f"keluar batas peta {W}x{H} piksel",
                )
            else:
                check_tiles(f"{label} rect piksel ({p['x']}, {p['y']}, {p['w']}, {p['h']})",
                            rect_pixel_tiles(p["x"], p["y"], p["w"], p["h"]))

        # 5. jangkauan entitas berkoordinat piksel
        for npc in ents["npc"]:
            check_point("npc", npc["label"], npc["x"], npc["y"])
        for enemy in ents["enemy"]:
            check_point("enemy", enemy["label"], enemy["x"], enemy["y"])
        for tr in ents["trainer"]:
            for pi, (px, py) in enumerate(tr["points"]):
                check_point("trainer", f"{tr['label']} p{pi + 1}", px, py)

        # 5/6. entitas berkoordinat tile
        point_tiles: dict = {}

        def note_tile(label: str, tx: int, ty: int) -> None:
            if cell(grid, tx, ty) is None:
                err("E_REACH", where, f"{label} di tile ({tx}, {ty}) di luar peta")
                return
            if not walkable(grid, tx, ty):
                err(
                    "E_REACH",
                    where,
                    f"{label} di tile ({tx}, {ty}) solid "
                    f"({cell(grid, tx, ty)})",
                )
                return
            if spawn_ok and (tx, ty) not in reachable:
                err(
                    "E_REACH",
                    where,
                    f"{label} terisolasi: tile ({tx}, {ty}) tidak terjangkau "
                    f"dari spawn {spawn_tile} lewat jalur non-solid",
                )
            point_tiles.setdefault((tx, ty), []).append(label)

        for kind in ("sign", "chest", "crate", "plate"):
            for item in ents[kind]:
                note_tile(item["label"], item["x"], item["y"])

        # 7. gate: rect dalam batas + id unik + jangkauan (gerbang dianggap terbuka)
        gate_ids: dict = {}
        for g in ents["gate"]:
            label = g["label"]
            if g["w"] <= 0 or g["h"] <= 0:
                err(
                    "E_GATE",
                    where,
                    f"{label}: ukuran rect {g['w']}x{g['h']} tidak positif",
                )
                continue
            if g["x"] < 0 or g["y"] < 0 or g["x"] + g["w"] > w or g["y"] + g["h"] > h:
                err(
                    "E_GATE",
                    where,
                    f"{label}: rect tile ({g['x']}, {g['y']}, {g['w']}, {g['h']}) "
                    f"keluar batas peta {w}x{h}",
                )
                continue
            if g["id"] in gate_ids:
                err(
                    "E_GATE",
                    where,
                    f"{label}: id {g['id']} duplikat dengan {gate_ids[g['id']]}",
                )
            else:
                gate_ids[g["id"]] = label
            tiles = rect_tile_tiles(g["x"], g["y"], g["w"], g["h"])
            check_tiles(f"{label} rect tile ({g['x']}, {g['y']}, {g['w']}, {g['h']})", tiles)
            for t in tiles:
                note_tile(f"{label} tile", t[0], t[1])

        # 6. tabrakan tile antar entitas
        for (tx, ty), labels in sorted(point_tiles.items()):
            if len(labels) > 1:
                err(
                    "E_DUP",
                    where,
                    f"tile ({tx}, {ty}) diduduki bersamaan oleh: "
                    + ", ".join(labels),
                )

    return errors, warnings


def loc(m: dict) -> str:
    return f'MAPS[{m["index"]}] "{m["name"]}"'


# --------------------------------------------------------------------------- #
# CLI
# --------------------------------------------------------------------------- #
def main(argv=None) -> int:
    ap = argparse.ArgumentParser(
        description="Validasi peta pada world.rs (format lama & baru)."
    )
    ap.add_argument(
        "path",
        nargs="?",
        default=DEFAULT_PATH,
        help="path world.rs (default: game_wasm/src/world.rs relatif repo)",
    )
    ap.add_argument("--json", action="store_true", help="keluaran JSON untuk mesin")
    ap.add_argument(
        "--allow-legacy-tiles",
        action="store_true",
        help=(
            "tile di luar 0..=11 (di luar sprite assets::TILES) "
            "dilaporkan sebagai WARNING, bukan ERROR"
        ),
    )
    args = ap.parse_args(argv)

    try:
        with open(args.path, "r", encoding="utf-8") as fh:
            text = fh.read()
        maps, _ = parse_source(text)
        errors, warnings = run_checks(
            maps, strict_tiles=not args.allow_legacy_tiles
        )
    except ParseError as exc:
        if args.json:
            print(
                json.dumps(
                    {
                        "file": args.path,
                        "ok": False,
                        "fatal": f"parse error: {exc}",
                        "errors": [],
                    },
                    ensure_ascii=False,
                    indent=2,
                )
            )
        else:
            print(f"PARSE ERROR: {exc}", file=sys.stderr)
        return 2
    except OSError as exc:
        print(f"tidak bisa membaca {args.path}: {exc}", file=sys.stderr)
        return 2

    bad_maps = sorted({e["where"] for e in errors})
    if args.json:
        print(
            json.dumps(
                {
                    "file": args.path,
                    "maps": len(maps),
                    "map_names": [m["name"] for m in maps],
                    "ok": not errors,
                    "error_count": len(errors),
                    "warning_count": len(warnings),
                    "errors": errors,
                    "warnings": warnings,
                },
                ensure_ascii=False,
                indent=2,
            )
        )
    else:
        for e in errors:
            print(f"ERROR [{e['code']}] {e['where']}: {e['msg']}")
        for wmsg in warnings:
            print(f"WARNING [{wmsg['code']}] {wmsg['where']}: {wmsg['msg']}")
        if errors:
            print(
                f"GAGAL: {len(errors)} error di {len(bad_maps)} peta "
                f"(total {len(maps)} peta"
                + (f", {len(warnings)} warning" if warnings else "")
                + ")."
            )
        elif warnings:
            print(
                f"OK: {len(maps)} peta lulus validasi "
                f"({len(warnings)} warning legacy tile)."
            )
        else:
            print(f"OK: {len(maps)} peta lulus validasi.")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())

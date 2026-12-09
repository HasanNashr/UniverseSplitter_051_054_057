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

  9. LAPORAN FLAG (informasi, bukan error): keterjangkauan sadar-flag. Flag
     dipetakan dari peti (ChestDef.flag), dialog NPC (NpcDef.set_flag), dan
     aksi cerita (PATH_STEAL memberi FLAG_KEY; PATH_REPORT memberi
     FLAG_BLESSING bila FLAG_QUEST|FLAG_KEY|FLAG_RELIC|FLAG_TOKEN sudah
     dipegang, meniru lib.rs). Gerbang berflag (GateDef.requires_flag)
     ditandai tertutup/terbuka, dan entitas yang hanya terjangkau setelah
     flag tertentu dilaporkan per peta. Gerbang tanpa flag (lempeng batu /
     teka-teki vektor) dianggap bisa dibuka dan dilaporkan mekanismenya.
     Pemeriksaan 1-8 tidak berubah; laporan ini tidak mengubah exit code.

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
from typing import Any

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
                        # Dipakai laporan flag; 0 bila field tidak ada.
                        "set_flag": parse_int(f["set_flag"], consts, ctx)
                        if "set_flag" in f
                        else 0,
                        "path_action": parse_int(f["path_action"], consts, ctx)
                        if "path_action" in f
                        else 0,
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
                        # 0 = hanya lewat lempeng / teka-teki.
                        "requires_flag": parse_int(f["requires_flag"], consts, ctx)
                        if "requires_flag" in f
                        else 0,
                    }
                )
            elif kind == "chest":
                out.append(
                    {
                        "kind": kind,
                        "label": f"{kind}#{i}",
                        "x": parse_int(f["x"], consts, ctx),
                        "y": parse_int(f["y"], consts, ctx),
                        # Bit flag yang diberikan peti saat dibuka.
                        "flag": parse_int(f["flag"], consts, ctx)
                        if "flag" in f
                        else 0,
                    }
                )
            elif kind == "plate":
                out.append(
                    {
                        "kind": kind,
                        "label": f"{kind}#{i}",
                        "x": parse_int(f["x"], consts, ctx),
                        "y": parse_int(f["y"], consts, ctx),
                        # Gerbang yang terbuka selama peti menimpa lempeng.
                        "gate": parse_int(f["gate"], consts, ctx)
                        if "gate" in f
                        else 0,
                    }
                )
            else:  # sign / crate -> koordinat tile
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
# Laporan keterjangkauan sadar-flag (informasi tambahan, bukan error)
# --------------------------------------------------------------------------- #
# Satu-satunya logika permainan yang digandakan di sini adalah efek aksi
# cerita, karena world.rs hanya menyimpan path_action (bukan efeknya):
#   PATH_STEAL  -> FLAG_KEY
#   PATH_REPORT -> FLAG_BLESSING bila FLAG_QUEST|FLAG_KEY|FLAG_RELIC|FLAG_TOKEN
#                  sudah dipegang (lihat lib.rs).
REPORT_REQUIRED_FLAGS = ("FLAG_QUEST", "FLAG_KEY", "FLAG_RELIC", "FLAG_TOKEN")


def jsonable(value) -> Any:
    """Set -> list terurut agar hasil analisis bisa dicetak sebagai JSON."""
    if isinstance(value, set):
        return sorted(value)
    if isinstance(value, dict):
        return {k: jsonable(v) for k, v in value.items()}
    if isinstance(value, list):
        return [jsonable(v) for v in value]
    return value


def flag_label(consts: dict, mask: int) -> str:
    """Nama flag dari bitmask, mis. 36 -> 'FLAG_KEY|FLAG_BLESSING'."""
    if not mask:
        return "0"
    bits = sorted(
        (v, n)
        for n, v in consts.items()
        if n.startswith("FLAG_") and isinstance(v, int) and v > 0
    )
    names: list[str] = []
    covered = 0
    for v, n in bits:
        if mask & v and not covered & v:
            names.append(n)
            covered |= v
    rest = mask & ~covered
    if rest:
        names.append(f"0x{rest:02x}")
    return "|".join(names)


def path_label(consts: dict, value: int) -> str:
    for n, v in sorted(consts.items()):
        if n.startswith("PATH_") and v == value:
            return n
    return f"PATH_{value}"


def portal_tiles(p: dict) -> set:
    return set(rect_pixel_tiles(p["x"], p["y"], p["w"], p["h"]))


def gate_mechanism(consts: dict, m: dict, g: dict) -> str:
    """Deskripsi cara gerbang terbuka: flag, lempeng, teka-teki, atau bebas."""
    req = g.get("requires_flag", 0)
    if req:
        return f"butuh {flag_label(consts, req)}"
    plates = [p for p in m["entities"]["plate"] if p.get("gate") == g["id"]]
    if plates:
        pos = ", ".join(f"({p['x']}, {p['y']})" for p in plates)
        return f"tanpa flag (lempeng batu di {pos})"
    vg_map = consts.get("VECTOR_GATE_MAP")
    vg_id = consts.get("VECTOR_GATE")
    if (
        isinstance(vg_map, int)
        and isinstance(vg_id, int)
        and m["index"] == vg_map
        and g["id"] == vg_id
    ):
        return f"tanpa flag (teka-teki vektor, id {g['id']})"
    return "tanpa flag (selalu terbuka)"


def bfs_with_gates(m: dict, flags_mask: int) -> set:
    """BFS dari spawn; gerbang berflag hanya bisa dilewati bila flag dipegang.

    Gerbang tanpa flag (lempeng/teka-teki) dianggap bisa dibuka supaya
    laporan ini fokus pada ketergantungan flag.
    """
    grid = m["grid"]
    blocked = set()
    for g in m["entities"]["gate"]:
        req = g.get("requires_flag", 0)
        if req and not (flags_mask & req):
            blocked |= set(rect_tile_tiles(g["x"], g["y"], g["w"], g["h"]))
    start = px_to_tile(*m["spawn"])
    if not walkable(grid, *start):
        return set()
    seen = {start}
    q = deque([start])
    while q:
        x, y = q.popleft()
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if (nx, ny) in seen or (nx, ny) in blocked:
                continue
            if walkable(grid, nx, ny):
                seen.add((nx, ny))
                q.append((nx, ny))
    return seen


def compute_enterable(maps: list[dict], flags_mask: int) -> set:
    """Peta yang bisa dimasuki dari MAPS[0] lewat portal dengan flag tertentu."""
    enterable = {0}
    changed = True
    while changed:
        changed = False
        for idx in sorted(enterable):
            reach = bfs_with_gates(maps[idx], flags_mask)
            for p in maps[idx]["entities"]["portal"]:
                tgt = p["target"]
                if (
                    0 <= tgt < len(maps)
                    and tgt not in enterable
                    and portal_tiles(p) & reach
                ):
                    enterable.add(tgt)
                    changed = True
    return enterable


def entity_anchors(m: dict, maps: list[dict], consts: dict) -> list[dict]:
    """Titik jangkar tiap entitas yang bisa dilaporkan keterjangkauannya."""
    out: list[dict] = []
    ents = m["entities"]
    for i, p in enumerate(ents["portal"]):
        note = ""
        if 0 <= p["target"] < len(maps):
            t = maps[p["target"]]
            note = f'-> MAPS[{p["target"]}] "{t["name"]}"'
        out.append(
            {"kind": "portal", "label": f"portal#{i}", "tiles": portal_tiles(p), "note": note}
        )
    for i, c in enumerate(ents["chest"]):
        note = f'memberi {flag_label(consts, c["flag"])}' if c.get("flag") else ""
        out.append(
            {"kind": "chest", "label": f"chest#{i}", "tiles": {(c["x"], c["y"])}, "note": note}
        )
    for n in ents["npc"]:
        parts = []
        if n.get("set_flag"):
            parts.append(f'dialog memberi {flag_label(consts, n["set_flag"])}')
        if n.get("path_action"):
            parts.append(f'aksi {path_label(consts, n["path_action"])}')
        out.append(
            {
                "kind": "npc",
                "label": n["label"],
                "tiles": {px_to_tile(n["x"], n["y"])},
                "note": ", ".join(parts),
            }
        )
    for i, p in enumerate(ents["plate"]):
        out.append(
            {
                "kind": "plate",
                "label": f"plate#{i}",
                "tiles": {(p["x"], p["y"])},
                "note": f'membuka gerbang id {p["gate"]}',
            }
        )
    for kind in ("sign", "crate"):
        for i, it in enumerate(ents[kind]):
            out.append(
                {"kind": kind, "label": f"{kind}#{i}", "tiles": {(it["x"], it["y"])}, "note": ""}
            )
    for i, e in enumerate(ents["enemy"]):
        out.append(
            {"kind": "enemy", "label": f"enemy#{i}", "tiles": {px_to_tile(e["x"], e["y"])}, "note": ""}
        )
    for tr in ents["trainer"]:
        for pi, (px, py) in enumerate(tr["points"]):
            out.append(
                {
                    "kind": "trainer",
                    "label": f"{tr['label']} p{pi + 1}",
                    "tiles": {px_to_tile(px, py)},
                    "note": "",
                }
            )
    return out


def necessary_flags(m: dict, tiles: set, flags_mask: int, cache: dict):
    """Flag yang wajib dipegang agar tiles terjangkau (nec), atau alternatif (alt)."""

    def reach(mask: int) -> set:
        key = (m["index"], mask)
        if key not in cache:
            cache[key] = bfs_with_gates(m, mask)
        return cache[key]

    bits = sorted(
        {
            g.get("requires_flag", 0)
            for g in m["entities"]["gate"]
            if g.get("requires_flag", 0) and flags_mask & g.get("requires_flag", 0)
        }
    )
    if not bits:
        return [], []
    nec = [b for b in bits if not (tiles & reach(flags_mask & ~b))]
    if nec:
        return nec, []
    alt = [b for b in bits if tiles & reach(b)]
    return [], alt


def analyze_flags(maps: list[dict], consts: dict) -> dict:
    """Peta flag -> sumber, status gerbang, dan jalur yang butuh flag."""
    n = len(maps)
    path_steal = consts.get("PATH_STEAL")
    path_report = consts.get("PATH_REPORT")
    flag_key = consts.get("FLAG_KEY")
    flag_blessing = consts.get("FLAG_BLESSING")
    req_values = [consts.get(name) for name in REPORT_REQUIRED_FLAGS]
    report_req = 0
    for v in req_values:
        if not isinstance(v, int):
            report_req = 0
            break
        report_req |= v

    # --- penutupan flag: mulai tanpa flag, ulangi sampai tidak ada flag baru ---
    flags = 0
    enterable = {0}
    while True:
        changed = False
        for idx in sorted(enterable):
            reach = bfs_with_gates(maps[idx], flags)
            for p in maps[idx]["entities"]["portal"]:
                tgt = p["target"]
                if (
                    0 <= tgt < n
                    and tgt not in enterable
                    and portal_tiles(p) & reach
                ):
                    enterable.add(tgt)
                    changed = True
        gained = 0
        for idx in sorted(enterable):
            m = maps[idx]
            reach = bfs_with_gates(m, flags)
            for c in m["entities"]["chest"]:
                if c.get("flag") and (c["x"], c["y"]) in reach:
                    gained |= c["flag"]
            for npc in m["entities"]["npc"]:
                if px_to_tile(npc["x"], npc["y"]) not in reach:
                    continue
                gained |= npc.get("set_flag", 0)
                action = npc.get("path_action", 0)
                if path_steal is not None and action == path_steal and flag_key:
                    gained |= flag_key
                if (
                    path_report is not None
                    and action == path_report
                    and flag_blessing
                    and report_req
                    and (flags & report_req) == report_req
                ):
                    gained |= flag_blessing
        gained &= ~flags
        if gained:
            flags |= gained
            changed = True
        if not changed:
            break

    base_enterable = compute_enterable(maps, 0)
    reach_final = {idx: bfs_with_gates(maps[idx], flags) for idx in enterable}
    reach_cache: dict = {(idx, flags): r for idx, r in reach_final.items()}
    for m in maps:
        reach_cache.setdefault((m["index"], 0), bfs_with_gates(m, 0))

    # --- sumber flag (statis) + status keterjangkauannya ---
    sources: list[dict] = []
    for m in maps:
        for c in m["entities"]["chest"]:
            if c.get("flag"):
                sources.append(
                    {
                        "flag": c["flag"],
                        "kind": "peti",
                        "where": loc(m),
                        "map_index": m["index"],
                        "label": f"peti ({c['x']}, {c['y']})",
                        "detail": "",
                        "tiles": {(c["x"], c["y"])},
                    }
                )
        for npc in m["entities"]["npc"]:
            tiles = {px_to_tile(npc["x"], npc["y"])}
            if npc.get("set_flag"):
                sources.append(
                    {
                        "flag": npc["set_flag"],
                        "kind": "dialog",
                        "where": loc(m),
                        "map_index": m["index"],
                        "label": npc["label"],
                        "detail": "dialog",
                        "tiles": tiles,
                    }
                )
            action = npc.get("path_action", 0)
            if path_steal is not None and action == path_steal and flag_key:
                sources.append(
                    {
                        "flag": flag_key,
                        "kind": "aksi",
                        "where": loc(m),
                        "map_index": m["index"],
                        "label": npc["label"],
                        "detail": "aksi PATH_STEAL",
                        "tiles": tiles,
                    }
                )
            if path_report is not None and action == path_report and flag_blessing:
                detail = "aksi PATH_REPORT"
                if report_req:
                    detail += f" (butuh {flag_label(consts, report_req)})"
                sources.append(
                    {
                        "flag": flag_blessing,
                        "kind": "aksi",
                        "where": loc(m),
                        "map_index": m["index"],
                        "label": npc["label"],
                        "detail": detail,
                        "tiles": tiles,
                    }
                )

    for s in sources:
        s["status"] = ""
        m = maps[s["map_index"]]
        if s["map_index"] not in enterable or not (s["tiles"] & reach_final.get(s["map_index"], set())):
            s["status"] = "TIDAK TERJANGKAU"
            continue
        if s["tiles"] & reach_cache[(s["map_index"], 0)]:
            continue
        nec, alt = necessary_flags(m, s["tiles"], flags, reach_cache)
        if nec:
            s["status"] = "hanya setelah " + flag_label(consts, sum(nec))
        elif alt:
            s["status"] = "hanya setelah salah satu " + flag_label(consts, sum(alt))
        else:
            s["status"] = "hanya setelah progres flag lain"

    # --- status tiap gerbang ---
    gates: list[dict] = []
    anchors_cache: dict = {}
    for m in maps:
        anchors_cache[m["index"]] = entity_anchors(m, maps, consts)
        for g in m["entities"]["gate"]:
            req = g.get("requires_flag", 0)
            status = "dianggap terbuka"
            unlocks_tiles = 0
            unlocks_entities = 0
            if req:
                if flags & req:
                    status = "TERBUKA bila flag dipegang"
                    before = bfs_with_gates(m, flags & ~req)
                    after = reach_final[m["index"]]
                    unlocks_tiles = len(after - before)
                    unlocks_entities = sum(
                        1
                        for a in anchors_cache[m["index"]]
                        if not (a["tiles"] & before) and (a["tiles"] & after)
                    )
                elif any(s["flag"] & req for s in sources):
                    status = "TERTUTUP (flag belum diperoleh)"
                else:
                    status = "TERTUTUP (tidak ada sumber flag)"
            gates.append(
                {
                    "map_index": m["index"],
                    "map": loc(m),
                    "label": g["label"],
                    "id": g["id"],
                    "x": g["x"],
                    "y": g["y"],
                    "w": g["w"],
                    "h": g["h"],
                    "requires_flag": req,
                    "requires": flag_label(consts, req) if req else "",
                    "mechanism": gate_mechanism(consts, m, g),
                    "status": status,
                    "unlocks_tiles": unlocks_tiles,
                    "unlocks_entities": unlocks_entities,
                }
            )

    # --- jalur/entitas yang hanya terjangkau setelah flag ---
    groups: list[dict] = []
    for m in maps:
        if m["index"] not in enterable:
            continue
        if m["index"] not in base_enterable:
            bits = sorted(
                {
                    g.get("requires_flag", 0)
                    for mm in maps
                    for g in mm["entities"]["gate"]
                    if g.get("requires_flag", 0) and flags & g.get("requires_flag", 0)
                }
            )
            entry_nec = [
                b for b in bits if m["index"] not in compute_enterable(maps, flags & ~b)
            ]
            groups.append(
                {
                    "map": loc(m),
                    "map_index": m["index"],
                    "entry": True,
                    "mode": "nec",
                    "flags": entry_nec,
                    "items": [],
                }
            )
            continue
        base_reach = reach_cache[(m["index"], 0)]
        full_reach = reach_final[m["index"]]
        buckets: dict = {}
        for a in entity_anchors(m, maps, consts):
            if a["tiles"] & base_reach:
                continue
            if not (a["tiles"] & full_reach):
                continue
            nec, alt = necessary_flags(m, a["tiles"], flags, reach_cache)
            key = ("nec", tuple(nec)) if nec else (("alt", tuple(alt)) if alt else ("lain", ()))
            buckets.setdefault(key, []).append(a)
        for (mode, bits), items in buckets.items():
            groups.append(
                {
                    "map": loc(m),
                    "map_index": m["index"],
                    "entry": False,
                    "mode": mode,
                    "flags": list(bits),
                    "items": items,
                }
            )

    groups.sort(key=lambda g: (g["map_index"], g["entry"], g["flags"]))

    notes: list[str] = []
    if any(not g["requires_flag"] for g in gates):
        notes.append(
            "Gerbang tanpa flag (lempeng/teka-teki) dianggap bisa dibuka; "
            "laporan ini hanya membuktikan ketergantungan flag."
        )
    for g in gates:
        if g["requires_flag"] and not (flags & g["requires_flag"]):
            notes.append(
                f'{g["map"]} {g["label"]} tetap tertutup: '
                f'{g["requires"]} tidak bisa diperoleh sebelum gerbang terbuka.'
            )
        elif g["requires_flag"] and g["unlocks_entities"] == 0:
            notes.append(
                f'{g["map"]} {g["label"]}: membuka {g["unlocks_tiles"]} tile saja; '
                "tidak ada entitas yang hanya terjangkau lewat gerbang ini."
            )
    for m in maps:
        if m["index"] not in enterable:
            notes.append(f'{loc(m)} tidak bisa dimasuki dari MAPS[0] bahkan dengan semua flag.')

    return jsonable(
        {
            "flags_mask": flags,
            "flags_obtained": flag_label(consts, flags),
            "enterable_maps": sorted(enterable),
            "base_enterable_maps": sorted(base_enterable),
            "sources": sources,
            "gates": gates,
            "path_groups": groups,
            "notes": notes,
        }
    )


def format_flag_report(a: dict, consts: dict) -> list[str]:
    lines = ["Laporan flag (informasi tambahan):"]

    lines.append("  Sumber flag:")
    if not a["sources"]:
        lines.append("    (tidak ada)")
    for s in sorted(a["sources"], key=lambda s: (s["flag"], s["where"])):
        suffix = f' [{s["status"]}]' if s["status"] else ""
        detail = f' ({s["detail"]})' if s["detail"] else ""
        lines.append(
            f'    {flag_label(consts, s["flag"])}: {s["label"]} di {s["where"]}'
            f"{detail}{suffix}"
        )

    lines.append("  Gerbang:")
    if not a["gates"]:
        lines.append("    (tidak ada)")
    for g in a["gates"]:
        extra = ""
        if g["requires_flag"] and g["status"].startswith("TERBUKA"):
            extra = (
                f' (+{g["unlocks_tiles"]} tile, '
                f'{g["unlocks_entities"]} entitas di baliknya)'
            )
        lines.append(
            f'    {g["map"]}: {g["label"]} (id {g["id"]}) di tile '
            f'({g["x"]}, {g["y"]}) {g["w"]}x{g["h"]}, {g["mechanism"]} -> {g["status"]}{extra}'
        )

    lines.append("  Jalur hanya setelah flag:")
    if not a["path_groups"]:
        lines.append("    (tidak ada; semua entitas terjangkau tanpa flag)")
    for grp in a["path_groups"]:
        if grp["entry"]:
            req = flag_label(consts, sum(grp["flags"])) if grp["flags"] else "flag lain"
            lines.append(f'    {grp["map"]}: baru bisa dimasuki setelah {req}')
            continue
        if grp["mode"] == "nec":
            req = "butuh " + flag_label(consts, sum(grp["flags"]))
        elif grp["mode"] == "alt":
            req = "butuh salah satu " + flag_label(consts, sum(grp["flags"]))
        else:
            req = "setelah progres flag lain"
        lines.append(f'    {grp["map"]} ({req}):')
        counts: dict = {}
        for it in grp["items"]:
            if it["kind"] in ("portal", "chest", "npc", "plate"):
                note = f' ({it["note"]})' if it["note"] else ""
                lines.append(f'      {it["label"]}{note}')
            else:
                counts[it["kind"]] = counts.get(it["kind"], 0) + 1
        if counts:
            summary = ", ".join(f"{v} {k}" for k, v in sorted(counts.items()))
            lines.append(f"      ... dan {sum(counts.values())} entitas lain: {summary}")

    if a["notes"]:
        lines.append("  Catatan:")
        for note in a["notes"]:
            lines.append(f"    - {note}")
    return lines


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
        maps, consts = parse_source(text)
        errors, warnings = run_checks(
            maps, strict_tiles=not args.allow_legacy_tiles
        )
        flag_analysis = analyze_flags(maps, consts)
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
                    "flag_analysis": flag_analysis,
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
        for line in format_flag_report(flag_analysis, consts):
            print(line)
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

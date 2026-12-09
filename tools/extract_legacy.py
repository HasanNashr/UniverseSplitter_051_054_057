#!/usr/bin/env python3
"""Extract the legacy Vector Valley data contract into versioned JSON.

The legacy web game (Rust -> WASM) is the source of truth. This tool READS the
legacy repository only - it never writes, resets or deletes anything there -
and emits deterministic JSON under ``data/legacy/v1/``.

Every record carries a ``source`` pointer (file/static/index) and every
hand-encoded formula asserts its exact code snippet still exists in the legacy
source, so a drifted legacy tree fails the extraction instead of silently
producing stale data.

Usage:
    python tools/extract_legacy.py [--legacy-root PATH] [--out PATH]

``--legacy-root`` defaults to ``$VECTOR_VALLEY_LEGACY`` or the sibling
checkout ``../UniverseSplitter_051_054_057``.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import sys
from pathlib import Path

SCHEMA_VERSION = "1.0.0"
CONTRACT_VERSION = "legacy-v1"

# Legacy files that the contract is extracted from. Hashed into manifest.json.
LEGACY_FILES = [
    "game_wasm/src/world.rs",
    "game_wasm/src/party.rs",
    "game_wasm/src/lib.rs",
    "game_wasm/src/clock.rs",
    "game_wasm/src/schedules.rs",
    "game_wasm/src/linalg.rs",
    "game_wasm/src/tiles_gfx.rs",
    "server/src/main.rs",
    "public/index.html",
    "public/pkg/game_wasm.js",
    "public/pkg/game_wasm_bg.wasm",
]


class ExtractionError(RuntimeError):
    pass


# ---------------------------------------------------------------------------
# Rust source parsing helpers
# ---------------------------------------------------------------------------


def strip_rust_comments(src: str) -> str:
    """Remove // and /* */ comments while preserving string literals."""
    out: list[str] = []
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
        if c == "/" and i + 1 < n and src[i + 1] == "*":
            j = src.find("*/", i + 2)
            i = n if j < 0 else j + 2
            continue
        out.append(c)
        i += 1
    return "".join(out)


def find_matching(text: str, start: int, open_ch: str, close_ch: str) -> int:
    depth = 0
    i = start
    in_str = False
    while i < len(text):
        c = text[i]
        if in_str:
            if c == "\\":
                i += 2
                continue
            if c == '"':
                in_str = False
        elif c == '"':
            in_str = True
        elif c == open_ch:
            depth += 1
        elif c == close_ch:
            depth -= 1
            if depth == 0:
                return i
        i += 1
    raise ExtractionError(f"unbalanced {open_ch}{close_ch} from offset {start}")


def split_top_level(text: str) -> list[str]:
    parts: list[str] = []
    start = 0
    depth = 0
    in_str = False
    i = 0
    while i < len(text):
        c = text[i]
        if in_str:
            if c == "\\":
                i += 2
                continue
            if c == '"':
                in_str = False
        elif c == '"':
            in_str = True
        elif c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
        elif c == "," and depth == 0:
            parts.append(text[start:i])
            start = i + 1
        i += 1
    tail = text[start:]
    if tail.strip():
        parts.append(tail)
    return [p for p in parts if p.strip()]


class RustValueParser:
    """Parse the subset of Rust literal syntax used by the legacy data tables."""

    def __init__(self, text: str):
        self.s = text
        self.i = 0

    def error(self, msg: str):
        raise ExtractionError(f"{msg} near {self.s[max(0, self.i - 40):self.i + 40]!r}")

    def skip_ws(self):
        while self.i < len(self.s) and self.s[self.i].isspace():
            self.i += 1

    def peek(self) -> str:
        return self.s[self.i] if self.i < len(self.s) else ""

    def expect(self, ch: str):
        self.skip_ws()
        if self.peek() != ch:
            self.error(f"expected {ch!r}")
        self.i += 1

    def parse_full(self):
        value = self.parse_value()
        self.skip_ws()
        if self.i != len(self.s):
            self.error("trailing input")
        return value

    def parse_value(self):
        self.skip_ws()
        c = self.peek()
        if c == "&":
            self.i += 1
            return self.parse_value()
        if c == '"':
            return self.parse_string()
        if c == "[":
            return self.parse_seq("[", "]")
        if c == "(":
            return self.parse_seq("(", ")")
        if c == "{":
            return self.parse_struct(None)
        if c == "-" or c.isdigit():
            return self.parse_number()
        return self.parse_path()

    def parse_ident(self) -> str:
        m = re.match(r"[A-Za-z_][A-Za-z0-9_]*", self.s[self.i:])
        if not m:
            self.error("expected identifier")
        self.i += m.end()
        return m.group(0)

    def parse_path(self):
        segments = [self.parse_ident()]
        while self.s.startswith("::", self.i):
            self.i += 2
            segments.append(self.parse_ident())
        self.skip_ws()
        if self.peek() == "{":
            return self.parse_struct(segments[-1])
        if self.peek() == "(":
            args = self.parse_seq("(", ")")
            name = "::".join(segments)
            if name == "Some":
                return {"__some__": args[0] if len(args) == 1 else args}
            return {"__call__": name, "args": args}
        name = "::".join(segments)
        if name == "None":
            return None
        if name == "true":
            return True
        if name == "false":
            return False
        return {"__path__": name}

    def parse_struct(self, type_name: str | None):
        self.expect("{")
        fields: dict[str, object] = {}
        while True:
            self.skip_ws()
            if self.peek() == "}":
                self.i += 1
                break
            name = self.parse_ident()
            self.expect(":")
            fields[name] = self.parse_value()
            self.skip_ws()
            if self.peek() == ",":
                self.i += 1
        if type_name is None:
            return fields
        return {"__type__": type_name, **fields}

    def parse_seq(self, open_ch: str, close_ch: str):
        self.expect(open_ch)
        items = []
        while True:
            self.skip_ws()
            if self.peek() == close_ch:
                self.i += 1
                break
            items.append(self.parse_value())
            self.skip_ws()
            if self.peek() == ",":
                self.i += 1
        return items

    def parse_number(self):
        m = re.match(
            r"-?(?:0x[0-9A-Fa-f_]+|\d[\d_]*(?:\.\d[\d_]*)?(?:[eE][+-]?\d+)?)"
            r"(?:f32|f64|u8|u16|u32|u64|usize|i8|i16|i32|i64|isize)?",
            self.s[self.i:],
        )
        if not m:
            self.error("bad number")
        raw = m.group(0)
        self.i += m.end()
        clean = raw.replace("_", "")
        clean = re.sub(r"(f32|f64|u8|u16|u32|u64|usize|i8|i16|i32|i64|isize)$", "", clean)
        if clean.lower().startswith("0x") or clean.lower().startswith("-0x"):
            return int(clean, 16)
        if "." in clean or "e" in clean.lower():
            return float(clean)
        return int(clean)

    def parse_string(self) -> str:
        self.expect('"')
        out: list[str] = []
        while self.i < len(self.s):
            c = self.s[self.i]
            if c == '"':
                self.i += 1
                return "".join(out)
            if c == "\\":
                nxt = self.s[self.i + 1]
                if nxt == "u" and self.s[self.i + 2] == "{":
                    end = self.s.index("}", self.i + 3)
                    out.append(chr(int(self.s[self.i + 3:end], 16)))
                    self.i = end + 1
                    continue
                mapping = {"n": "\n", "t": "\t", "r": "\r", '"': '"', "\\": "\\", "'": "'"}
                out.append(mapping.get(nxt, nxt))
                self.i += 2
                continue
            out.append(c)
            self.i += 1
        self.error("unterminated string")


def array_literal_text(src: str, name: str) -> str:
    m = re.search(rf"\b(?:static|const)\s+{re.escape(name)}\s*:", src)
    if not m:
        raise ExtractionError(f"no static/const named {name}")
    eq = src.index("=", m.end())
    start = src.index("[", eq)
    end = find_matching(src, start, "[", "]")
    return src[start + 1:end]


def parse_named_array(src: str, name: str) -> list:
    body = array_literal_text(src, name)
    return [RustValueParser(item).parse_full() for item in split_top_level(body)]


def all_array_statics(src: str) -> dict[str, list]:
    names = re.findall(r"(?m)^\s*(?:pub\s+)?static\s+([A-Z][A-Z0-9_]*)\s*:\s*&\[", src)
    return {name: parse_named_array(src, name) for name in names}


def resolve_ref(value, registry: dict[str, list]):
    if isinstance(value, dict) and "__path__" in value:
        name = value["__path__"]
        if name not in registry:
            raise ExtractionError(f"unresolved static reference {name}")
        return registry[name]
    return value


def deep_resolve(value, consts: dict[str, dict], registry: dict[str, list] | None = None):
    """Resolve constant/static path references inside parsed Rust literals."""
    if isinstance(value, dict):
        if "__path__" in value:
            name = value["__path__"]
            if name in consts:
                return deep_resolve(consts[name]["value"], consts, registry)
            if registry is not None and name in registry:
                return deep_resolve(registry[name], consts, registry)
            return value
        return {k: deep_resolve(v, consts, registry) for k, v in value.items() if k != "__type__"}
    if isinstance(value, list):
        return [deep_resolve(v, consts, registry) for v in value]
    return value


def normalize_ws(text: str) -> str:
    return re.sub(r"\s+", " ", text).strip()


def require_snippet(src: str, snippet: str, where: str):
    if normalize_ws(snippet) not in normalize_ws(src):
        raise ExtractionError(
            f"legacy source drifted: expected snippet not found ({where}):\n  {snippet[:160]}"
        )


# ---------------------------------------------------------------------------
# Generic record helpers
# ---------------------------------------------------------------------------


def strip_type(value):
    """Drop ``__type__`` markers from parsed struct literals, recursively."""
    if isinstance(value, dict):
        return {
            k: strip_type(v)
            for k, v in value.items()
            if k != "__type__"
        }
    if isinstance(value, list):
        return [strip_type(v) for v in value]
    return value


def slug(text: str) -> str:
    return re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")


def struct_field(entry: dict, name: str):
    if name not in entry:
        raise ExtractionError(f"missing field {name} in {entry.get('__type__')}")
    return entry[name]


def source_ref(file: str, static: str, index: int | None = None) -> dict:
    ref = {"file": file, "static": static}
    if index is not None:
        ref["index"] = index
    return ref


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def render_json(payload: dict) -> str:
    return json.dumps(payload, ensure_ascii=False, indent=2, sort_keys=True) + "\n"


def base_doc(schema: str, legacy_files: list[str], notes: str | None = None) -> dict:
    doc = {
        "schema": f"vector-valley.legacy.{schema}",
        "schema_version": SCHEMA_VERSION,
        "contract_version": CONTRACT_VERSION,
        "generated_by": "tools/extract_legacy.py",
        "legacy_sources": sorted(legacy_files),
    }
    if notes:
        doc["notes"] = notes
    return doc


# ---------------------------------------------------------------------------
# Legacy loading
# ---------------------------------------------------------------------------


class Legacy:
    def __init__(self, root: Path):
        self.root = root
        if not (root / "game_wasm" / "src" / "world.rs").is_file():
            raise ExtractionError(f"not a Vector Valley legacy checkout: {root}")
        self._cache: dict[str, str] = {}
        self._bytes: dict[str, bytes] = {}

    def read(self, rel: str) -> str:
        if rel not in self._cache:
            self._cache[rel] = (self.root / rel).read_text(encoding="utf-8")
        return self._cache[rel]

    def raw(self, rel: str) -> bytes:
        if rel not in self._bytes:
            self._bytes[rel] = (self.root / rel).read_bytes()
        return self._bytes[rel]

    def exists(self, rel: str) -> bool:
        return (self.root / rel).is_file()


def normalize_float(value: float):
    """Keep integral floats as floats (Rust f32 fields are all floats)."""
    return float(value)


def parse_consts(src: str) -> dict[str, dict]:
    """Collect ``const NAME: type = value;`` items with their raw value text."""
    out: dict[str, dict] = {}
    for m in re.finditer(
        r"(?m)^\s*(?:pub(?:\([a-z]+\))?\s+)?const\s+([A-Z][A-Z0-9_]*)\s*:",
        src,
    ):
        name = m.group(1)
        eq = src.find("=", m.end())
        if eq < 0:
            continue
        ty = src[m.end():eq].strip()
        i = eq + 1
        depth = 0
        in_str = False
        while i < len(src):
            c = src[i]
            if in_str:
                if c == "\\":
                    i += 2
                    continue
                if c == '"':
                    in_str = False
            elif c == '"':
                in_str = True
            elif c in "([{":
                depth += 1
            elif c in ")]}":
                depth -= 1
            elif c == ";" and depth == 0:
                break
            i += 1
        raw = src[eq + 1:i].strip()
        try:
            value = RustValueParser(raw).parse_full()
            parsed = True
        except ExtractionError:
            value = raw
            parsed = False
        out[name] = {
            "name": name,
            "type": ty,
            "value": value,
            "raw": raw,
            "parsed": parsed,
        }
    return out


# ---------------------------------------------------------------------------
# world.rs -> maps.json, entities.json, dialogues.json
# ---------------------------------------------------------------------------

# Semantic tile IDs, documented at the top of world.rs and in tiles_gfx.rs.
TILE_LEGEND = [
    {"id": 0, "name": "grass", "label": "rumput", "solid": False},
    {"id": 1, "name": "tree_wall", "label": "pohon/dinding", "solid": True},
    {"id": 2, "name": "ice_floor", "label": "lantai es", "solid": False},
    {"id": 3, "name": "wind_zone", "label": "zona angin", "solid": False},
    {"id": 4, "name": "tall_grass", "label": "semak/rumput tinggi", "solid": False},
    {"id": 5, "name": "dirt_road", "label": "jalan tanah", "solid": False},
    {"id": 6, "name": "water", "label": "air", "solid": True},
    {"id": 7, "name": "flower_grass", "label": "rumput berbunga", "solid": False},
    {"id": 8, "name": "ruins_floor", "label": "lantai reruntuhan", "solid": False},
    {"id": 9, "name": "stall", "label": "lapak/fasad toko", "solid": False},
    {"id": 10, "name": "dock", "label": "dermaga", "solid": False},
    {"id": 11, "name": "sand", "label": "pasir", "solid": False},
]

PATH_ACTIONS = {
    1: ("Selidik", "Lina"),
    2: ("Kutil", "Bram"),
    3: ("Pulihkan", "Sari"),
    4: ("Istirahat", "gratis"),
    5: ("Lapor", "Juru Catat"),
    6: ("Bantu", "Penjaga Mercusuar"),
    7: ("Coba arus", "Penjaga Arus"),
}

FOE_NAMES = {
    0: "Lumut Liar",
    1: "Roh Danau",
    2: "Kelelawar Gua",
    3: "Pengawas",
    4: "Penjaga Prisma",
    5: "Arus Penjaga",
    6: "Gema Karang",
}

MAP_ORDER_NOTE = "Indeks peta adalah identitas simpanan (server menyimpan map_id sebagai String(indeks))."


def map_slug(index: int, name: str) -> str:
    return f"{index:02d}-{slug(name)}"


def trunc_div(numerator: float, denominator: float) -> int:
    """Rust ``as i32`` truncates toward zero; positions here are non-negative."""
    return int(numerator / denominator)


def extract_world(legacy: Legacy) -> dict:
    raw_src = legacy.read("game_wasm/src/world.rs")
    src = strip_rust_comments(raw_src)
    registry = all_array_statics(src)
    consts = parse_consts(src)
    registry = {name: deep_resolve(items, consts, registry) for name, items in registry.items()}

    if "MAPS" not in registry:
        raise ExtractionError("world.rs: MAPS static not found")
    maps = registry["MAPS"]
    if len(maps) != 8:
        raise ExtractionError(f"expected 8 maps, found {len(maps)}")

    map_slugs = [map_slug(i, struct_field(m, "name")) for i, m in enumerate(maps)]
    map_stable = [f"map:{s}" for s in map_slugs]

    flag_names = {
        name: info["value"]
        for name, info in consts.items()
        if name.startswith("FLAG_")
    }

    index_html = legacy.read("public/index.html")
    require_snippet(index_html, "map_id: String(engine.get_map_index()),", "save map id")
    require_snippet(index_html, "const savedMap = Number(data.map_id);", "restore map id")

    maps_out = []
    for idx, m in enumerate(maps):
        grid = [[int(cell) for cell in row] for row in struct_field(m, "grid")]
        w = int(struct_field(m, "w"))
        h = int(struct_field(m, "h"))
        if len(grid) != h:
            raise ExtractionError(f"map {idx}: grid has {len(grid)} rows, h={h}")
        for row_idx, row in enumerate(grid):
            if len(row) != w:
                raise ExtractionError(f"map {idx} row {row_idx}: {len(row)} cells, w={w}")
        counts: dict[str, int] = {}
        for row in grid:
            for cell in row:
                key = str(cell)
                counts[key] = counts.get(key, 0) + 1
        spawn = [normalize_float(v) for v in struct_field(m, "spawn")]
        maps_out.append({
            "id": idx,
            "stable_id": map_stable[idx],
            "slug": map_slugs[idx],
            "name": struct_field(m, "name"),
            "w": w,
            "h": h,
            "pixel_size": [w * 16, h * 16],
            "spawn": spawn,
            "save_map_id": str(idx),
            "tiles": [cell for row in grid for cell in row],
            "tile_counts": dict(sorted(counts.items())),
            "source": source_ref("game_wasm/src/world.rs", "MAPS", idx),
        })

    maps_doc = base_doc(
        "maps",
        ["game_wasm/src/world.rs", "game_wasm/src/tiles_gfx.rs", "public/index.html"],
        "Full legacy tile grids, flat row-major. Tile IDs are legacy semantic IDs (0-11), "
        "not atlas frames. Collision is engine-side: tiles 1 and 6 are solid, out-of-bounds "
        "is solid, closed gates and crates block movement. save_map_id is the string sent to "
        "the server (String(map index)) and parsed back with Number().",
    )
    maps_doc.update({
        "tile_size_px": 16,
        "tile_legend": TILE_LEGEND,
        "collision": {
            "solid_tiles": [1, 6],
            "out_of_bounds": "solid (MapDef::tile returns 1)",
            "closed_gate_blocks": True,
            "crate_blocks_movement": True,
            "minimap_tile_encoding": {"1": 1, "6": 2, "other": 0},
            "source": {"file": "game_wasm/src/world.rs", "symbol": "MapDef::solid_at"},
        },
        "map_order_note": MAP_ORDER_NOTE,
        "maps": maps_out,
    })

    # -- entity tables ------------------------------------------------------
    entities: dict[str, list] = {
        "npcs": [],
        "trainers": [],
        "portals": [],
        "signs": [],
        "chests": [],
        "crates": [],
        "plates": [],
        "gates": [],
        "enemies": [],
    }
    dialogues: list[dict] = []

    enemy_offset = 0
    trainer_offset = 0
    enemy_offsets: list[int] = []
    trainer_offsets: list[int] = []

    for idx, m in enumerate(maps):
        ms = map_slugs[idx]
        mst = map_stable[idx]
        enemy_offsets.append(enemy_offset)
        trainer_offsets.append(trainer_offset)
        enemy_offset += len(resolve_ref(m["enemies"], registry))
        trainer_offset += len(resolve_ref(m["trainers"], registry))

    portal_edges: set[tuple[int, int]] = set()

    for idx, m in enumerate(maps):
        ms = map_slugs[idx]
        mst = map_stable[idx]

        for i, npc in enumerate(resolve_ref(m["npcs"], registry)):
            npc = strip_type(npc)
            name = struct_field(npc, "name")
            stable = f"npc:{ms}:{i:02d}-{slug(name)}"
            dlg_id = f"dlg:npc:{ms}:{i:02d}"
            path_id = f"dlg:path:{ms}:{i:02d}"
            action = int(struct_field(npc, "path_action"))
            x = normalize_float(struct_field(npc, "x"))
            y = normalize_float(struct_field(npc, "y"))
            set_flag = int(struct_field(npc, "set_flag"))
            entities["npcs"].append({
                "stable_id": stable,
                "kind": "npc",
                "map": idx,
                "map_stable_id": mst,
                "index": i,
                "name": name,
                "position": [x, y],
                "center": [x + 8.0, y + 8.0],
                "tile": [trunc_div(x + 8.0, 16), trunc_div(y + 8.0, 16)],
                "dir": [normalize_float(struct_field(npc, "dir_x")), normalize_float(struct_field(npc, "dir_y"))],
                "variant": int(struct_field(npc, "variant")),
                "set_flag": {
                    "bit": set_flag,
                    "name": next((n for n, v in flag_names.items() if v == set_flag), None) if set_flag else None,
                },
                "path_action": {
                    "id": action,
                    "name": PATH_ACTIONS.get(action, ("", ""))[0],
                    "actor": PATH_ACTIONS.get(action, ("", ""))[1],
                    "text_id": path_id if action else None,
                },
                "dialogue_id": dlg_id,
                "source": source_ref("game_wasm/src/world.rs", f"MAPS[{idx}].npcs", i),
            })
            dialogues.append({
                "id": dlg_id,
                "kind": "npc",
                "speaker": name,
                "pages": struct_field(npc, "lines"),
                "repeat_pages": struct_field(npc, "repeat_lines"),
                "set_flag": set_flag,
                "set_flag_name": next((n for n, v in flag_names.items() if v == set_flag), None) if set_flag else None,
                "source": source_ref("game_wasm/src/world.rs", f"MAPS[{idx}].npcs", i),
            })
            path_text = struct_field(npc, "path_text")
            if action and path_text:
                dialogues.append({
                    "id": path_id,
                    "kind": "path_action",
                    "speaker": name,
                    "pages": [path_text],
                    "action": action,
                    "action_name": PATH_ACTIONS.get(action, ("", ""))[0],
                    "source": source_ref("game_wasm/src/world.rs", f"MAPS[{idx}].npcs", i),
                })

        for i, sign in enumerate(resolve_ref(m["signs"], registry)):
            sign = strip_type(sign)
            stable = f"sign:{ms}:{i:02d}"
            dlg_id = f"dlg:sign:{ms}:{i:02d}"
            tx, ty = int(struct_field(sign, "x")), int(struct_field(sign, "y"))
            text = struct_field(sign, "text")
            entities["signs"].append({
                "stable_id": stable,
                "kind": "sign",
                "map": idx,
                "map_stable_id": mst,
                "index": i,
                "tile": [tx, ty],
                "center": [tx * 16 + 8, ty * 16 + 8],
                "text_id": dlg_id,
                "source": source_ref("game_wasm/src/world.rs", f"MAPS[{idx}].signs", i),
            })
            dialogues.append({
                "id": dlg_id,
                "kind": "sign",
                "speaker": "Papan",
                "pages": [text],
                "source": source_ref("game_wasm/src/world.rs", f"MAPS[{idx}].signs", i),
            })

        for i, chest in enumerate(resolve_ref(m["chests"], registry)):
            chest = strip_type(chest)
            stable = f"chest:{ms}:{i:02d}"
            dlg_id = f"dlg:chest:{ms}:{i:02d}"
            tx, ty = int(struct_field(chest, "x")), int(struct_field(chest, "y"))
            flag = int(struct_field(chest, "flag"))
            entities["chests"].append({
                "stable_id": stable,
                "kind": "chest",
                "map": idx,
                "map_stable_id": mst,
                "index": i,
                "tile": [tx, ty],
                "center": [tx * 16 + 8, ty * 16 + 8],
                "grant_flag": {
                    "bit": flag,
                    "name": next((n for n, v in flag_names.items() if v == flag), None),
                },
                "text_id": dlg_id,
                "source": source_ref("game_wasm/src/world.rs", f"MAPS[{idx}].chests", i),
            })
            dialogues.append({
                "id": dlg_id,
                "kind": "chest",
                "speaker": "Peti Tua",
                "pages": [struct_field(chest, "text")],
                "grant_flag": flag,
                "grant_flag_name": next((n for n, v in flag_names.items() if v == flag), None),
                "empty_text": "Peti tua itu sudah kosong.",
                "source": source_ref("game_wasm/src/world.rs", f"MAPS[{idx}].chests", i),
            })

        for i, portal in enumerate(resolve_ref(m["portals"], registry)):
            portal = strip_type(portal)
            target = int(struct_field(portal, "target"))
            x, y = int(struct_field(portal, "x")), int(struct_field(portal, "y"))
            w, h = int(struct_field(portal, "w")), int(struct_field(portal, "h"))
            entities["portals"].append({
                "stable_id": f"portal:{ms}:{i:02d}",
                "kind": "portal",
                "map": idx,
                "map_stable_id": mst,
                "index": i,
                "rect": [x, y, w, h],
                "center_tile": [trunc_div(x + w / 2, 16), trunc_div(y + h / 2, 16)],
                "target_map": target,
                "target_map_stable_id": map_stable[target],
                "spawn": [normalize_float(v) for v in struct_field(portal, "spawn")],
                "source": source_ref("game_wasm/src/world.rs", f"MAPS[{idx}].portals", i),
            })
            portal_edges.add((min(idx, target), max(idx, target)))

        for i, trainer in enumerate(resolve_ref(m["trainers"], registry)):
            trainer = strip_type(trainer)
            p1 = [normalize_float(v) for v in struct_field(trainer, "p1")]
            p2 = [normalize_float(v) for v in struct_field(trainer, "p2")]
            entities["trainers"].append({
                "stable_id": f"trainer:{ms}:{i:02d}",
                "kind": "trainer",
                "map": idx,
                "map_stable_id": mst,
                "index": i,
                "patrol": {"a": p1, "b": p2},
                "speed": normalize_float(struct_field(trainer, "speed")),
                "save_bit": {"map": idx, "index": i, "global_offset": trainer_offsets[idx] + i},
                "battle_profile_id": "battle_profile:trainer",
                "source": source_ref("game_wasm/src/world.rs", f"MAPS[{idx}].trainers", i),
            })

        for i, enemy in enumerate(resolve_ref(m["enemies"], registry)):
            enemy = strip_type(enemy)
            x = normalize_float(struct_field(enemy, "x"))
            y = normalize_float(struct_field(enemy, "y"))
            kind = int(struct_field(enemy, "kind"))
            boss_kind = consts.get("SIDE_QUEST_BOSS_KIND", {}).get("value")
            spawn_gate = None
            if kind == 5:
                spawn_gate = "harbor_chart"
            elif boss_kind is not None and kind == boss_kind:
                spawn_gate = "side_quest_active"
            entities["enemies"].append({
                "stable_id": f"enemy:{ms}:{i:02d}",
                "kind": "enemy",
                "map": idx,
                "map_stable_id": mst,
                "index": i,
                "position": [x, y],
                "center": [x + 8.0, y + 8.0],
                "hp": int(struct_field(enemy, "hp")),
                "speed": normalize_float(struct_field(enemy, "speed")),
                "visual_kind": kind,
                "visual_kind_name": FOE_NAMES.get(kind, "Makhluk Liar"),
                "spawn_gate": spawn_gate,
                "save_bit": {"map": idx, "index": i, "global_offset": enemy_offsets[idx] + i},
                "battle_profile_id": "battle_profile:enemy",
                "source": source_ref("game_wasm/src/world.rs", f"MAPS[{idx}].enemies", i),
            })

        for i, crate in enumerate(resolve_ref(m["crates"], registry)):
            crate = strip_type(crate)
            entities["crates"].append({
                "stable_id": f"crate:{ms}:{i:02d}",
                "kind": "crate",
                "map": idx,
                "map_stable_id": mst,
                "index": i,
                "tile": [int(struct_field(crate, "x")), int(struct_field(crate, "y"))],
                "save_group": idx,
                "save_slot": i,
                "source": source_ref("game_wasm/src/world.rs", f"MAPS[{idx}].crates", i),
            })

        for i, plate in enumerate(resolve_ref(m["plates"], registry)):
            plate = strip_type(plate)
            entities["plates"].append({
                "stable_id": f"plate:{ms}:{i:02d}",
                "kind": "plate",
                "map": idx,
                "map_stable_id": mst,
                "index": i,
                "tile": [int(struct_field(plate, "x")), int(struct_field(plate, "y"))],
                "gate_id": int(struct_field(plate, "gate")),
                "source": source_ref("game_wasm/src/world.rs", f"MAPS[{idx}].plates", i),
            })

        for i, gate in enumerate(resolve_ref(m["gates"], registry)):
            gate = strip_type(gate)
            gid = int(struct_field(gate, "id"))
            req = int(struct_field(gate, "requires_flag"))
            x, y = int(struct_field(gate, "x")), int(struct_field(gate, "y"))
            w, h = int(struct_field(gate, "w")), int(struct_field(gate, "h"))
            entities["gates"].append({
                "stable_id": f"gate:{ms}:{gid}",
                "kind": "gate",
                "map": idx,
                "map_stable_id": mst,
                "index": i,
                "id": gid,
                "rect_tiles": [x, y, w, h],
                "rect_px": [x * 16, y * 16, w * 16, h * 16],
                "requires_flag": {
                    "bit": req,
                    "name": next((n for n, v in flag_names.items() if v == req), None) if req else None,
                },
                "source": source_ref("game_wasm/src/world.rs", f"MAPS[{idx}].gates", i),
            })

    # -- schedules ----------------------------------------------------------
    sched_src = strip_rust_comments(legacy.read("game_wasm/src/schedules.rs"))
    schedule_defs = parse_named_array(sched_src, "SCHEDULES")
    schedules = []
    for i, sched in enumerate(schedule_defs):
        sched = strip_type(sched)
        map_idx = int(struct_field(sched, "map"))
        npc_idx = int(struct_field(sched, "npc"))
        npc_stable = next(
            e["stable_id"] for e in entities["npcs"]
            if e["map"] == map_idx and e["index"] == npc_idx
        )
        schedules.append({
            "stable_id": f"schedule:{map_slugs[map_idx]}:{npc_idx:02d}",
            "map": map_idx,
            "npc_index": npc_idx,
            "npc_stable_id": npc_stable,
            "stops": [
                {
                    "from_hour": int(struct_field(stop, "from")),
                    "to_hour": int(struct_field(stop, "to")),
                    "position": [normalize_float(struct_field(stop, "x")), normalize_float(struct_field(stop, "y"))],
                }
                for stop in strip_type(struct_field(sched, "stops"))
            ],
            "source": source_ref("game_wasm/src/schedules.rs", "SCHEDULES", i),
        })

    for key in entities:
        entities[key].sort(key=lambda item: item["stable_id"])

    entities_doc = base_doc(
        "entities",
        ["game_wasm/src/world.rs", "game_wasm/src/schedules.rs", "game_wasm/src/lib.rs"],
        "One record per legacy map entity. save_bit.global_offset is the position of the "
        "entity's bit inside the stage_state e=/t= bit string (maps concatenated in MAPS order).",
    )
    entities_doc.update({
        "world_graph": {
            "nodes": [
                {"id": i, "stable_id": map_stable[i], "name": maps[i]["name"]}
                for i in range(len(maps))
            ],
            "edges": [list(edge) for edge in sorted(portal_edges)],
            "derived_from": "portals (undirected, deduplicated)",
        },
        "map_entity_counts": {
            map_slugs[i]: {
                key: len([e for e in entities[key] if e["map"] == i])
                for key in entities
            }
            for i in range(len(maps))
        },
        "save_bit_totals": {
            "enemies": sum(len(resolve_ref(m["enemies"], registry)) for m in maps),
            "trainers": sum(len(resolve_ref(m["trainers"], registry)) for m in maps),
            "crate_groups": len(maps),
        },
        "schedules": schedules,
        **entities,
    })

    dialogues_doc = base_doc(
        "dialogues",
        ["game_wasm/src/world.rs"],
        "All static dialogue pages: NPC lines/repeat lines, path-action texts, signs and chests. "
        "Every id is referenced from entities.json or quests.json.",
    )
    dialogues_doc["dialogues"] = sorted(dialogues, key=lambda item: item["id"])

    return {
        "maps": maps_doc,
        "entities": entities_doc,
        "dialogues": dialogues_doc,
        "flag_names": flag_names,
        "consts": consts,
        "map_slugs": map_slugs,
        "map_stable": map_stable,
        "maps_raw": maps,
        "registry": registry,
    }


# ---------------------------------------------------------------------------
# party.rs -> party.json, items_skills.json
# ---------------------------------------------------------------------------


def short_enum(value) -> str | None:
    if value is None:
        return None
    if isinstance(value, dict) and "__path__" in value:
        return value["__path__"].split("::")[-1]
    if isinstance(value, str):
        return value.split("::")[-1]
    return str(value)


def extract_party(legacy: Legacy) -> dict:
    src = strip_rust_comments(legacy.read("game_wasm/src/party.rs"))
    registry = all_array_statics(src)
    consts = parse_consts(src)
    registry = {name: deep_resolve(items, consts, registry) for name, items in registry.items()}
    mastery = parse_named_array(src, "MASTERY_SKILLS")
    tree_refs = parse_named_array(src, "JOB_TREES")
    job_trees = [resolve_ref(ref, registry) for ref in tree_refs]

    party_list = registry["PARTY"]
    jobs_list = registry["JOBS"]
    equipment_list = registry["EQUIPMENT"]
    job_names = [struct_field(strip_type(job), "name") for job in jobs_list]

    skills: dict[str, dict] = {}

    def register_skill(raw_skill, owner: str, source: dict) -> str:
        skill = strip_type(raw_skill)
        name = struct_field(skill, "name")
        stable = f"skill:{slug(name)}"
        record = {
            "stable_id": stable,
            "name": name,
            "kind": short_enum(struct_field(skill, "kind")),
            "ap_cost": int(struct_field(skill, "cost")),
            "power": int(struct_field(skill, "power")),
            "status": short_enum(struct_field(skill, "status")),
            "owners": [owner],
            "source": source,
        }
        if stable in skills:
            previous = skills[stable]
            signature = ("kind", "ap_cost", "power", "status")
            if any(previous[key] != record[key] for key in signature):
                raise ExtractionError(f"conflicting definitions for skill {name}")
            if owner not in previous["owners"]:
                previous["owners"].append(owner)
            return stable
        skills[stable] = record
        return stable

    allies = []
    for i, raw_ally in enumerate(party_list):
        ally = strip_type(raw_ally)
        name = struct_field(ally, "name")
        role = struct_field(ally, "role")
        job_index = job_names.index(role) if role in job_names else None
        skill_ids = [
            register_skill(s, f"ally:{i}", source_ref("game_wasm/src/party.rs", "PARTY", i))
            for s in struct_field(ally, "skills")
        ]
        allies.append({
            "stable_id": f"ally:{i:02d}-{slug(name)}",
            "index": i,
            "name": name,
            "role": role,
            "primary_job": job_index,
            "variant": int(struct_field(ally, "variant")),
            "base_stats": {
                "max_hp": int(struct_field(ally, "max_hp")),
                "atk": int(struct_field(ally, "atk")),
                "def": int(struct_field(ally, "def")),
                "speed": normalize_float(struct_field(ally, "speed")),
            },
            "skill_ids": skill_ids,
            "source": source_ref("game_wasm/src/party.rs", "PARTY", i),
        })

    jobs = []
    for j, raw_job in enumerate(jobs_list):
        job = strip_type(raw_job)
        jobs.append({
            "stable_id": f"job:{j}-{slug(struct_field(job, 'name'))}",
            "index": j,
            "name": struct_field(job, "name"),
            "short": struct_field(job, "short"),
            "color": [int(c) for c in struct_field(job, "color")],
            "skill_ids": [
                register_skill(s, f"job:{j}", source_ref("game_wasm/src/party.rs", "JOBS", j))
                for s in struct_field(job, "skills")
            ],
            "tree": [
                {
                    "index": k,
                    "skill_id": register_skill(
                        entry["skill"],
                        f"job:{j}:tree:{k}",
                        source_ref("game_wasm/src/party.rs", f"JOB_TREES[{j}]", k),
                    ),
                    "jp_cost": int(entry["jp_cost"]),
                    "requires": int(entry["requires"]["__some__"]) if isinstance(entry["requires"], dict) and "__some__" in entry["requires"] else None,
                }
                for k, entry in enumerate(job_trees[j])
            ],
            "source": source_ref("game_wasm/src/party.rs", "JOBS", j),
        })

    mastery_ids = [
        register_skill(s, "mastery", source_ref("game_wasm/src/party.rs", "MASTERY_SKILLS", i))
        for i, s in enumerate(mastery)
    ]

    equipment = [
        {
            "stable_id": f"equipment:{i}",
            "index": i,
            "name": struct_field(strip_type(item), "name"),
            "atk_bonus": int(struct_field(strip_type(item), "atk")),
            "def_bonus": int(struct_field(strip_type(item), "def")),
            "source": source_ref("game_wasm/src/party.rs", "EQUIPMENT", i),
        }
        for i, item in enumerate(equipment_list)
    ]

    html = legacy.read("public/index.html")
    talisman_labels = [
        ("Tanpa talisman", "Tidak ada bonus."),
        ("Pelita", "+1 AP saat pertarungan dimulai."),
        ("Tameng", "Mengurangi kerusakan saat elakan atau parry gagal."),
        ("Kompas", "+1 BP saat pertarungan dimulai."),
    ]
    for name, desc in talisman_labels:
        require_snippet(html, f"<strong>{name}</strong><small>{desc}</small>", "public/index.html talisman option")
    talismans = [
        {
            "index": i,
            "stable_id": f"talisman:{i}",
            "name": name,
            "effect": desc,
            "mechanics_ref": f"formulas.json#battle.talisman[{i}]",
            "source": {"file": "public/index.html", "symbol": "input[name=talisman]", "index": i},
        }
        for i, (name, desc) in enumerate(talisman_labels)
    ]

    status_effects = [
        {"name": "Burn", "label": "Bakar", "turns": 2, "tick_damage": 4},
        {"name": "Poison", "label": "Racun", "turns": 3, "tick_damage": 3},
    ]
    require_snippet(src, "Self::Burn => 2", "StatusEffect::turns")
    require_snippet(src, "Self::Poison => 3", "StatusEffect::turns")
    require_snippet(src, "Self::Burn => 4", "StatusEffect::tick")
    require_snippet(src, "Self::Poison => 3", "StatusEffect::tick")

    party_doc = base_doc(
        "party",
        ["game_wasm/src/party.rs", "public/index.html"],
        "Starting roster, base stats, jobs, job skill trees, equipment and talismans. "
        "Skill ids resolve into items_skills.json.",
    )
    party_doc.update({
        "allies": allies,
        "jobs": jobs,
        "mastery_skill_ids": mastery_ids,
        "equipment": equipment,
        "talismans": talismans,
        "status_effects": status_effects,
    })

    skills_doc = base_doc(
        "items_skills",
        ["game_wasm/src/party.rs", "game_wasm/src/lib.rs"],
        "Full skill catalog (deduplicated by name), consumables, shop and coin rewards.",
    )
    skills_doc.update({
        "skills": [skills[key] for key in sorted(skills)],
        "consumables": [
            {
                "stable_id": "item:tonik",
                "name": "Tonik",
                "kind": "heal",
                "heal_amount": 20,
                "max_hold": 9,
                "shop_price": 5,
                "target_rule": "most injured by hp/max_hp ratio, tie-break lowest ally index",
                "source": {"file": "game_wasm/src/lib.rs", "symbol": "GameEngine::{buy_tonic,use_tonic}"},
            }
        ],
        "supplies_initial": {"coins": 10, "tonics": 1},
        "coin_rewards": {
            "enemy_kind_default": 5,
            "enemy_kind_5": 15,
            "enemy_kind_6": 20,
            "trainer": 0,
            "harbor_report": 30,
            "forest_current": 20,
            "side_quest": 25,
        },
    })
    return {"party": party_doc, "items_skills": skills_doc, "skills": skills, "jobs": jobs, "allies": allies}


# ---------------------------------------------------------------------------
# lib.rs / clock.rs / server -> quests, flags, progression, formulas, codec
# ---------------------------------------------------------------------------


class RuleSet:
    """Build formula records whose code snippet is asserted in the legacy tree."""

    def __init__(self, legacy: Legacy):
        self.legacy = legacy
        self._src: dict[str, str] = {}

    def source(self, rel: str) -> str:
        if rel not in self._src:
            self._src[rel] = self.legacy.read(rel)
        return self._src[rel]

    def rule(self, rid: str, file: str, symbol: str, snippet, expression: str,
             value=None, unit: str | None = None, notes: str | None = None) -> dict:
        snippets = [snippet] if isinstance(snippet, str) else list(snippet)
        for text in snippets:
            require_snippet(self.source(file), text, rid)
        record = {
            "id": rid,
            "expression": expression,
            "source": {"file": file, "symbol": symbol},
            "snippet_verified": True,
        }
        if value is not None:
            record["value"] = value
        if unit:
            record["unit"] = unit
        if notes:
            record["notes"] = notes
        return record


def const_table(consts: dict[str, dict], rel: str) -> dict:
    return {
        name: {
            "type": info["type"],
            "value": info["value"] if info["parsed"] else info["raw"],
            "source": {"file": rel, "symbol": f"const {name}"},
        }
        for name, info in sorted(consts.items())
    }


def const_value(consts: dict[str, dict], name: str):
    info = consts.get(name)
    if info is None:
        raise ExtractionError(f"legacy constant {name} not found")
    return info["value"] if info["parsed"] else info["raw"]


def extract_formulas(legacy: Legacy, world: dict, party: dict) -> dict:
    rules = RuleSet(legacy)
    lib = "game_wasm/src/lib.rs"
    world_rs = "game_wasm/src/world.rs"
    party_rs = "game_wasm/src/party.rs"
    clock_rs = "game_wasm/src/clock.rs"
    linalg_rs = "game_wasm/src/linalg.rs"
    index_html = "public/index.html"

    lib_consts = parse_consts(strip_rust_comments(legacy.read(lib)))
    clock_consts = parse_consts(strip_rust_comments(legacy.read(clock_rs)))

    doc = base_doc(
        "formulas",
        [lib, world_rs, party_rs, clock_rs, linalg_rs, index_html],
        "Numeric contract of the legacy engine, grouped by subsystem. Each rule carries the "
        "exact source symbol and was verified against a verbatim source snippet at extraction "
        "time. Integer divisions are Rust integer divisions (truncating).",
    )

    doc["coordinates"] = {
        "logical_resolution": [const_value(lib_consts, "WIDTH"), const_value(lib_consts, "HEIGHT")],
        "framebuffer_scale": 2,
        "framebuffer_scale_test_build": 1,
        "tile_px": 16,
        "actor_sprite_px": 16,
        "notes": "Gameplay coordinates are logical 240x160; the non-test framebuffer is 480x320. "
                 "Tests run at SCALE=1, so a browser check is required for the 2x path.",
    }
    rules.rule("coordinates.logical_width", lib, "const WIDTH", "const WIDTH: usize = 240;", "WIDTH = 240", 240, "px")
    rules.rule("coordinates.logical_height", lib, "const HEIGHT", "const HEIGHT: usize = 160;", "HEIGHT = 160", 160, "px")
    rules.rule("coordinates.scale", lib, "const SCALE", "const SCALE: usize = if cfg!(test) { 1 } else { 2 };", "SCALE = test ? 1 : 2", 2)

    doc["constants"] = {
        lib: const_table(lib_consts, lib),
        clock_rs: const_table(
            {name: {**info, "value": deep_resolve(info["value"], clock_consts)} for name, info in clock_consts.items()},
            clock_rs,
        ),
        world_rs: const_table(world["consts"], world_rs),
    }

    doc["input"] = {
        "button_bits": {
            "up": 1, "down": 2, "left": 4, "right": 8, "a": 16, "b": 32, "p": 64, "sprint": 128,
        },
        "source": {"file": lib, "symbol": "BTN_* constants"},
        "edge_triggered": ["a", "b", "p", "up", "down", "left", "right"],
        "held": ["direction bits", "sprint"],
    }
    for name, bit in [("up", 1), ("down", 2), ("left", 4), ("right", 8), ("a", 16), ("b", 32), ("p", 64), ("sprint", 128)]:
        const = {"up": "BTN_UP", "down": "BTN_DOWN", "left": "BTN_LEFT", "right": "BTN_RIGHT",
                 "a": "BTN_A", "b": "BTN_B", "p": "BTN_P", "sprint": "BTN_SPRINT"}[name]
        rules.rule(f"input.bit.{name}", lib, const, f"const {const}: u8 = 1 << {bit.bit_length() - 1};", f"{const} = 1 << {bit.bit_length() - 1}", bit)

    doc["movement"] = [
        rules.rule("movement.walk_sprint_speed", lib, "GameEngine::update",
                   "self.player_vel = input.normalize().scale(if sprinting { 1.5 } else { 0.9 });",
                   "velocity = normalize(input) * (sprinting ? 1.5 : 0.9)", 0.9, "px/frame"),
        rules.rule("movement.ice_target_speed", lib, "GameEngine::update",
                   "let target = input.normalize().scale(if sprinting { 1.9 } else { 1.1 });",
                   "target = normalize(input) * (sprinting ? 1.9 : 1.1)", 1.1, "px/frame"),
        rules.rule("movement.ice_acceleration", lib, "GameEngine::update",
                   "self.player_vel = self.player_vel.add(target.sub(self.player_vel).scale(0.1));",
                   "velocity += (target - velocity) * 0.1", 0.1, "lerp/frame"),
        rules.rule("movement.wind_force", lib, "GameEngine::update",
                   ["let wind_force = Vec2::new(0.65, 0.0);", "self.player_vel = self.player_vel.add(wind_force);"],
                   "on wind tile (3): velocity += (0.65, 0.0)", 0.65, "px/frame"),
        rules.rule("movement.sprint_gate", lib, "GameEngine::update",
                   "let sprinting = wants_sprint && if self.sprinting { self.stamina > 0.0 } else { self.stamina >= SPRINT_MIN };",
                   "start sprint requires stamina >= 8.0; continue while stamina > 0 (hysteresis)", 8.0, "stamina"),
        rules.rule("movement.sprint_drain", lib, "GameEngine::update",
                   "self.stamina = (self.stamina - SPRINT_DRAIN).max(0.0);",
                   "stamina -= 0.15 per sprinting frame, floor 0", 0.15, "stamina/frame"),
        rules.rule("movement.stamina_regen", lib, "GameEngine::update",
                   "self.stamina = (self.stamina + 0.1).min(100.0);",
                   "when no attack/parry and not sprinting: stamina = min(stamina + 0.1, 100)", 0.1, "stamina/frame"),
        rules.rule("movement.moving_threshold", lib, "GameEngine::update",
                   "self.moving = self.player_vel.norm() > 0.25;",
                   "moving = ||velocity|| > 0.25", 0.25),
        rules.rule("movement.player_center", lib, "GameEngine::update",
                   "let tile = self.tile_at(self.player_pos.x + 8.0, self.player_pos.y + 8.0);",
                   "player centre = position + (8, 8) for tile lookups, portals, interaction", 8.0, "px"),
    ]

    doc["collision"] = [
        rules.rule("collision.solid_tiles", world_rs, "MapDef::solid_at",
                   "matches!(self.tile(tx, ty), 1 | 6)",
                   "solid = tile in {1, 6}", [1, 6]),
        rules.rule("collision.out_of_bounds", world_rs, "MapDef::tile",
                   "if tx < 0 || ty < 0 || tx as usize >= self.w || ty as usize >= self.h { return 1; }",
                   "outside the map reads as tile 1 (solid)", 1),
        rules.rule("collision.engine_solid", lib, "GameEngine::is_solid",
                   "matches!(self.tile_at(px, py), 1 | 6) || self.gate_closed_at(px, py)",
                   "solid = tile in {1,6} or a closed gate covers the point"),
        rules.rule("collision.hitbox", lib, "GameEngine::hits_wall",
                   ["let min_x = x + 2.0;", "let max_x = x + 13.9;", "let min_y = y + 2.0;", "let max_y = y + 13.9;"],
                   "actor box is [x+2.0, x+13.9] x [y+2.0, y+13.9]; any solid corner blocks", [2.0, 13.9], "px"),
        rules.rule("collision.axis_slide_x", lib, "GameEngine::update",
                   "self.player_vel = self.player_vel.slide_along_wall(Vec2::new(1.0, 0.0));",
                   "x blocked: velocity = slide_along_wall(velocity, (1,0)); x stays"),
        rules.rule("collision.axis_slide_y", lib, "GameEngine::update",
                   "self.player_vel = self.player_vel.slide_along_wall(Vec2::new(0.0, 1.0));",
                   "y blocked: velocity = slide_along_wall(velocity, (0,1)); y stays"),
        rules.rule("collision.tile_of_pixel", lib, "GameEngine::tile_at",
                   "let tx = (px.floor() as i32).div_euclid(16);",
                   "tile = floor(pixel) div_euclid 16 per axis", 16, "px"),
    ]

    doc["interaction"] = [
        rules.rule("interaction.radius", lib, "GameEngine::nearest_target",
                   "if d < 24.0 && best.map_or(true, |(_, bd)| d < bd) {",
                   "target if distance(centre, target centre) < 24.0, nearest wins", 24.0, "px"),
        rules.rule("interaction.npc_center", lib, "GameEngine::nearest_target",
                   "consider(Target::Npc(i), npc.x + 8.0, npc.y + 8.0);",
                   "NPC centre = (x + 8, y + 8)"),
        rules.rule("interaction.sign_center", lib, "GameEngine::nearest_target",
                   "sign.x as f32 * 16.0 + 8.0,",
                   "sign/chest centre = tile * 16 + 8"),
        rules.rule("interaction.portal_center", lib, "GameEngine::update",
                   ["let cx = self.player_pos.x + 8.0;", "if cx >= p.x as f32", "&& cx < (p.x + p.w) as f32"],
                   "portal triggers when the player centre is inside [x, x+w) x [y, y+h)"),
        rules.rule("interaction.portal_lock", lib, "GameEngine::load_map",
                   "self.portal_lock = 24;",
                   "24 frames after a map load portals are ignored", 24, "frames"),
    ]

    doc["camera"] = [
        rules.rule("camera.target", lib, "GameEngine::camera_target",
                   "let tx = (pos.x + 8.0 - WIDTH as f32 / 2.0).clamp(0.0, max_x);",
                   "cam = clamp(player + 8 - (120, 80), 0, map_px - (240, 160))"),
        rules.rule("camera.follow", lib, "GameEngine::update_camera",
                   "self.cam_x += (tx - self.cam_x) * 0.18;",
                   "cam += (target - cam) * 0.18", 0.18, "lerp/frame"),
        rules.rule("camera.snap", lib, "GameEngine::update_camera",
                   "if (tx - self.cam_x).abs() < 0.4 {",
                   "snap when |target - cam| < 0.4", 0.4, "px"),
    ]

    doc["battle"] = {
        "resources": [
            rules.rule("battle.max_ap", lib, "const MAX_AP", "const MAX_AP: i32 = 5;", "MAX_AP = 5", 5),
            rules.rule("battle.max_bp", lib, "const MAX_BP", "const MAX_BP: i32 = 5;", "MAX_BP = 5", 5),
            rules.rule("battle.max_boost", lib, "const MAX_BOOST", "const MAX_BOOST: u8 = 3;", "MAX_BOOST = 3", 3),
            rules.rule("battle.initial_ap", lib, "GameEngine::start_enemy_battle",
                       "ap: 3 + i32::from(self.talisman == 1),",
                       "start AP = 3 + (talisman == Pelita ? 1 : 0)", 3),
            rules.rule("battle.initial_bp", lib, "GameEngine::start_enemy_battle",
                       "bp: 1 + i32::from(self.talisman == 3),",
                       "start BP = 1 + (talisman == Kompas ? 1 : 0)", 1),
            rules.rule("battle.bp_per_round", lib, "GameEngine::begin_turn",
                       "b.bp = (b.bp + 1).min(MAX_BP);",
                       "at the start of a new round: BP = min(BP + 1, 5)"),
            rules.rule("battle.boost_cost", lib, "Battle::spend_boost",
                       ["self.boost_fx = std::mem::take(&mut self.boost);", "self.bp -= i32::from(self.boost_fx);"],
                       "spending boost consumes BP equal to the boost level"),
        ],
        "talisman": [
            {"index": 0, "name": "Tanpa talisman", "ap_bonus": 0, "bp_bonus": 0, "armor": 0},
            {"index": 1, "name": "Pelita", "ap_bonus": 1, "bp_bonus": 0, "armor": 0},
            {"index": 2, "name": "Tameng", "ap_bonus": 0, "bp_bonus": 0, "armor": 3},
            {"index": 3, "name": "Kompas", "ap_bonus": 0, "bp_bonus": 1, "armor": 0},
        ],
        "damage": [
            rules.rule("battle.boost_multiplier", lib, "boosted",
                       "value * (10 + 5 * boost) / 10",
                       "boosted(v, b) = v * (10 + 5b) / 10 (integer division)", notes="x1.0, x1.5, x2.0, x2.5 for boost 0..3"),
            rules.rule("battle.preview_damage", lib, "GameEngine::get_battle_ui",
                       "let dmg = boosted(skill.power + self.attack_stat(actor as usize) / 2, boost);",
                       "preview = boosted(power + atk/2, boost)"),
            rules.rule("battle.preview_precise", lib, "GameEngine::get_battle_ui",
                       "\"precise\":b.broken_bonus(dmg * 5 / 4)",
                       "precise preview = broken_bonus(dmg * 5 / 4)"),
            rules.rule("battle.precise_damage", lib, "GameEngine::update_battle",
                       "let damage = if precise { b.strike_damage * 5 / 4 } else { b.strike_damage };",
                       "timing hit: damage = strike * 5 / 4; else strike"),
            rules.rule("battle.broken_bonus", lib, "Battle::broken_bonus",
                       "damage * 3 / 2",
                       "if target is broken: damage = damage * 3 / 2"),
            rules.rule("battle.incoming_damage", lib, "GameEngine::incoming_damage",
                       ["let armor = if self.talisman == 2 { 3 } else { 0 };",
                        "(battle.enemy_atk - self.defense_stat(target) / 2 - armor).max(1)"],
                       "incoming = max(1, enemy_atk - def/2 - (talisman == Tameng ? 3 : 0))"),
            rules.rule("battle.guard_damage", lib, "GameEngine::update_battle",
                       "dmg = (dmg / 2).max(1);",
                       "guarding halves incoming damage, minimum 1"),
            rules.rule("battle.parry_counter", lib, "GameEngine::update_battle",
                       "b.enemy_hp -= 5 + self.attack_stat(t) / 2;",
                       "parry counter = 5 + atk/2"),
            rules.rule("battle.parry_ap", lib, "GameEngine::update_battle",
                       "b.ap = (b.ap + 1).min(MAX_AP);",
                       "parry grants +1 AP (cap 5)"),
            rules.rule("battle.quick_attack", lib, "GameEngine::update_battle",
                       "b.enemy_hp -= b.broken_bonus(boosted(8 + atk / 2, boost));",
                       "quick attack (B): broken_bonus(boosted(8 + atk/2, boost)); +1 AP"),
            rules.rule("battle.break_pressure_quick", lib, "GameEngine::update_battle",
                       "b.break_gauge = (b.break_gauge + 1).min(BREAK_MAX);",
                       "quick attack adds 1 break pressure"),
            rules.rule("battle.break_pressure_skill", lib, "GameEngine::update_battle",
                       "let pressure = if b.effect == SkillKind::Heavy { 2 } else { 1 };",
                       "landed skill adds 2 break for Heavy, else 1"),
            rules.rule("battle.break_max", lib, "const BREAK_MAX", "const BREAK_MAX: u8 = 3;", "BREAK_MAX = 3", 3),
            rules.rule("battle.weakness_extra_break", lib, "Battle::hit_weakness",
                       "self.break_gauge = (self.break_gauge + 1).min(BREAK_MAX);",
                       "hitting a weakness adds 1 more break pressure and reveals the icon"),
        ],
        "weakness_table": {
            "0": ["attack"], "1": ["heavy"], "2": ["attack", "heavy"],
            "4": ["heavy"], "5": ["heavy"], "6": ["heavy"], "3": [], "default": [],
            "bits": {"attack": 1, "heavy": 2},
            "source": {"file": lib, "symbol": "weakness_for"},
        },
        "turn_order": [
            rules.rule("battle.turn_order", lib, "GameEngine::build_order",
                       "sb.partial_cmp(&sa).unwrap_or(std::cmp::Ordering::Equal)",
                       "actors sorted by speed descending; enemy uses its battle speed; ties keep insertion order (stable sort)"),
        ],
        "timing": [
            rules.rule("battle.strike_window", lib, "GameEngine::strike_ready",
                       "if self.timing_assist { (3..=18).contains(&timer) } else { STRIKE_WINDOW.contains(&timer) }",
                       "strike ready: timer in 6..=12, with assist 3..=18"),
            rules.rule("battle.parry_window", lib, "GameEngine::parry_window",
                       "if self.timing_assist { 13 } else { PARRY_WINDOW }",
                       "parry window: timer <= 5, with assist <= 13"),
            rules.rule("battle.dodge_window", lib, "GameEngine::dodge_window",
                       "if self.timing_assist { 21 } else { DODGE_WINDOW }",
                       "dodge window: timer <= 10, with assist <= 21"),
            rules.rule("battle.strike_time", lib, "const STRIKE_TIME", "const STRIKE_TIME: u16 = 24;", "STRIKE_TIME = 24", 24, "frames"),
        ],
        "enemy_profiles": {
            "enemy": [
                rules.rule("battle.enemy.kind1", lib, "GameEngine::start_enemy_battle", "1 => (8.0, 13),", "kind 1 Roh Danau: speed 8.0, atk 13"),
                rules.rule("battle.enemy.kind2", lib, "GameEngine::start_enemy_battle", "2 => (8.5, 15),", "kind 2 Kelelawar Gua: speed 8.5, atk 15"),
                rules.rule("battle.enemy.kind5", lib, "GameEngine::start_enemy_battle", "5 => (9.0, 16),", "kind 5 Arus Penjaga: speed 9.0, atk 16"),
                rules.rule("battle.enemy.kind6", lib, "GameEngine::start_enemy_battle", "world::SIDE_QUEST_BOSS_KIND => (9.5, 18),", "kind 6 Gema Karang: speed 9.5, atk 18"),
                rules.rule("battle.enemy.default", lib, "GameEngine::start_enemy_battle", "_ => (7.5, 11),", "other kinds: speed 7.5, atk 11"),
            ],
            "trainer": [
                rules.rule("battle.trainer.hp", lib, "GameEngine::start_trainer_battle", "enemy_hp: 50,", "trainer foe HP = 50"),
                rules.rule("battle.trainer.atk", lib, "GameEngine::start_trainer_battle", "enemy_atk: 8,", "trainer foe ATK = 8"),
                rules.rule("battle.trainer.speed", lib, "GameEngine::start_trainer_battle", "let enemy_speed = 6.5;", "trainer foe speed = 6.5"),
            ],
        },
        "boss_awaken": [
            rules.rule("battle.awaken.trigger", lib, "Battle::awaken_boss",
                       "|| self.enemy_hp > self.enemy_max / 2",
                       "kinds 4,5,6 awaken once when HP <= max/2"),
            rules.rule("battle.awaken.heal", lib, "Battle::awaken_boss",
                       "self.enemy_hp = (self.enemy_hp + self.enemy_max / 4).min(self.enemy_max);",
                       "awaken heals max/4 (capped at max)"),
            rules.rule("battle.awaken.atk", lib, "Battle::awaken_boss", "self.enemy_atk += 4;", "awaken ATK += 4"),
            rules.rule("battle.awaken.speed", lib, "Battle::awaken_boss", "self.enemy_speed += 1.5;", "awaken speed += 1.5"),
        ],
        "status_effects": [
            rules.rule("battle.status.burn_turns", party_rs, "StatusEffect::turns", "Self::Burn => 2,", "Burn lasts 2 enemy turns"),
            rules.rule("battle.status.poison_turns", party_rs, "StatusEffect::turns", "Self::Poison => 3,", "Poison lasts 3 enemy turns"),
            rules.rule("battle.status.burn_tick", party_rs, "StatusEffect::tick", "Self::Burn => 4,", "Burn deals 4 at the start of the enemy turn"),
            rules.rule("battle.status.poison_tick", party_rs, "StatusEffect::tick", "Self::Poison => 3,", "Poison deals 3 at the start of the enemy turn"),
        ],
        "rewards": [
            rules.rule("battle.reward.coins", lib, "GameEngine::update_battle",
                       "self.coins = self.coins.saturating_add(foe_coin_reward(b.kind));",
                       "coins += foe_coin_reward(kind) once per won encounter with remove_enemy"),
            rules.rule("battle.reward.jp_primary", lib, "GameEngine::update_battle",
                       "progress[base] = (progress[base] + 2).min(MAX_JOB_JP);",
                       "each ally's primary job +2 JP, capped at 12"),
            rules.rule("battle.reward.jp_secondary", lib, "GameEngine::update_battle",
                       "*jp = (*jp + 1).min(MAX_JOB_JP);",
                       "each ally's secondary job +1 JP, capped at 12"),
            rules.rule("battle.reward.cooldown", lib, "GameEngine::update_battle",
                       "self.encounter_cd = 240;", "after victory: 240 frame encounter cooldown", 240, "frames"),
            rules.rule("battle.reward.invuln", lib, "GameEngine::update_battle",
                       "self.invuln = 60;", "after victory: 60 frame invulnerability", 60, "frames"),
            rules.rule("battle.reward.revive", lib, "GameEngine::update_battle",
                       "ally.hp = (ally.max_hp / 4).max(1);", "downed allies revive with max(1, max_hp/4) after victory"),
        ],
        "coin_reward_by_kind": {"0": 5, "1": 5, "2": 5, "3": 5, "4": 5, "5": 15, "6": 20, "default": 5},
        "ko_rules": {
            "enemy": "enemy_hp <= 0 at the end of an animation => Won with remove_enemy",
            "party": "all allies downed => Lost; after the timer the party respawns at the map spawn with full HP",
        },
    }

    doc["field_combat"] = [
        rules.rule("field.melee_range", lib, "const MELEE_RANGE", "const MELEE_RANGE: f32 = 32.0;", "melee range = 32.0", 32.0, "px"),
        rules.rule("field.attack_gate", lib, "GameEngine::update_combat",
                   "if b_pressed && self.attack_cd == 0 && self.stamina >= 20.0 {",
                   "B attack requires cooldown 0 and stamina >= 20"),
        rules.rule("field.attack_cost", lib, "GameEngine::update_combat",
                   ["self.stamina -= 20.0;", "self.attack_timer = 12;", "self.attack_cd = 18;"],
                   "attack: stamina -20, animation 12, cooldown 18"),
        rules.rule("field.opening_strike", lib, "GameEngine::player_attack",
                   "e.hp = (e.hp - 15).max(1);",
                   "opening strike deals 15 but never kills (min 1 HP), then a battle starts"),
        rules.rule("field.parry_gate", lib, "GameEngine::update_combat",
                   "if p_pressed && self.parry_timer == 0 && self.stamina >= 25.0 {",
                   "P parry requires timer 0 and stamina >= 25"),
        rules.rule("field.parry_window", lib, "GameEngine::update_combat",
                   "if e.state == EnemyState::Windup && e.timer <= 22 {",
                   "parry stuns enemies in windup with timer <= 22", 22, "frames"),
        rules.rule("field.parry_stun", lib, "GameEngine::update_combat",
                   "e.timer = 45;", "parried enemy is stunned for 45 frames", 45, "frames"),
        rules.rule("field.enemy_chase", lib, "GameEngine::update_enemies",
                   "if d < 80.0 && can_see[i] {", "enemy chases within 80 px with line of sight", 80.0, "px"),
        rules.rule("field.enemy_attack_range", lib, "GameEngine::update_enemies",
                   "if d > 20.0 {", "enemy closes distance until 20 px", 20.0, "px"),
        rules.rule("field.enemy_windup", lib, "GameEngine::update_enemies",
                   "e.timer = 34;", "enemy windup 34 frames", 34, "frames"),
        rules.rule("field.enemy_hit", lib, "GameEngine::update_enemies",
                   "damage += 10;", "unparried enemy hit deals 10", 10, "hp"),
        rules.rule("field.enemy_invuln", lib, "GameEngine::update_enemies",
                   "self.invuln = 50;", "player invulnerable 50 frames after a hit", 50, "frames"),
        rules.rule("field.parry_stamina", lib, "GameEngine::update_enemies",
                   "self.stamina = (self.stamina + 20.0).min(100.0);", "a parry refunds 20 stamina", 20.0),
        rules.rule("field.respawn_invuln", lib, "GameEngine::respawn",
                   "self.invuln = 90;", "respawn grants 90 frames of invulnerability", 90, "frames"),
        rules.rule("field.attack_hit_any_angle", lib, "GameEngine::player_attack",
                   "// Bisa diserang dari sudut mana pun selama masih dalam jarak serang.",
                   "the opening strike only checks distance, not facing"),
    ]

    doc["encounter"] = [
        rules.rule("encounter.dynamic_cap", lib, "const DYNAMIC_ENEMY_CAP",
                   "const DYNAMIC_ENEMY_CAP: usize = 3;", "at most 3 dynamic enemies per map", 3),
        rules.rule("encounter.wild_maps", lib, "GameEngine::spawn_random_enemy",
                   "if !matches!(self.map_idx, 1..=5) || self.battle.is_some() {",
                   "random spawns only on maps 1..=5, never during battle"),
        rules.rule("encounter.salt_loop", lib, "GameEngine::spawn_random_enemy",
                   "for salt in 1..=32u32 {", "try 32 deterministic salts before giving up", 32),
        rules.rule("encounter.hash", lib, "GameEngine::spawn_hash",
                   ["let mut n = (self.frame)", ".wrapping_mul(0x9E37_79B1)", "^ salt.wrapping_mul(0x85EB_CA6B)",
                    "^ (self.map_idx as u32);", "n ^= n >> 15;", "n = n.wrapping_mul(0x2C1B_3C6D);", "n ^ (n >> 12)"],
                   "spawn hash is a pure function of frame, salt and map index (no RNG state)"),
        rules.rule("encounter.tile", lib, "GameEngine::spawn_random_enemy",
                   ["let tx = (n % def.w as u32) as i32;", "let ty = ((n / 7) % def.h as u32) as i32;"],
                   "tile = (n % w, (n / 7) % h)"),
        rules.rule("encounter.center", lib, "GameEngine::spawn_random_enemy",
                   "let cx = tx as f32 * 16.0 + 8.0;", "spawn centre = tile * 16 + 8"),
        rules.rule("encounter.solid", lib, "GameEngine::spawn_random_enemy",
                   "if def.solid_at(tx, ty) {", "solid tiles are rejected"),
        rules.rule("encounter.min_player_distance", lib, "GameEngine::spawn_random_enemy",
                   "!far(self.player_pos.x, self.player_pos.y, 120.0)",
                   "must be at least 120 px from the player", 120.0, "px"),
        rules.rule("encounter.min_entity_distance", lib, "GameEngine::spawn_random_enemy",
                   "|| self.enemies.iter().any(|enemy| !far(enemy.pos.x, enemy.pos.y, 32.0))",
                   "must be at least 32 px from enemies/trainers/NPCs", 32.0, "px"),
        rules.rule("encounter.portal_margin", lib, "GameEngine::spawn_random_enemy",
                   ["tx >= p.x / 16 - 2", "&& tx <= (p.x + p.w) / 16 + 2"],
                   "reject tiles within 2 tiles of a portal rectangle", 2, "tiles"),
        rules.rule("encounter.interval", index_html, "public/index.html game loop",
                   "nextSpawnAt = performance.now() + 9000;",
                   "the web page calls spawn_random_enemy roughly every 9000 ms", 9000, "ms"),
        rules.rule("encounter.table.forest", lib, "GameEngine::spawn_random_enemy",
                   "1 => (0, 40, 0.25),", "map 1: kind 0, hp 40, speed 0.25"),
        rules.rule("encounter.table.lake", lib, "GameEngine::spawn_random_enemy",
                   "2 => (1, 45, 0.25),", "map 2: kind 1, hp 45, speed 0.25"),
        rules.rule("encounter.table.cave", lib, "GameEngine::spawn_random_enemy",
                   "3 => (2, 50, 0.2),", "map 3: kind 2, hp 50, speed 0.2"),
        rules.rule("encounter.table.ruins", lib, "GameEngine::spawn_random_enemy",
                   "4 => (if self.frame % 2 == 0 { 1 } else { 2 }, 50, 0.25),",
                   "map 4: kind 1/2 alternating by frame parity, hp 50, speed 0.25"),
        rules.rule("encounter.table.tower", lib, "GameEngine::spawn_random_enemy",
                   "_ => (4, 120, 0.4),", "map 5: kind 4, hp 120, speed 0.4"),
    ]

    doc["trainer_ai"] = [
        rules.rule("trainer.vision", lib, "GameEngine::update",
                   "t.spotted = trainer_can_see(t.pos, t.dir, self.player_pos, 72.0, 60.0) && trainer_los[i];",
                   "spotted = cone(range 72, fov 60 deg) and line of sight", notes="range 72 px, half-angle 30 deg"),
        rules.rule("trainer.fov_cos", linalg_rs, "trainer_can_see",
                   "let cos_half_fov = (fov_degrees * 0.5 * PI / 180.0).cos();",
                   "in cone when dot(normalize(to_player), normalize(dir)) >= cos(fov/2)"),
        rules.rule("trainer.engage", lib, "GameEngine::update",
                   "if (dx * dx + dy * dy).sqrt() < 40.0 && seen_trainer.is_none() {",
                   "battle starts when a spotting trainer is within 40 px", 40.0, "px"),
        rules.rule("trainer.patrol_pause", lib, "GameEngine::update",
                   "t.pause = 36;", "trainer pauses 36 frames at each patrol end", 36, "frames"),
        rules.rule("trainer.patrol_arrive", lib, "GameEngine::update",
                   "if delta.norm() < 2.0 {", "patrol target reached within 2 px", 2.0, "px"),
    ]

    doc["crate"] = [
        rules.rule("crate.push_lock", lib, "GameEngine::try_push",
                   "self.push_lock = 10;", "10 frames between pushes", 10, "frames"),
        rules.rule("crate.deadlock_rule", lib, "GameEngine::try_push",
                   "if !self.crate_on_plate(nx, ny) && self.crate_deadlocked(nx, ny, ci) {",
                   "refuse a push that corners the crate unless it lands on a plate"),
        rules.rule("crate.deadlock_shape", lib, "GameEngine::crate_deadlocked",
                   "(left && up) || (left && down) || (right && up) || (right && down)",
                   "deadlocked when blocked on a horizontal and a vertical side"),
        rules.rule("crate.sanitize", lib, "GameEngine::sanitize_crates",
                   "if self.crate_on_plate(x, y) || !self.crate_deadlocked(x, y, i) {",
                   "on map load, a deadlocked crate not on a plate returns to its initial tile"),
    ]

    doc["clock"] = [
        rules.rule("clock.day_frames", clock_rs, "const DAY_FRAMES",
                   "pub(crate) const DAY_FRAMES: u32 = 28_800;", "one day = 28800 frames (8 real minutes at 60 fps)", 28800, "frames"),
        rules.rule("clock.start_frame", clock_rs, "const START_FRAME",
                   "pub(crate) const START_FRAME: u32 = DAY_FRAMES * 8 / 24;", "game starts at 08:00", 9600, "frames"),
        rules.rule("clock.phase_ranges", clock_rs, "phase_name",
                   ["5..=9 => \"Pagi\",", "10..=14 => \"Siang\",", "15..=17 => \"Sore\",", "18..=20 => \"Senja\","],
                   "Pagi 5-9, Siang 10-14, Sore 15-17, Senja 18-20, Malam otherwise"),
        rules.rule("clock.minutes", clock_rs, "clock_text",
                   "let minutes = (day_frame % DAY_FRAMES) as u64 * 24 * 60 / DAY_FRAMES as u64;",
                   "minutes = (frame mod DAY_FRAMES) * 24 * 60 / DAY_FRAMES"),
    ]

    doc["vision"] = {
        "radius": 40.0,
        "per_map": {
            "0": {"darkness": 130, "tint": [34, 26, 62]},
            "1": {"darkness": 160, "tint": [8, 20, 14]},
            "2": {"darkness": 145, "tint": [10, 22, 44]},
            "3": {"darkness": 200, "tint": [6, 4, 16]},
            "4": {"darkness": 165, "tint": [26, 16, 10]},
            "5": {"darkness": 185, "tint": [12, 8, 26]},
            "6": {"darkness": 200, "tint": [6, 4, 16]},
            "7": {"darkness": 200, "tint": [6, 4, 16]},
        },
        "source": {"file": lib, "symbol": "GameEngine::vision"},
    }
    for map_id, entry in doc["vision"]["per_map"].items():
        if int(map_id) in (0, 1, 2, 4, 5):
            rules.rule(f"vision.map{map_id}", lib, "GameEngine::vision",
                       f"{map_id} => (40.0, {entry['darkness']}, [{entry['tint'][0]}, {entry['tint'][1]}, {entry['tint'][2]}]),",
                       "per-map darkness/tint; light radius is always 40 px")

    doc["cutscene"] = [
        rules.rule("cutscene.pan_ticks", lib, "const CUTSCENE_PAN_TICKS",
                   "const CUTSCENE_PAN_TICKS: u16 = 160;", "camera pan lasts 160 ticks", 160, "frames"),
        rules.rule("cutscene.pan_px", lib, "const CUTSCENE_PAN_PX",
                   "const CUTSCENE_PAN_PX: f32 = 170.0;", "camera pans 170 logical px east", 170.0, "px"),
        rules.rule("cutscene.insert_timeout", lib, "const CUTSCENE_INSERT_TIMEOUT",
                   "const CUTSCENE_INSERT_TIMEOUT: u16 = 900;", "anime insert has a 900 frame safety timeout", 900, "frames"),
        rules.rule("cutscene.pan_lerp", lib, "GameEngine::update_cutscene",
                   "self.cam_x += (cs.cam_target.0 - self.cam_x) * 0.035;",
                   "pan lerp factor 0.035", 0.035),
        rules.rule("cutscene.return_lerp", lib, "GameEngine::update_cutscene",
                   "self.cam_x += (tx - self.cam_x) * 0.12;",
                   "return lerp factor 0.12", 0.12),
        rules.rule("cutscene.return_limit", lib, "GameEngine::update_cutscene",
                   "if arrived || cs.timer >= 90 {", "return ends when arrived or after 90 frames", 90, "frames"),
        rules.rule("cutscene.skip_marks_flag", lib, "GameEngine::skip_cutscene",
                   "self.flags |= world::FLAG_CUTSCENE_EAST;",
                   "watching and skipping both set FLAG_CUTSCENE_EAST exactly once"),
    ]

    doc["math"] = [
        rules.rule("math.dot", linalg_rs, "Vec2::dot", "self.x * other.x + self.y * other.y", "dot(u, v) = ux*vx + uy*vy"),
        rules.rule("math.norm", linalg_rs, "Vec2::norm", "self.dot(self).sqrt()", "norm(v) = sqrt(v . v)"),
        rules.rule("math.normalize", linalg_rs, "Vec2::normalize",
                   ["let n = self.norm();", "if n < 1e-6 {"],
                   "normalize(v) = v / ||v||, or (0,0) when ||v|| < 1e-6"),
        rules.rule("math.project_onto", linalg_rs, "Vec2::project_onto",
                   "a.scale(self.dot(a) / denom)", "project_a(u) = ((u.a) / (a.a)) * a; (0,0) if a.a < 1e-12"),
        rules.rule("math.slide_along_wall", linalg_rs, "Vec2::slide_along_wall",
                   "self.sub(self.project_onto(wall_normal))", "slide(v, n) = v - project_n(v)"),
    ]

    doc["presentation"] = {
        "notes": "Presentation-only values are recorded because they affect observable QA output; they are not gameplay rules.",
    }
    return doc


# ---------------------------------------------------------------------------
# flags, quests, progression, save codec
# ---------------------------------------------------------------------------

FLAG_MEANINGS = {
    "FLAG_QUEST": "Kakek Vektor sudah menyampaikan misi utama (dialog pertama selesai).",
    "FLAG_ENDING": "Kristal di Gua Proyeksi sudah ditemukan; penjaga kristal memberi restu.",
    "FLAG_KEY": "Kunci Danau sudah didapat (peti hutan selatan atau aksi Kutil).",
    "FLAG_RELIC": "Relik Gema dari peti Reruntuhan Resonansi.",
    "FLAG_TOKEN": "Kenang-kenangan dari peti Pasar Titik.",
    "FLAG_BLESSING": "Restu Juru Catat Pelabuhan; membuka gerbang teluk tersegel.",
    "FLAG_SHELL": "Kerang dari peti di teluk tersegel.",
    "FLAG_CUTSCENE_EAST": "Adegan pembuka Kristal di Timur sudah ditonton atau dilewati.",
}


def doc_comment_before(raw_src: str, name: str) -> str | None:
    lines = raw_src.splitlines()
    for i, line in enumerate(lines):
        if re.search(rf"\bconst\s+{re.escape(name)}\b", line):
            collected: list[str] = []
            j = i - 1
            while j >= 0 and lines[j].strip().startswith("//"):
                collected.insert(0, lines[j].strip().lstrip("/").strip())
                j -= 1
            text = " ".join(part for part in collected if part)
            return text or None
    return None


def extract_flags(legacy: Legacy, world: dict) -> dict:
    raw = legacy.read("game_wasm/src/world.rs")
    consts = world["consts"]
    doc = base_doc(
        "flags",
        ["game_wasm/src/world.rs", "game_wasm/src/lib.rs"],
        "Story flag bits and progress keys. `doc` is the verbatim source comment (when one "
        "exists); `meaning` is an interpretation of how the code uses the bit.",
    )
    story_flags = []
    for name, info in sorted(
        ((n, i) for n, i in consts.items() if n.startswith("FLAG_")),
        key=lambda item: item[1]["value"],
    ):
        bit = info["value"]
        require_snippet(raw, f"pub const {name}: {info['type']} = {bit};", f"flag {name}")
        story_flags.append({
            "name": name,
            "bit": bit,
            "mask_hex": f"0x{bit:02X}",
            "mask_binary": format(bit, "08b"),
            "doc": doc_comment_before(raw, name),
            "meaning": FLAG_MEANINGS.get(name),
            "source": {"file": "game_wasm/src/world.rs", "symbol": f"const {name}"},
        })
    doc["story_flags"] = story_flags
    doc["flag_space"] = {
        "type": "u8",
        "serialized_as": "stage_state field f (decimal)",
        "bit_128_reserved": "bit 128 is reserved by the side-quest design; the UI also mirrors flags into localStorage",
    }
    doc["merge_rules"] = {
        "set_story_flags": "self.flags |= flags (OR only, never clears bits)",
        "restore_stage_state": "f= assigns the parsed u8 directly",
        "browser_restore_order": "server stage_state first, then local story flags as OR-merge",
        "auto_quest_flag": "set_story_flags also sets FLAG_QUEST when map_idx >= 4 and it is missing",
        "source": {"file": "game_wasm/src/lib.rs", "symbol": "GameEngine::set_story_flags"},
    }
    require_snippet(legacy.read("game_wasm/src/lib.rs"), "self.flags |= flags;", "set_story_flags OR merge")
    require_snippet(legacy.read("game_wasm/src/lib.rs"), "self.flags |= world::FLAG_QUEST;", "auto quest flag")

    sidequest_names = [n for n in consts if n.startswith("SIDE_QUEST_")]
    doc["side_quest"] = {
        "stages": [
            {"value": 0, "name": "SIDE_QUEST_NONE", "label": "none"},
            {"value": 1, "name": "SIDE_QUEST_ACTIVE", "label": "active"},
            {"value": 2, "name": "SIDE_QUEST_BOSS_DOWN", "label": "boss_down"},
            {"value": 3, "name": "SIDE_QUEST_DONE", "label": "done"},
        ],
        "constants": {name: consts[name]["value"] for name in sorted(sidequest_names)},
        "storage": "stage_state key sq",
        "reserved_bit": 128,
    }
    for name in sidequest_names:
        require_snippet(raw, f"pub const {name}: {consts[name]['type']} = {consts[name]['value']};", f"side quest const {name}")

    doc["progress_keys"] = [
        {
            "key": "sq",
            "field": "side quest stage",
            "range": [0, 3],
            "stages": ["none", "active", "boss_down", "done"],
            "default_when_missing": 0,
            "source": {"file": "game_wasm/src/world.rs", "symbol": "SIDE_QUEST_*"},
        },
        {
            "key": "vg",
            "field": "vector gate solved",
            "range": [0, 1],
            "stages": ["closed", "solved"],
            "default_when_missing": 0,
            "source": {"file": "game_wasm/src/world.rs", "symbol": "VECTOR_GATE"},
        },
        {
            "key": "fc",
            "field": "forest current path",
            "range": [0, 2],
            "stages": ["belum baca papan", "aktif", "hadiah diambil"],
            "default_when_missing": 0,
            "source": {"file": "game_wasm/src/world.rs", "symbol": "FOREST_CURRENT_*"},
        },
    ]
    doc["chest_flag_sources"] = [
        {
            "chest": chest["stable_id"],
            "map": chest["map"],
            "flag_bit": chest["grant_flag"]["bit"],
            "flag_name": chest["grant_flag"]["name"],
        }
        for chest in world["entities"]["chests"]
    ]
    doc["item_text_by_flag"] = {
        "FLAG_KEY": "Kunci Danau",
        "other": "",
        "source": {"file": "game_wasm/src/lib.rs", "symbol": "GameEngine::get_item_text"},
    }
    return doc


def extract_quests(legacy: Legacy, world: dict, party: dict) -> dict:
    rules = RuleSet(legacy)
    lib = "game_wasm/src/lib.rs"
    world_rs = "game_wasm/src/world.rs"
    consts = world["consts"]
    lib_consts = parse_consts(strip_rust_comments(legacy.read(lib)))
    doc = base_doc(
        "quests",
        [lib, world_rs],
        "Main quest text ladder, side quest, and the three educational puzzles with their "
        "exact constants and texts.",
    )

    main_stages = [
        {"priority": 0, "flag": "FLAG_ENDING", "text": "Selesai: Kristal Proyeksi telah ditemukan."},
        {"priority": 1, "flag": "FLAG_KEY", "text": "Buka gerbang timur hutan, lalu cari Kristal di Gua Proyeksi."},
        {"priority": 2, "flag": "FLAG_QUEST", "text": "Cari Kunci Danau di peti tua hutan selatan."},
        {"priority": 3, "flag": None, "text": "Bicaralah dengan Kakek Vektor di Kampung Vektor."},
    ]
    for stage in main_stages:
        rules.rule(f"quest.main.stage{stage['priority']}", lib, "GameEngine::get_quest_text",
                   f'"{stage["text"]}"', stage["text"])
        if stage["flag"]:
            rules.rule(f"quest.main.condition{stage['priority']}", lib, "GameEngine::get_quest_text",
                       f"if self.flags & world::{stage['flag']} != 0 {{", f"stage matches when {stage['flag']} is set")
    doc["main_quest"] = {
        "id": "quest:main-kristal-timur",
        "title": "Kristal di Timur",
        "evaluation": "first matching stage in priority order (ending > key > quest > default)",
        "stages": main_stages,
        "source": {"file": lib, "symbol": "GameEngine::get_quest_text"},
    }

    side_lines = {
        "none": [
            "Gema di teluk tersegel terdengar seperti lonceng yang salah nada.",
            "Tenangkan Gema Karang di sana. Tekan P kalau kau menerima misi ini.",
        ],
        "active": [
            "Gema Karang masih mengaum di teluk tersegel.",
            "Gerbang teluk dibuka Juru Catat bila catatan ekspedisimu lengkap.",
        ],
        "boss_down": [
            "Gema yang tenang itu kau bawa pulang!",
            "Tekan P untuk menyerahkannya dan menerima hadiah.",
        ],
        "done": ["Teluk sudah bernyanyi dengan nada yang benar. Terima kasih, pengembara."],
    }
    side_objectives = {
        "none": "Cari Penjaga Mercusuar di Pelabuhan Titik.",
        "active": "Buka gerbang teluk lewat Juru Catat, lalu kalahkan Gema Karang.",
        "boss_down": "Kembali ke Penjaga Mercusuar dan serahkan gema.",
        "done": "Selesai. Teluk Titik kembali tenang.",
    }
    for stage, lines in side_lines.items():
        for line in lines:
            rules.rule(f"quest.side.lines.{stage}", lib, "GameEngine::side_quest_lines", f'"{line}"', line)
    for stage, text in side_objectives.items():
        rules.rule(f"quest.side.objective.{stage}", lib, "GameEngine::side_quest_objective", f'"{text}"', text)
    rules.rule("quest.side.title", lib, "GameEngine::get_side_quest_ui", '"title": "Gema yang Hilang"', "Gema yang Hilang")
    for value, name in [("SIDE_QUEST_ACTIVE", "active"), ("SIDE_QUEST_BOSS_DOWN", "boss_down"), ("SIDE_QUEST_DONE", "done")]:
        rules.rule(f"quest.side.state_name.{name}", lib, "GameEngine::get_side_quest_ui",
                   f'world::{value} => "{name}",', name)

    doc["side_quest"] = {
        "id": "quest:gema-yang-hilang",
        "title": "Gema yang Hilang",
        "map": consts["SIDE_QUEST_MAP"]["value"],
        "gate_id": consts["SIDE_QUEST_GATE"]["value"],
        "boss_kind": consts["SIDE_QUEST_BOSS_KIND"]["value"],
        "boss_name": "Gema Karang",
        "reward": {"coins": consts["SIDE_QUEST_COINS"]["value"], "tonics": consts["SIDE_QUEST_TONICS"]["value"]},
        "stages": ["none", "active", "boss_down", "done"],
        "lines_by_stage": side_lines,
        "objective_by_stage": side_objectives,
        "ui_fields": ["state", "state_name", "title", "objective", "boss_active", "gate_open", "reward_claimed"],
        "action_texts": {
            "accept": "Misi diterima: Gema yang Hilang. Gema Karang kini menunggu di teluk tersegel.",
            "active": "Gema Karang masih mengaum di teluk tersegel. Gerbangnya dibuka Juru Catat.",
            "turn_in": "Gema Karang telah tenang. Terima 25 koin dan satu tonik.",
            "done": "Teluk sudah tenang. Tak ada yang perlu kau lakukan lagi.",
        },
        "gate_prerequisite": "Juru Catat opens the cove gate when FLAG_QUEST|FLAG_KEY|FLAG_RELIC|FLAG_TOKEN are all set (FLAG_BLESSING).",
        "boss_spawn_condition": "side_quest == active",
        "source": {"file": lib, "symbol": "GameEngine::{get_side_quest_ui,try_path_action}"},
    }
    for text in [
        "Misi diterima: Gema yang Hilang. Gema Karang kini menunggu di teluk tersegel.",
        "Gema Karang masih mengaum di teluk tersegel. Gerbangnya dibuka Juru Catat.",
        "Gema Karang telah tenang. Terima 25 koin dan satu tonik.",
        "Teluk sudah tenang. Tak ada yang perlu kau lakukan lagi.",
        "Juru Catat: catatan lengkap! Gerbang teluk tersegel kini terbuka.",
    ]:
        rules.rule("quest.side.action_text", lib, "GameEngine::try_path_action", f'"{text}"', text)
    rules.rule("quest.side.boss_spawn", lib, "GameEngine::spawn_enemies",
               "|| self.side_quest == world::SIDE_QUEST_ACTIVE)", "boss spawns only while active")

    # -- vector gate --------------------------------------------------------
    terms = consts["VECTOR_TERMS"]["value"]
    resultant = [sum(t[0] for t in terms), sum(t[1] for t in terms)]
    sign_entity = next(s for s in world["entities"]["signs"]
                       if s["map"] == consts["VECTOR_GATE_MAP"]["value"]
                       and s["tile"] == [consts["VECTOR_GATE_SIGN_X"]["value"], consts["VECTOR_GATE_SIGN_Y"]["value"]])
    sign_dialogue = next(d for d in world["dialogues"]["dialogues"] if d["id"] == sign_entity["text_id"])
    doc["vector_gate"] = {
        "id": "puzzle:gerbang-vektor",
        "map": consts["VECTOR_GATE_MAP"]["value"],
        "gate_id": consts["VECTOR_GATE"]["value"],
        "sign_tile": [consts["VECTOR_GATE_SIGN_X"]["value"], consts["VECTOR_GATE_SIGN_Y"]["value"]],
        "sign_dialogue_id": sign_entity["text_id"],
        "terms": terms,
        "resultant": resultant,
        "rule": "solve_vector_gate(x,y) is accepted only near the sign, only once, and only when (x,y) equals the term sum.",
        "progress_key": "vg",
        "gate_open_requires": ["map == 5", "gate id == 3", "vg == 1"],
        "texts": {
            "sign": sign_dialogue["pages"][0],
            "action_hint": "Menu → Jurnal: Gerbang Vektor",
            "wrong_answer": "rejected silently (returns false); the form stays open",
        },
        "source": {"file": world_rs, "symbol": "VECTOR_TERMS/VECTOR_GATE"},
    }
    rules.rule("quest.vector.sign_hint", lib, "GameEngine::get_path_hint",
               '"Menu → Jurnal: Gerbang Vektor"', "sign hint text")
    rules.rule("quest.vector.sum", lib, "GameEngine::solve_vector_gate",
               ".fold((0, 0), |(ax, ay), (bx, by)| (ax + bx, ay + by));", "resultant = component-wise sum of terms")

    # -- forest current -----------------------------------------------------
    forest_sign = next(s for s in world["entities"]["signs"]
                       if s["map"] == consts["FOREST_CURRENT_MAP"]["value"]
                       and s["tile"] == [consts["FOREST_CURRENT_SIGN_X"]["value"], consts["FOREST_CURRENT_SIGN_Y"]["value"]])
    forest_dialogue = next(d for d in world["dialogues"]["dialogues"] if d["id"] == forest_sign["text_id"])
    try_texts = consts["FOREST_CURRENT_TRY_TEXTS"]["value"]
    doc["forest_current"] = {
        "id": "puzzle:arus-hutan",
        "map": consts["FOREST_CURRENT_MAP"]["value"],
        "sign_tile": [consts["FOREST_CURRENT_SIGN_X"]["value"], consts["FOREST_CURRENT_SIGN_Y"]["value"]],
        "sign_dialogue_id": forest_sign["text_id"],
        "pond_tile": [consts["FOREST_CURRENT_POND_X"]["value"], consts["FOREST_CURRENT_POND_Y"]["value"]],
        "hint_delta": list(consts["FOREST_CURRENT_HINT"]["value"]),
        "guard_npc_position": [consts["FOREST_CURRENT_NPC_X"]["value"], consts["FOREST_CURRENT_NPC_Y"]["value"]],
        "currents": consts["FOREST_CURRENTS"]["value"],
        "target": list(consts["FOREST_CURRENT_TARGET"]["value"]),
        "reward_coins": consts["FOREST_CURRENT_COINS"]["value"],
        "progress_key": "fc",
        "stages": {"0": "belum baca papan", "1": "aktif", "2": "hadiah diambil"},
        "rules": [
            "reading the sign sets fc = max(fc, 1)",
            "toggle is allowed only while fc == 1; at most two currents selected",
            "try requires exactly two selected; a wrong sum is free (selection resets)",
            "a correct sum sets fc = 2 and grants 20 coins once",
            "try text is chosen by the selected pair bitmask: 0b110 -> text 0, 0b101 -> text 1, otherwise text 2",
        ],
        "sign_text": forest_dialogue["pages"][0],
        "try_texts": try_texts,
        "action_texts": {
            "before_reading": "Penjaga Arus: baca dulu patok arus di jalur utama; timur menambah X, utara menambah Y.",
            "done": "Penjaga Arus: kolam sudah tenang. Hadiahmu sudah kau bawa.",
            "one_selected": "Penjaga Arus: satu arus dipilih. Tekan P lagi untuk memilih arus kedua.",
        },
    }
    for i, text in enumerate(try_texts):
        rules.rule(f"quest.forest.try_text{i}", world_rs, "FOREST_CURRENT_TRY_TEXTS", f'"{text}"', text)
    rules.rule("quest.forest.sign_sets_stage", lib, "GameEngine::update",
               "self.forest_current = self.forest_current.max(1);", "reading the sign sets fc=max(fc,1)")
    rules.rule("quest.forest.max_two", lib, "GameEngine::toggle_forest_current",
               "if self.forest_pick.count_ones() >= 2 {", "at most two currents")
    rules.rule("quest.forest.reward", lib, "GameEngine::try_forest_current",
               "self.coins = self.coins.saturating_add(world::FOREST_CURRENT_COINS);", "+20 coins once")

    # -- harbor chart -------------------------------------------------------
    doc["harbor_chart"] = {
        "id": "puzzle:bagan-pelabuhan",
        "npc": "Kapten Perahu",
        "terms": [[3, -1], [2, 4]],
        "operation": "dot",
        "answer": 2,
        "reward_coins": 30,
        "progress_keys": ["chart", "report"],
        "requires_for_chart": ["not in battle", "chart not solved", "near Kapten Perahu"],
        "requires_for_report": ["not in battle", "report not claimed", "cleared_enemies[7][0]", "near Kapten Perahu"],
        "source": {"file": lib, "symbol": "GameEngine::{solve_harbor_chart,report_harbor_quest}"},
    }
    rules.rule("quest.harbor.answer", lib, "GameEngine::solve_harbor_chart",
               "answer != Vec2::new(3.0, -1.0).dot(Vec2::new(2.0, 4.0)) as i32",
               "answer = (3,-1) . (2,4) = 2", 2)
    rules.rule("quest.harbor.reward", lib, "GameEngine::report_harbor_quest",
               "self.coins = self.coins.saturating_add(30);", "+30 coins for reporting", 30)

    # -- east crystal cutscene ----------------------------------------------
    cutscene_dialogue = "Ke timur, Vektor. Lihat kristal di perbukitan itu."
    doc["cutscene_east"] = {
        "id": "cutscene:kristal-di-timur",
        "phases": {"0": "none", "1": "camera pan", "2": "anime insert", "3": "camera return"},
        "pan_ticks": const_value(lib_consts, "CUTSCENE_PAN_TICKS"),
        "insert_timeout": const_value(lib_consts, "CUTSCENE_INSERT_TIMEOUT"),
        "pan_px": const_value(lib_consts, "CUTSCENE_PAN_PX"),
        "trigger": "map 0, near Kakek Vektor, and flags & (FLAG_QUEST | FLAG_CUTSCENE_EAST) == 0",
        "dialogue": [cutscene_dialogue],
        "completion_flag": "FLAG_CUTSCENE_EAST",
        "skip": "skip_cutscene() sets the flag and jumps to phase 3; cutscene_insert_done() sets the flag and returns.",
        "after": "Kakek dialogue opens (normal or repeat lines) and the player can move.",
    }
    rules.rule("quest.cutscene.trigger", lib, "GameEngine::update",
               "&& self.flags & (world::FLAG_QUEST | world::FLAG_CUTSCENE_EAST) == 0",
               "cutscene only before quest accepted / already seen")
    rules.rule("quest.cutscene.dialogue", lib, "GameEngine::begin_east_crystal_cutscene",
               f'"{cutscene_dialogue}"', cutscene_dialogue)

    # -- quest items --------------------------------------------------------
    doc["quest_items"] = [
        {
            "stable_id": "item:kunci-danau",
            "name": "Kunci Danau",
            "granted_by_flag": "FLAG_KEY",
            "ui_text": "Kunci Danau",
            "sources": [
                chest["stable_id"] for chest in world["entities"]["chests"]
                if chest["grant_flag"]["name"] == "FLAG_KEY"
            ] + ["npc path action Kutil (PATH_STEAL sets FLAG_KEY)"],
        },
        {"stable_id": "item:relik-gema", "name": "Relik Gema", "granted_by_flag": "FLAG_RELIC", "ui_text": ""},
        {"stable_id": "item:kenang-kenangan-pasar", "name": "Kenang-kenangan Pasar", "granted_by_flag": "FLAG_TOKEN", "ui_text": ""},
        {"stable_id": "item:kerang-teluk", "name": "Kerang Teluk", "granted_by_flag": "FLAG_SHELL", "ui_text": ""},
    ]
    return doc


def extract_progression(legacy: Legacy, world: dict, party: dict) -> dict:
    rules = RuleSet(legacy)
    lib = "game_wasm/src/lib.rs"
    party_rs = "game_wasm/src/party.rs"
    doc = base_doc(
        "progression",
        [lib, party_rs],
        "JP economy, level formula, mastery unlock, equipment/talisman slots, starting supplies "
        "and progression validation rules.",
    )
    doc["job_progression"] = {
        "jp_per_level": 4,
        "max_jp": 12,
        "level_formula": "1 + jp / 4",
        "mastery_threshold": 12,
        "mastery_rule": "when a job's JP reaches 12, its mastery skill is added to that ally's skill list",
        "mastery_skill_by_job": [
            {"job": job["index"], "job_name": job["name"], "skill_id": party["party"]["mastery_skill_ids"][job["index"]]}
            for job in party["jobs"]
        ],
        "battle_jp_reward": {"primary_job": 2, "secondary_job": 1, "cap": 12, "granted_on": "victory with remove_enemy"},
        "initial_progress": {"jp": [[0, 0, 0, 0]] * 4, "learned": [[0, 0, 0, 0]] * 4},
        "spent_jp_rule": "spent JP is derived from the learned bitmask (sum of learned entries' costs); JP is never deducted a second time",
        "valid_learned_rule": "only existing tree bits, and a prerequisite bit must be learned too",
        "source": {"file": lib, "symbol": "GameEngine::{learn_job_skill,restore_job_progress}"},
    }
    rules.rule("progression.jp_per_level", lib, "const JP_PER_LEVEL", "const JP_PER_LEVEL: u8 = 4;", "JP_PER_LEVEL = 4", 4)
    rules.rule("progression.max_jp", lib, "const MAX_JOB_JP", "const MAX_JOB_JP: u8 = 12;", "MAX_JOB_JP = 12", 12)
    rules.rule("progression.level", lib, "job_level", "1 + jp / JP_PER_LEVEL", "level = 1 + jp / 4")
    rules.rule("progression.mastery", lib, "GameEngine::skills_for", "if progress[base] >= MAX_JOB_JP {", "mastery at JP >= 12")
    rules.rule("progression.spent", party_rs, "spent_jp",
               ".map(|(_, entry)| entry.jp_cost)", "spent = sum of costs for learned bits")

    doc["equipment"] = {
        "slots": 4,
        "default": [0, 0, 0, 0],
        "options": [item["stable_id"] for item in party["party"]["equipment"]],
        "only_outside_battle": True,
        "stat_rule": "effective atk = base atk + equipment atk; effective def = base def + equipment def",
    }
    rules.rule("progression.equipment_guard", lib, "GameEngine::set_equipment",
               "if self.battle.is_some() || ally >= self.equipment.len() || item >= party::EQUIPMENT.len() {",
               "reject in battle or out-of-range ally/item")
    rules.rule("progression.equipment_atk", lib, "GameEngine::attack_stat",
               "self.allies[ally].atk + party::EQUIPMENT[self.equipment[ally]].atk", "atk + equipment atk")
    rules.rule("progression.equipment_def", lib, "GameEngine::defense_stat",
               "self.allies[ally].def + party::EQUIPMENT[self.equipment[ally]].def", "def + equipment def")
    doc["talisman"] = {
        "slots": 1,
        "default": 0,
        "options": [t["stable_id"] for t in party["party"]["talismans"]],
        "only_outside_battle": True,
        "effects": party["party"]["talismans"],
        "mechanics_ref": "formulas.json#battle.talisman",
    }
    rules.rule("progression.talisman_guard", lib, "GameEngine::set_talisman",
               "if index > 3 || self.battle.is_some() { return false; }",
               "reject index > 3 or in battle")

    doc["supplies"] = {
        "initial": {"coins": 10, "tonics": 1},
        "tonic_price": 5,
        "tonic_max": 9,
        "tonic_heal": 20,
        "merchant_npc": "Pedagang Titik",
        "buy_rule": "not in battle, near the merchant, coins >= 5, tonics < 9",
        "use_rule": "not in battle, tonics > 0, and an injured ally exists; heals the most injured ally by hp/max_hp ratio",
        "source": {"file": lib, "symbol": "GameEngine::{buy_tonic,use_tonic,injured_ally}"},
    }
    rules.rule("progression.buy_price", lib, "GameEngine::buy_tonic", "self.coins -= 5;", "price 5", 5)
    rules.rule("progression.buy_cap", lib, "GameEngine::buy_tonic", "self.tonics >= 9", "max 9 tonics", 9)
    rules.rule("progression.tonic_heal", lib, "GameEngine::use_tonic",
               "ally.hp = (ally.hp + 20).min(ally.max_hp);", "heal 20 capped at max", 20)
    rules.rule("progression.injured_ally", lib, "GameEngine::injured_ally",
               ".min_by(|(_, a), (_, b)| (a.hp * b.max_hp).cmp(&(b.hp * a.max_hp)))",
               "lowest hp/max_hp ratio; ties keep lowest index (stable min_by)")

    doc["story_progression"] = {
        "main_flag_order": ["FLAG_QUEST", "FLAG_KEY", "FLAG_RELIC|FLAG_TOKEN|FLAG_BLESSING", "FLAG_ENDING"],
        "cutscene_flag": "FLAG_CUTSCENE_EAST (independent of the main flag ladder)",
        "chest_sources": {chest["grant_flag"]["name"]: chest["stable_id"] for chest in world["entities"]["chests"]},
        "blessing_rule": "Juru Catat sets FLAG_BLESSING when QUEST|KEY|RELIC|TOKEN are all present",
    }
    rules.rule("progression.blessing", lib, "GameEngine::try_path_action",
               "== world::FLAG_QUEST | world::FLAG_KEY | world::FLAG_RELIC | world::FLAG_TOKEN",
               "blessing requires all four story flags")
    doc["puzzle_progression"] = {
        "vector_gate": {"key": "vg", "stages": [0, 1], "reward": "gate opens"},
        "forest_current": {"key": "fc", "stages": [0, 1, 2], "reward_coins": 20},
        "side_quest": {"key": "sq", "stages": [0, 1, 2, 3], "reward": {"coins": 25, "tonics": 1}},
        "harbor": {"keys": ["chart", "report"], "reward_coins": 30},
    }
    return doc


def crate_groups(entities_doc: dict, overrides: dict[int, str] | None = None) -> str:
    overrides = overrides or {}
    groups: dict[int, list[str]] = {}
    for crate in entities_doc["crates"]:
        groups.setdefault(crate["map"], []).append(f"{crate['tile'][0]},{crate['tile'][1]}")
    out = []
    for map_index in range(8):
        out.append(overrides.get(map_index, ";".join(groups.get(map_index, []))))
    return "/".join(out)


def extract_save_codec(legacy: Legacy, world: dict, party: dict) -> dict:
    rules = RuleSet(legacy)
    lib = "game_wasm/src/lib.rs"
    server = "server/src/main.rs"
    entities = world["entities"]
    enemy_total = entities["save_bit_totals"]["enemies"]
    trainer_total = entities["save_bit_totals"]["trainers"]
    zero_e = "0" * enemy_total
    zero_t = "0" * trainer_total
    fresh_crates = crate_groups(entities)
    fresh = (
        f"v1|f=0|e={zero_e}|t={zero_t}|c={fresh_crates}"
        "|coins=10|tonics=1|chart=0|report=0|sq=0|vg=0|fc=0"
    )

    first_enemy = next(e for e in entities["enemies"] if e["save_bit"]["global_offset"] == 0)
    last_enemy = next(e for e in entities["enemies"] if e["save_bit"]["global_offset"] == enemy_total - 1)
    first_trainer = next(t for t in entities["trainers"] if t["save_bit"]["global_offset"] == 0)
    bits_e = "1" + "0" * (enemy_total - 2) + "1"
    bits_t = "1" + "0" * (trainer_total - 1)
    plate_override = {2: "8,8"}

    doc = base_doc(
        "save_codec",
        [lib, server],
        "stage_state v1 wire format, job-progress v1/v2, and the server save DTO. No "
        "credentials or user data are stored here; only field names, defaults and rules.",
    )
    doc["stage_state"] = {
        "format_id": "vector-valley.stage-state",
        "version_prefix": "v1",
        "part_separator": "|",
        "key_value_separator": "=",
        "encoder_template": "v1|f={}|e={}|t={}|c={}|coins={}|tonics={}|chart={}|report={}|sq={}|vg={}|fc={}",
        "canonical_field_order": ["f", "e", "t", "c", "coins", "tonics", "chart", "report", "sq", "vg", "fc"],
        "fresh_value_at_spawn": fresh,
        "bit_string_lengths": {"e": enemy_total, "t": trainer_total, "c_groups": 8},
        "fields": [
            {"key": "f", "type": "u8", "meaning": "story flag mask", "parse": "value.parse::<u8>() ok assigns, else keeps previous", "encode": "decimal"},
            {"key": "e", "type": "bitstring", "meaning": "cleared enemies", "order": "maps in MAPS order, enemies in array order", "parse": "char '1' => true, anything else/missing => false", "encode": "all maps concatenated"},
            {"key": "t", "type": "bitstring", "meaning": "cleared trainers", "order": "maps in MAPS order, trainers in array order", "parse": "same as e", "encode": "same as e"},
            {"key": "c", "type": "crate-groups", "meaning": "crate tile per map", "parse": "if value contains '/', group i replaces crate_state[i]; otherwise crate_state[current map] = pairs. Then sanitize_crates().", "encode": "groups joined '/', each group pairs 'x,y' joined ';'"},
            {"key": "coins", "type": "u16", "meaning": "coin count", "parse": "invalid => 10", "encode": "decimal"},
            {"key": "tonics", "type": "u8", "meaning": "tonic count", "parse": "invalid => 1, then min 9", "encode": "decimal"},
            {"key": "chart", "type": "bool", "meaning": "harbor chart solved", "parse": "value == '1'", "encode": "u8 0/1"},
            {"key": "report", "type": "bool", "meaning": "harbor reward reported", "parse": "value == '1'", "encode": "u8 0/1"},
            {"key": "sq", "type": "u8", "meaning": "side quest stage", "parse": "invalid => 0, then min 3", "encode": "decimal"},
            {"key": "vg", "type": "bool", "meaning": "vector gate solved", "parse": "value == '1'", "encode": "u8 0/1"},
            {"key": "fc", "type": "u8", "meaning": "forest current stage", "parse": "invalid => 0, then min 2", "encode": "decimal"},
        ],
        "parse_rules": [
            "empty string returns without touching state",
            "parts without '=' are skipped",
            "unknown keys are ignored",
            "fields apply left to right, so later duplicates win",
            "restore_stage_state calls refresh_spawns() at the end",
            "restore_stage_state must be called after set_map: c= without '/' targets the current map",
        ],
        "source": {"file": lib, "symbol": "GameEngine::{get_stage_state,restore_stage_state,apply_bits,parse_pairs}"},
    }
    rules.rule("codec.template", lib, "GameEngine::get_stage_state",
               '"v1|f={}|e={}|t={}|c={}|coins={}|tonics={}|chart={}|report={}|sq={}|vg={}|fc={}"',
               "encoder template")
    rules.rule("codec.coins_default", lib, "GameEngine::restore_stage_state",
               '"coins" => self.coins = value.parse().unwrap_or(10),', "invalid coins => 10")
    rules.rule("codec.tonics_clamp", lib, "GameEngine::restore_stage_state",
               '"tonics" => self.tonics = value.parse::<u8>().unwrap_or(1).min(9),', "invalid tonics => 1, clamp 9")
    rules.rule("codec.sq_clamp", lib, "GameEngine::restore_stage_state",
               '"sq" => self.side_quest = value.parse::<u8>().unwrap_or(0).min(world::SIDE_QUEST_DONE),', "sq clamp 3")
    rules.rule("codec.fc_clamp", lib, "GameEngine::restore_stage_state",
               '"fc" => self.forest_current = value.parse::<u8>().unwrap_or(0).min(2),', "fc clamp 2")
    rules.rule("codec.apply_bits", lib, "GameEngine::apply_bits",
               "*slot = matches!(chars.next(), Some('1'));", "bits: '1' true, else false")
    rules.rule("codec.crate_groups", lib, "GameEngine::restore_stage_state",
               "if value.contains('/') {", "slash form distributes per map; plain form targets the current map")

    doc["stage_state"]["cases"] = [
        {
            "id": "legacy-pre-sidequest",
            "map": 1,
            "input": "v1|f=69|e=|t=|c=|coins=42|tonics=2|chart=1|report=0",
            "expected_encoded": f"v1|f=69|e={zero_e}|t={zero_t}|c={fresh_crates}|coins=42|tonics=2|chart=1|report=0|sq=0|vg=0|fc=0",
            "expected": {"flags": 69, "coins": 42, "tonics": 2, "chart": True, "report": False,
                         "sq": 0, "vg": False, "fc": 0, "enemy_count": 5, "trainer_count": 3},
        },
        {
            "id": "legacy-pre-vectorgate",
            "map": 1,
            "input": "v1|f=69|e=|t=|c=|coins=42|tonics=2|chart=1|report=0|sq=1",
            "expected_encoded": f"v1|f=69|e={zero_e}|t={zero_t}|c={fresh_crates}|coins=42|tonics=2|chart=1|report=0|sq=1|vg=0|fc=0",
            "expected": {"flags": 69, "coins": 42, "tonics": 2, "chart": True, "report": False,
                         "sq": 1, "vg": False, "fc": 0, "enemy_count": 5, "trainer_count": 3},
        },
        {
            "id": "bits-and-crate-on-plate",
            "map": 1,
            "input": f"v1|f=5|e={bits_e}|t={bits_t}|c=//{plate_override[2]}/|coins=7|tonics=9|chart=0|report=1|sq=3|vg=1|fc=2",
            "expected_encoded": f"v1|f=5|e={bits_e}|t={bits_t}|c={crate_groups(entities, plate_override)}|coins=7|tonics=9|chart=0|report=1|sq=3|vg=1|fc=2",
            "expected": {"flags": 5, "coins": 7, "tonics": 9, "chart": False, "report": True,
                         "sq": 3, "vg": True, "fc": 2, "enemy_count": 4, "trainer_count": 2,
                         "cleared_enemy_ids": [first_enemy["stable_id"], last_enemy["stable_id"]],
                         "cleared_trainer_ids": [first_trainer["stable_id"]]},
        },
        {
            "id": "clamps-and-invalid",
            "map": 1,
            "input": "v1|f=300|e=|t=|c=|coins=abc|tonics=99|chart=2|report=x|sq=9|vg=2|fc=9",
            "expected_encoded": f"v1|f=0|e={zero_e}|t={zero_t}|c={fresh_crates}|coins=10|tonics=9|chart=0|report=0|sq=3|vg=0|fc=2",
            "expected": {"flags": 0, "coins": 10, "tonics": 9, "chart": False, "report": False,
                         "sq": 3, "vg": False, "fc": 2, "enemy_count": 5, "trainer_count": 3},
        },
        {
            "id": "unknown-keys-and-missing",
            "map": 1,
            "input": "v1|zz=9|f=2|coins=3",
            "expected_encoded": f"v1|f=2|e={zero_e}|t={zero_t}|c={fresh_crates}|coins=3|tonics=1|chart=0|report=0|sq=0|vg=0|fc=0",
            "expected": {"flags": 2, "coins": 3, "tonics": 1, "chart": False, "report": False,
                         "sq": 0, "vg": False, "fc": 0, "enemy_count": 5, "trainer_count": 3},
        },
        {
            "id": "map-relative-crate",
            "map": 2,
            "input": "v1|f=0|e=|t=|c=8,8|coins=10|tonics=1",
            "expected_encoded": f"v1|f=0|e={zero_e}|t={zero_t}|c={crate_groups(entities, plate_override)}|coins=10|tonics=1|chart=0|report=0|sq=0|vg=0|fc=0",
            "expected": {"flags": 0, "coins": 10, "tonics": 1, "chart": False, "report": False,
                         "sq": 0, "vg": False, "fc": 0, "enemy_count": 5, "trainer_count": 2,
                         "gate2_open": True},
        },
    ]

    doc["job_progress"] = {
        "shape_v1": "raw 4x4 JSON array of u8 JP values",
        "shape_v2": {"v": 2, "jp": "4x4 u8", "learned": "4x4 u32 bitmask"},
        "version": 2,
        "max_jp": 12,
        "accepted_rules": [
            "empty string resets to zeros",
            "a bare 4x4 array is read as v1 (learned defaults to zero)",
            "otherwise the object must have v == 2",
            "every jp value <= 12",
            "each learned mask only contains existing tree bits with its prerequisite",
            "spent_jp(job, mask) <= jp[ally][job] for every ally/job",
            "restore_job_progress is rejected during battle",
        ],
        "cases": [
            {"id": "v1-empty", "input": "[[0,0,0,0],[0,0,0,0],[0,0,0,0],[0,0,0,0]]", "accepted": True},
            {"id": "v2-valid", "input": '{"v":2,"jp":[[5,0,0,0],[0,0,0,0],[0,0,0,0],[0,0,0,0]],"learned":[[1,0,0,0],[0,0,0,0],[0,0,0,0],[0,0,0,0]]}', "accepted": True},
            {"id": "reject-jp-over-max", "input": '[[13,0,0,0],[0,0,0,0],[0,0,0,0],[0,0,0,0]]', "accepted": False},
            {"id": "reject-wrong-version", "input": '{"v":1,"jp":[[0,0,0,0],[0,0,0,0],[0,0,0,0],[0,0,0,0]],"learned":[[0,0,0,0],[0,0,0,0],[0,0,0,0],[0,0,0,0]]}', "accepted": False},
            {"id": "reject-missing-prerequisite", "input": '{"v":2,"jp":[[0,0,0,0],[0,0,0,0],[0,0,0,0],[0,0,0,0]],"learned":[[2,0,0,0],[0,0,0,0],[0,0,0,0],[0,0,0,0]]}', "accepted": False},
            {"id": "reject-unaffordable-learned", "input": '{"v":2,"jp":[[4,0,0,0],[0,0,0,0],[0,0,0,0],[0,0,0,0]],"learned":[[1,0,0,0],[0,0,0,0],[0,0,0,0],[0,0,0,0]]}', "accepted": False},
            {"id": "reject-out-of-tree-bit", "input": '{"v":2,"jp":[[0,0,0,0],[0,0,0,0],[0,0,0,0],[0,0,0,0]],"learned":[[4,0,0,0],[0,0,0,0],[0,0,0,0],[0,0,0,0]]}', "accepted": False},
        ],
        "source": {"file": lib, "symbol": "GameEngine::{get_job_progress,restore_job_progress}"},
    }
    rules.rule("codec.job_version", lib, "const JOB_SAVE_VERSION", "const JOB_SAVE_VERSION: u8 = 2;", "job save version 2", 2)
    rules.rule("codec.job_reject_version", lib, "GameEngine::restore_job_progress",
               "if save.v != JOB_SAVE_VERSION {", "reject other versions")
    rules.rule("codec.job_reject_jp", lib, "GameEngine::restore_job_progress",
               "if progress.iter().flatten().any(|&jp| jp > MAX_JOB_JP) {", "reject jp > 12")

    doc["server_dto"] = {
        "login": {
            "method": "POST /api/login",
            "request": {
                "username": "string",
                "password": "SECRET - never recorded in fixtures",
                "slot": "u8 1..=3, default 1",
            },
            "response": {
                "user_id": "i64",
                "slot": "u8",
                "slot_has_save": "bool",
                "pos_x": "f32",
                "pos_y": "f32",
                "spotted_count": "i64",
                "map_id": "string",
                "stage_state": "string",
            },
        },
        "save": {
            "method": "POST /api/save",
            "request": {
                "slot": "u8, default 1",
                "pos_x": "f32",
                "pos_y": "f32",
                "spotted_count": "i64",
                "map_id": "string",
                "stage_state": "string, default ''",
            },
            "response": "plain text OK",
        },
        "defaults": {"pos_x": 32.0, "pos_y": 112.0, "map_id": "vector_valley", "stage_state": ""},
        "slot_has_save_rule": "stage_state non-empty OR spotted_count != 0 OR map_id != 'vector_valley' OR pos_x != 32.0 OR pos_y != 112.0",
        "session": {
            "cookie": "vector_valley_session",
            "ttl_seconds": 28800,
            "save_requires_session": True,
            "save_requires_session_slot_equal": True,
        },
        "status_codes": {
            "login_bad_slot": "400 Slot simpan tidak valid.",
            "login_bad_password": "401 Kata sandi untuk akun ini salah.",
            "save_no_session": "401 Sesi berakhir. Silakan login kembali.",
            "save_missing_row": "404 Progres tersimpan untuk akun ini tidak ditemukan.",
        },
        "auth_note": "Only field names and status codes are recorded. Passwords, hashes, session tokens and databases are excluded from this contract.",
        "source": {"file": server, "symbol": "AuthRes/SaveReq/slot_has_save"},
    }
    rules.rule("codec.dto.login_fields", server, "struct AuthRes", "slot_has_save: bool,", "login response includes slot_has_save")
    rules.rule("codec.dto.save_fields", server, "struct SaveReq", "stage_state: String,", "save request includes stage_state")
    rules.rule("codec.dto.defaults", server, "const SAVE_DEFAULT_X", "const SAVE_DEFAULT_X: f32 = 32.0;", "default x 32", 32.0)
    rules.rule("codec.dto.defaults_y", server, "const SAVE_DEFAULT_Y", "const SAVE_DEFAULT_Y: f32 = 112.0;", "default y 112", 112.0)
    rules.rule("codec.dto.default_map", server, "const SAVE_DEFAULT_MAP", 'const SAVE_DEFAULT_MAP: &str = "vector_valley";', "default map id vector_valley")
    rules.rule("codec.dto.session_ttl", server, "const SESSION_TTL", "const SESSION_TTL: Duration = Duration::from_secs(8 * 60 * 60);", "session 8 hours", 28800, "seconds")
    return doc


def count_rules(value) -> int:
    if isinstance(value, dict):
        return (1 if value.get("snippet_verified") else 0) + sum(count_rules(v) for v in value.values())
    if isinstance(value, list):
        return sum(count_rules(v) for v in value)
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--legacy-root", default=os.environ.get("VECTOR_VALLEY_LEGACY"))
    parser.add_argument("--out", default=None, help="output directory (default: <repo>/data/legacy/v1)")
    parser.add_argument("--check", action="store_true", help="verify the output directory is up to date instead of writing")
    args = parser.parse_args(argv)

    repo_root = Path(__file__).resolve().parent.parent
    legacy_root = Path(args.legacy_root) if args.legacy_root else repo_root.parent / "UniverseSplitter_051_054_057"
    legacy = Legacy(legacy_root)
    out_dir = Path(args.out) if args.out else repo_root / "data" / "legacy" / "v1"

    world = extract_world(legacy)
    party = extract_party(legacy)
    flags = extract_flags(legacy, world)
    quests = extract_quests(legacy, world, party)
    progression = extract_progression(legacy, world, party)
    formulas = extract_formulas(legacy, world, party)
    save_codec = extract_save_codec(legacy, world, party)

    payloads: dict[str, dict] = {
        "maps": world["maps"],
        "entities": world["entities"],
        "dialogues": world["dialogues"],
        "party": party["party"],
        "items_skills": party["items_skills"],
        "flags": flags,
        "quests": quests,
        "progression": progression,
        "formulas": formulas,
        "save_codec": save_codec,
    }
    source_files = []
    for rel in LEGACY_FILES:
        data = legacy.raw(rel)
        source_files.append({"path": rel, "bytes": len(data), "sha256": sha256_bytes(data)})

    rendered = {name: render_json(payload) for name, payload in payloads.items()}
    generated_files = []
    for name in sorted(rendered):
        data = rendered[name].encode("utf-8")
        generated_files.append({"path": f"{name}.json", "bytes": len(data), "sha256": sha256_bytes(data)})

    entities = world["entities"]
    manifest = base_doc(
        "manifest",
        LEGACY_FILES,
        "Deterministic extraction manifest. Same legacy inputs and extractor produce byte-identical "
        "output: no timestamps, absolute paths or locale-dependent formatting are recorded.",
    )
    manifest.update({
        "contract_name": "vector-valley-legacy-contract",
        "contract_version": CONTRACT_VERSION,
        "schema_version": SCHEMA_VERSION,
        "source_files": source_files,
        "generated_files": generated_files,
        "record_counts": {
            "maps": len(world["maps"]["maps"]),
            "entities": {
                key: len(entities[key])
                for key in ("npcs", "trainers", "portals", "signs", "chests", "crates", "plates", "gates", "enemies")
            },
            "schedules": len(entities["schedules"]),
            "dialogues": len(world["dialogues"]["dialogues"]),
            "allies": len(party["allies"]),
            "jobs": len(party["jobs"]),
            "job_tree_entries": sum(len(job["tree"]) for job in party["jobs"]),
            "skills": len(party["skills"]),
            "equipment": len(party["party"]["equipment"]),
            "talismans": len(party["party"]["talismans"]),
            "formula_rules_verified": count_rules(formulas),
            "quests": {
                "main": 1,
                "side": 1,
                "puzzles": 3,
                "cutscene": 1,
            },
            "save_codec_cases": {
                "stage_state": len(save_codec["stage_state"]["cases"]),
                "job_progress": len(save_codec["job_progress"]["cases"]),
            },
        },
        "output_layout": {
            "data/legacy/v1": "the contract JSON files",
            "data/legacy/schema/v1.schema.json": "JSON schema used by the validation test",
            "data/legacy/v1/traces": "seeded oracle traces (written by tools/legacy_oracle.mjs --write)",
        },
    })
    rendered["manifest"] = render_json(manifest)

    if args.check:
        stale = [
            name for name in sorted(rendered)
            if not (out_dir / f"{name}.json").is_file()
            or (out_dir / f"{name}.json").read_text(encoding="utf-8") != rendered[name]
        ]
        if stale:
            print(f"STALE: {', '.join(stale)}")
            print("run: python tools/extract_legacy.py")
            return 1
        print(f"up to date: {len(rendered)} documents in {out_dir}")
        return 0

    out_dir.mkdir(parents=True, exist_ok=True)
    for name in sorted(rendered):
        with open(out_dir / f"{name}.json", "w", encoding="utf-8", newline="\n") as handle:
            handle.write(rendered[name])

    print(f"extracted from {legacy_root}")
    print(f"  maps: {len(world['maps']['maps'])}")
    print(f"  entities: {sum(manifest['record_counts']['entities'].values())}")
    print(f"  dialogues: {manifest['record_counts']['dialogues']}")
    print(f"  skills: {manifest['record_counts']['skills']}")
    print(f"  verified formula rules: {manifest['record_counts']['formula_rules_verified']}")
    print(f"  -> {out_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

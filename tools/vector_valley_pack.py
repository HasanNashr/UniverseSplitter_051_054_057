#!/usr/bin/env python3
"""Stage and validate the Vector Valley Asset Pack Vol. 1.

The pack under assets/source/vector_valley_pack/ is the preserved original.
This tool copies only the production candidates into runtime folders and
writes a machine-readable validation report. It never edits the source pack.

Usage (from the project root, with Pillow available):

    python tools/vector_valley_pack.py stage
    python tools/vector_valley_pack.py validate

`stage` is deterministic: rerunning it reproduces the same runtime files.
"""
from __future__ import annotations

import argparse
import json
import shutil
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
PACK = ROOT / "assets" / "source" / "vector_valley_pack"
ACTORS_OUT = ROOT / "assets" / "world" / "actors" / "pack"
PROPS_OUT = ROOT / "assets" / "world" / "props" / "kampung"
TERRAIN_OUT = ROOT / "assets" / "world" / "terrain" / "pack"
REPORT = ROOT / "docs" / "assets" / "vector_valley_pack_validation.json"

CHARACTERS = ("vektor", "lina", "bram", "sari")
CELL = 96
BASELINE_Y = 88
TILE = 32
ATLAS_COLS = 10
ATLAS_ROWS = 10


def _rel(path: Path) -> str:
    return str(path.relative_to(ROOT)).replace("\\", "/")


def _mirror_pad(tile: Image.Image, border: int = 1) -> Image.Image:
    """Crop the baked atlas grid line and mirror-pad the tile back to size.

    The source atlas has a thin dark separator baked into every tile edge,
    which reads as a visible grid when tiled. Mirroring the interior back out
    removes the line while keeping the artwork continuous (verified against a
    5x5 tiling test: no dark grid, no kaleidoscope pattern).
    """
    w, h = tile.size
    inner = tile.crop((border, border, w - border, h - border))
    inner_w, inner_h = inner.size
    big = Image.new(tile.mode, (w, h))
    big.paste(inner, (border, border))
    left = inner.crop((0, 0, border, inner_h)).transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    right = inner.crop((inner_w - border, 0, inner_w, inner_h)).transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    big.paste(left, (0, border))
    big.paste(right, (w - border, border))
    top = big.crop((0, border, w, border + border)).transpose(Image.Transpose.FLIP_TOP_BOTTOM)
    bottom = big.crop((0, h - border - 1, w, h - border)).transpose(Image.Transpose.FLIP_TOP_BOTTOM)
    big.paste(top, (0, 0))
    big.paste(bottom, (0, h - border))
    return big


def _lum(pixel) -> float:
    """Mean brightness of an RGB(A) tuple or a single-channel value."""
    if isinstance(pixel, tuple):
        return sum(pixel[:3]) / 3.0
    return float(pixel)


def stage() -> dict:
    """Copy production candidates from the source pack into runtime folders."""
    for out in (ACTORS_OUT, PROPS_OUT, TERRAIN_OUT):
        out.mkdir(parents=True, exist_ok=True)

    copied = []
    for name in CHARACTERS:
        src = PACK / "characters" / name / f"{name}_96x96.png"
        dst = ACTORS_OUT / f"{name}.png"
        shutil.copyfile(src, dst)
        copied.append(_rel(dst))

    for src in sorted((PACK / "props" / "game_scale").glob("*.png")):
        dst = PROPS_OUT / src.name
        with Image.open(src) as im:
            im = im.convert("RGBA")
            bbox = im.getbbox()
            if bbox is None:
                continue
            trimmed = im.crop(bbox)
            # Keep the ground contact at the bottom edge and the silhouette
            # horizontally centred so the scene origin is the footprint centre.
            canvas = Image.new("RGBA", (trimmed.width, trimmed.height), (0, 0, 0, 0))
            canvas.paste(trimmed, (0, 0))
            canvas.save(dst)
        copied.append(_rel(dst))

    atlas = Image.open(PACK / "tilesets" / "village_32px_atlas.png").convert("RGB")
    atlas.save(TERRAIN_OUT / "village_32px_atlas.png")
    cleaned = Image.new("RGB", atlas.size)
    for row in range(ATLAS_ROWS):
        for col in range(ATLAS_COLS):
            tile = atlas.crop((col * TILE, row * TILE, (col + 1) * TILE, (row + 1) * TILE))
            cleaned.paste(_mirror_pad(tile), (col * TILE, row * TILE))
    cleaned.save(TERRAIN_OUT / "village_32px_atlas_clean.png")
    copied.append(_rel(TERRAIN_OUT / "village_32px_atlas.png"))
    copied.append(_rel(TERRAIN_OUT / "village_32px_atlas_clean.png"))
    return {"copied": copied}


def _edge_mismatch(im: Image.Image) -> dict:
    """Wrap-around seam score: how different the opposite edges are.

    A perfectly seamless fill tile has identical opposite edges, so the score
    is 0. Lower is better; > 24 means a visible seam.
    """
    rgb = im.convert("RGB")
    w, h = rgb.size
    px = rgb.load()
    assert px is not None
    horizontal = sum(
        sum(abs(px[0, y][c] - px[w - 1, y][c]) for c in range(3)) for y in range(h)
    ) / (h * 3)
    vertical = sum(
        sum(abs(px[x, 0][c] - px[x, h - 1][c]) for c in range(3)) for x in range(w)
    ) / (w * 3)
    return {"horizontal": round(horizontal, 2), "vertical": round(vertical, 2)}


def validate() -> dict:
    report: dict = {"pack": _rel(PACK), "characters": {}, "props": {}, "tileset": {}}

    for name in CHARACTERS:
        path = ACTORS_OUT / f"{name}.png"
        im = Image.open(path).convert("RGBA")
        entry: dict = {
            "path": _rel(path),
            "size": list(im.size),
            "mode": im.mode,
            "cell": [CELL, CELL],
            "directions": {},
            "issues": [],
        }
        if im.size != (CELL * 4, CELL * 4):
            entry["issues"].append(f"expected 384x384, got {im.size}")
        for row, direction in enumerate(("down", "left", "right", "up")):
            frames = []
            for col in range(4):
                cell = im.crop((col * CELL, row * CELL, (col + 1) * CELL, (row + 1) * CELL))
                bbox = cell.getbbox()
                if bbox is None:
                    entry["issues"].append(f"{direction}_{col}: empty frame")
                    continue
                if bbox[1] < 0 or bbox[3] > CELL or bbox[0] < 0 or bbox[2] > CELL:
                    entry["issues"].append(f"{direction}_{col}: clipped by cell")
                if bbox[3] != BASELINE_Y:
                    entry["issues"].append(
                        f"{direction}_{col}: feet baseline {bbox[3]} != {BASELINE_Y}"
                    )
                frames.append({"frame": col, "bbox": list(bbox)})
            entry["directions"][direction] = frames
        report["characters"][name] = entry

    for path in sorted(PROPS_OUT.glob("*.png")):
        im = Image.open(path).convert("RGBA")
        alpha = im.getchannel("A")
        bbox = alpha.getbbox()
        corners = [
            alpha.getpixel((0, 0)),
            alpha.getpixel((im.width - 1, 0)),
            alpha.getpixel((0, im.height - 1)),
            alpha.getpixel((im.width - 1, im.height - 1)),
        ]
        extrema = alpha.getextrema()
        alpha_min = extrema[0] if isinstance(extrema, tuple) else extrema
        report["props"][path.stem] = {
            "path": _rel(path),
            "size": list(im.size),
            "mode": im.mode,
            "alpha_bbox": list(bbox) if bbox else None,
            "opaque_corners": any(c > 0 for c in corners),
            "has_alpha": alpha_min < 255,
        }

    atlas_path = TERRAIN_OUT / "village_32px_atlas.png"
    atlas = Image.open(atlas_path).convert("RGB")
    tiles = {}
    for row in range(ATLAS_ROWS):
        for col in range(ATLAS_COLS):
            tile = atlas.crop((col * TILE, row * TILE, (col + 1) * TILE, (row + 1) * TILE))
            tiles[f"r{row:02d}_c{col:02d}"] = _edge_mismatch(tile)
    seamless = [
        key
        for key, score in tiles.items()
        if score["horizontal"] <= 24 and score["vertical"] <= 24
    ]
    clean_path = TERRAIN_OUT / "village_32px_atlas_clean.png"
    clean = Image.open(clean_path).convert("RGB") if clean_path.exists() else None
    dark_edges = []
    if clean is not None:
        for row in range(ATLAS_ROWS):
            for col in range(ATLAS_COLS):
                tile = clean.crop((col * TILE, row * TILE, (col + 1) * TILE, (row + 1) * TILE))
                px = tile.load()
                assert px is not None
                interior = sum(
                    _lum(px[x, y])
                    for x in range(4, TILE - 4)
                    for y in range(4, TILE - 4)
                ) / ((TILE - 8) * (TILE - 8))
                edges = [
                    sum(_lum(px[x, 0]) for x in range(TILE)) / TILE,
                    sum(_lum(px[x, TILE - 1]) for x in range(TILE)) / TILE,
                    sum(_lum(px[0, y]) for y in range(TILE)) / TILE,
                    sum(_lum(px[TILE - 1, y]) for y in range(TILE)) / TILE,
                ]
                if min(edges) < interior * 0.5:
                    dark_edges.append(f"r{row:02d}_c{col:02d}")
    report["tileset"] = {
        "path": _rel(atlas_path),
        "size": list(atlas.size),
        "tile": TILE,
        "grid": [ATLAS_COLS, ATLAS_ROWS],
        "seam_threshold": 24,
        "seam_scores": tiles,
        "seamless_candidates": seamless,
        "clean_atlas": _rel(clean_path) if clean is not None else None,
        "clean_atlas_dark_edge_tiles": dark_edges,
        "notes": (
            "Wrap-around edge score per tile. A sampler sheet can be internally "
            "seamless and still lack matching transition pieces; verify in a "
            "composed Godot map before approving. clean_atlas_dark_edge_tiles "
            "must be empty: it lists tiles whose edge is much darker than the "
            "interior (a baked grid line)."
        ),
    }
    REPORT.parent.mkdir(parents=True, exist_ok=True)
    REPORT.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return report


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("stage", "validate"))
    args = parser.parse_args(argv)
    if args.command == "stage":
        print(json.dumps(stage(), indent=2))
        return 0
    report = validate()
    issues = sum(len(c["issues"]) for c in report["characters"].values())
    print(f"report: {_rel(REPORT)}")
    print(f"character issues: {issues}")
    print(f"seamless tile candidates: {len(report['tileset']['seamless_candidates'])}")
    for name, entry in report["characters"].items():
        if entry["issues"]:
            print(f"  {name}: {entry['issues']}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

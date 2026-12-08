"""Konversi lembar PNG asset_pack menjadi konstanta Rust.

Menulis game_wasm/src/assets_pack.rs dari master di asset_pack/. Ukuran frame
dibaca dari tinggi gambar (32 px).

Pemakaian:
    python tools/import_asset_pack.py
"""

import os

from PIL import Image

BASE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(BASE)
PACK = os.path.join(ROOT, "asset_pack")
OUT = os.path.join(ROOT, "game_wasm", "src", "assets_pack.rs")

# (nama konstanta Rust, path relatif terhadap asset_pack/)
SHEETS = [
    ("PLAYER", "characters/player/player_overworld_sheet.png"),
    ("NPC_ELDER", "characters/npcs/elder/npc_elder_sheet.png"),
    ("NPC_MERCHANT", "characters/npcs/merchant/npc_merchant_sheet.png"),
    ("NPC_GUARD", "characters/npcs/guard/npc_guard_sheet.png"),
    ("NPC_KID", "characters/npcs/resident/npc_kid_sheet.png"),
    ("TILES_VILLAGE", "tilesets/village/village_tileset_sheet.png"),
    ("TILES_FOREST", "tilesets/forest/forest_tileset_sheet.png"),
    ("TILES_LAKE", "tilesets/lake/lake_tileset_sheet.png"),
    ("TILES_CAVE", "tilesets/cave/cave_tileset_sheet.png"),
    ("ENV_VILLAGE", "environment/village/village_environment_sheet.png"),
    ("ENV_FOREST", "environment/forest/forest_environment_sheet.png"),
    ("ENV_LAKE", "environment/lake/lake_environment_sheet.png"),
    ("ENV_CAVE", "environment/cave/cave_environment_sheet.png"),
    ("ENV_VILLAGE_PROPS", "environment_hd/village_props/village_props_environment_sheet.png"),
    ("ENV_FOREST_PROPS", "environment_hd/forest_props/forest_props_environment_sheet.png"),
    ("ENV_LAKE_PROPS", "environment_hd/lake_props/lake_props_environment_sheet.png"),
    ("ENV_RUINS", "environment_hd/ruins/ruins_environment_sheet.png"),
    ("ENV_TOWER", "environment_hd/tower/tower_environment_sheet.png"),
    ("ENV_MARKET", "environment_hd/market/market_environment_sheet.png"),
    ("ENV_HARBOR", "environment_hd/harbor/harbor_environment_sheet.png"),
    ("PROPS_BUILDINGS", "props/buildings/buildings_sheet.png"),
    ("PROPS_DECORATIONS", "props/decorations/decorations_sheet.png"),
    ("PROPS_FURNITURE", "props/furniture/furniture_sheet.png"),
    ("PROPS_VEGETATION", "props/vegetation/vegetation_sheet.png"),
    ("FX_CRYSTAL", "effects/lighting/crystal_glow_sheet.png"),
    ("FX_LEAF", "effects/particles/falling_leaf_sheet.png"),
    ("FX_GRASS", "effects/vegetation/grass_sway_sheet.png"),
    ("FX_LAMP", "effects/lighting/lamp_flicker_sheet.png"),
    ("FX_WATER", "effects/water/water_anim_sheet.png"),
]


def frame_pixels(path, frame, size):
    im = Image.open(path).convert("RGBA")
    ox = frame * size
    vals = []
    for y in range(size):
        for x in range(size):
            pixel = im.getpixel((ox + x, y))
            r, g, b, a = pixel if isinstance(pixel, tuple) else (0, 0, 0, 0)
            vals.append(0 if a == 0 else (a << 24) | (r << 16) | (g << 8) | b)
    return vals


def array(vals, indent="    "):
    lines = []
    for i in range(0, len(vals), 8):
        chunk = vals[i:i + 8]
        lines.append(indent + ", ".join(f"0x{int(v):08x}" for v in chunk) + ",")
    return "\n".join(lines)


def main():
    parts = [
        "//! Aset dari asset_pack/ (dibuat dengan Aseprite). Jangan diedit manual.",
        "//! Dibangkitkan oleh tools/import_asset_pack.py.",
        "",
    ]
    for name, rel in SHEETS:
        path = os.path.join(PACK, rel)
        size = Image.open(path).height
        count = Image.open(path).width // size
        parts.append(f"pub const {name}: [[u32; {size * size}]; {count}] = [")
        for f in range(count):
            parts.append("  [")
            parts.append(array(frame_pixels(path, f, size)))
            parts.append("  ],")
        parts.append("];")
        parts.append("")
    with open(OUT, "w", encoding="utf-8") as fh:
        fh.write("\n".join(parts))
    print("wrote", OUT)


if __name__ == "__main__":
    main()

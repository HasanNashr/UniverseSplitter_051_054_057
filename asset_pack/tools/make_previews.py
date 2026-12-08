"""Buat pratinjau sebelum/sesudah: aset lama vs aset baru, diskalakan NEAREST.

  python asset_pack/tools/make_previews.py
"""

import os
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "asset_pack", "previews")
BG = (24, 26, 34, 255)


def up(im, s):
    return im.resize((im.width * s, im.height * s), Image.NEAREST)


def strip_frames(sheet, frames):
    out = Image.new("RGBA", (32 * len(frames), 32))
    for i, f in enumerate(frames):
        out.paste(sheet.crop((f * 32, 0, (f + 1) * 32, 32)), (i * 32, 0))
    return out


def pair(old, new, path, scale=5):
    w = max(old.width, new.width)
    canvas = Image.new("RGBA", (w, old.height + new.height + 2), BG)
    canvas.paste(old, (0, 0), old)
    canvas.paste(new, (0, old.height + 2), new)
    canvas = up(canvas, scale)
    canvas.save(path)
    print("tulis", path, canvas.size)


def main():
    os.makedirs(OUT, exist_ok=True)
    old_player = Image.open(os.path.join(ROOT, "assets", "aseprite", "player.png")).convert("RGBA")
    new_player = Image.open(os.path.join(ROOT, "asset_pack", "characters", "player", "player_overworld_sheet.png")).convert("RGBA")
    pair(old_player, strip_frames(new_player, [0, 6, 12, 18]), os.path.join(OUT, "player_before_after.png"))

    old_trainer = Image.open(os.path.join(ROOT, "assets", "aseprite", "trainer.png")).convert("RGBA")
    new_guard = Image.open(os.path.join(ROOT, "asset_pack", "characters", "npcs", "guard", "npc_guard_sheet.png")).convert("RGBA")
    pair(old_trainer, strip_frames(new_guard, [0, 6, 12, 18]), os.path.join(OUT, "npc_before_after.png"))

    old_tiles = Image.open(os.path.join(ROOT, "assets", "aseprite", "tiles.png")).convert("RGBA")
    new_tiles = Image.open(os.path.join(ROOT, "asset_pack", "tilesets", "village", "village_tileset_sheet.png")).convert("RGBA")
    pair(old_tiles, new_tiles, os.path.join(OUT, "tiles_before_after.png"), scale=2)


if __name__ == "__main__":
    main()

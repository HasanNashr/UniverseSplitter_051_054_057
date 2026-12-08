"""Redraw the 16x16 pixel art sheets (tiles, player, trainer) with richer detail.

Outputs the same PNG files that generate.lua produces, so gen_assets_rs.py can
rebuild game_wasm/src/assets.rs afterwards:

    python assets/aseprite/redraw_assets.py
    python assets/aseprite/gen_assets_rs.py
"""

import os

from PIL import Image

BASE = os.path.dirname(os.path.abspath(__file__))

T = (0, 0, 0, 0)

# ---------------------------------------------------------------- characters

PALETTE = {
    "o": (26, 26, 46, 255),    # outline
    "h": (90, 58, 34, 255),    # hair
    "H": (138, 90, 50, 255),   # hair highlight
    "s": (248, 216, 168, 255), # skin
    "S": (216, 168, 120, 255), # skin shadow
    "e": (32, 32, 48, 255),    # eye
    "b": (216, 56, 64, 255),   # bandana / scarf
    "B": (240, 96, 96, 255),   # bandana highlight
    "t": (56, 96, 200, 255),   # tunic
    "T": (90, 136, 232, 255),  # tunic light
    "p": (40, 48, 120, 255),   # pants
    "k": (48, 48, 56, 255),    # boots
    "w": (248, 248, 240, 255), # shirt
    "W": (200, 200, 208, 255), # shirt shadow
    "c": (56, 96, 200, 255),   # cap
    "C": (90, 136, 232, 255),  # cap highlight
    "g": (120, 200, 160, 255), # glasses
}

PLAYER_DOWN = [
    "................",
    "................",
    "................",
    ".....oooooo.....",
    "....ohhhhhho....",
    "....ohHHHHho....",
    "....ohssssho....",
    "....osesseso....",
    "....osssssso....",
    ".....osssso.....",
    "....obbbbbbo....",
    "...obBbbbbbBo...",
    "...otttttttto...",
    "...otTtttTtto...",
    "....oppppppo....",
    "....okk..kko....",
]

PLAYER_UP = [
    "................",
    "................",
    "................",
    ".....oooooo.....",
    "....ohhhhhho....",
    "....ohHHHHho....",
    "....ohhhhhho....",
    "....ohhhhhho....",
    "....ohhhhhho....",
    ".....ohhhho.....",
    "....obbbbbbo....",
    "...obBbbbbbBo...",
    "...otttttttto...",
    "...otttttttto...",
    "....oppppppo....",
    "....okk..kko....",
]

PLAYER_LEFT = [
    "................",
    "................",
    "................",
    "....oooooo......",
    "...ohhhhhho.....",
    "...ohHHhhho.....",
    "...ohssssho.....",
    "...oseesso......",
    "...ossssso......",
    "....osssso......",
    "....obbbbo......",
    "...obBbbbbo.....",
    "...otttttto.....",
    "...otTtttto.....",
    "....oppppo......",
    "....okkkko......",
]

TRAINER_DOWN = [
    "................",
    "................",
    "................",
    ".....oooooo.....",
    "....occccco.....",
    "....ocCCcco.....",
    "....ossssso.....",
    "....oseesso.....",
    "....ossssso.....",
    ".....osssso.....",
    "....owwwwwwo....",
    "...owwwwwwwo....",
    "...occcwwwco....",
    "...occcWWcco....",
    "....opppppo.....",
    "....okk..kko....",
]

TRAINER_UP = [
    "................",
    "................",
    "................",
    ".....oooooo.....",
    "....occccco.....",
    "....ocCCcco.....",
    "....occccco.....",
    "....ohhhhho.....",
    "....ohhhhho.....",
    ".....ohhhho.....",
    "....owwwwwwo....",
    "...owwwwwwwo....",
    "...occcwwwco....",
    "...occcWWcco....",
    "....opppppo.....",
    "....okk..kko....",
]

TRAINER_LEFT = [
    "................",
    "................",
    "................",
    "....oooooo......",
    "...occcccco.....",
    "...ocCCccco.....",
    "...ossssso......",
    "...oseesso......",
    "...osssso.......",
    "....ossso.......",
    "....owwwo.......",
    "...owwwwwo......",
    "...occcwwo......",
    "...occcWwo......",
    "....oppppo......",
    "....okkkko......",
]


def mirror(rows):
    return [r[::-1] for r in rows]


def rows_to_image(rows):
    im = Image.new("RGBA", (16, 16), T)
    px = im.load()
    assert px is not None
    for y, row in enumerate(rows):
        assert len(row) == 16, f"row {y} is {len(row)} wide: {row!r}"
        for x, ch in enumerate(row):
            if ch != ".":
                px[x, y] = PALETTE[ch]
    return im


def character_sheet(down, up, left, right):
    sheet = Image.new("RGBA", (64, 16), T)
    for i, rows in enumerate([down, up, left, right]):
        sheet.paste(rows_to_image(rows), (i * 16, 0))
    return sheet


# --------------------------------------------------------------------- tiles

def _rng(x, y, seed):
    n = (x * 374761393 + y * 668265263 + seed * 1442695040888963407) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFF) / 255.0


def grass(im, y0, seed=1, base=(120, 200, 88), dark=(88, 168, 64), light=(152, 216, 112)):
    px = im.load()
    assert px is not None
    for y in range(16):
        for x in range(16):
            r = _rng(x, y, seed)
            if r > 0.86:
                c = light
            elif r > 0.58:
                c = dark
            else:
                c = base
            px[x, y0 + y] = (*c, 255)
    # a few blades: short vertical strokes with a highlight tip
    for i in range(5):
        bx = int(_rng(i, 7, seed) * 13) + 1
        by = int(_rng(i, 11, seed) * 10) + 2
        for k in range(3):
            if by + k < 16:
                px[bx, y0 + by + k] = (*(dark if k < 2 else light), 255)
    for i in range(3):
        bx = int(_rng(i, 23, seed) * 14) + 1
        by = int(_rng(i, 29, seed) * 13) + 2
        px[bx, y0 + by] = (*light, 255)


def tile_tree(im, y0):
    px = im.load()
    assert px is not None
    base = (32, 88, 48)
    mid = (56, 136, 72)
    light = (104, 192, 104)
    dark = (20, 64, 36)
    for y in range(16):
        for x in range(16):
            r = _rng(x, y, 5)
            c = base if r < 0.6 else (mid if r < 0.9 else dark)
            px[x, y0 + y] = (*c, 255)
    # canopy clusters
    for cy, cx, rad in [(3, 4, 3), (3, 11, 3), (8, 7, 4), (12, 3, 2), (12, 12, 2)]:
        for dy in range(-rad, rad + 1):
            for dx in range(-rad, rad + 1):
                if dx * dx + dy * dy <= rad * rad:
                    x, y = cx + dx, cy + dy
                    if 0 <= x < 16 and 0 <= y < 16:
                        r = _rng(x, y, 9)
                        c = light if (dx + dy < -1 and r > 0.3) else mid
                        px[x, y0 + y] = (*c, 255)
    # trunk
    for y in range(12, 16):
        for x in (7, 8):
            px[x, y0 + y] = (108, 72, 40, 255)
        px[6, y0 + y] = (76, 48, 28, 255)
    px[9, y0 + 15] = (76, 48, 28, 255)


def tile_ice(im, y0):
    px = im.load()
    assert px is not None
    base = (168, 224, 248)
    light = (224, 248, 255)
    mid = (128, 200, 240)
    dark = (96, 168, 216)
    for y in range(16):
        for x in range(16):
            r = _rng(x, y, 13)
            c = base if r < 0.7 else (light if r < 0.85 else mid)
            px[x, y0 + y] = (*c, 255)
    # cracks
    for pts in [[(2, 3), (5, 5), (8, 4), (10, 7)], [(12, 10), (13, 13), (11, 15)], [(3, 12), (6, 11), (8, 13)]]:
        for (x, y) in pts:
            px[x, y0 + y] = (*dark, 255)
    for (x, y) in [(4, 2), (13, 4), (1, 8), (9, 13)]:
        px[x, y0 + y] = (*light, 255)


def tile_wind(im, y0):
    grass(im, y0, seed=21, base=(112, 196, 152), dark=(80, 164, 120), light=(160, 232, 192))
    px = im.load()
    assert px is not None
    # pale swirl arcs
    for pts in [[(2, 9), (4, 7), (7, 6), (10, 7)], [(11, 12), (13, 10), (14, 7)]]:
        for (x, y) in pts:
            px[x, y0 + y] = (232, 255, 248, 255)


def tile_tall_grass(im, y0):
    px = im.load()
    assert px is not None
    base = (64, 144, 64)
    dark = (40, 112, 48)
    light = (112, 192, 96)
    for y in range(16):
        for x in range(16):
            r = _rng(x, y, 17)
            px[x, y0 + y] = (*base, 255) if r < 0.75 else (*dark, 255)
    # blade clusters
    for i in range(9):
        bx = min(int(_rng(i, 3, 17) * 14) + 1, 14)
        h = 3 + int(_rng(i, 7, 17) * 3)
        by = min(int(_rng(i, 5, 17) * 10) + 4, 16 - h)
        for k in range(h):
            px[bx, y0 + by + k] = (*dark, 255)
        px[bx, y0 + by - 1] = (*light, 255)
        px[bx + 1, y0 + by] = (*light, 255)
        px[bx - 1, y0 + by + h - 1] = (*dark, 255)


def tile_path(im, y0):
    px = im.load()
    assert px is not None
    base = (224, 192, 128)
    dark = (184, 144, 88)
    light = (248, 224, 168)
    for y in range(16):
        for x in range(16):
            r = _rng(x, y, 23)
            px[x, y0 + y] = (*base, 255) if r < 0.8 else (*dark, 255)
    for (x, y, c) in [(3, 4, dark), (4, 4, dark), (11, 9, light), (12, 9, light),
                     (7, 13, dark), (8, 13, dark), (13, 3, light), (2, 11, light)]:
        px[x, y0 + y] = (*c, 255)
    # scattered specks
    for i in range(8):
        x = int(_rng(i, 31, 23) * 16)
        y = int(_rng(i, 37, 23) * 16)
        px[x, y0 + y] = (*dark, 255)


def tile_water(im, y0):
    px = im.load()
    assert px is not None
    deep = (48, 104, 168)
    base = (64, 136, 208)
    light = (112, 184, 240)
    foam = (200, 232, 255)
    for y in range(16):
        for x in range(16):
            r = _rng(x, y, 29)
            px[x, y0 + y] = (*base, 255) if r < 0.7 else (*deep, 255)
    for yy in (3, 9, 14):
        for x in range(16):
            if (x + yy) % 5 < 3:
                px[x, y0 + yy] = (*light, 255)
    for (x, y) in [(4, 4), (12, 10), (7, 15)]:
        px[x, y0 + y] = (*foam, 255)


def tile_flowers(im, y0):
    grass(im, y0, seed=31)
    px = im.load()
    assert px is not None
    flowers = [
        (4, 5, (232, 112, 160), (255, 216, 96)),
        (11, 4, (255, 240, 248), (255, 200, 64)),
        (7, 11, (144, 160, 255), (255, 240, 160)),
        (12, 12, (255, 168, 96), (255, 240, 160)),
    ]
    for (x, y, petal, center) in flowers:
        px[x, y0 + y] = (*petal, 255)
        px[x - 1, y0 + y] = (*petal, 255)
        px[x + 1, y0 + y] = (*petal, 255)
        px[x, y0 + y - 1] = (*petal, 255)
        px[x, y0 + y + 1] = (*petal, 255)
        px[x, y0 + y] = (*center, 255)
        px[x, y0 + y + 2] = (64, 144, 64, 255)
        px[x, y0 + y + 3] = (48, 120, 56, 255)


def tile_ruins(im, y0):
    """Lantai reruntuhan: ubin batu retak dengan lumut di sela."""
    px = im.load()
    assert px is not None
    stone = (104, 96, 88)
    stone_dark = (74, 68, 64)
    stone_light = (140, 130, 118)
    mortar = (52, 48, 52)
    moss = (86, 122, 78)
    for y in range(16):
        for x in range(16):
            r = _rng(x, y, 41)
            px[x, y0 + y] = (*stone, 255) if r < 0.72 else (*stone_dark, 255)
    for i in range(16):
        px[i, y0] = (*mortar, 255)
        px[i, y0 + 8] = (*mortar, 255)
        px[0, y0 + i] = (*mortar, 255)
        px[8, y0 + i] = (*mortar, 255)
    for (x, y) in [(1, 1), (2, 1), (9, 1), (1, 9), (9, 9), (10, 9)]:
        px[x, y0 + y] = (*stone_light, 255)
    for (x, y) in [(4, 7), (5, 7), (12, 15), (13, 15), (7, 3), (15, 10)]:
        px[x, y0 + y] = (*moss, 255)


def tile_cobble(im, y0):
    px = im.load()
    assert px is not None
    base = (122, 116, 104)
    dark = (86, 80, 72)
    light = (156, 148, 132)
    for y in range(16):
        for x in range(16):
            r = _rng(x, y, 41)
            px[x, y0 + y] = (*base, 255) if r < 0.7 else (*dark, 255)
    # baris batu bergeser seperti jalan tua
    for row in range(4):
        yy = row * 4 + 1
        offset = (row % 2) * 3
        for x in range(16):
            if (x + offset) % 6 == 0:
                px[x, y0 + yy] = (*dark, 255)
                if x + 1 < 16:
                    px[x + 1, y0 + yy] = (*light, 255)


def tile_dock(im, y0):
    px = im.load()
    assert px is not None
    plank = (150, 108, 66)
    gap = (94, 64, 38)
    shine = (184, 138, 88)
    for y in range(16):
        for x in range(16):
            px[x, y0 + y] = (*plank, 255) if (y % 5) else (*gap, 255)
    for y in (2, 7, 12):
        for x in range(16):
            if _rng(x, y, 43) > 0.55:
                px[x, y0 + y] = (*shine, 255)
    for x in (1, 14):
        for y in range(16):
            px[x, y0 + y] = (*gap, 255)


def tile_sand(im, y0):
    px = im.load()
    assert px is not None
    base = (214, 190, 140)
    dark = (184, 158, 112)
    light = (238, 218, 172)
    for y in range(16):
        for x in range(16):
            r = _rng(x, y, 47)
            px[x, y0 + y] = (*base, 255) if r < 0.75 else (*dark, 255)
    for i in range(7):
        x = int(_rng(i, 53, 47) * 16)
        y = int(_rng(i, 59, 47) * 16)
        px[x, y0 + y] = (*light, 255)


def tile_sheet():
    sheet = Image.new("RGBA", (192, 16), T)
    painters = [
        lambda img: grass(img, 0, seed=1),
        lambda img: tile_tree(img, 0),
        lambda img: tile_ice(img, 0),
        lambda img: tile_wind(img, 0),
        lambda img: tile_tall_grass(img, 0),
        lambda img: tile_path(img, 0),
        lambda img: tile_water(img, 0),
        lambda img: tile_flowers(img, 0),
        lambda img: tile_ruins(img, 0),
        lambda img: tile_cobble(img, 0),
        lambda img: tile_dock(img, 0),
        lambda img: tile_sand(img, 0),
    ]
    for i, paint in enumerate(painters):
        cell = Image.new("RGBA", (16, 16), T)
        paint(cell)
        sheet.paste(cell, (i * 16, 0))
    return sheet


def save_preview(im, path, scale=8):
    im.resize((im.width * scale, im.height * scale), Image.Resampling.NEAREST).save(path)


# ------------------------------------------------------- 32px refinement pass
#
# Desain master tetap 16x16. Setiap petak diperbesar 2x; grid genap
# (2x, 2y) dipertahankan identik dengan desain lama supaya tes piksel Rust
# tetap bermakna, sedangkan piksel ganjil dipakai untuk detail subpiksel:
# tepi yang lebih halus pada karakter dan butiran tekstur yang lebih rapat
# pada tile.

def _hash(x, y, salt):
    n = (x * 374761393 + y * 668265263 + salt * 1442695040888963407) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFF) / 255.0


def _blend(a, b, t):
    return (
        round(a[0] * (1 - t) + b[0] * t),
        round(a[1] * (1 - t) + b[1] * t),
        round(a[2] * (1 - t) + b[2] * t),
        a[3],
    )


def _shade(c, amount):
    return tuple(max(0, min(255, c[i] + amount)) for i in range(3)) + (c[3],)


def refine(src, salt, texture=0, keys=()):
    """Perbesar 2x dengan detail subpiksel; grid genap tidak berubah.

    Warna di `keys` dipakai palet runtime (remap NPC/party), jadi tepinya tidak
    dicampur: piksel ganjil tetap warna aslinya agar penukaran palet tidak
    menyisakan pinggiran warna lama.
    """
    w, h = src.size
    out = Image.new("RGBA", (w * 2, h * 2), T)
    sp = src.load()
    op = out.load()
    assert sp is not None and op is not None
    for y in range(h):
        for x in range(w):
            c = sp[x, y]
            if c[3] == 0:
                continue
            right = sp[x + 1, y] if x + 1 < w else T
            down = sp[x, y + 1] if y + 1 < h else T
            diag = sp[x + 1, y + 1] if x + 1 < w and y + 1 < h else T
            locked = c in keys or right in keys or down in keys or diag in keys

            def detail(dx, dy):
                n = _hash(x * 2 + dx, y * 2 + dy, salt)
                if texture:
                    return _shade(c, int((n - 0.5) * 2 * texture))
                return c

            op[2 * x, 2 * y] = c
            if right[3] and right != c and not locked:
                op[2 * x + 1, 2 * y] = _blend(c, right, 0.45)
            else:
                op[2 * x + 1, 2 * y] = detail(1, 0)
            if down[3] and down != c and not locked:
                op[2 * x, 2 * y + 1] = _blend(c, down, 0.40)
            else:
                op[2 * x, 2 * y + 1] = detail(0, 1)
            if right[3] and down[3] and (right != c or down != c) and not locked:
                op[2 * x + 1, 2 * y + 1] = _blend(_blend(c, right, 0.3), down, 0.3)
            elif diag[3] and diag != c and not locked:
                op[2 * x + 1, 2 * y + 1] = _blend(c, diag, 0.25)
            else:
                op[2 * x + 1, 2 * y + 1] = detail(1, 1)
    return out


if __name__ == "__main__":
    player = character_sheet(PLAYER_DOWN, PLAYER_UP, PLAYER_LEFT, mirror(PLAYER_LEFT))
    trainer = character_sheet(TRAINER_DOWN, TRAINER_UP, TRAINER_LEFT, mirror(TRAINER_LEFT))
    tiles = tile_sheet()
    # Detail subpiksel: karakter halus di tepi, tile berbutir lebih rapat.
    # Warna kunci remap runtime dibiarkan keras agar palet NPC tetap bersih.
    KEY = {(216, 56, 64, 255), (160, 32, 48, 255)}
    player = refine(player, salt=1, keys=KEY)
    trainer = refine(trainer, salt=2, keys=KEY)
    tiles = refine(tiles, salt=3, texture=7)
    player.save(os.path.join(BASE, "player.png"))
    trainer.save(os.path.join(BASE, "trainer.png"))
    tiles.save(os.path.join(BASE, "tiles.png"))
    save_preview(player, os.path.join(BASE, "preview_player.png"), scale=4)
    save_preview(trainer, os.path.join(BASE, "preview_trainer.png"), scale=4)
    save_preview(tiles, os.path.join(BASE, "preview_tiles.png"), scale=4)
    print("wrote player.png, trainer.png, tiles.png (32px) + previews")

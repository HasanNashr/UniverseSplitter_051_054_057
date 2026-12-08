"""vvlib - kompiler aset Vector Valley HD.

Alur kerja:
  grid piksel bertulis tangan (per bagian tubuh / petak)
    -> compose()  : menempel bagian ke kanvas 32x32, bisa dicerminkan
    -> layers_of(): memecah warna ke lapisan Aseprite (base/shade/highlight/detail/outline)
    -> write_animset(): menulis strip PNG per lapisan + plan.json untuk jembatan MCP Aseprite

Semua koordinat dalam piksel aset. Sel standar 32x32 (16x16 logis).
"""

from PIL import Image
import json
import os

W = H = 32

# ---------------------------------------------------------------- palet
# Ramp tiga tingkat per material, konsisten dengan ART_STYLE.md lama.
PAL = {
    "ink": "#14151F", "ink_soft": "#23253A", "ink_warm": "#2A2333",
    "skin_h": "#FFE9C4", "skin": "#F6D6A8", "skin_s": "#D9AE7C", "skin_d": "#A87A52",
    "hair_h": "#8A5F38", "hair": "#5A3A22", "hair_s": "#3C2616",
    "blue_h": "#6E9AFF", "blue": "#3A64D0", "blue_s": "#27408C", "blue_d": "#1B2B5E",
    "red_h": "#FF7A6E", "red": "#D83840", "red_s": "#A02030", "red_d": "#6E1420",
    "gold_h": "#F0D494", "gold": "#C5A46D", "gold_s": "#8F7045", "bronze_d": "#5E4A2E",
    "ivory_h": "#FFFFFF", "ivory": "#F1E7D2", "ivory_s": "#CDBFA4", "ivory_d": "#9A8C72",
    "slate_h": "#5A5E72", "slate": "#3A3E50", "slate_s": "#24263A",
    "boot": "#4A3428", "boot_s": "#2E1F18",
    "grass_h": "#AEE86E", "grass": "#78C858", "grass_s": "#58A840", "grass_d": "#3E7C32",
    "moss": "#719B79", "moss_s": "#4E6E56", "moss_d": "#35503E",
    "dirt_h": "#F0DCA0", "dirt": "#E0C080", "dirt_s": "#BC9858", "dirt_d": "#8A6838",
    "stone_h": "#C8C0B2", "stone": "#948A7C", "stone_s": "#686058",
    "stone_d": "#45403A", "stone_dd": "#2B2724",
    "wood_h": "#C08A50", "wood": "#8A5A32", "wood_s": "#5E3C20", "wood_d": "#3E2814",
    "water_h": "#8ED0FF", "water": "#4A90D8", "water_s": "#2E62A8", "water_d": "#1D4278",
    "ice_h": "#E8FBFF", "ice": "#A8E0F8", "ice_s": "#6CB4D8", "ice_d": "#4688B0",
    "crys_h": "#E0B8FF", "crys": "#A070D8", "crys_s": "#6A44A0", "crys_d": "#402466",
    "pink_h": "#F8A8C8", "pink": "#E870A0", "pink_s": "#B44870",
    "yellow_h": "#FFE9A0", "yellow": "#F0C850", "yellow_s": "#C09028",
    "teal_h": "#8AE8DC", "teal": "#40C0B8", "teal_s": "#248078",
    "orange_h": "#FFC89A", "orange": "#FFA860", "orange_s": "#C07030",
    "lava_h": "#FFB080", "lava": "#FF6A38", "lava_s": "#C02E18",
    "leaf_d": "#2E5B34",
    # detail / aksen
    "eye": "#1A1420", "eye_h": "#FFFFFF", "mouth": "#8A4A3A",
    "buckle": "#F0D494", "rune": "#8AE8DC", "petal_r": "#E870A0",
    "petal_y": "#F0C850", "ember": "#FFC840",
}

# Warna yang masuk lapisan "detail" (bukan base/shade/highlight).
DETAIL = {"eye", "eye_h", "mouth", "buckle", "rune", "petal_r", "petal_y", "ember"}

LAYERS = ["base", "shade", "highlight", "detail", "outline"]


def layer_of(name):
    if name.startswith("ink"):
        return "outline"
    if name in DETAIL:
        return "detail"
    if name.endswith("_h"):
        return "highlight"
    if name.endswith("_s") or name.endswith("_d") or name.endswith("_dd"):
        return "shade"
    return "base"


def rgba(name):
    h = PAL[name].lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


def unique_palette():
    """Warna unik berurutan; nama ganda (mis. eye_h == ivory_h) tetap ada di PAL
    tetapi hanya muncul sekali di palet Aseprite supaya indeks tidak ambigu."""
    seen, out = set(), []
    for v in PAL.values():
        if v.lower() in seen:
            continue
        seen.add(v.lower())
        out.append(v)
    return out


def gpl():
    out = ["GIMP Palette", "Name: Vector Valley HD", "Columns: 8", "#"]
    for v in unique_palette():
        h = v.lstrip("#")
        out.append("%d %d %d\t%s" % (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), v))
    return "\n".join(out) + "\n"


def palette_list():
    return unique_palette()


# ---------------------------------------------------------------- grid


def check(rows, w=None, name="grid"):
    w = w or len(rows[0])
    bad = [(i, len(r), r) for i, r in enumerate(rows) if len(r) != w]
    if bad:
        msg = "\n".join("  %s baris %d panjang %d (harus %d): %r" % (name, i, n, w, r) for i, n, r in bad)
        raise AssertionError("%s: %d baris salah panjang\n%s" % (name, len(bad), msg))
    return rows


def compose(parts, placements, cell=(W, H), flip=False):
    """Tempel beberapa bagian ke kanvas. placements = [(nama_bagian, dx, dy), ...]."""
    cw, ch = cell
    canvas = [[None] * cw for _ in range(ch)]
    for name, dx, dy in placements:
        rows = check(parts[name], name=name)
        for y, row in enumerate(rows):
            for x, ch_ in enumerate(row):
                if ch_ == ".":
                    continue
                if ch_ not in LEGEND:
                    raise KeyError("%s baris %d kolom %d: karakter %r tidak ada di legenda" % (name, y, x, ch_))
                px, py = dx + x, dy + y
                assert 0 <= px < cw and 0 <= py < ch, "%s di luar kanvas: %d,%d" % (name, px, py)
                canvas[py][px] = ch_
    if flip:
        canvas = [row[::-1] for row in canvas]
    return canvas


def lint_parts(parts):
    """Laporkan semua karakter asing di semua bagian sebelum menggambar apa pun."""
    bad = []
    for pname, rows in parts.items():
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch != "." and ch not in LEGEND:
                    bad.append((pname, y, x, ch, row))
    if bad:
        msg = "\n".join("  %s baris %d kolom %d: %r di %r" % b for b in bad)
        raise ValueError("karakter tidak dikenal di legenda:\n" + msg)


LEGEND = {}


def legend(mapping):
    LEGEND.update(mapping)


def layers_of(canvas):
    imgs = {l: Image.new("RGBA", (len(canvas[0]), len(canvas))) for l in LAYERS}
    for y, row in enumerate(canvas):
        for x, ch_ in enumerate(row):
            if ch_ is None or ch_ == ".":
                continue
            name = LEGEND[ch_]
            imgs[layer_of(name)].putpixel((x, y), rgba(name))
    return imgs


def composite(imgs):
    base = Image.new("RGBA", imgs[LAYERS[0]].size)
    for l in LAYERS:
        base.alpha_composite(imgs[l])
    return base


# ---------------------------------------------------------------- pembantu grid


def canvas(w=W, h=H, fill=None):
    return [[fill] * w for _ in range(h)]


def put(g, x, y, ch):
    if 0 <= y < len(g) and 0 <= x < len(g[0]):
        g[y][x] = ch


def rect(g, x, y, w, h, ch):
    for yy in range(y, y + h):
        for xx in range(x, x + w):
            put(g, xx, yy, ch)


def rows(g):
    return ["".join(ch or "." for ch in row) for row in g]


def ground(base, specks, seed, n=16, w=W, h=H):
    """Permukaan dasar dengan bintik deterministik; aman diulang (seamless)."""
    import random

    rnd = random.Random(seed)
    g = canvas(w, h, base)
    for _ in range(n):
        x, y = rnd.randrange(w - 1), rnd.randrange(h)
        ch = rnd.choice(specks)
        g[y][x] = ch
        g[y][x + 1] = ch
        if rnd.random() < 0.3 and y + 1 < h:
            put(g, x, y + 1, ch)
    return rows(g)


def edge_band(g, side, depth, ch, w=W, h=H):
    """Pita warna di satu sisi petak (transisi terrain)."""
    for d in range(depth):
        for x in range(w):
            if side == "n":
                put(g, x, d, ch)
            elif side == "s":
                put(g, x, h - 1 - d, ch)
            elif side == "w":
                put(g, d, x, ch)
            elif side == "e":
                put(g, w - 1 - d, x, ch)
    return g


def ellipse(g, x, y, w, h, ch):
    """Elips padat di kotak (x, y, w, h)."""
    cx, cy = x + (w - 1) / 2.0, y + (h - 1) / 2.0
    rx, ry = max(w / 2.0, 0.5), max(h / 2.0, 0.5)
    for yy in range(y, y + h):
        for xx in range(x, x + w):
            dx, dy = (xx - cx) / rx, (yy - cy) / ry
            if dx * dx + dy * dy <= 1.0:
                put(g, xx, yy, ch)
    return g


def outline(g, ch="o", empty=(None, ".")):
    """Garis 1 piksel di sekeliling siluet (hanya ke sel kosong)."""
    h, w = len(g), len(g[0])
    add = []
    for y in range(h):
        for x in range(w):
            if g[y][x] not in empty:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and g[ny][nx] not in empty:
                    add.append((x, y))
                    break
    for x, y in add:
        g[y][x] = ch
    return g


# ---------------------------------------------------------------- keluaran


def write_animset(root, name, anims, out_rel, cell=(W, H), seconds_per_frame=None):
    """anims: [{"tag","fps","loop","frames":[canvas,...]}] -> strip PNG + plan.json."""
    frames = []
    tag_spans = []
    for a in anims:
        start = len(frames)
        for c in a["frames"]:
            frames.append((a["tag"], c))
        tag_spans.append(
            {"tag": a["tag"], "from": start, "to": len(frames) - 1, "fps": a["fps"], "loop": a.get("loop", True)}
        )

    d = os.path.join(root, name)
    os.makedirs(d, exist_ok=True)

    # strip per lapisan: satu PNG berisi semua frame berderet
    for l in LAYERS:
        strip = Image.new("RGBA", (cell[0] * len(frames), cell[1]))
        for i, (_, c) in enumerate(frames):
            strip.paste(layers_of(c)[l], (i * cell[0], 0))
        strip.save(os.path.join(d, "%s_%s.png" % (name, l)))

    # pratinjau gabungan (di atas latar netral)
    prev = Image.new("RGBA", (cell[0] * len(frames), cell[1]), (32, 34, 44, 255))
    for i, (_, c) in enumerate(frames):
        prev.alpha_composite(composite(layers_of(c)), (i * cell[0], 0))
    prev.save(os.path.join(d, "%s_preview.png" % name))

    durations = []
    for tag, _ in frames:
        span = next(s for s in tag_spans if s["tag"] == tag)
        durations.append(max(1, round(1000 / span["fps"])))

    plan = {
        "name": name,
        "sprite_path": out_rel,
        "cell": list(cell),
        "layers": LAYERS,
        "frame_count": len(frames),
        "tags": tag_spans,
        "durations_ms": durations,
        "strip_pattern": "%s_%s.png" % (name, "{layer}"),
    }
    with open(os.path.join(d, "plan.json"), "w", encoding="utf-8") as f:
        json.dump(plan, f, indent=2)
    print("built %-12s %2d frame, %d tag -> %s" % (name, len(frames), len(tag_spans), d))
    return plan

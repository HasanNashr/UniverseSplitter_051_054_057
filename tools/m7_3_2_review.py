"""M7.3.2 armed battle review: comparison sheets, metrics, GIFs, transitions.

Development evidence tool (not part of the game). Reads the staged Rev3 armed
strips under assets/world/actors/vol4a_candidates/rev3_armed, the approved
battle sheets under assets/world/actors/vol4a and the rendered preview captures
from M7AnimationPreview, then writes comparison images, metrics and GIFs.

    python tools/m7_3_2_review.py --shots E:/path/preview_shots --out E:/path/review
"""
import argparse
import json
import os
from collections import Counter
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

CELL = 128
ANCHOR_Y = 120
STATES = ["guard", "hit", "victory", "defeat", "cast", "attack"]
ENTRIES = [
    ("vektor", "attack"),
    ("lina", "attack"),
    ("bram", "defeat"),
    ("sari", "cast"),
]


def font(size):
    for path in (
        "C:/Windows/Fonts/consola.ttf",
        "C:/Windows/Fonts/arial.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf",
    ):
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def load_strip(path):
    image = Image.open(path).convert("RGBA")
    count = image.width // CELL
    return [image.crop((i * CELL, 0, (i + 1) * CELL, CELL)) for i in range(count)]


def color_counter(frames):
    counts = Counter()
    for frame in frames:
        for pixel in frame.getdata():
            if pixel[3] > 0:
                counts[pixel[:3]] += 1
    return counts


def nearest_palette_stats(candidate, approved, sample=40):
    palette = list(approved)
    distances = []
    for color, _ in candidate.most_common(sample):
        best = min((color[0] - q[0]) ** 2 + (color[1] - q[1]) ** 2 + (color[2] - q[2]) ** 2 for q in palette)
        distances.append(best ** 0.5)
    distances.sort()
    if not distances:
        return {}
    return {
        "median": round(distances[len(distances) // 2], 1),
        "p90": round(distances[int(len(distances) * 0.9)], 1),
        "max": round(distances[-1], 1),
    }


def metrics(frame):
    box = frame.getchannel("A").getbbox()
    alpha = frame.getchannel("A")
    pixels = [(x, y) for y in range(CELL) for x in range(CELL) if alpha.getpixel((x, y)) > 0]
    lowest = max((y for (_, y) in pixels), default=0)
    foot_pixels = [(x, y) for (x, y) in pixels if y > lowest - 6]
    foot_x = sum(x for (x, _) in foot_pixels) / len(foot_pixels) if foot_pixels else 0.0
    return {
        "bbox": list(box) if box else None,
        "width": box[2] - box[0] if box else 0,
        "height": box[3] - box[1] if box else 0,
        "top": box[1] if box else 0,
        "bottom": box[3] if box else 0,
        "opaque_pixels": len(pixels),
        "foot_x": round(foot_x, 1),
    }


def comparison_sheet(approved, armed_idle, action, out_path):
    scale = 2
    pad = 16
    label_h = 30
    cells = [("approved idle %d" % i, f, (150, 190, 220)) for i, f in enumerate(approved)]
    cells += [("armed idle %d" % i, f, (140, 235, 190)) for i, f in enumerate(armed_idle)]
    cells += [("action %d" % i, f, (240, 200, 120)) for i, f in enumerate(action)]
    cell = CELL * scale
    width = pad * 2 + len(cells) * cell + (len(cells) - 1) * 10
    height = label_h + pad * 2 + cell + 24
    sheet = Image.new("RGBA", (width, height), (8, 16, 24, 255))
    draw = ImageDraw.Draw(sheet)
    small = font(15)
    x = pad
    for label, frame, color in cells:
        draw.text((x + 4, 4), label, font=small, fill=color)
        sheet.alpha_composite(frame.resize((cell, cell), Image.Resampling.NEAREST), (x, label_h))
        x += cell + 10
    ground = label_h + ANCHOR_Y * scale
    draw.line([(pad, ground), (width - pad, ground)], fill=(255, 90, 90, 120), width=1)
    draw.text((pad, ground + 4), "ground anchor y=120 (red line)", font=small, fill=(255, 120, 120))
    sheet.convert("RGB").save(out_path, quality=95)


def crop_box(meta):
    crop = meta["crop"]
    return (crop[0], crop[1], crop[0] + crop[2], crop[1] + crop[3])


def build_action_gif(shots, meta, out_path):
    box = crop_box(meta)
    prefix = f"{meta['character'].lower()}-{meta['animation']}"
    frames = [Image.open(shots / f"{prefix}-01-idle.png").convert("RGB").crop(box)]
    durations = [500]
    for index in range(4):
        path = shots / f"{prefix}-02-candidate-f{index}.png"
        if not path.exists():
            continue
        frames.append(Image.open(path).convert("RGB").crop(box))
        durations.append(meta["frame_durations_ms"][index] or round(1000 / meta["fps"]))
    final_name = "03-held-final" if meta["hold_final"] else "03-return-idle"
    frames.append(Image.open(shots / f"{prefix}-{final_name}.png").convert("RGB").crop(box))
    durations.append(800 if meta["hold_final"] else 500)
    frames[0].save(out_path, save_all=True, append_images=frames[1:], duration=durations, loop=0, optimize=False)


def build_transition_gif(shots, meta, out_path):
    box = crop_box(meta)
    prefix = f"{meta['character'].lower()}-{meta['animation']}"
    frames = [Image.open(shots / f"{prefix}-01-idle.png").convert("RGB").crop(box)]
    durations = [450]
    for index in range(4):
        path = shots / f"{prefix}-02-candidate-f{index}.png"
        if path.exists():
            frames.append(Image.open(path).convert("RGB").crop(box))
            durations.append(meta["frame_durations_ms"][index] or round(1000 / meta["fps"]))
    for state in STATES:
        path = shots / f"{prefix}-04-state-{state}.png"
        if path.exists():
            frames.append(Image.open(path).convert("RGB").crop(box))
            durations.append(450)
    back = shots / f"{prefix}-04-back-to-armed-idle.png"
    if back.exists():
        frames.append(Image.open(back).convert("RGB").crop(box))
        durations.append(500)
    frames[0].save(out_path, save_all=True, append_images=frames[1:], duration=durations, loop=0, optimize=False)


def transition_sheet(shots, meta, out_path):
    box = crop_box(meta)
    prefix = f"{meta['character'].lower()}-{meta['animation']}"
    panels = [("armed idle", Image.open(shots / f"{prefix}-01-idle.png").convert("RGB").crop(box))]
    for state in STATES:
        path = shots / f"{prefix}-04-state-{state}.png"
        if path.exists():
            panels.append((state, Image.open(path).convert("RGB").crop(box)))
    panels.append(("back to armed", Image.open(shots / f"{prefix}-04-back-to-armed-idle.png").convert("RGB").crop(box)))
    scale = 2
    label_h = 26
    width = len(panels) * (box[2] - box[0]) * scale + (len(panels) - 1) * 6
    height = label_h + (box[3] - box[1]) * scale
    sheet = Image.new("RGB", (width, height), (8, 16, 24))
    draw = ImageDraw.Draw(sheet)
    small = font(14)
    x = 0
    for label, panel in panels:
        draw.text((x + 4, 4), label, font=small, fill=(230, 220, 180))
        sheet.paste(panel.resize((panel.width * scale, panel.height * scale), Image.Resampling.NEAREST), (x, label_h))
        x += panel.width * scale + 6
    sheet.save(out_path, quality=95)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--shots", required=True)
    parser.add_argument("--out", required=True)
    parser.add_argument("--project", default=Path(__file__).resolve().parents[1])
    args = parser.parse_args()
    project = Path(args.project)
    shots = Path(args.shots)
    out = Path(args.out)
    for folder in ("comparisons", "gifs"):
        (out / folder).mkdir(parents=True, exist_ok=True)
    report = {}
    for name, animation in ENTRIES:
        approved = load_strip(project / "assets/world/actors/vol4a" / f"chr_{name}_battle_idle.png")
        armed_idle = load_strip(project / "assets/world/actors/vol4a_candidates/rev3_armed" / f"chr_{name}_battle_idle.png")
        action = load_strip(project / "assets/world/actors/vol4a_candidates/rev3_armed" / f"chr_{name}_{animation}.png")
        palette = Counter()
        for path in sorted((project / "assets/world/actors/vol4a").glob(f"chr_{name}_*.png")):
            palette.update(color_counter(load_strip(path)))
        comparison_sheet(approved, armed_idle, action, out / "comparisons" / f"{name}-armed-comparison.png")
        meta = json.loads((shots / f"{name}-{animation}-meta.json").read_text())
        build_action_gif(shots, meta, out / "gifs" / f"{name}-action.gif")
        build_transition_gif(shots, meta, out / "gifs" / f"{name}-transitions.gif")
        transition_sheet(shots, meta, out / "comparisons" / f"{name}-transitions.png")
        entry = {
            "approved_idle": [metrics(frame) for frame in approved],
            "armed_idle": [metrics(frame) for frame in armed_idle],
            "action": [metrics(frame) for frame in action],
            "armed_idle_palette": nearest_palette_stats(color_counter(armed_idle), palette),
            "action_palette": nearest_palette_stats(color_counter(action), palette),
            "measured_frame_ms": meta["frame_ms"],
            "measured_durations_ms": meta["frame_durations_ms"],
        }
        report[name] = entry
        approved_h = entry["approved_idle"][0]["height"]
        print(f"{name:7s} approved idle {approved_h} px | armed idle heights={[f['height'] for f in entry['armed_idle']]} "
              f"widths={[f['width'] for f in entry['armed_idle']]} | action heights={[f['height'] for f in entry['action']]} "
              f"durations={entry['measured_durations_ms']}")
    (out / "metrics.json").write_text(json.dumps(report, indent=2))
    print("WROTE", out)


if __name__ == "__main__":
    main()

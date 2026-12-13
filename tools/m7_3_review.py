"""M7.3 candidate animation review: comparison sheets, metrics and GIFs.

Development evidence tool (not part of the game). Reads the staged candidate
strips under assets/world/actors/vol4a_candidates and the approved idle strips
under assets/world/actors/vol4a, writes comparison images, a metrics JSON and
GIFs from the real rendered preview captures.

    python tools/m7_3_review.py --shots E:/path/preview_shots --out E:/path/review
"""
import argparse
import json
import os
from collections import Counter
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

CELL = 128
ANCHOR_Y = 120
ENTRIES = [
    ("vektor", "attack", "chr_vektor_attack", 10),
    ("lina", "attack", "chr_lina_attack", 10),
    ("bram", "defeat", "chr_bram_defeat", 6),
    ("sari", "cast", "chr_sari_cast", 8),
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
    """Median/p90/max nearest RGB distance of the candidate's most common
    colours to the approved palette. Exact-set overlap is meaningless here:
    the approved art carries tens of thousands of anti-aliased shades."""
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


def comparison_sheet(name, animation, idle_frames, candidate_frames, out_path):
    scale = 2
    pad = 16
    label_h = 30
    cols = len(idle_frames) + len(candidate_frames)
    cell = CELL * scale
    width = pad * 2 + cols * cell + (cols - 1) * 10
    height = label_h + pad * 2 + cell + 24
    sheet = Image.new("RGBA", (width, height), (8, 16, 24, 255))
    draw = ImageDraw.Draw(sheet)
    small = font(15)
    x = pad
    for index, frame in enumerate(idle_frames):
        draw.text((x + 4, 4), f"approved idle {index}", font=small, fill=(150, 190, 220))
        sheet.alpha_composite(frame.resize((cell, cell), Image.Resampling.NEAREST), (x, label_h))
        x += cell + 10
    for index, frame in enumerate(candidate_frames):
        draw.text((x + 4, 4), f"candidate {animation} {index}", font=small, fill=(240, 200, 120))
        sheet.alpha_composite(frame.resize((cell, cell), Image.Resampling.NEAREST), (x, label_h))
        x += cell + 10
    # Ground line at the shared anchor.
    ground = label_h + ANCHOR_Y * scale
    draw.line([(pad, ground), (width - pad, ground)], fill=(255, 90, 90, 120), width=1)
    draw.text((pad, ground + 4), "ground anchor y=120 (red line)", font=small, fill=(255, 120, 120))
    sheet.convert("RGB").save(out_path, quality=95)
    return out_path


def build_gif(shots, meta, out_path):
    crop = meta["crop"]
    frames = []
    durations = []
    idle = Image.open(shots / f"{meta['character'].lower()}-{meta['animation']}-01-idle.png").convert("RGB")
    frames.append(idle.crop((crop[0], crop[1], crop[0] + crop[2], crop[1] + crop[3])))
    durations.append(600)
    for index in range(4):
        path = shots / f"{meta['character'].lower()}-{meta['animation']}-02-candidate-f{index}.png"
        if not path.exists():
            continue
        frames.append(Image.open(path).convert("RGB").crop((crop[0], crop[1], crop[0] + crop[2], crop[1] + crop[3])))
        durations.append(meta["frame_durations_ms"][index] or round(1000 / meta["fps"]))
    final_name = "03-held-final" if meta["hold_final"] else "03-return-idle"
    final = Image.open(shots / f"{meta['character'].lower()}-{meta['animation']}-{final_name}.png").convert("RGB")
    frames.append(final.crop((crop[0], crop[1], crop[0] + crop[2], crop[1] + crop[3])))
    durations.append(800 if meta["hold_final"] else 600)
    frames[0].save(out_path, save_all=True, append_images=frames[1:], duration=durations, loop=0, optimize=False)
    return out_path


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--shots", required=True, help="preview capture directory")
    parser.add_argument("--out", required=True, help="review output directory")
    parser.add_argument("--project", default=Path(__file__).resolve().parents[1])
    args = parser.parse_args()
    project = Path(args.project)
    shots = Path(args.shots)
    out = Path(args.out)
    (out / "comparisons").mkdir(parents=True, exist_ok=True)
    (out / "gifs").mkdir(parents=True, exist_ok=True)
    report = {}
    for name, animation, asset_id, fps in ENTRIES:
        idle_path = project / "assets/world/actors/vol4a" / f"chr_{name}_battle_idle.png"
        candidate_path = project / "assets/world/actors/vol4a_candidates" / f"{asset_id}.png"
        idle_frames = load_strip(idle_path)
        candidate_frames = load_strip(candidate_path)
        approved = Counter()
        for path in sorted((project / "assets/world/actors/vol4a").glob(f"chr_{name}_*.png")):
            approved.update(color_counter(load_strip(path)))
        candidate_colors = color_counter(candidate_frames)
        comparison_sheet(name, animation, idle_frames, candidate_frames, out / "comparisons" / f"{name}-{animation}-comparison.png")
        entry = {
            "asset_id": asset_id,
            "fps": fps,
            "idle": [metrics(frame) for frame in idle_frames],
            "candidate": [metrics(frame) for frame in candidate_frames],
            "palette_nearest_to_all_approved": nearest_palette_stats(candidate_colors, approved),
        }
        meta_path = shots / f"{name}-{animation}-meta.json"
        if meta_path.exists():
            meta = json.loads(meta_path.read_text())
            entry["measured_frame_ms"] = meta["frame_ms"]
            entry["measured_durations_ms"] = meta["frame_durations_ms"]
            entry["crop"] = meta["crop"]
            build_gif(shots, meta, out / "gifs" / f"{name}-{animation}.gif")
        report[f"{name}-{animation}"] = entry
        idle = entry["idle"][0]
        print(f"{name:7s} {animation:6s} idle {idle['width']}x{idle['height']} "
              f"candidate widths={[f['width'] for f in entry['candidate']]} "
              f"heights={[f['height'] for f in entry['candidate']]} "
              f"tops={[f['top'] for f in entry['candidate']]} "
              f"palette={entry['palette_nearest_to_all_approved']}")
    (out / "metrics.json").write_text(json.dumps(report, indent=2))
    print("WROTE", out)


if __name__ == "__main__":
    main()

"""M7.6/M7.7 field motion evidence: GIFs and gait strips.

Development evidence tool (not part of the game). Turns the per-frame captures
from M7FieldCapture into motion GIFs and 2-row gait strips for visual review.

    python tools/m7_6_7_review.py --before <dir> --after <dir> --out <review dir>
"""
import argparse
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

# Crop around the player in the 480x320 WorldViewport (camera keeps it centred
# in the open corridors the capture picks).
CROP = (130, 70, 350, 230)
SEQUENCES = [
    "idle", "walk_right", "walk_left", "walk_up", "walk_down",
    "run_right", "run_left", "run_up", "run_down",
    "sprint_release", "blocked_right",
]


def font(size):
    try:
        return ImageFont.truetype("C:/Windows/Fonts/consola.ttf", size)
    except OSError:
        return ImageFont.load_default()


def load_sequence(directory, name):
    path = Path(directory) / f"{name}-meta.json"
    if not path.exists():
        return None, []
    meta = json.loads(path.read_text())
    frames = []
    for entry in meta.get("frames", []):
        image_path = Path(directory) / entry["file"]
        if not image_path.exists():
            continue
        frames.append((Image.open(image_path).convert("RGB"), max(10, int(entry["duration_ms"]))))
    return meta, frames


def save_gif(frames, out_path, screen):
    if not frames:
        return False
    cx, cy = screen
    crop = (max(0, cx - 40), max(0, cy - 56), cx + 40, cy + 16)
    images = [frame.crop(crop).resize((160, 144), Image.Resampling.NEAREST) for frame, _ in frames]
    durations = [duration for _, duration in frames]
    images[0].save(out_path, save_all=True, append_images=images[1:], duration=durations, loop=0, optimize=False)
    return True


def save_strip(frames, out_path, label, screen):
    if not frames:
        return False
    cx, cy = screen
    crop = (max(0, cx - 32), max(0, cy - 48), cx + 32, cy + 16)
    cells = [frame.crop(crop) for frame, _ in frames]
    scale = 6
    width = cells[0].width * scale
    height = cells[0].height * scale
    label_h = 24
    per_row = 4
    rows = (len(cells) + per_row - 1) // per_row
    sheet = Image.new("RGB", (width * per_row + (per_row - 1) * 6, label_h + rows * (height + 6)), (8, 16, 24))
    draw = ImageDraw.Draw(sheet)
    draw.text((4, 3), label, font=font(15), fill=(235, 225, 185))
    for index, cell in enumerate(cells):
        cell = cell.resize((width, height), Image.Resampling.NEAREST)
        x = (index % per_row) * (width + 6)
        y = label_h + (index // per_row) * (height + 6)
        sheet.paste(cell, (x, y))
    sheet.save(out_path, quality=95)
    return True


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--before", required=True)
    parser.add_argument("--after", required=True)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()
    out = Path(args.out)
    (out / "gifs").mkdir(parents=True, exist_ok=True)
    (out / "strips").mkdir(parents=True, exist_ok=True)
    for name in SEQUENCES:
        for tag, directory in (("before", args.before), ("after", args.after)):
            meta, frames = load_sequence(directory, name)
            if not frames:
                continue
            screen = meta.get("player_screen", [284, 160])
            save_gif(frames, out / "gifs" / f"{tag}-{name}.gif", screen)
            animation = meta["frames"][0]["animation"] if meta.get("frames") else "?"
            save_strip(frames, out / "strips" / f"{tag}-{name}.png",
                       f"{tag} {name} ({animation}) {len(frames)} frames", screen)
    print("WROTE", out)


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Generate character portrait art with the local ComfyUI install.

Uses SD 1.5 + IP-Adapter (reference = the canonical pack sprite) so the
generated portrait keeps the character's identity instead of inventing a
new design. Outputs land in assets/source/generated/portraits/ and are
reviewed with vision before anything is promoted to assets/ui/portraits/.

Usage (ComfyUI must be running on 127.0.0.1:8188):

    python tools/generate_character_art.py --characters vektor,lina --seeds 1
    python tools/generate_character_art.py --characters bram,sari --style pixel
"""
from __future__ import annotations

import argparse
import json
import shutil
import time
import urllib.parse
import urllib.request
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
COMFY = Path("E:/AI/ComfyUI")
SERVER = "http://127.0.0.1:8188"
ATLAS_DIR = ROOT / "assets" / "world" / "actors" / "pack"
OUT_DIR = ROOT / "assets" / "source" / "generated" / "portraits"
CELL = 96
FEET = 88

# Canonical designs from the pack's individual sheets (see ART_STYLE.md).
CHARACTERS = {
    "vektor": {
        "desc": "young male fantasy adventurer, messy brown spiky hair, red scarf around the neck, navy blue tunic with gold trim, small cyan chest crystal, brown belt and boots",
        "palette": "warm red scarf, deep navy, gold accents",
    },
    "lina": {
        "desc": "young female ranger, auburn brown ponytail with a small white flower clip, green tunic with gold trim and white collar, gold pendant, leather boots",
        "palette": "forest green, gold, auburn",
    },
    "bram": {
        "desc": "burly bearded male guardian, thick brown hair and full beard, cream fur mantle over a blue tunic with gold trim, brown gloves, heavy build",
        "palette": "cream fur, royal blue, gold",
    },
    "sari": {
        "desc": "female healer mage, rose pink hair under a wide cream hat with a gold band, white bodice, deep rose-red layered skirt with gold trim, gentle expression",
        "palette": "cream, rose pink, gold",
    },
}

STYLES = {
    "illustration": (
        "painterly anime RPG character portrait, bust shot, detailed face, "
        "soft rim light, dark ornate background with subtle geometric vector motifs, "
        "high quality game menu illustration"
    ),
    "pixel": (
        "16-bit pixel art character portrait, bust shot, crisp pixels, limited palette, "
        "dark UI background, retro JRPG dialogue portrait"
    ),
}

NEGATIVE = (
    "low quality, blurry, deformed, extra limbs, extra fingers, bad hands, text, "
    "watermark, signature, multiple characters, full body, landscape, photo"
)


def _post(path: str, payload: dict) -> dict:
    data = json.dumps(payload).encode("utf-8")
    request = urllib.request.Request(
        SERVER + path, data=data, headers={"Content-Type": "application/json"}
    )
    with urllib.request.urlopen(request, timeout=60) as response:
        return json.loads(response.read().decode("utf-8"))


def _get(path: str) -> dict:
    with urllib.request.urlopen(SERVER + path, timeout=60) as response:
        return json.loads(response.read().decode("utf-8"))


def _reference(character: str) -> str:
    """Copy the canonical front idle frame into ComfyUI's input dir."""
    atlas = Image.open(ATLAS_DIR / f"{character}.png").convert("RGBA")
    frame = atlas.crop((0, 0, CELL, FEET))
    target_dir = COMFY / "input"
    target_dir.mkdir(parents=True, exist_ok=True)
    name = f"vv_ref_{character}.png"
    # 2x nearest keeps the silhouette readable for CLIP without inventing detail.
    frame.resize((CELL * 2, FEET * 2), Image.NEAREST).save(target_dir / name)
    return name


def _graph(character: str, style: str, seed: int, reference: str) -> dict:
    info = CHARACTERS[character]
    positive = (
        f"portrait of a {info['desc']}, {STYLES[style]}, "
        f"color palette {info['palette']}"
    )
    return {
        "ckpt": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": "v1-5-pruned-emaonly.safetensors"}},
        "ipmodel": {"class_type": "IPAdapterModelLoader", "inputs": {"ipadapter_file": "ip-adapter-plus_sd15.safetensors"}},
        "clipvis": {"class_type": "CLIPVisionLoader", "inputs": {"clip_name": "CLIP-ViT-H-14-laion2B-s32B-b79K.safetensors"}},
        "ref": {"class_type": "LoadImage", "inputs": {"image": reference}},
        "ipa": {
            "class_type": "IPAdapterAdvanced",
            "inputs": {
                "model": ["ckpt", 0], "ipadapter": ["ipmodel", 0], "clip_vision": ["clipvis", 0],
                "image": ["ref", 0], "weight": 0.70, "weight_type": "linear",
                "combine_embeds": "concat", "start_at": 0.0, "end_at": 0.85,
                "embeds_scaling": "V only",
            },
        },
        "pos": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["ckpt", 1], "text": positive}},
        "neg": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["ckpt", 1], "text": NEGATIVE + (", white skirt, cream skirt" if character == "sari" else "")}},
        "latent": {"class_type": "EmptyLatentImage", "inputs": {"width": 512, "height": 640, "batch_size": 1}},
        "sampler": {
            "class_type": "KSampler",
            "inputs": {
                "model": ["ipa", 0], "positive": ["pos", 0], "negative": ["neg", 0],
                "latent_image": ["latent", 0], "seed": seed, "steps": 26, "cfg": 7.0,
                "sampler_name": "dpmpp_2m", "scheduler": "karras", "denoise": 1.0,
            },
        },
        "decode": {"class_type": "VAEDecode", "inputs": {"samples": ["sampler", 0], "vae": ["ckpt", 2]}},
        "save": {"class_type": "SaveImage", "inputs": {"images": ["decode", 0], "filename_prefix": f"vv_{character}_{style}"}},
    }


def _wait(prompt_id: str, timeout: float = 300.0) -> list:
    deadline = time.time() + timeout
    while time.time() < deadline:
        history = _get(f"/history/{prompt_id}")
        if prompt_id in history:
            entry = history[prompt_id]
            if entry.get("outputs"):
                images = []
                for output in entry["outputs"].values():
                    images.extend(output.get("images", []))
                return images
            status = entry.get("status", {})
            if status.get("status_str") == "error":
                raise RuntimeError(f"ComfyUI error: {status}")
        time.sleep(1.0)
    raise TimeoutError(f"ComfyUI did not finish {prompt_id} in {timeout}s")


def _download(image: dict, destination: Path) -> None:
    query = urllib.parse.urlencode(
        {"filename": image["filename"], "subfolder": image.get("subfolder", ""), "type": image.get("type", "output")}
    )
    with urllib.request.urlopen(f"{SERVER}/view?{query}", timeout=120) as response:
        destination.write_bytes(response.read())


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--characters", default=",".join(CHARACTERS))
    parser.add_argument("--style", default="illustration", choices=sorted(STYLES))
    parser.add_argument("--seeds", default="1")
    args = parser.parse_args()
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    made = []
    for character in args.characters.split(","):
        character = character.strip()
        if character not in CHARACTERS:
            print(f"skip unknown character {character}")
            continue
        reference = _reference(character)
        for seed in [int(s) for s in args.seeds.split(",")]:
            graph = _graph(character, args.style, seed, reference)
            prompt_id = _post("/prompt", {"prompt": graph})["prompt_id"]
            images = _wait(prompt_id)
            for i, image in enumerate(images):
                suffix = f"_{i}" if len(images) > 1 else ""
                destination = OUT_DIR / f"{character}_{args.style}_{seed}{suffix}.png"
                _download(image, destination)
                made.append(str(destination))
                print("WROTE", destination)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

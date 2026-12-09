# Vector Flow menu artwork

Original 2D menu artwork for the four party members, generated locally with
ComfyUI (SD 1.5) from the project's own portrait SVGs. Every file here is new;
no game source code was changed.

## Runtime files

| File | Use |
| --- | --- |
| `manifest.json` | Array of `{name, portrait, art, accent}` for menu code |
| `art/<name>.webp` | Transparent menu artwork (768 px tall, WebP q90, alpha) |

`portrait` and `art` paths are relative to the `public/` root (same convention
as `./portraits/vektor.svg` in `vector-flow-menu.mjs`). `accent` is the
character's identity colour for UI tinting.

## Provenance (`source/<name>/`)

Each folder keeps the unmodified ComfyUI output and its replay record:

- `original.png` - raw generation, untouched
- `workflow_api.json` - ComfyUI API graph (replay via `POST /prompt`)
- `metadata.json` - checkpoint, seed, prompts, sampler, SHA-256

| Name | Pipeline | Seed |
| --- | --- | --- |
| Vektor | portrait img2img (d0.75) -> 1.5x latent hires (d0.35) | 1001 |
| Lina | portrait img2img (d0.60) | 1001 |
| Bram | portrait img2img (d0.45) | 1001 |
| Sari | portrait img2img (d0.45) -> lanczos 1.5x refine (d0.28) | 1001 |

Checkpoint `v1-5-pruned-emaonly.safetensors`, sampler `dpmpp_2m` / `karras`.
The `LoadImage` reference is the portrait SVG rendered to 512x480 PNG on white.
Post-processing (not in the graph): border-colour background segmentation,
1 px matte erosion, ~0.5 px choke, edge-colour pull, then WebP export with
alpha; content normalised to 720 px height on a transparent canvas.

Raw outputs are references, not production assets - only the matted,
reviewed exports in `art/` are the runtime artwork.

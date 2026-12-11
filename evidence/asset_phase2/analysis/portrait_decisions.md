# Portrait batch decisions

Generator: `tools/generate_character_art.py` (ComfyUI, SD 1.5, IP-Adapter
plus SD15 conditioned on the canonical pack sprite, CLIP-ViT-H, 26 steps,
dpmpp_2m/karras, 512x640). Every image was reviewed with vision.

| File | Character check | Verdict |
| --- | --- | --- |
| vektor_illustration_1.png | brown hair, red scarf, navy/gold, clean | ACCEPT |
| lina_illustration_1.png | auburn ponytail, green/gold ranger, bow | ACCEPT |
| bram_illustration_1.png | bearded, fur mantle, blue/gold guardian | ACCEPT |
| vektor_pixel_1.png | pixel-art variant, canonical colours | ACCEPT (style variant) |
| sari_illustration_1.png | hat/hair right, skirt white-yellow | REJECT |
| sari_illustration_2.png | skirt cream/blue | REJECT |
| sari_illustration_3.png | skirt white/blue | REJECT |
| sari_illustration_4.png | skirt cream/yellow despite negative prompt | REJECT |

Sari's portrait is pending: four attempts (including an explicit "rose-red
skirt" prompt and a "white skirt, cream skirt" negative) kept the light skirt.
No accepted Sari portrait is claimed.

Accepted portraits stay in `assets/source/generated/portraits/`; they are not
wired into the UI because the existing SVG portraits are the current
canonical look and must not be overwritten without a decision.

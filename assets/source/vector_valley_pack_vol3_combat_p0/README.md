# Vector Valley — Vol. 3 Combat / P0 revision and regional terrain candidates

Basis: ASSET_PRODUCTION_REQUESTS.md section 11 from the uploaded updated request ZIP.
These are newly authored deterministic pixel-art candidates, not concept-board crops.
They have not been imported into Godot. Existing approved assets remain authoritative.

## Contents
- props/: flower_white, flower_pink, fern (32×32 RGBA, bottom-center anchor).
- enemies/: 4 field enemy idle strips, slime battle pose/hurt strip, two crystal boss strips.
- vfx/: 9 horizontal 64×64 effect strips. Shield/impact six frames; others eight.
- terrain/: 4 regional 47-mask transition atlas candidates, and a 7-material fill atlas.
- source/: editable generators (Python/Pillow). Run generate_assets.py, then generate_terrain.py.
  This recreates PNGs, JSON metadata and ASSET_MANIFEST.json; QA files are static previews.
- qa/: per-asset validation, contact sheets, GIFs, and regional composed samples.

## Technical notes
- All runtime PNGs are RGBA with alpha values drawn from {0,255}.
- All enemy strips match the requested cell sizes. Boss uses a centered hovering construct
  rather than an explicitly left-facing humanoid; bat and shade are mostly frontal.
- Slime battle strip is split: frame 0 idle, frames 1–2 hurt; do not loop the entire strip.
- VFX FPS is a proposed 12 fps; timing should be aligned to actual combat event logic.
- The boss attack candidate depicts a charge and energy release cue, not a complete authored
  attack choreography. Pair it with appropriate effects and the existing game logic.
- Flower and fern 32×32 are replacements for earlier 32×29/30/21 canvases, keep old pivots
  in mind when swapping PackedScenes. Test at native scale before promotion.
- Terrain atlas is 8 columns × 6 rows, 47 occupied 32px cells, final cell unused. Neighbor
  masks use N=1, NE=2, E=4, SE=8, S=16, SW=32, W=64, NW=128. Apply existing mask normalization.
- Regional terrain is a **partial** ground/material library, not the complete requested
  forest/dungeon/interior art sets. Dungeon wall blob is a top surface treatment, not
  a complete wall face/height system. Existing collision/portals/quests remain authoritative.
- Do not treat raster sample as a Godot terrain-painting validation.
- Art uses compact pixel clusters and regional palette anchors; additional colors are
  recorded in the generator source, and should be reviewed against ART_STYLE.md.
- Do not mirror-pad these atlases. Keep NEAREST filtering and scale terrain 0.5.

## Not included
New walk/run or seven party battle animations, full regional props and walls, four
three-layer battle backgrounds, four 1024×1024 menu illustrations. Canonical character
art was not altered or replaced with generated approximations. These remain open.

## Acceptance
Test the actual game at its native logical resolution. Compare to canonical actors and
existing approved art. Keep any inferior candidate in staging; report the exact defect.
No production-ready or in-engine claim is made by this package.

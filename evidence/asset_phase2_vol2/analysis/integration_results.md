# Vol.2 / P0 Batch A - integration results

Source preserved at `assets/source/vector_valley_pack_vol2/` (never edited).
Tools: `tools/build_vol2_resources.gd`, `tools/build_vol2_test_scenes.gd`,
capture harness `tests/benchmark/BenchmarkCapture.tscn`.

## Characters

| Asset | Result |
| --- | --- |
| chr_*_idle_breath | INTEGRATED. 2 frames per direction at 4 fps, 96x88 regions, feet at y=88. Motion-tested at gameplay scale (0.55) with an 8-shot burst: the difference is confined to the upper body, the lower body is anchored, and vision judged it breathing rather than bobbing -> keep. |
| chr_*_walk | NOT USED as an upgrade: the package repackages the existing walk sheet, no new artwork. |

Production SpriteFrames (`resources/characters/pack_*_frames.tres`) now carry
the breathing idle; `test_*_frames.tres` holds the same set for A/B testing.

## Terrain

TileSet: `assets/world/terrain/kampung_vol2_tileset.tres` (editable, 5 atlas
sources: grass_blob, water_shore, stone_path, dirt, fills). Only cells listed
in the supplier metadata exist. No mirror-pad cleanup was applied.

Mask mapping: explicit lookup from the supplier JSON (N=1, NE=2, E=4, SE=8,
S=16, SW=32, W=64, NW=128; a diagonal counts only when both adjacent cardinals
are foreground). Cells are baked into persistent TileMapLayer data; the scene
is authoritative.

Godot-side verification (not just raster checks):

- `TerrainMaskTest.tscn` paints a ring with a hole, a thin route, a diagonal
  touch and a solid block for the grass, water and stone families. Rendered in
  Godot and reviewed with vision: grass and water panels show continuous
  edges/corners/hole/thin route with no broken mask or gap.
- `KampungBenchmarkV2.tscn` is a copy of the validated benchmark with the
  Ground layer repainted from the new atlases (same layout masks, props,
  actors, lights, camera and decor). Side-by-side at an identical camera:
  the new version removes the visible tile grid and hard stair-step edges,
  gives organic dirt/grass transitions and a natural pond shoreline, and the
  stone plaza reads as a distinct material. No water leaked into grass.

## Regression

`regression/regression_vol2.txt`: world 444, region layout 671, pack assets
475, playthrough main PASS, playthrough full PASS, UI 271 - all 0 failures.

## WebAssembly

Re-exported after integration and booted in Chromium: field renders, player
intact, no console error (see `web/web-field-vol2.png`).

## Known limitations

- Vol.2 terrain is benchmark-only for now. The playable Kampung map still uses
  the old terrain because its collision is derived from the legacy atlas
  coordinates of the region TileMapLayer; a visual migration needs the
  collision source separated first (documented in the manifest).
- The breathing idle is a 2 px upper-body deformation, not a hand-drawn cycle;
  it is subtle at gameplay scale.
- No portraits, props, decals, transparent icons or button prompts were in
  this batch; those remain pending with the artwork team.

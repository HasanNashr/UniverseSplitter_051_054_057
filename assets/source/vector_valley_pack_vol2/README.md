# Vector Valley — Asset Pack Vol. 2 / P0 Batch A

Status: **technical candidates, not yet engine-tested**.
This batch was produced from the canonical sprite sheets in the Hermes
production request and the original Vol. 1 terrain artwork. It is not a new
character redesign. It does not supersede accepted portraits or the existing
game art until Hermes validates it.

## Contents
- `characters/chr_<name>_idle_breath.png`: 192×384, 2 columns × 4 directions;
  96×96 cells, 4 FPS loop, down/left/right/up, anchor (48,88).
  Frame 1 uses the original idle pose, frame 2 uses a 2px upper-body lift
  tapering to fixed lower body. This is a subtle technical candidate, not a
  hand-drawn breathing cycle. Canonical alpha and any existing baked contact
  shadow are preserved. Motion must be evaluated in engine.
- `characters/chr_<name>_walk.png`: original 384×384 sheet repackaged with
  explicit metadata, no new walk artwork. 4 columns × 4 directions, 7 FPS.
- `terrain/ter_kampung_grass_blob.png`, `ter_kampung_water_shore.png`,
  `ter_kampung_stone_path.png`: each 384×384 (12×12 cells, 141 populated tiles,
  3 variants per 47 canonical masks). 32×32 tile, 0.5 world scale.
  Tiles have opaque foreground and background. Not preconfigured Godot autotiles.
- `terrain/ter_kampung_dirt.png`: four dirt fill alternatives, 128×32.
- `terrain/ter_kampung_fills.png`: 15 grass/dirt/sand/water/stone fills,
  160×96. Match the background family to the transition set.
- `qa/`: raster previews, idle GIFs, exact border/pivot validation JSON.
- `tools/build_p0_assets.py`: reproducible source processor. Python 3 +
  NumPy + Pillow. Run from pack directory: `python tools/build_p0_assets.py`.
- `source_art/`: original inputs kept separate from runtime output.

## Validation and limitations
All 47 valid 8-neighbor blob masks are present for each terrain family.
For each family, exhaustive enumeration of 4,096 3×4 and 4,096 4×3 binary
neighborhoods verifies identical edge pixels for the central adjoining cells.
The 94 alternative tiles per family were checked against the corresponding
base variant along all four borders; background alternatives share borders.
This is a raster edge check, not a Godot autotiling, collision or rendering test.
Some motifs still repeat and 32px grid geometry remains discernible; use
decal layers, varied placements and further art refinement. Water is static.
No native Godot resource is claimed to exist in this pack.
Character frame extents terminate at y=88 (exclusive bounding-box edge)
and idle lower-body pixels are unchanged. Original alpha is not forced binary
in order to preserve the canonical sprite; confirm import filtering and
shadow behavior with current resources.

Remaining P0: Sari/party final portrait decisions, village building and
vegetation variants, terrain decals, 33 transparent item icons, button prompts.
P1/P2: run/interact and battle animation, enemies/bosses, UI, VFX,
layered backgrounds, forest/dungeon/interior.
No external tool installation, Git commit, game modification or Godot testing
was performed during package creation.

Read `docs/HERMES_INTEGRATION.md` before importing.

# Implementation changes - Phase 2

## Real-game integration (tracked files)

- `scenes/world/regions/Kampung.tscn` - new `Decor` Node2D (y-sorted) with 15
  prop instances (lamp posts, flower bushes), each collision-disabled so
  gameplay, portals, quests and saves are unchanged.
- `scripts/world/region_layout.gd` - keeps the region scene's `Decor` subtree
  as a template and exposes `decor(map_index)`.
- `scripts/world/world_view.gd` - instances the authored `Decor` subtree into
  the world, so editor placements are what the running game shows.
- `tools/bake_kampung_decor.gd` - deterministic decor baker (positions derived
  from the legacy map contract, entity markers kept clear, `--force` guard).
- `tests/assets/run_pack_asset_tests.gd` - structural guard for the pack
  resources (427 checks).

## Asset production

- `tools/vector_valley_pack.py` - staging, atlas grid cleanup (mirror pad),
  technical validation report.
- `tools/build_pack_resources.gd` - editable SpriteFrames (4 characters),
  TileSet, 14 prop scenes, `PackActor.tscn`.
- `tools/build_kampung_benchmark.gd` - composed benchmark scene.
- `tools/generate_character_art.py` - ComfyUI portrait generation with
  IP-Adapter identity conditioning.
- New runtime assets: `assets/world/actors/pack/`,
  `assets/world/props/kampung/`, `assets/world/terrain/pack/`,
  `resources/characters/pack_*_frames.tres`,
  `scenes/world/props/kampung/*.tscn`, `scenes/world/benchmark/`,
  `assets/source/vector_valley_pack/` (preserved original),
  `assets/source/generated/portraits/`.

## Phase 1 changes still uncommitted in this working tree

Player pack character: `scenes/world/entities/PlayerActor.tscn` and the
guarded pack branch in `scripts/world/world_view.gd`.

No commits were made: the standing instruction is to commit only when the
user explicitly authorizes it. Checkpoints used: `HEAD 0f21a74` plus file
backups under `E:/Hermes/cache/scratch/vv_phase2_checkpoints/`.

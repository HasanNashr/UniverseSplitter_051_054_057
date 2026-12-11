# Implementation changes - overnight C/D

## New files

- `tools/bake_kampung_environment.gd` - environment prop scene builder and
  deterministic placement into the region's Decor node (`--force` guarded).
- `scenes/world/props/environment/*.tscn` - 12 reusable prop scenes.
- `scripts/ui/vol2_icon_map.gd` - item/skill/input id -> icon registry.
- `assets/ui/icons/vol2/` + `vol2_2x/`, `assets/ui/prompts/vol2/` +
  `vol2_2x/` - Batch D runtime copies.
- `assets/source/vector_valley_pack_vol2_batchc|batchd/` - preserved sources.

## Modified files

- `scenes/world/regions/Kampung.tscn` - `Decor/BatchC` with 57 prop instances.
- `scripts/ui/vf_pages_data.gd` - inventory `ItemIcon` slot filled from the
  registry (modulate set to white; the scene shipped a teal placeholder).
- `docs/ASSET_MANIFEST.md`, `docs/ASSET_PRODUCTION_REQUESTS.md` - batch status.

## Regression (evidence/overnight_development/regression)

world 444, region layout 671, region terrain 335922, pack assets 475,
playthrough main PASS, playthrough full PASS, UI 271 - all 0 failures.

## Remaining blockers

- No larger portrait slot for Sari's 512x640 neutral portrait.
- No skill icon slots in the UI; the skill mapping is provisional.
- flower/fern need a 1x art revision from the artwork team.
- Terrain families for forest/dungeon/interior are still missing.

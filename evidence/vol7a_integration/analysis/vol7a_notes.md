# Vol.7A forest props integration

Source kept intact: `assets/source/vector_valley_pack_vol7a_forest_props/`.
Runtime textures: `assets/world/props/forest/`. Scenes:
`scenes/world/props/forest/*.tscn` (Node2D + Sprite2D + ContactShadow +
`prop_visual.gd`, collision disabled, no Body). Built by
`tools/build_vol7a_forest_props.gd`; composed by `tools/bake_hutan_decor.gd`.

## Accepted / rejected (reviewed at native and 0.5 gameplay scale)

Accepted (14): tree_ancient_oak, tree_pine, tree_moss_oak, tree_gold_birch,
rock_moss_large, rock_moss_cluster, log_hollow, stump_moss, ruin_pillar,
ruin_arch, crystal_shrine, crystal_cluster, bush_flowering, fern_large.

Rejected (2): wildflower_cluster and mushroom_cluster - both collapse into a
few pixels at 0.5 scale (the pack itself warns about aliasing at gameplay
scale). They stay in the source pack.

## Hutan Titik composition

`tools/bake_hutan_decor.gd` (deterministic seed 7701) added a y-sorted `Decor`
node with 50 instances:
2 ruin_arch, 2 crystal_shrine, 3 crystal_cluster, 3 ruin_pillar,
4 ancient oak, 4 moss oak, 3 pine, 3 gold birch, 3 rock_moss_large,
5 rock_moss_cluster, 3 log_hollow, 3 stump_moss, 6 bush_flowering, 8 fern_large.

Rules: grass cells only; roads, water and every entity marker are reserved
(plus a ring); each prop reserves its canopy footprint so nothing overlaps;
trees only near solid forest edges so open routes stay clear. No collider was
added and no walkable route changed. Before/after in `world/` with the same
camera and spawn.

Visual review of the result: tree variety (oak/pine/birch), ruin and shrine
landmarks, and sparse understory are present; the player stays visible and the
central route is not obstructed. The gold birch is accepted but was not visible
in the reviewed spawn frame.

## Editor-first

Props are native PackedScenes instanced in `Hutan.tscn`; scale, anchor,
texture and collision flag are Inspector properties. The runtime flattens the
authored decor into the y-sorted Actors layer (same system as Kampung), so
canopy fade applies to trees whose prop id contains "tree".

## Regression

See `regression/regression_vol7a.txt` (world, region terrain, playthrough
main, UI).

## Not done / remaining

- The seamless forest path transition atlas is not in this package; the
  rectangular clearings stay as documented earlier.
- Remaining Vector Flow V2 pages (7) and Battle Interface V2 were not
  completed in this pass; the legacy menu remains the fallback.
- WebAssembly build was not re-exported for this change.

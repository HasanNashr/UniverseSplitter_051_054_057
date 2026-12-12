# Vol.7B forest path & development continuation

## 1. Vol.7A evidence audit - explained

Re-measured: hutan-before-props.png vs hutan-after-props.png differ by 0.000%
(not even 0.099%). Cause: all 52 authored props are far from the spawn view;
the spawn camera never sees them. The authored decoration was in the scene
(52 instances confirmed by reading Hutan.tscn) but outside the camera view, so
the spawn screenshot was uninformative - exactly what the audit suspected.

Corrected evidence: location captures through the existing QA teleport command
(technical harness, clearly not ordinary progression):
- `world/ruins-landmark.png` - crystal shrine landmark visible.
- `world/trees-area.png` - forest edge with vegetation.
- `world/shrine-after-rebake.png` - shrine still present after the terrain
  rebake (Decor is not overwritten).
A gold birch capture at (965,190) did not show the birch (occluded by streamed
scenery or outside the narrow camera); no claim is made for it.

## 2. Vol.7B path atlas

- Source intact: `assets/source/vector_valley_pack_vol7b_forest_path/`.
  Runtime atlas: `assets/world/terrain/pack/ter_forest_dirt_path_blob.png`.
- 47 masks x 3 variants (12x12 atlas, 141 used cells, no mirror padding),
  dirt foreground over grass background.
- Wired into the real Hutan VisualTerrain bake as source 3
  (`tools/bake_hutan_visual_terrain.gd`): every road cell now picks a path
  tile from the road-neighbour mask (variants chosen by cell hash), while
  grass keeps the forest grass blob and water keeps the water shore.
- Existing forest grass and water resources are preserved.
- Legacy Terrain/Water collision is untouched; NPCs, portals, encounters,
  quests, puzzles and saves are unchanged (regression below).

Validation: the atlas was validated on the actual playable map at an
intersection (all four road neighbours) - `world/path-intersection.png` shows
organic dirt-to-grass edges, connected branches and no mismatched tiles. The
underlying rectangular map topology is unchanged (as the pack states), only
the transitions within the existing path cells improved.

## 3. Remaining Vector Flow V2 pages

Not completed in this pass. The seven other pages still use the legacy menu,
which remains the fallback; V2 navigation shows the expedition hub with real
content for them. This is a documented gap, not a claimed completion.

## 4. Battle Interface V2

Not started in this pass. The battle actor architecture, animated boss,
party SpriteFrames and VFX integrations from earlier batches remain in place.

## 5. WebAssembly

No fresh export was made for this change in this pass. V2 browser interaction
was verified earlier in the session; the Hutan terrain change is native-only
so far.

## 6. Regression

See `regression/regression_vol7b.txt` (world, region terrain, playthrough
main).

## 7. Blockers

- Seamless forest path atlas: DELIVERED in Vol.7B and integrated.
- Still missing: wildflower/mushroom 1x revisions, party walk/run, battle
  backgrounds for regions 4-7, menu illustrations beyond the four, complete
  regional terrain libraries.
- V2 page parity and Battle Interface V2 remain the largest technical
  backlog items.

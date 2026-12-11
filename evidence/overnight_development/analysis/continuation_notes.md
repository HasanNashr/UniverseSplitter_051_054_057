# Environment composition refinement + Batch D skill icons (continuation)

Follow-up to the Batch C/D overnight session, same bounded rules: no installs,
no spending, no push, no real save writes.

## Environment composition (Batch C refinement)

Problems carried over from the Batch C review: canopies clipping paths and
buildings, oversized rock clusters, repetitive placement, flat depth, and a
placement bug found while inspecting the baked scene: the first building was
anchored at y = -1 (entirely above the map edge, invisible) because the bake
tool had no map bounds check.

Changes:

- `tools/bake_kampung_environment.gd`
  - `_free` now rejects placements whose sprite would leave the map: a prop
    grows upward from its feet, so `cell.y - half_h` and the horizontal span
    must stay inside 64x48 tiles.
  - Per-prop overhang claim (`CLAIM`): tree 3x5 cells, bush 2x2, rock cluster
    2x1, small props 1x1. The whole canopy, not just the trunk cell, is kept
    clear of roads, buildings, entity markers and map edges.
  - Scatter budget halved (trees 5->4, bushes 6->4, rocks 6->4, flowers
    10->5 each, grass 8->5, fern 5->3, stump 2->1, rock cluster 4->2) so the
    batch accents the map instead of duplicating the streamed forest.
  - Per-instance variation for flora: +-2.5 px jitter, scale 0.92-1.06 of 0.5,
    optional horizontal flip. Buildings stay grid-aligned.
- `scripts/world/world_view.gd`
  - Authored decor now enters the y-sorted `Actors` layer one prop at a time
    (previously the whole `Decor` subtree sat in `PropsYSort`, below every
    actor). Tall props and the player now interleave by their feet position.
  - Trees register in `_authored_canopy`; the per-frame sync fades a tree to
    alpha 0.34 only while the player stands behind it (dy 0..90 px,
    |dx| < 46 px) and restores it afterwards. No collision is changed.

Rebake: `godot --headless --path . -s tools/bake_kampung_environment.gd -- --force`
-> BAKED 29 Batch C props (was 57). All anchors now inside the 1024x768 map.

## Batch D - skill icon slot

- Skill & Job rows (`scripts/ui/vf_pages_data.gd` `_sync_skill_rows`) now set
  the native `Button.icon` from `Vol2IconMap.icon_for_skill(stable_id)` with
  `icon_max_width` 22. The mapping is by stable id (`skill:*`), never by
  filename; unmapped skills stay text-only.
- Verified live in the actual Vector Flow Skill & Job page: the `Putaran
  Vektor` row shows the vortex glyph, readable at UI size, not clipped.
  `Tebasan Silang` has no icon because it is intentionally unmapped.
- Inventory tonic icon stays as before (`item:tonik` -> potion_red).

## Screenshots

- `batch_c/kampung-before-composition.png` - spawn view before the refinement
  (captured with the same camera, WorldProof scene).
- `batch_c/kampung-after-composition.png` - same framе after the rebake and
  runtime y-sort change.
- `batch_d/jobs-skill-icons.png` - live Skill & Job page with the vortex icon.

## Pond artifact (root cause found and fixed)

The translucent green squares around the pond were the "flower scatter" in
`world_view.gd` `_update_decor`: it built an `AtlasTexture` from the terrain
tileset cell (7, map*8+3) - an **opaque 32x32 grass tile** (alpha 255 on every
pixel, verified from terrain-v2.png) - scaled it to ~0.25 and drew it at 70%
alpha. That is a green square by construction. The cached texture was also
never rebuilt on map switch, so the region could go stale.

Fix: the scatter uses the transparent `assets/world/props/kampung/flower_bush.png`
cutout instead (scale 0.10-0.16, alpha 0.85). Same camera capture before/after:
`stabilization/pond-artifact-before-after.png` - the three squares are replaced
by flower plants with no rectangular edge. `_flower_texture` is now a plain
Texture2D, so the map-switch staleness is gone as well.

## WebAssembly deep test (Web QA export, Chromium via CDP)

Not just the title screen: the exported build was served on 127.0.0.1:3210 and
driven with real CDP key events.

- Title -> Enter -> exploration in Kampung Vektor (world HUD visible).
- `M` -> Vector Flow hub; the Jurnal page opened.
- Five ArrowDowns + Enter -> Regu page (four members, portraits, HP bars).
- ArrowUp + Enter -> Setelan page (accessibility toggles, text size 100/125/150).
- Esc back to the hub, four ArrowDowns + Enter -> Skill & Job page.
- Esc twice -> world; holding ArrowRight for 1 s moved the player east (the
  quest hint changed from "4 petak barat laut" to "7 petak barat", minimap
  marker moved right, camera stays centred on the player, no canopy covers it).
- Combat was not reachable in the village area during this test; combat is
  covered by the headless combat suite (154) and the full playthrough.
- Screenshots: `web/deep-test/01-after-enter.png` ... `07-skill-job.png`
  (`04-setelan.png` is the Setelan page captured while navigating).

## Remaining blockers

- Flower/fern still need a 1x revision from the artwork team.
- No larger portrait slot for Sari's 512x640 neutral portrait.
- Skill icons exist only in the Job tree rows; battle command slots and
  equipment rows still have no icon slots.
- Existing pre-Batch-C artifact: translucent green squares near the pond
  appear in both the before and after captures (not introduced by Batch C).

# Batch C / D integration notes

## Batch C - environment

Source kept intact at `assets/source/vector_valley_pack_vol2_batchc/`.

Technical: 12 RGBA cutouts, binary alpha, bottom-center anchors from the
supplier manifest. Reviewed on the QA contact sheet with vision: 9 read as
production-ready (shop_blue, inn, house_small, tree_oak_large, bush_round,
rock_small, grass_wild, stump, rock_cluster); flower_white, flower_pink and
fern have thin silhouettes and are marked pending a 1x revision.

Integration:

- One editable PackedScene per prop in `scenes/world/props/environment/`
  (Sprite2D + ContactShadow + optional StaticBody2D footprint +
  `prop_visual.gd` with `prop_id` and `collision_enabled`).
- 57 instances appended to `Decor/BatchC` in the playable `Kampung.tscn` by
  `tools/bake_kampung_environment.gd` (deterministic seed, skip unless
  `--force`).
- Scale 0.5 for every prop so the set stays coherent with the 16 px world and
  ~30 px characters; the developer can change scale per instance.
- Only the three buildings and the oak have a footprint collider. Vegetation
  has none, and no legacy collision cell was changed: world, region and
  playthrough suites still pass.
- Placement is derived from the map contract: buildings on grass beside road
  cells, vegetation scattered on open grass, all clear of entity markers,
  existing decor, runtime landmarks and canopy spots.

Vision review of the playable spawn before/after: new buildings, trees,
bushes, flowers, rocks and ferns share the outline/palette of the existing
art; NPC positions are unchanged; noted issues are canopies clipping the path
and the lower-right house, and a large rock cluster (both minor).

## Batch D - UI icons and prompts

Sources: `assets/source/vector_valley_pack_vol2_batchd/`; runtime copies in
`assets/ui/icons/vol2/`, `assets/ui/icons/vol2_2x/`,
`assets/ui/prompts/vol2/`, `assets/ui/prompts/vol2_2x/`. SVG masters stay in
source.

Technical (supplier `qa/validation.json`, re-checked): 41 PNGs at 48x48, 41
exact nearest-neighbor 96x96 variants, binary alpha, transparent corners.
The dark squares in the contact sheet are preview swatches, not baked plates.

InputMap verification (project.godot, not the glyph sheet):

| Action | Real bindings |
| --- | --- |
| interact | E, Space, Enter |
| menu | Escape, M |
| move_* | WASD + arrow keys |
| gamepad / mouse buttons | none |

Mapping registry: `scripts/ui/vol2_icon_map.gd`.

- `item:tonik` -> `ui_icon_potion_red`: INTEGRATED into the existing
  `ItemIcon` slot of the inventory card. Verified in the real Vector Flow
  inventory page: red potion, transparent, no tint, readable at UI size.
- 22 skill ids -> icons: mapped provisionally by name meaning; no skill icon
  slot exists in the UI yet, so nothing is wired.
- `interact` -> space prompt, `menu` -> menu prompt: mapped; the HUD legend
  remains text because it is the authoritative binding description.
- Prompt A/B and mouse-left/right: REJECTED for UI - no matching InputMap
  actions exist.
- Ambiguous glyphs (prism, star, triangle, coordinate, projection,
  direction): pending, too close to other icons at small size.

No existing approved icon was replaced: the Batch D names do not collide with
the project's page icons, and the old dark-background board crops were never
integrated.

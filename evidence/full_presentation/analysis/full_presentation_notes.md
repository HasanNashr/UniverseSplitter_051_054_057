# Full game presentation & regional development - Hutan Titik terrain

Bounded pass. Priorities 1-3 of the instruction (all seven V2 pages, battle
interface V2) are large multi-session work; the verified, playable improvement
done here is the Hutan Titik terrain integration, plus the compact layout
refinements.

## Hutan Titik visual terrain (playable region, real game)

- `tools/bake_hutan_visual_terrain.gd` bakes a `VisualTerrain` TileMapLayer into
  `scenes/world/regions/Hutan.tscn` from the legacy map contract (160x160),
  using the validated Vol.3 forest atlases:
  - forest grass 47-mask blob for grass cells,
  - forest water shore 47-mask for water cells,
  - regional fill atlas (verified brown soil tile) for road cells.
- The legacy `Terrain`/`Water` layers stay untouched as the authoritative
  collision source; the runtime draws the visual layer above them. NPCs,
  portals, encounters, quests, puzzles and save compatibility are unchanged.
- Combined editable TileSet: `assets/world/terrain/vol3_hutan_tileset.tres`.
- Before/after in `world/` (identical camera, spawn view).

### Honest visual result

The grass surface is richer and the road is now the matching forest dirt
material. The large rectangular clearings still read as rectangles: that is
the legacy map shape (verified: the area is tile id 5 road), not a missing
transition - the supplied atlases have no road-edge family. The pond edge
remains hard where tree canopies do not cover it. These are documented for the
next external forest pack instead of being patched with generated art.

## Compact layout refinements

- The selection wedge is re-targeted every frame against the live layout, so it
  always sits on the active entry (verified at all four sizes).
- Compact spacing: brand 24, nav/content start at y=96 instead of 128, which
  grows the usable content area at 764x429 from 213 to 245 px.
- `PageScroll.follow_focus = true`, and the page host is a VBoxContainer inside
  a ScrollContainer so long pages scroll instead of being clipped.
- Real wheel-input scrolling verified: 1280 -> 45 (max), 1024 -> 189 (max),
  764 -> 183 (of 336).

## WebAssembly

V2 interaction was verified in this session before this pass: the menu opens
in Chromium, E switches characters, Esc returns to exploration (see
`evidence/continuation/web/`). No new export was made for the terrain change;
the web build does not include it yet.

## Regression

world 444, region terrain 335922, playthrough main and full PASS
(`regression/regression_hutan.txt`). No save, quest or collision change.

## Remaining (not claimed)

- The seven other V2 menu pages are not migrated; the legacy menu remains.
- Battle Interface V2 not started.
- The optional remaining polish items (1920 spacing, pond edges) are
  documented, not restyled again (three-attempt limit respected).
- External artwork (party walk/run, forest props/road edges, menu
  illustrations) is still pending from the art team.

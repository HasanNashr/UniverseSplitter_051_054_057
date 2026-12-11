# Vector Valley — Asset Pack Vol. 1

Processed prototype asset pack for editor-first Godot 4 development. This is not a fully production-ready or engine-tested asset library.

## Start here
- `characters/`: four normalized 384×384 transparent atlases with 96×96 cells, plus 64 individual frames. Canonical designs come from the first individual sheets, not the later inconsistent concept boards. Rows down/left/right/up; first column standing pose, remaining poses are candidate walking frames. Each character uses consistent scale across its frames, with feet/shadow area aligned near (48,88). Walking is not yet motion-tested. No independent animated idle or combat cycle is included.
- `props/game_scale/`: 14 individual transparent village objects, resized to roughly one third of the source. `props/source_resolution/` preserves larger extracted variants. Adjust scale and collision in Godot, especially building entrances and bridge.
- `tilesets/`: 10×10 village atlas, 100 tiles at 32×32; sampled from the original approximate grid. Edges may not tile seamlessly. Terrain masks, collision, water behavior and navigation must be configured and tested manually.
- `icons/board_crops/`: 33 small UI icon crops with dark backing, not transparent standalone symbols. Use as draft artwork only.
- `backgrounds/preview/`: 4 low-resolution opaque crops for composition prototypes, not full-size parallax layers.
- `concept_boards/`: six full concept/reference sheets including enemies, battle poses, portraits, VFX, UI, forest/dungeon and environment. These have baked labels/backgrounds and/or inconsistent character designs. Do not import them wholesale as game art. Individual production assets still need recreation or careful extraction.
- `source_art/`: six original standalone sprite, prop and terrain sheets, preserved unchanged.
- `metadata/`: frame and terrain information. `ASSET_MANIFEST.json` records each processed asset with status/source. `qa/` contains contact sheets, not engine screenshots.
- `docs/HERMES_INTEGRATION_PROMPT.md`: instructions for integration into the existing project.

## Known limitations
No Godot executable or current project was used for validation. No `.tscn` or `.tres` files are claimed to work. No audio, finished portrait pack, independent combat cycles, production forest/dungeon atlas, finished enemy/boss sprites or transparent VFX atlas is included. The package retains all 12 original generated source images (6 individual sheets and 6 boards) and contains draft production candidates. Visual checks were limited to contact sheets. Further art consistency, animation timing, tiling and in-game QA are required.

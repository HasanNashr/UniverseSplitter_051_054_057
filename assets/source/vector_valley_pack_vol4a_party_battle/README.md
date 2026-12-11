# Vector Valley — Vol. 4A Party Battle Candidates

Four characters, 22 extracted poses each (88 total); 28 individual animation strips, 4 combined 4x6 atlases, 28 GIF previews. Source art was generated as one sheet, then segmented into 88 connected poses, thresholded to binary alpha and normalized using a single scale per character. No missing frames were invented using whole-sprite transformations. All animation frame cells are 128x128, nominal ground anchor (64,120), facing 3/4 right. The 4x6 atlas is optional; use the per-animation strips for convenient Godot import. Row 0 is idle 2 then guard 2, row 1 attack, row 2 cast, row 3 victory, row 4 defeat, row 5 hit 2 plus two empty cells. Metadata gives the FPS and loop policy. GIF previews intentionally loop for inspection; runtime one-shot flags are authoritative.

## Visual review caveats
- Generated poses match the main character color schemes but have not been approved at gameplay scale. Vektor's cape/scarf shape, Lina's weapon (blade instead of canonical ranger quiver), Bram's proportions and Sari's outfit/hand poses vary; verify against canonical sprites and existing actual skill identities. Reject individual unsuitable animations, especially if weapon semantics conflict. Attack/cast can look similar, notably Sari; guard and idle are subtle. These are candidate poses, not verified fluid animations. Do not use artwork to change gameplay or invent equipment.
- Binary alpha and largest-component extraction may remove detached details. Original image is retained. Ground line y=120 is verified; horizontal anchor estimated from the lower silhouette and constrained to prevent clipping. Defeat ends seated/exhausted. Inspect motion at actual scale; adjust offsets in editable resources if needed.
- No Godot or WebAssembly tests were performed here. Walk/run, background layers and menu art are not in this package.

Read `docs/HERMES_INTEGRATION.md`, `ASSET_MANIFEST.json`, `metadata/`, and `qa/validation.json`.

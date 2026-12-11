# Vector Valley — Vol.2 P0 Batch D / Vector Flow UI

33 original icon candidates matching Vol.1 board-crop identifiers and eight input-prompt candidates. All 48×48 RGBA, binary alpha; 96×96 exports are exact nearest-neighbor duplicates. SVG masters provided for manual editing. Original stylized geometric glyphs, not cropped from concept boards.

- `metadata/manifest.json`: paths, names, bounding boxes and mapping.
- `qa/contact.png`: native-sized preview on both dark and light backgrounds.
- `qa/validation.json`: raster checks; no Godot run.
- `source/`: editable masters; keep them separate from runtime PNGs.

## Integration
Use native 48px PNGs and nearest texture filtering where appropriate. Do not replace all UI assets blindly; map existing item IDs and input actions to the correct icon and test actual slots, contrast, readability and focus. Some of the 33 older names are math/skill glyphs rather than inventory items; use only where meaningful. Prompts A, B, Menu, Space, Enter, Escape, Mouse Left, Mouse Right are proposed variants. Escape is a return/back glyph; draw actual binding text dynamically in a Control node. Keep button labels and localization separate. Use keyboard/controller bindings from InputMap, not hard-coded legends. Preserve approved artwork and UI logic, and keep any rejected candidates in source only.

Quality gates: compare legacy and candidate in actual menus; inspect 24/32/48px at native UI scale; verify transparent corners, no background plates on item icons; verify disabled and focus states, accessible input hints, Godot native and Web export. Update manifest, report rejected candidates. No new dependency or commit without explicit approval.

## Regeneration
Optional generator uses Python, Pillow and CairoSVG; existing PNGs need no dependencies. Edit individual SVG masters manually when needed, or update the generator and re-run it in a staging copy; regeneration overwrites its own outputs. Review changes before copying. Main palette: ink #071b2e, teal #45e8df, ivory #e6fffa, gold #f0c272, cool metal #a8c7d0, plus category-specific red/blue/green/yellow/purple and leather tones. These are proposed UI palette additions, not automatic world palette changes.

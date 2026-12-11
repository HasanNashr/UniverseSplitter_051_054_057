# Vector Valley - Asset Phase 2 evidence

Prepared for independent review. Everything here was produced in this phase;
none of it is a mock-up.

## Contents

- `before_after/` - the playable Kampung before and after the decor
  integration, at identical positions, plus an in-game lamp capture.
- `editor/` - real Godot Editor windows: the playable `Kampung.tscn` and
  `KampungBenchmark.tscn`, captured from the running editor.
- `character_previews/` - walk-cycle sheets (4 directions x 4 frames, 4x) and
  animated GIFs at the authored 7 fps for all four party characters.
- `portraits/` - generated portraits plus `contact_sheets/portraits_contact.png`
  with every variant (accepted and rejected).
- `contact_sheets/` - benchmark shots, the integrated player in the game and
  in the browser build, and the pack's own QA contact sheets.
- `regression/` - the final regression run (world, region terrain, region
  layout, pack asset guard, bot playthroughs main/full, combat, rpg, vfx,
  cinematics, UI).
- `analysis/` - tool availability, visual review, missing asset inventory,
  portrait decisions.
- `changes/` - what changed and where.

## Key facts

- All three art tools that were reported missing are actually installed and
  were verified working (Aseprite 1.3.17, Blender 5.1.2, ComfyUI with CUDA).
- The playable Kampung now renders 15 editor-authored decor props at runtime;
  the runtime reads the saved region scene instead of regenerating it.
- The player uses the pack character sprites in the real game and in the
  WebAssembly build.
- The asset pack is a sampler: transitions, combat animation, portraits and
  UI icons are partially or fully missing. `analysis/missing_assets.md`
  states exactly what is not done.
- No commits were made (the user has not authorized them).

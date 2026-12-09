# Phase 2 - Godot Web Proof evidence

Build: `Web QA` (Godot 4.7.2 stable, GDScript, Compatibility, Web single-thread).
QA URL: `http://127.0.0.1:3200` served from `build/web/`.
No commit was made.

## Engine and templates

- Primary editor: `D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe`
  - `--version` -> `4.7.2.stable.steam.ed1daf0bf`
  - size 180,860,936 bytes, sha256 `12310c74bdda7dcd43f28e971f33047dcecadd436b68169d61ce41009006df38`
- Secondary copy kept (not deleted): `E:/Hermes/tools/godot-4.7.2/Godot_v4.7.2-stable_win64.exe`
  - official release build, `--version` -> `4.7.2.stable.official.ed1daf0bf`
  - sha256 `ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424`
- Export templates: `%APPDATA%/Godot/export_templates/4.7.2.stable/`
  - `version.txt` = `4.7.2.stable`
  - `web_debug.zip`, `web_release.zip`, `web_nothreads_debug.zip`, `web_nothreads_release.zip`
  - official `Godot_v4.7.2-stable_export_templates.tpz` was verified against the release SHA512 before selective extraction.

## Build

- `--headless --path . --editor --import --quit` -> exit 0
- `--headless --path . --export-debug "Web QA" build/web/index.html` -> exit 0
- Web preset: `variant/thread_support=false`, `variant/extensions_support=false`,
  `html/canvas_resize_policy=2` (adaptive), custom feature `qa_bridge` (QA only;
  `Web Release` preset has no `qa_bridge`).

Artifacts (final export):

| file | bytes |
|---|---|
| index.wasm | 37,902,138 |
| index.pck | 1,368,060 |
| index.js | 315,645 |
| index.html | 5,462 |
| total raw | 39,591,305 |
| total gzip -9 | 10,219,927 |

The PCK includes `data/legacy/v1/*.json` and `tests/fixtures/legacy/golden.json`
written by other lanes in this repo. Boot code alone was ~37 KB before those
files landed. No compression is configured on the local static server; the
gzip figure is the compressed transfer estimate.

## Boot metrics (headless Chromium, localhost, uncompressed WASM over HTTP)

Marks are `performance.now()` at the end of the title scene `_ready`.

| run | cold (cache cleared) | warm (cache) |
|---|---|---|
| final build | 5,040 ms | 887 ms |
| earlier runs | 4,357 / 6,366 ms | 385 / 434 / 976 ms |

Cold transfer: wasm 37.9 MB, pck 1.37 MB, js 316 KB, pngs 28 KB. Warm: all
resources report 0 transfer bytes (cache).

Frame metrics from the engine (last 600 frame deltas, field scene):
p50 = 5.56 ms, p95 = 11.11 ms (~140 FPS) in this headless run. In other runs
Chromium throttled `requestAnimationFrame` to ~1 FPS, so frame numbers are
environment-dependent and are NOT a claim about real desktop/mobile devices.

## Browser checks (Chromium via CDP)

Passed:
- WebGL 2.0 context (`WebGL 2.0 (OpenGL ES 3.0 Chromium)`); renderer `gl_compatibility`.
- No page scroll: `scrollHeight == innerHeight` and `scrollWidth == innerWidth` at
  764x429, 844x390 and 390x844; `body { overflow-y: hidden }`.
- Canvas resizes to the window (764x429, 844x390, 390x844).
- Real key input: ArrowRight moved the player to the portal (x 320 -> 1020),
  E switched zone A -> B (`portal_uses = 1`).
- Menu hub: Escape opens, 8 categories, Back/Escape closes (tree paused while open).
- Save/load: K saved, player moved to x=28, L restored x=320; after page reload
  the title reported `has_save: true` and L continued into the saved position
  (IndexedDB `/userfs`).
- Clean context: after deleting IndexedDB `/userfs` and localStorage on the same
  origin, title reported `has_save: false` and the field started at spawn (320,360)
  with `save_exists: false`.
- Audio: AudioContext `suspended` before the first key press, `running` after the
  real Enter press (user gesture).
- Portrait hub: 2x4 category grid, Back visible, no clipped buttons.

Limitations:
- The browser harness is shared with other concurrent agents; some helper
  screenshots captured another agent's tab. Only `*-ingame.png` files (captured
  from this project's own framebuffer through the QA bridge) are authoritative,
  plus the JSON state dumps in `browser-report.json`.
- Under CDP device-metrics emulation the logical viewport updated one resize
  event late (e.g. 1280x2770 observed after clearing the override). Canvas size
  and portrait layout were visually confirmed; physical device rotation was not.
- No physical Android/iOS/Firefox test was run (`not_run`).

## Files

- `00-title-ingame.png`, `02-field-ingame.png`, `04-menu-ingame.png`,
  `09-portrait-ingame.png` - authoritative in-engine captures.
- `01-title-cdp.png`, `02-field-cdp.png` - verified Chromium captures.
- `01-title-cold.png`, `02-field.png`, `04-menu-hub.png`,
  `10-clean-context-field.png` - verified 1280x720 captures from the full flow run.
- `03-field-after-portal.png` - portal state capture.
- `browser-report.json` - state, boot, viewport and feature values from the full run.

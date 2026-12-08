# Viewport architecture correction — QA

Date: 8 December 2026. Branch: `percobaan`.
Local pre-change checkpoint: `08c1973` (not pushed).
The checkpoint is the pre-correction baseline; consult Git for the current
delivery commit and remote synchronization status.

## Architecture delivered

- A fixed, full-viewport gameplay shell with independent rendering, HUD,
  battle, dialogue, modal-menu and cinematic layers. No gameplay website navbar.
- Save, fullscreen, minimal HUD and return-to-title controls live inside the
  pause scene. The default is always one viewport, not an optional web layout.
- Exploration uses a second, responsive Rust framebuffer drawn from the same
  real world, tiles and entities. Desktop expands the horizontal camera;
  portrait expands its vertical coverage. The original 480x320 framebuffer,
  cinematic camera, save serialization and vector-math implementation remain.
- Rendering uses one uniform nearest-neighbor scale. No independent horizontal
  and vertical stretching. Battle trims only unused stage margins, preserving
  both formations; portrait retains the complete arena above its command area.
- Compact location/quest top-left, minimap top-right, party status at the edge,
  world-projected interaction prompts, and temporary discovery/quest notices.
- The battlefield is the background. Turn order is overlaid at the top,
  commands bottom-left, party status bottom-right, enemy HP/Break near the foe.
  Party stage positions were shifted clear of the command footprint.
- Hierarchical Serang / Skill / Jaga / Item commands. Skill selection is a
  non-consuming preview with AP costs and availability text, then an explicit
  target-confirmation page. Actual targets remain engine-defined (one foe,
  automatic healing target, or self). Esc returns one level.
- Item view honestly explains that tonics cannot be used during battle;
  inventory and purchases retain the existing field/merchant restrictions.
- Pause uses a native modal, stops simulation, scrolls only its own long content,
  and restores canvas input/focus. All eight categories remain accessible.

## Before: actual Playwright captures, 1366x768

| Scene | Document height | Canvas | Defect |
|---|---:|---:|---|
| Exploration | 1467 px | 674x449 px | Header, banner and external party sidebar dominate |
| Battle | 1674 px | 476x317 px | Commands extend to y=799 below viewport |

`references/ui/viewport-correction/before.json` preserves exact rectangles.
Before images: `before-exploration.png`, `before-battle.png` in that directory.

## Final: Playwright + production WASM

| Viewport | Exploration | Battle main / skills / target | Document dimensions |
|---|---|---|---|
| 1920x1080 | PASS | PASS | 1920x1080 |
| 1366x768 | PASS | PASS | 1366x768 |
| 1280x720 | PASS | PASS | 1280x720 |
| 390x844 | PASS | PASS | 390x844 |
| 844x390 | PASS | PASS | 844x390 |
| 360x740 | PASS | PASS | 360x740 |

The script asserts document scrollHeight/scrollWidth, uniform pixel aspect,
absence of navbar/debug display, a closed pause dialog really being invisible,
and visible battle buttons AND critical name/resource/status rectangles staying
inside the viewport. It also exercises:

- Actual keyboard movement and pause stopping simulation.
- Map page, save request, Escape close and canvas focus restoration.
- Hidden skill list on main commands; nested skill and target navigation.
- Item restrictions, non-consuming skill preview, Boost and cancellation.
- Committed skill execution, real timing input and actual enemy HP reduction.
- Cutscene skip through the real Kakek interaction, dialogue completion,
  all pause categories, reduced motion, live viewport resize and rotation.

Evidence and machine-readable results:
`references/ui/viewport-correction/after/` (`results.json` plus screenshots).
Playwright assertions passed for 12 scene cases and the additional regression flow.

## Actual visual review

`vision_analyze` successfully inspected the actual before/after pixels (not
just DOM measurements). Desktop exploration/battle and mobile portrait/landscape,
including skills, target confirmation and pause/map, were reviewed iteratively.
Detected and fixed: closed dialogs painting while not open, inherited
`display:contents` on the minimap, resource badges over party sprites, actor-name
clipping in short landscape skill menus, enemy Break over its head, and clipped
mobile category labels. The last reviewed landscape skill frame has no critical
clipping/occlusion; portrait menu categories are fully contained (some wrap).

Official comparison used actual frames at 1 second from:
- https://www.jp.square-enix.com/octopathtraveler2/assets/mp4/system02.mp4
- https://www.jp.square-enix.com/octopathtraveler2/assets/mp4/system04.mp4

Those frames show battle overlays grouped by actor/enemy and an exploration
world filling the screen. They are study material only, kept in scratch, not
production assets. This change corrects viewport composition; it does not claim
that the original top-down art or renderer now matches Octopath's HD-2D depth.

## Builds / regression suites

- Rust: 183 passed, 0 failed.
- JavaScript: 119 passed, 0 failed.
- Map validator: all 8 maps passed.
- `cargo check --locked --manifest-path game_wasm/Cargo.toml --target wasm32-unknown-unknown`: PASS.
- `wasm-pack build --target web --out-dir ../public/pkg`: PASS.
- Served WASM SHA-256 matches the rebuilt local artifact:
  `623a84c44ea4d14ee2e57ea0ca1de56b9ac34631da42983d2703eb12d0938914`.
- Static HTML and WASM return HTTP 200 with Cache-Control: no-cache.
- `git diff --check`: PASS. Rust files retain CRLF.

## Reproduce browser QA

Install/use Playwright outside the repo if desired. This session used
playwright-core and an existing Chrome installation, without changing project
dependencies. From repository root in Git Bash:

    PLAYWRIGHT_MODULE='E:/Hermes/cache/scratch/vv-viewport-qa/node_modules/playwright-core/index.mjs' \
    CHROME_PATH='C:/Program Files/Google/Chrome/Application/chrome.exe' \
    VV_QA_OUTPUT='E:/Hermes/cache/scratch/vv-viewport-qa/after' \
    node tools/qa_viewport.mjs

Override `VV_URL` to test another running server.

## Limits, not claimed as tested

- Login and `/api/save` were intercepted fixtures; real authentication and
  SQLite save/reload were not retested or altered, and no user saves were touched.
- Mobile tests use emulated Chrome viewports/touch, not physical iOS/Android.
- Native browser fullscreen activation and a physical gamepad were not tested.
- Internal scrolling in long skills/inventory/journal lists is intentional.
- Artwork remains the original 2D game; matching commercial art quality is not
  an acceptance claim. Small map annotations can be improved independently.

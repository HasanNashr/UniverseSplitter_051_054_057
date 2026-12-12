# V2 stabilization & development continuation

Bounded stabilization (max three correction cycles) on top of the V2
production pass. No V3, no restart, no large PartyPage redesign.

## 1. WebAssembly V2 - ROOT CAUSE AND VERIFIED INTERACTION

- First failure (captured): `CONSOLE.ERROR: Trying to assign value of type
  'Control' to a variable of type 'CanvasLayer'` at `world_proof.gd:287`.
  `menu_layer`/`hub_layer` were typed CanvasLayer while V2 is a Control.
  Retyped to `Node`. A later run still showed the field because the browser
  was serving the previous build.
- Final instrumented run (logs in `web/webassembly_v2_lifecycle_log.txt`):
  `[MENU] open requested; use_v2=true`, `[MENU] instantiated
  VectorFlowMenuV2`, `[V2] _ready nodes_ok=true`, `[V2] open(); size=(763.86,
  429) paused=true`, `[MENU] added; paused=true` - the complete lifecycle
  succeeds.
- Actual interaction in the browser: menu opens at 764x429 with the compact
  layout (`web/web_v2_open.png`), E switches Vektor -> Lina
  (`web/web_v2_switch_e.png`), Esc closes it and returns to exploration
  (`web/web_v2_closed.png`).
- Legacy menu stays the production default: the V2 toggle is a ProjectSetting
  (`vector_flow/use_v2`, default false); the web test build enabled it
  temporarily for the export only.

## 2. Navigation state

One authoritative identifier (`active_page`). The wedge is re-targeted every
frame against the live layout, so a deferred layout, resize or scroll cannot
leave it on the wrong row; keyboard focus keeps the theme's focus underline.
Verified with real key events (`Input.parse_input_event`): 5x Down reaches
Regu, Enter opens it, wedge stays on Regu; character switching does not change
the page; close/reopen restores the state. At 1280 the reviewer confirms the
wedge is now on Regu.

## 3. Responsive layout and content accessibility

The project keeps a 1280x720 logical viewport (canvas_items + expand), so the
capture disables content scaling and sets a real logical size; the FULL
viewport is captured, never a cropped 1280 shot.

| Logical size | Nav | Content | Artwork | Page scroll |
| --- | --- | --- | --- | --- |
| 1920x1080 | (40,128) 230x832 | 797x864 | 845x940 | - |
| 1280x720 | (40,128) 230x472 | 426x504 | 563x580 | content 549, max 45 |
| 1024x576 | (40,128) 230x328 | 278x360 | 450x436 | content 549, max 189 |
| 764x429 | (16,128) 210x181 | 498x213 | hidden | content 549, max 336 |

- `PageHost` is a VBoxContainer inside a ScrollContainer now (a plain Control
  clipped its child), so long pages can scroll instead of being cut.
- Scrolling was verified with real wheel events over the scroll area:
  1280 -> 45 (max), 1024 -> 189 (max), 764 -> 159 (of 336 after six ticks).
- The compact rail no longer overflows: `set_compact()` shrinks the entry
  height/font and the wedge sits on Regu; all eight labels stay full.
- Remaining: at 1920 the content column has unused vertical space (documented,
  not restyled); at 764 the page scroll area is small (213 px) though usable.

## 4. Editor preview

`VectorFlowPreviewV2.tscn` now shows representative sample values directly in
the editor viewport (name, role, level, HP, JP/mastery, ATK/DEF/SPD, equipment,
talisman, skills, job rows, input hints) - authored as node defaults, so no
script runs in the editor and no player data is touched. Editor screenshot:
`editor/preview-v2-tree.png`. Minor: the third skill row is partly clipped in
the editor viewport height.

## 5. Remaining menu pages

Not extended in this bounded pass. The other seven pages still use the legacy
menu (fallback), and the V2 nav routes them to the expedition hub with real
content (objective, party status) - not an empty placeholder. Extending pages
one by one is the next batch.

## 6. Battle interface and regional terrain

No battle interface redesign in this pass; accepted battle animations, the
boss SpriteFrames and the battle VFX from the previous batches remain.
Regional terrain stays at validated isolated benchmarks - no playable region
was changed (collision/portals/quests/saves untouched).

## 7. Regression

See `regression/regression_continuation.txt` (UI, combat, modern battle, math,
world, playthrough main and full).

## 8. Unresolved blockers

- Battle interface V2 not started.
- Regional terrain integration into playable regions not done.
- 1920-space usage and editor-preview clipping are documented minor issues.
- External artwork (party walk/run, battle backgrounds for the other regions,
  menu illustrations beyond the four) is still pending from the art team.

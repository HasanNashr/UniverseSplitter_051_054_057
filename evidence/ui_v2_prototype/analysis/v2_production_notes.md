# V2 production completion pass

Continues the V2 prototype without creating V3 or restarting the architecture.

## Defects from the independent review

1. Wedge on Jurnal while Regu is shown.
   Root cause: the wedge followed KEYBOARD FOCUS, while the active page was only
   reflected by the button's pressed state - two different highlights.
   Fix: the wedge now follows the ACTIVE page (`set_active`), moved with a
   deferred call because at `_ready` the entries have no size yet; keyboard
   focus keeps the theme's focus underline. Verified with real keyboard input
   (`Input.parse_input_event`): focus starts on Jurnal, five Down presses reach
   Regu, Enter opens it; the wedge stays on Regu.
2. Darkening over Lina's and Sari's faces.
   Root cause: the settled screenshots were taken one or two frames after the
   switch, while the 0.22 s diagonal wipe was still running (`progress` < 1).
   The reduced-motion shot looked brighter because it set progress to 1
   instantly. Fix: every capture now waits out the transition; the art
   progress is printed per shot and is 1.0 for the settled, rapid-input and
   reduced-motion shots. No shader or artwork change was needed.
3. Pause menu incomplete: the prototype note was replaced by player-facing
   content - quest objective, real party status rows (name, role, HP from the
   RPG session) and the existing location/currency meta; the artwork now shows
   because it settles before capture.
4. Typography raised toward the target sizes (nav 28, page title 52, artwork
   name 96, role 18, party role 18, level/JP 14, attribute values 36, captions
   14, loadout 15, skills 16, hints 14).
5. Responsive testing was previously done by resizing the root Control inside
   a 1280x720 logical viewport, which proves nothing about real layout.
   The project keeps a 1280x720 logical viewport (canvas_items + expand), so
   the capture now disables content scaling and sets a real logical size
   (`--logical=WxH`) and captures the FULL actual viewport:
   - 1920x1080: nav 230x832, content 797x864, artwork 845x940.
   - 1280x720: nav 230x472, content 426x504, artwork 563x580.
   - 1024x576: nav 230x328, content 278x360, artwork 450x436.
   - 764x429: nav 16,128 210x181, content 250..748 498x213, artwork hidden.
   At 764 the rail was overflowing its 181 px height, so the wedge landed near
   Simpan; `VfNavigationV2.set_compact()` now shrinks label height/font and the
   wedge sits on Regu. At 1024 and 764 the vision review confirms all eight
   nav labels are full (never "Re"), the stats/skills/JP are reachable and
   there is no horizontal clipping.
6. Motion/input: entrance, switch wipe (interruptible, tween killed), rapid
   input (4 switches -> settled, art progress 1.0), reduced motion (instant,
   progress 1.0), close during a transition (visible=false) and reopen
   (visible=true) - all printed by the runner, not just code-inspected.
7. WebAssembly V2: the first browser failure had a real, captured root cause -
   `CONSOLE.ERROR: Trying to assign value of type 'Control' to a variable of
   type 'CanvasLayer'` at `world_proof.gd:287` (`menu_layer` was typed
   CanvasLayer; V2 is a Control). Both `menu_layer` and `hub_layer` are now
   typed `Node`. After the fix the web build boots with no errors, but the
   menu still did not open from the scripted M keypress in the browser
   (screenshot shows the field), so V2 in the browser is NOT confirmed.
   No browser V2 claim is made.

## Editor preview

`VectorFlowPreviewV2.tscn` is complete and opens in the Godot editor:
navigation labels, active indicator, artwork, identity, HP gauge, attributes,
equipment, skills, job progression and input hints are all present as native
nodes. It never instantiates VfData/RpgSession, so it cannot modify player data.

## Remaining limitations

- V2 covers the pause menu and the party page only; the other pages still use
  the legacy menu (the legacy menu remains the fallback).
- Browser V2 interaction is unconfirmed.
- Only one mid-wipe frame could be captured at this frame rate; no video.

## Regression

See `regression/regression_v2_production.txt` (UI, world, playthrough main and
full).

# Vector Flow UI V2 prototype

Independent presentation prototype. The legacy `VectorFlowMenu` stays the
functional fallback and is untouched by this work.

## Pixel-diff audit (why the last comparison looked unchanged)

Re-measured myself: `evidence/vol6bc_integration/party/before-shell-rebuild-lina.png`
vs `party_1_lina.png` differ by 0.58% of pixels overall (0.86% inside the page
area) - consistent with the reported ~1.08%. Cause: the "before" capture was
taken AFTER the PartyPage redesign, so that pair only measures the shell
changes. It is not evidence that the page redesign did nothing; it is evidence
that the pair was mis-chosen. This V2 prototype is a separate composition
instead of another pass on that page.

## Architecture (all native, editable)

- `scenes/ui/v2/VectorFlowMenuV2.tscn` - full-viewport composition:
  navigation x40-270, information x300-750, artwork x720-1280 at 1280x720
  (artwork column overlaps the information column by 30 px).
- `scenes/ui/v2/VectorFlowNavigationV2.tscn` + `scripts/ui/v2/vf_navigation_v2.gd` -
  typographic rail with a sliding wedge cursor; entries come from the existing
  page identifiers.
- `scenes/ui/v2/VectorFlowPartyV2.tscn` + `scripts/ui/v2/vf_party_v2.gd` -
  grouped character data (identity, resources, attributes, loadout, skills,
  job JP) read from VfData/RpgSession.
- `scenes/ui/v2/VectorFlowTransitionsV2.tscn` - diagonal wipe in/out.
- `scenes/ui/v2/VectorFlowPreviewV2.tscn` - isolated editor preview using
  `show_sample()`; it never instantiates VfData/RpgSession, so it cannot touch
  player state.
- `resources/ui/vector_flow_v2_theme.tres` - reusable Theme (built by
  `tools/build_vf_v2_theme.gd`).
- Optional game integration: `vector_flow/use_v2` ProjectSetting switches the
  pause menu to V2 in `field.gd`/`world_proof.gd`; default false keeps legacy.

## Runtime measurements (from the capture run)

- At 1280x720: nav rect (40,128) 230x472, content (300,128) 426x504,
  artwork (716.8,80) 563x580; artwork name font 96 measured 207 px.
- At 1920x1080 (forced logical size): nav 230x832, content 797x864,
  artwork 845x940 - proportions preserved.
- At 1024x576: nav 230x328, content 278x360, artwork 450x436.
- At 764x429 (compact): nav moves to x16 (210 wide), content 250..748,
  artwork hidden; the "Regu" nav label is NOT truncated (verified visually and
  in the screenshot).
- Window resizing alone does not change the logical viewport in this harness
  (it stayed 1280x720), so the four sizes were forced on the root Control and
  the shots cropped to that region - the diagnostics print target, window,
  visible rect and root rect for every size.

## Motion

- Entrance: navigation slides in (0.32 s), transitions wipe in.
- Character switch: diagonal shader wipe 0.22 s, interruptible (tween killed
  on a new switch); reduced motion snaps.
- Rapid input: four switches back to back -> settled on the last one
  (RAPID INPUT: selected=2), no stuck state.
- Reduced motion: `set_reduced_motion(true)` capture saved.
- Captured frames: `motion/switch_frame_mid.png` is a real mid-wipe frame; at
  this capture frame rate only one mid-wipe frame could be grabbed before the
  wipe finished. Honest limitation, not a claim of a full sequence.

## WebAssembly

New Web QA export with `vector_flow/use_v2=true` (temporary, reverted after the
export) and a Chromium run. The build boots and the world renders, but the menu
did not open from the scripted M keypress in this run, so V2 in the browser is
NOT verified. Screenshot `web/web-attempt-world-no-menu.png` shows the actual
state. No browser V2 claim is made. (The legacy menu was verified in the
browser in the previous round.)

## Reviewer assessment of the native V2 (vision)

Positives: no card panels, nav is a typographic list with an angular wedge, the
artwork is large and frameless, hierarchy REGU-style title > name > stats >
labels is present. Remaining: secondary text is small/low contrast; artwork
name overlaps the illustration and competes with the identity column; job list
has a single active marker; at compact sizes some meta text is clipped (slot
label hidden in compact to fix part of it).

## Not done

- V2 for the other seven pages (explicitly gated: only pause menu + party for now).
- Battle interface V2.
- Browser verification of V2.
- Compiled video; only still frames.

## Regression

See `regression/regression_v2.txt` (UI, modern battle, math, world, playthrough
main).

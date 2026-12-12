# Vector Flow composition rebuild - party page

Follow-up to the independent review that judged the first Vol.6 prototype a
dashboard with artwork inserted into a rectangular side panel. This round
rebuilds the composition instead of restyling it.

## What changed

`scenes/ui/pages/PartyPage.tscn` (native Control tree, all Inspector-editable):

- Page title is now a major typographic element: uppercase REGU at 64 px with
  a tight subtitle, replacing the small section heading.
- Artwork is dominant and frameless: the stage illustration runs nearly the
  full stage height, masked diagonally, with no bordered panel and no opaque
  card over it. A soft gradient (GradientTexture2D) replaces the solid chin
  band under the nameplate.
- The nameplate is transparent (StyleBoxFlat with zero margins and zero
  alpha): the 58 px character name and job/level line sit directly on the
  artwork. Controlled overlap into the info column (-24 px left offset).
- Large diagonal wedges (teal + gold line) share the mask angle (-0.503 rad).
- Typography hierarchy: REGU > character name in the artwork > job/level >
  HP gauge value > statistics > JP footer. The duplicate big name in the info
  column is hidden; the stage line now carries job, level and JP only.
- Member switching is an underline tab row (teal baseline, quiet inactive
  tabs) instead of four bordered boxes.
- HP is a `ResourceGauge` (extends ProgressBar, script `resource_gauge.gd`):
  segmented notches, diamond cap at the current value, gold baseline. The
  numeric value stays a normal ProgressBar value, so the existing binding
  and accessibility are unchanged.
- The JP line is pushed to the bottom of the column by an expand spacer.

## Motion

- Diagonal wipe on character switch (0.22 s, Tween on the shader progress,
  interruptible, skipped under reduced motion). Captured frame sequence:
  `redesign/switch_frame_0..2.png` (frame 0 differs from the settled page,
  proving the wipe animates).
- First display is instant.

## QA (honest)

Vision review after the rebuild: title now clearly dominant, member tabs read
as underline tabs, nameplate merges with the artwork, HP gauge has segments,
duplicate big name removed. Still open: the left column has a gap between the
skill list and the JP footer, the illustration panel has no interactive info
(equipment slot ideas), equipment/talisman are still plain text rows, and the
persistent sidebar/footer still read as app chrome. The page is closer to a
character-driven JRPG layout, not yet a full Persona-style composition.

## Verification

- UI 271, modern battle 39, world 444, playthrough main PASS
  (`regression/regression_redesign.txt`).
- Editor-first: layout is a saved .tscn; mask, gauge and gradient are native
  resources with exported parameters.
- WebAssembly UI was verified in an earlier round (exploration + party/
  settings/skill menus); this rebuild was not re-tested in the browser.

## Remaining

- Extending the validated language to the other pages and the battle
  interface (explicitly requested only after this prototype passes).
- Reduced-motion and rapid-input behaviour verified in code (tween kill +
  VfMotion guard), not captured as video.

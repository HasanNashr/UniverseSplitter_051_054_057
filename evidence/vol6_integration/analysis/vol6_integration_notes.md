# Vol.6 Vector Flow artwork + battle presentation corrections

Source kept intact: `assets/source/vector_valley_pack_vol6_vector_flow/`.
Runtime copies: `assets/ui/art/menu_illustrations/{vektor,lina,bram,sari}.png`.

## Artwork QA

Accepted: the four primary 1024x1024 illustrations (Vektor, Lina, Bram,
Sari). Vision review at contact-sheet scale: one consistent set (same outline
weight, cel shading, gold trim, navy/ivory palette, bust framing). The 96x96
pixel portraits are untouched and still used for small UI elements.
Rejected: `chr_vektor_menu_illustration_alt.png` - half-body dynamic pose
instead of a bust, wider asymmetric silhouette (large red scarf) and a rough
cut at the waist; it does not sit with the quartet. Kept in the source pack.

Identity mapping is the verified ally order (data/legacy/v1/party.json):
0 Vektor, 1 Lina, 2 Bram, 3 Sari. Paths are resolved by character name, never
by filename guessing.

## Vector Flow prototype (quality-first, party page)

Per the instruction, one representative page was rebuilt before touching the
rest: `scenes/ui/pages/PartyPage.tscn` + the shared character stage.

- The Vol.6 illustration now fills the right stage through a diagonal mask
  (`assets/shaders/vf_diagonal_mask.gdshader`, ShaderMaterial editable in the
  Inspector), with two geometry slashes aligned to the mask angle.
- Typography: the character name plate grew to 34 px, the plate narrows to the
  left 62 % so the artwork stays visible, and the stage keeps the existing
  stats/skills column intact.
- Character switching runs a 0.22 s diagonal wipe (Tween on the shader
  `progress`), interruptible, skipped under reduced motion. The first display
  is instant, never a forced wait.
- Everything stays native: Control/TextureRect/Container nodes in the scene,
  exported resources, no runtime-built static layout.

Screenshots: `menu/party_0_vektor.png` ... `party_3_sari.png`.
Prototype review notes (still open): JP line is dense, name/stats duplicated
between the left card and the plate, section labels are low contrast, the HP
bar is a plain web-style bar. These are the next refinements before the design
system is extended to the other pages.

## Battle presentation corrections

- Ground alignment: formation is now a configurable system -
  `formation_points` (ground contact per slot) plus `formation_scale`
  (per-slot perspective size), both `@export` on BattleArena. New defaults keep
  a real back/front row (y 0.82/0.83 vs 0.90/0.95) instead of a back row at
  0.65-0.66 that floated above the ground plane. Every actor keeps its own
  vertical position - not flattened to one line.
- Before/after: `battle/party-idle-before.png` vs
  `battle/party-idle-groundfixed.png` (same capture setup).
- Portrait consistency: the battle HUD resolved portraits only as `.svg`;
  Sari's accepted portrait is `.png` since Revision 2, so hers was missing.
  The path now resolves SVG then PNG per verified member name. Verified in
  the capture (Sari portrait visible on her party card).
- Background scaling: the BattleBackground TextureRects use
  STRETCH_KEEP_ASPECT_COVERED (`stretch_mode = 6`), so aspect ratio is
  preserved; no Godot-side stretch distortion. The visible vertical smear and
  abrupt layer boundaries come from the supplied artwork (documented by the
  pack itself: extended far bottom, mirrored middle ground) - reported for
  ChatGPT revision, not "fixed" by generating replacement art.
- Lighting/grade: per-region grade colours come from the Vol.5 presets;
  contact shadows are drawn at each actor's feet.

## Not done (remaining)

- Full redesign of the other Vector Flow pages (journal, map, inventory,
  gear, jobs, settings, save) with the validated prototype language.
- Battle interface redesign (the command deck is still the rectangular
  dashboard layout).
- Reproducible WebAssembly battle harness through ordinary progression.
- Regional terrain integration remains at isolated benchmarks.

## Regression

combat 154, modern battle 39, UI 271, math 199, world 444, playthrough main
and full PASS (`regression/regression_vol6.txt`).

## Git checkpoint

Last checkpoint: 8656662 (Vol.3 + Vol.4A). The Vol.5 and Vol.6 changes are
left uncommitted: the checkpoint authorization in this task named the Vol.3/
Vol.4A work, which is already committed, and the Vol.6 instructions say not to
commit without explicit authorization.

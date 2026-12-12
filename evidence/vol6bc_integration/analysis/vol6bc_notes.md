# Vol.6BC shared menu shell rebuild

Source kept intact: `assets/source/vector_valley_pack_vol6bc_ui/`.
Runtime SVG copies: `assets/ui/svg/vol6bc/` (8 files, imported as textures).
Portraits stay in source (decision below).

## Portraits (accepted / rejected)

The four 96x96 crops were compared with the approved portraits at 96 and 32 px
on the supplied preview sheet.

- vektor: readable at 96 and 32, identity consistent.
- lina: medium; low contrast at 32 px.
- bram: poor at 32 px - beard, hair and dark clothes merge, fur clipped by
  the crop; not usable as a navigation thumbnail.
- sari: readable, but the accepted Sari pixel portrait is equally readable and
  keeps the pixel-art language.

Rejected as a set: the crops are antialiased illustration thumbnails, while
the approved portraits are pixel art. Mixing them would break portrait
consistency, and Bram is clearly worse at small sizes. The approved pixel
portraits (Sari included) are preserved. Nothing was replaced.

## Shared shell rebuild (VectorFlowMenu.tscn + vf_menu.gd)

Actual shell paths: `scenes/ui/VectorFlowMenu.tscn` (CanvasLayer >
VectorFlow > Shell > Layout > HeaderMargin/Header, Body/Rail, Main/Hub,
PageHost, FooterMargin/Footer) and `scripts/ui/vf_menu.gd`.

- Navigation: the eight authored rail buttons now use large typography
  (21 px at full size, 50 px rows), no card borders, a quiet left-accent
  hover and the supplied `ui_vf_selection_wedge` as the pressed background
  (StyleBoxTexture, tinted teal). Focus is a bottom rule, not a full ring.
- Header: brand 40 px with the 12 px teal subline, 40 px crystal.
- Footer: back control and hints restyled; the advertised "gamepad D-pad/A/B"
  hint was removed from the menu footer because the project InputMap has no
  joypad actions. Same correction for the battle hint "A/Enter" -> "Enter".
- Background identity: `ui_vf_vector_orbits`, `ui_vf_diagonal_ribbon` and
  `ui_vf_corner_bracket` are placed as low-alpha TextureRects in the shell,
  above the gradient and below the layout. All editable in the editor.
- Everything stays native: Control/Button/TextureRect nodes, StyleBoxTexture
  and StyleBoxFlat resources, exported scene structure.

Second pass after review: wedge tinted to the teal accent, the 58 px name
plate moved back inside the stage (it crossed the frame at -24 px), and the
resource gauge cap clamped so a full bar no longer shows a short last segment.

## Honest review status

Vision review of the rebuilt shell: header and decoration read as one system,
but the rail still reads as a flat text list more than a "JRPG" menu (large
type and wedge are present, yet the wedge is a static state, no animated
cursor), secondary text is small and low contrast, the middle column still has
a dead gap, and the artwork panel carries no interactive information. Scores
from the reviewer: proportions 7/10, hierarchy 6/10, wedge 5/10, decoration
7.5/10, readability 5/10. The composition is closer to a character-driven
JRPG page but not yet "premium".

## WebAssembly

New Web QA export, served on 127.0.0.1:3211 and driven in Chromium (Enter, M,
5x Down, Enter). The redesigned shell and the party page render in the browser.
At the 764x429 viewport the menu uses its existing compact layout (nav in two
rows, artwork stage hidden by design below the size threshold); some nav labels
and header meta are clipped at that size - a remaining narrow-viewport issue,
not a WASM failure. Screenshot: `web/web-regu-764x429.png`.

## Regression

UI 271, modern battle 39, world 444, playthrough main PASS
(`regression/regression_shell.txt`).

## Git checkpoint

Local commit `5499642` "Bangun ulang shell menu Vector Flow dan integrasikan
aset Vol.5-Vol.6BC" on branch `godot-engine`, parent `8656662`. Not pushed.
Evidence archives (*.zip) are excluded; no credentials or caches included.

## Not done / remaining

- Propagaing the validated language to the other pages and the battle
  interface (explicitly gated on this prototype passing).
- Animated focus cursor on the rail (the wedge is a static pressed state).
- Narrow viewport clipping in compact mode.
- Reduced-motion and rapid-input behaviour are covered in code (tween kill +
  VfMotion guard), not recorded as video.

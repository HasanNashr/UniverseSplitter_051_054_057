# Vol.5 battle background integration notes

Source kept intact: `assets/source/vector_valley_pack_vol5_battle_backgrounds/`.
Runtime copies: `assets/battle/vol5/{kampung,hutan,danau,gua}/{far,middle,near}.png`.
Metadata, manifest and validation were read before integration.

## Region mapping (verified identifiers, data/legacy/v1/maps.json)

| Region index | Map | Background |
| --- | --- | --- |
| 0 | Kampung Vektor | bg_battle_kampung |
| 1 | Hutan Titik | bg_battle_hutan |
| 2 | Danau Titik | bg_battle_lake |
| 3 | Gua Proyeksi | bg_battle_gua |
| 4-7 | Reruntuhan, Menara, Pasar, Pelabuhan | no supplied art: legacy backdrop stays |

## Visual QA (full-resolution composites, vision)

Accepted: all four composites show no horizontal seam, no straight cut edge in
the play area, no baked checkerboard and no obvious duplicated structure.
Rejected: nothing on those grounds.
Notes: the Far layer alone carries a vertical smear at its bottom (the pack
extended the last row); the Middle layer covers it in the composite. The Gua
background is the busiest/darkest behind dark characters, the Hutan one has
the lowest contrast for the green moss enemy, and Kampung's glowing tower in
the top-right competes with UI. Near layers are fragmented at the left/right
edges by design of the source strips; they sit behind actors.

## Architecture

`scenes/battle/BattleBackground.tscn` keeps the editable Far/Middle/Near
TextureRects, Grade, Particles slot and PointLight2D. Per-region data lives in
`resources/battle/backgrounds/region_<id>_<slug>.tres`
(BattleBackgroundPreset: layers, parallax per layer, grade colour, particle
preset) and is assigned in the scene's `presets` export - all Inspector
editable. `battle_background.gd` picks the preset by region index, keeps the
legacy backdrop when a region has no preset, clamps the parallax offset
(6 px) so no empty edge can show, and honours reduced motion for the drift.

Parallax factors follow the pack suggestion (far 0, middle 0.02, near 0.04),
so motion is intentionally tiny; the offset API is ready for camera-driven
parallax if the battle camera ever moves. No combat state is touched.

## Battle presentation

Battle captures for all four regions with the Vol.4A party animations and the
Vol.3 VFX show distinct, region-appropriate arenas; nothing is empty or black
(`battle/regions_montage.png`). Readability caveats are the Hutan green-on-
green enemy and the dark Gua background; no characters are hidden.

## Not done / blockers

- Layers for regions 4-7 (Reruntuhan, Menara, Pasar, Pelabuhan) were not
  supplied; those battles keep the legacy backdrop.
- WebAssembly combat was not reached through ordinary progression; no browser
  battle is claimed.
- Editor screenshot in this package is the BattleScene tree captured earlier
  (Arena > BattleBackground, HeroArt, ...).

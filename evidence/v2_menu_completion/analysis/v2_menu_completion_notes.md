# V2 menu completion sprint 2

Checkpoint 2358fe5 preserved; no V3, no shell redesign.

## Completed pages

| Page | Status | Evidence |
| --- | --- | --- |
| Regu | complete (earlier) | party-v2-final.png |
| Inventori | complete + fixes | inventory-desktop/compact-after-use.png |
| Setelan | complete | settings-desktop/compact.png, after-toggle |

Still legacy (fallback): Jurnal, Peta, Perlengkapan, Skill & Job, Simpan.
See `analysis/V2_PARITY_CHECKLIST.md` for each page's audited functionality.

## Inventory corrections (from the independent inspection)

- Header showed a stale "1 TONIK" after use: `_refresh_meta` read the VfData
  snapshot, which is only filled when the world syncs it. It now reads the
  live `RpgSession.inventory` values (verified after use: header shows
  "10 KOIN · 0 TONIK" while the panel shows "Tonik ×0").
- Pakai/Beli buttons had no labels: now "Pakai tonik" / "Beli tonik", with an
  explicit disabled font colour so disabled state stays readable.
- Next-action preview vs last result are labelled: "Berikutnya: ... (+10)"
  (capped at max HP) vs "Hasil: +20 HP untuk Vektor." The +10/+20 difference is
  the cap, not a bug - the labels make it explicit.

## Settings page

`scenes/ui/v2/pages/VectorFlowSettingsV2.tscn` +
`scripts/ui/v2/vf_settings_v2.gd`. Same services as legacy: reduced-motion
(via VfMenuV2), text scale through `content_scale_factor`, cue audio flag,
music/SFX sliders and mute through `AudioService.director` (rows only when a
director exists). Verified through real input at both sizes:
`SETTINGS reduced motion: false -> true`.

## Interaction verification (real input pipeline)

- Inventori: `INVENTORY use: tonik 1 -> 0, HP 60 -> 80` (QA save damaged first,
  since the use button is correctly disabled at full HP).
- Setelan: reduced-motion toggle changed through focus + Space.
- Both also run at 764x429 (compact), same results.

## Not completed

- Jurnal, Peta, Perlengkapan, Skill & Job, Simpan have no V2 page yet.
- Buy tonic is wired but not exercised.
- WebAssembly was not re-exported for this sprint; browser verification of the
  new pages is pending.

## Regression

UI 271, modern battle 39, world 444, playthrough main PASS
(`regression/regression_v2_completion.txt`).

# V2 menu completion sprint

Dedicated to the existing V2 menu system: no V3, no PartyPage redesign, no new
environment asset work.

## Completed this pass

- Inventori V2 (`scenes/ui/v2/pages/VectorFlowInventoryV2.tscn` +
  `scripts/ui/v2/vf_inventory_v2.gd`): tonik count, purse/map line, verified
  item icon (Batch D registry), auto-target preview with a segmented
  `ResourceGauge`, shop line, party HP rows, Pakai/Beli actions and a result
  note. It calls the same services as the legacy page (`use_preview`,
  `use_tonic`, `buy_preview`, `buy_tonic`) - no rules reimplemented.
- Page routing in `VfMenuV2` is now a page dictionary (`party`, `inventory`);
  pages without a V2 scene show the expedition hub with real content and the
  legacy menu remains the fallback.
- The inventory emits `state_changed` so the V2 header (coin/tonik meta)
  refreshes after an action.
- Regu V2 (already existing) remains complete.

## Verified interaction

The QA save starts at full HP, so "Pakai tonic" is correctly disabled. The
runner damaged one ally first (isolated QA save), focused the Use button and
pressed Enter through `Input.parse_input_event`:
`INVENTORY use: tonik 1 -> 0, HP 60 -> 80, catatan=Tonik dipakai: +20 HP untuk Vektor.`

## Not completed

Only 2 of 8 pages have V2 presentations (Regu, Inventori). Jurnal, Peta,
Perlengkapan, Skill & Job, Setelan and Simpan still use the legacy menu; the
parity checklist documents each one's audited functionality and what remains.
This is reported as incomplete, not as parity.

Known gaps inside the inventory page: no member bar (character selection lives
on Regu), the buy action is wired but was not exercised, and the target
preview caps at max HP while the note reports the raw heal (+10 vs +20).

## Git checkpoint

`2358fe5` "Checkpoint pengembangan Vol.5-Vol.7B dan halaman Inventori V2"
(parent 5499642), local only, not pushed; evidence archives excluded.

## Regression

UI 271, modern battle 39, world 444, playthrough main PASS
(`regression/regression_v2_menu.txt`).

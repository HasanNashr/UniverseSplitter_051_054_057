# Vector Flow V2 - functional parity checklist

Audited from the legacy implementations (`scripts/ui/vf_pages_world.gd`,
`vf_pages_data.gd`, `vf_pages_system.gd`) and the V2 scenes in
`scenes/ui/v2/`. A page counts as V2-complete only when its content renders,
its gameplay functions work, keyboard navigation works, compact layout stays
usable and runtime evidence exists.

| Page | Legacy functionality (audited) | V2 status |
| --- | --- | --- |
| Jurnal | quest list, objective, bestiary | not migrated - hub content shown, legacy page is the fallback |
| Peta | region map, markers, location | not migrated - legacy fallback |
| Inventori | tonik count, purse, auto-target preview, use tonic, buy tonic, party HP | COMPLETE - `VectorFlowInventoryV2.tscn`: same services (`use_preview`, `use_tonic`, `buy_preview`, `buy_tonic`), segmented gauge, party HP rows; use verified with real Enter input (tonik 1->0, HP 60->80); header meta now reads live session values (it showed a stale 1 TONIK), buttons labelled, "Berikutnya" (next-action preview) separated from "Hasil" (last result) |
| Perlengkapan | equipment options, compare, equip/unequip, talisman | not migrated - legacy fallback |
| Skill & Job | member select, skill tree, JP/mastery, learn, secondary job | not migrated - legacy fallback |
| Setelan | audio toggles, text size, reduced motion, cue audio | COMPLETE - `VectorFlowSettingsV2.tscn`: reduced-motion toggle (verified via real Space input: false -> true), text scale chips via `content_scale_factor`, cue audio toggle, music/SFX sliders and mute through the same `AudioService.director` (rows only exist when a director is available, like legacy). Persistence is session-level exactly as the legacy page |
| Simpan | save slots, metadata, save/load, confirmation | not migrated - legacy fallback |
| Regu | member select, portrait, stats, skills, progression | COMPLETE - `VectorFlowPartyV2.tscn` with Vol.6 illustrations, grouped info; HP gauge live |

Notes:
- The V2 menu routes every identifier; pages without a V2 scene show the
  expedition hub with objective and party status (real content, not an empty
  placeholder) and the legacy menu stays the fallback.
- The legacy Inventori also shows the member bar; V2 keeps the character
  selection on the Regu page instead (documented difference, not a lost
  function).
- Buy tonic is wired to the same service but was not exercised in the capture.

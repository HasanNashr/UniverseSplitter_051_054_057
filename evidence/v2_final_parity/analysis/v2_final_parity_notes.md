# V2 functional parity sprint

Checkpoint 2358fe5 preserved (no commit in this pass - none authorized).

## Throughput investigation (brief)

- Delegation tool: `delegate_task` is available in general, but a subagent
  cannot call `clarify` and shares the same working tree; each child would
  need explicit file ownership and the full page context. Previous
  workstreams were not delegated: the dev instructions put the main agent in
  charge of integration and the pages share `vf_menu_v2.gd`,
  `vf_page.gd` and the theme.
- Resource limit: this session is already extremely long and context-heavy;
  large parallel outputs would be hard to review. Sequential work with
  immediate runtime verification was chosen.
- No hard blocker was found - the remaining pages are simply large.

## Pages completed in this pass (native V2, real data)

| Page | Scene | Data |
| --- | --- | --- |
| Jurnal | `VectorFlowJournalV2.tscn` | `rpg.journal` main/side quest, puzzles, bestiary, discovery |
| Peta | `VectorFlowMapV2.tscn` | reuses `VfPagesWorld.RegionMap` + `MapPreview`, region chips, map entries |

Earlier completed: Regu, Inventori, Setelan. Now 5 of 8 pages.

First Peta capture showed the region graph and minimap missing: the reused
controls were added to plain Control slots that do not lay children out, so
they had zero size. Pinned with `set_anchors_and_offsets_preset(PRESET_FULL_RECT)`;
the chips also had no visible style in the V2 theme and got explicit
normal/hover/pressed styleboxes. Recapture shows graph, chips, name, minimap
and detail.

## Routing rule

Perlengkapan, Skill & Job and Simpan have no V2 page yet, so their navigation
entries are now DISABLED (marked with "-" and a tooltip) instead of showing
expedition hub content while a page appears active. The legacy menu remains
the functional fallback for them.

## Inventory fixes (verified)

- Header tonik was stale: `_refresh_meta` read the VfData snapshot; it now
  reads live `RpgSession.inventory` (verified: header "0 TONIK" matches
  "Tonik x0").
- Buttons labelled "Pakai tonik"/"Beli tonik", readable disabled colour.
- "Berikutnya" (next-action preview, capped at max HP) separated from "Hasil"
  (last result) - the +10 vs +20 difference is the cap.
- Use verified with real Enter input: tonik 1 -> 0, HP 60 -> 80.

## Settings (verified)

Reduced-motion toggle changed through focus + Space (`false -> true`), text
scale chips drive `content_scale_factor`, cue audio and music/SFX/mute use the
same AudioService director as legacy. Desktop and compact captures.

## Not completed

- Perlengkapan, Skill & Job, Simpan have no V2 pages (nav disabled, legacy
  fallback functional).
- Buy tonic wired but not exercised.
- Fresh WebAssembly export of these pages was not made in this pass; the V2
  browser interaction (open / switch / close) was verified earlier.

## Regression

See `regression/regression_final_parity.txt`.

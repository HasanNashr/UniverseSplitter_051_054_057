# Vector Flow V2 functional parity

M2.6 introduces contextual portrait, hybrid and information layouts over the same V2 routes. The native readiness runner passed 97/97 desktop and 94/94 compact, including 100%, 125% and 150% horizontal fit. Hardware-accelerated Edge passed 32/32 on a fresh Web QA export, including the compact gear scroll flow at 150%. Vector Flow UI 271/271 and Save Continuity 174/174 also passed. See the [M2.6 checkpoint](AGENT_HANDOFF.md#m26-visual-polish-checkpoint) for capture and report paths.

M2 candidate based on `081b157` plus the Hermes M1 working tree. Legacy and V2 use the same RpgSession services. The production default remains legacy. See [AGENT_HANDOFF.md](AGENT_HANDOFF.md) for test commands and browser evidence.

Re-verified on the integrated local tree (Godot 4.8, 2026-12-12): V2ReadinessRunner 78/78 checks at both 1280×720 and 390×844, and a fresh Web QA export passed the Edge actions/saves/legacy browser lanes with zero runtime errors. A hardware-accelerated Edge pass (verified NVIDIA RTX 2060 SUPER, D3D11) passed 32/32 browser cases with world and V2 idle RAF p50/p95 at 5.6/5.6 ms.

| Page | Legacy behavior and V2 evidence | Remaining verification |
| --- | --- | --- |
| Regu | Member, HP, stats, skills, XP/JP and job information. V2 now has real focusable and touchable member choices and identifies the active secondary job. Native selection and browser keyboard/pointer selection exercised. | No outstanding gap in inspected routes. |
| Inventori | Purse, tonic auto-target and healing, HP rows, merchant purchase via RpgSession. Native and browser confirmed coins debit and tonic/HP updates. Result note uses full width beneath wrapping actions. | The legacy member bar is informational here. V2 provides member selection on Regu and uses the same automatic tonic target. |
| Perlengkapan | Authoritative ATK/DEF preview, HP and SPD display, equip, unequip, cancel, talisman. Native checked preview against the service and exercised the actions. Chromium repeated preview, cancel, equip and talisman. | None for this flow. |
| Skill & Job | Job view, skill tree and mastery, insufficient JP, learn, secondary changes. Native checked no learn at 0 JP, cost 5 from 6 JP, then secondary equip. Chromium checked insufficient JP, learned the skill and equipped a secondary job. V2 labels the current job separately from a viewed tree. | None for this flow. |
| Jurnal | Objective, side quest, puzzle rows, bestiary and discovery. Native and browser inspected. Native save/load exercised non-default discovery and puzzle progress. | All quest routes are covered by existing Main/Full suites. |
| Peta | Route drawing, map chips, selected-region metadata and preview from the shared world controls. Portrait reserves preview height so the details follow it. Chromium selected a different region. | None for this flow. |
| Setelan | Cue audio, music/SFX volume and master mute through existing AudioService. Reduced motion, 125% and 150% tested natively. | Audio audibility needs listening assessment. |
| Simpan | Profile, three slots, metadata, overwrite/clear confirmation, and save/load. Native round-trip exercised full party, items, JP/jobs, journal, stage, position and clue history. Tested keyboard Escape, confirmation, independent slots, and a non-Kampung slot heading. Chromium verified IndexedDB round-trip, second context isolation and title Continue. | See the agent handoff for exact builds and reports. |

Both native windows exercised all eight page selections, scroll bounds and horizontal fit at 100% and 150%. Gear, Jobs, and Save retain their HFlow action rows. Desktop rail and portrait grid are navigable. Real mouse input closed the paused menu and returned to exploration, and the default route opened and closed the legacy menu.

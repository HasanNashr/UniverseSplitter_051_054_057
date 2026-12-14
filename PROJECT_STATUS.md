# Vector Valley - development status, roadmap and requirements

## Current status

- **M9 HD-2D lighting and atmosphere implemented for review (2026-12-14).** Editor F5 previews eight regional lighting profiles, atmospheric depth, grounded projections and shared Battle V2 actor grading. Native field and battle smoke passed, along with three hardware-accelerated Web QA checks. Full landscape review, Web Release verification and visual acceptance remain open. See the [M9 handoff](docs/AGENT_HANDOFF.md#m9-hd-2d-lighting-and-atmosphere-2026-12-14).

- **M8 regional environment upgrade in progress.** Editor F5 previews authored arrival and landmark compositions in all eight regions. The first pass reuses approved props with local control over repeated scenery and retains the original region layouts. Matched native captures, a Kampung portal check and Region Layout 671/671 are complete. Terrain coverage, new battle plates and broader Hermes QA remain open. See the M8 review and artwork request archives. M7 closeout remains with Hermes and performance work stays deferred to M11.

- **M6 provisionally accepted; M7 Character Sprite & Animation started (2026-12-13, not committed).** M6 is functionally complete for continued development. Performance optimization is deferred to M11 by the Development Lead's decision and is **not passing**: PerfRunner world load median 723 ms (budget 500) and world ready median 1139 ms (budget 1000), unchanged budgets and assertions; the pre-M6 checkpoint also fails. M7 now focuses on character presentation and animation with approved artwork.

- **M6 Game Feel, Audio & Living World in progress (2026-12-13, not committed).** Living-world presentation is now visibly rendered: the `RegionEnvironment` node was drawing behind the opaque authored VisualTerrain (`z_index` 0 vs 1); it now sits at `z_index` 9 with glows at effective 4, verified by enabled/disabled pixel diffs and sequential regional frames. Terrain-aware footsteps use editable surface resources (one approved sample, per-surface pitch/volume/cadence). `AudioDirector` gained regional ambience for all eight regions (six new original procedural loops), BGM/ambience crossfades and a deduplicated cue table. Field VFX (movement dust, portal/quest bursts), queued animated toasts, portal/battle-exit fades, and animated puzzle verdict/head-to-tail diagrams are integrated. World suite 506/0; `ExplorationV2Smoke` windowed 1280x720 0 failures (headless keeps 3 pre-existing failures); Web QA build boots, moves with real keys and runs the living-world layer with no console errors. PerfRunner: world load 434.7-965 ms (median 723, one run inside the 500 ms budget), world ready 1033-1386 ms (median 1139, over the 1000 ms budget); the pre-M6 checkpoint measures load 524-671 / ready 948-1127, and interleaved script-graph profiling attributes ~155 ms of compile to the new M6 scripts. Evidence: `Vector_Valley_M6_Game_Feel_Review.zip`.

- **Landscape battle visual reconstruction implemented for V2.** Backgrounds use registered cover framing, with coherent existing Hutan/Gua plates, a Danau join matte, and regional haze. Measured actor spacing and a left-side skill deck preserve battlefield visibility at 150% text. Equipment attachment infrastructure is ready for approved artwork. Focused native smoke passed; regional evidence and pending artwork are listed in the agent handoff. M6 remains postponed.

- **M3.11 Landscape battle composition reconstructed (2026-12-13, not committed).** Vector Valley active development is now landscape-only: 1280x720 is the design resolution, 1920x1080 and 1366x768 are mandatory targets, and portrait support is deferred and removed from release gates (existing portrait code and tests stay). Battle actor placement moved from ad-hoc arena offsets to editor-authored `BattlefieldProfile` resources per background region (`resources/battle/profiles/`): measured ground-plane depth band, compact staggered party cluster on the left, foe anchor on the right, narrow perspective scale range, boss/regular enemy heights and a HUD-safe rect. Feet are hard-clamped to the ground plane of each artwork, so no actor can stand on sky, roofs, water or foreground props. Contact shadows and the active ring now follow the attack lunge and the authored animation offset instead of staying at the idle spot. Pengawas no longer floats over the buildings, the party is a compact 2x2 cluster with a ~50 px depth spread instead of a ~150 px diagonal staircase, and the party/foe gap is reduced. `BattleV2Smoke` passes with 0 failures at 1280x720 and at 390x844/150% (deferred portrait kept intact); runtime captures were reviewed at 1280x720, 1920x1080, 1366x768 and 150% text. Evidence: `Vector_Valley_Landscape_Battle_Review.zip`.
- **M3.10 final battle composition implemented (2026-12-13, not committed).** The battlefield is restored to Vector Valley's original orientation - party left, foe right - while the Octopath-inspired HUD stays: vertical command menu bottom-right, upper-right party status, top-left turn order, contextual foe panel. Canonical art was verified to face correctly in this orientation (heroes 3/4 right, Pengawas left), so no mirror is applied. The Battle V2 interface now mounts at the battle root so the battlefield is truly full-bleed at 1280x720, with independent safe regions for party and foe, soft actor-sized contact shadows, the active-ally ring visible above the background, and the timing panel moved to a bottom-centre band that covers no actors. `BattleV2Smoke` passes with 0 failures at 1280x720 and 390x844/150%. Evidence: `Vector_Valley_M3_10_Battle_Composition_Review.zip`; the equipment artwork handoff is `Vector_Valley_Equipment_Artwork_Request.zip`. The actor composition itself was superseded by M3.11 after the user's gameplay screenshot review.
- **M3.9 Octopath-inspired battle presentation implemented (2026-12-13, not committed).** Battle V2 recomposes the desktop battlefield with the foe on the left and a staggered 2x2 party formation on the right, depth-sorted by ground contact, with continuous actor scaling, stronger contact shadows, the active-ally ring, restrained atmosphere and a fixed four-corner HUD grammar (turn order top-left, foe info left, vertical party status upper-right, narrow vertical command deck bottom-right). The skill picker widens the deck instead of covering the party. Equipment is stat-only and has no canonical attached artwork, so the status panel shows its authoritative name and eight overlay requests are filed in `docs/ASSET_PRODUCTION_REQUESTS.md` section 3.1. `BattleV2Smoke` passes with 0 failures at 1280x720 and 390x844/150%; Combat 154/0 and Modern Battle 39/0. Evidence: `Vector_Valley_M3_9_Battle_Presentation_Review.zip`. Nothing is committed or pushed.
- **M4 Unified V2 Integration and M5 Exploration HUD & Minimap implemented and smoke-tested.** Normal editor F5 opens Menu, Battle, and Exploration V2. The new HUD, minimap, prompts, dialogue/shop guidance, vector puzzle presentation, touch controls, region reveal, and pixel-snapped camera are connected to the existing world. Native smoke passed with zero failures at 1280×720 and 390×844 with 150% text. Exported defaults remain legacy. Hermes owns regression, WebAssembly, and release verification. See [AGENT_HANDOFF.md](docs/AGENT_HANDOFF.md#m4m5-exploration-checkpoint-2026-12-13) for commands and captures. M6 has not started.
- **M4/M5 verified by Hermes (2026-12-13).** Extended `ExplorationV2Smoke` now also solves all three puzzles through the real puzzle UI, activates the forest current by reading its sign, and reaches the merchant Inventory page: 0 failures at 1280×720, 390×844 with 150% text and headless. New Web QA `explore` lane: 8/8 checks in Edge 159 (HUD/minimap, real keyboard movement, region transition, NPC dialogue, puzzle modal, menu ownership, compact resize, Battle V2 mount). PerfRunner 162/0 (world load 420 ms). Headless exit holds only AudioService playback state. Evidence: `Vector_Valley_M5_Exploration_Review.zip`. Remaining: manual F5 portal/quest/touch/text-scale/reduced-motion passes and a browser shop purchase.
- **M4/M5 final refinement (2026-12-13).** Touch d-pad arrows and the region-banner ornament are drawn primitives (the Web fonts lacked ▲◀▼▶◆); the compact region reveal is a small name pill; the minimap has a higher-contrast palette, marker halos and whole-pixel terrain scaling (fixing a marker-outside-panel bug at 160×160-tile maps); vector-diagram labels no longer collide with arrows or each other; puzzle feedback scrolls into view. `ExplorationV2Smoke` additionally verifies the shop purchase through the Inventory button, reduced-motion region reveal and the compact touch d-pad via a real pointer press, with 0 failures at both sizes and headless. The Web QA explore lane passes 8/8 in Edge 159. A proposed Git manifest is in the agent handoff; nothing is staged or committed. M6 remains postponed.
- **M3 accepted for development.** Hermes completed the M3.7 compact reconstruction and M3.8 cinematic battle presentation. The exploration milestone builds on those changes.

- **M2.6 visual polish approved.** All eight Vector Flow V2 pages have contextual compositions and updated controls. Native QA passed 97/97 desktop and 94/94 compact. Fresh Web QA passed 32/32 in hardware-accelerated Edge with zero runtime errors. The capture archive is `Vector_Valley_M2_6_Visual_Polish.zip`. M2.7 technical closeout is assigned to Hermes.
- **M2 integrated locally (2026-12-12).** `Vector_Valley_M2.patch` is applied in the working tree on top of `081b157`; nothing is committed or pushed.
- Native world-integrated V2 QA on the integrated tree: 78 checks at 1280×720 and 78 at 390×844, zero failures, exit 0 for both.
- Performance gate now PASSES locally: PerfRunner 149 passed / 0 failed (world load 362-370 ms vs the 500 ms budget, ready 655-678 ms vs 1 s, battle 172-186 ms). Before the fixes: 148/1 with world load 699-880 ms.
- Exit diagnostics fixed: `region_layout.gd` never freed its duplicated template nodes. 1537 → 4 ObjectDB instances, 600 → 0 CanvasItem RIDs, 46 → 2 resources in use; the remainder is AudioService playback state at exit.
- Fresh Web QA export from the integrated tree passed the Edge browser actions (12), saves (5) and legacy (1) lanes with no runtime errors; a hardware-accelerated Edge pass (verified RTX 2060 SUPER, D3D11) passed 32/32 cases with world and V2 idle RAF p50/p95 at 5.6/5.6 ms.
- M2 verdict: READY WITH NON-BLOCKING ISSUES. Functional, native, compact, WebAssembly, save, legacy-fallback, performance, lifecycle and hardware-browser gates pass. Remaining: human listening check of menu audio (cannot be verified by an agent) and the explicit activation authorization. V2 stays opt-in (`vector_flow/use_v2` default false; the setting is not declared in project.godot, so activation requires adding it or setting it at runtime).
- See [agent handoff](docs/AGENT_HANDOFF.md) for evidence, commands and remaining gates.

- Engine: M2 tested on Godot 4.8 stable with the Compatibility renderer. The M1 checkpoint used 4.7.2.
- Core game complete and green: 8 regions, story, combat engine, math
  puzzles, RPG progression, save/load, continuous playthrough to the ending
  (main and full plans PASS).
- M2 regression on the integrated tree: UI 271, combat 154, Modern Battle 39, Mathematics 199, World 444, Region layout 671, Region terrain 335922, RPG UI 67, Save Continuity 174 and both playthroughs passed; PerfRunner 149/0.
- Vector Flow V2 presentation: all 8 pages implemented (Regu, Inventori,
  Perlengkapan, Skill & Job, Setelan, Jurnal, Peta, Simpan). V2 is behind the
  `vector_flow/use_v2` ProjectSetting (default false); the legacy menu is the
  production fallback until the browser re-verification pass is done.
- Web QA was rebuilt from the integrated tree and re-run in Edge (actions, saves and legacy lanes). See the agent handoff for the browser reports.

## Completed milestones (recent)

- Asset pipeline Vol.1-Vol.2, terrain quality pass, editor-first refactor.
- Vol.3 combat pack: props revision, enemy/boss SpriteFrames, 9 VFX strips
  (4 mapped to real SkillKinds), regional terrain benchmarks.
- Vol.4A party battle animations: per-character SpriteFrames, 6 of 7
  animations accepted per character (rejected: Vektor attack, Lina attack,
  Bram defeat, Sari cast).
- Vol.5 battle backgrounds: 3-layer architecture with per-region presets for
  Kampung, Hutan, Danau, Gua.
- Vol.6/6BC Vector Flow artwork and shared shell rebuild; V2 prototype.
- Vol.7A forest props (14 accepted) composed into Hutan Titik; Vol.7B forest
  path atlas integrated into Hutan's VisualTerrain; Hutan visual terrain
  migration.

## Roadmap (next meaningful steps)

The prioritized backlog M1-M7 lives in `docs/DEVELOPMENT_HANDOFF.md`:
M1 completed the eight V2 menu pages. M2 covered functional parity and production readiness. M3 added Battle Interface V2. M4 unifies the V2 interfaces, and M5 covers Exploration HUD & Minimap. M6 is now in progress (game feel, audio and living world), and M7 (audio and final polish) overlaps its audio track. Regional environment completion, character animation revisions, and audio polish remain in the backlog.

## Remaining technical requirements

- V2: close the remaining readiness gates in the agent handoff, then review with the Development Lead before changing the default or starting Battle Interface V2.
- Reproducible WebAssembly battle harness through ordinary progression.
- HUD/minimap readability improvements.
- Regional terrain integration for regions other than Hutan/Kampung.

## Remaining artwork requirements (external team)

- Equipment overlay sheets for the four party members (Lencana Daya badge and
  Jubah Pelindung cloak) synced to the existing battle animations - see
  `docs/ASSET_PRODUCTION_REQUESTS.md` section 3.1.
- Party walk/run field animations; revised Vektor attack, Lina attack,
  Bram defeat, Sari cast.
- Enemy/boss battle art matching identities (Crystal Slime has no enemy).
- Battle backgrounds for regions 4-7 (Reruntuhan, Menara, Pasar, Pelabuhan).
- Complete forest/dungeon/interior terrain libraries and forest path edge
  variants; wildflower and mushroom 1x revisions.
- Vector Flow menu illustrations beyond the four accepted (optional alt
  Vektor was rejected).

## Git checkpoint

- Latest local checkpoint: `081b157` "Handoff V2 dan checkpoint pekerjaan
  setelah 2358fe5" (branch `godot-engine`). Not pushed.
- Uncommitted working-tree changes exist (V2 Perlengkapan/Skill & Job/Simpan
  pages, VfChoice theme variation, capture harness, docs) - see `git status`.

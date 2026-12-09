# Testing and acceptance criteria

Treat legacy engine as oracle. Current baseline reported by Hermes: JS 162, Rust 199, server 2; rerun at Phase 0. Audit inspected live title, QA field and hub/pages; prior playtest and QA report cover battle, slots/gate, secret. Compiled engine probe uses fresh in-memory no DB; exported values in `evidence/wasm-probe.json`. New Godot tests do not exist yet. Mark status `not_run`, `pass`, `fail`, `blocked` with evidence, no pretending automated test proves visual/performance/device.

## Architecture of tests

- Implement pure GDScript unit suite as `tests/run.gd` via headless `SceneTree` and `quit(1)` on failure, or adopt one compatible lightweight test addon only if benefit measurable. Test rules independent of tree and rendering. Use generated JSON fixture from legacy test/function outputs; no production account data. Include `schema_version`, old build hash, seed, dt/tick/input commands, initial/expected states and state equality rules. Direct WASM fixture via Node `initSync({module: readFileSync(...)})`, `new GameEngine(32,112)`, `set_map`, `restore_stage_state` on fresh isolates; exact legacy tests/codec take precedence over guessed formulas. Save raw API fixtures synthetic/approved disposable. Golden replay capture every decisive state (order, AP/BP, selected actor/target, HP, status, rewards and flags). Ignore presentation-only timing if no mechanics impacted; compare float positions with tolerance derived from legacy steps; integer outcomes exact.
- Integration tests instantiate `.tscn` with script harness, verify focus, signals, scene lifecycle, resource validity, where nodes are GUI and math, no orphan nodes. Validate `Resource` definitions unique IDs, graph connections, portal coordinates, asset atlas rect/tracks, scene paths, shader compile logs. Run engine headless/import on all changed scenes. `--headless` uses dummy display/audio; cannot verify render/audio/browser. Run visible native for debug and actual Web export for acceptance.
- Playwright web harness one browser context per route/fixture, explicit viewport, no arbitrary sleeps (wait for app readiness/expected state). Canvas has no DOM locators for native Control nodes; use `data-testid` on HTML loading shell only, keyboard/pointer coordinates from UI screenshot/device scale, test-only read-only bridge or state signal through QA-only JS bridge under debug preset; production exclude commands/fixtures. Native capture via Viewport texture readback only when rendered, web `page.screenshot` after settled state. Capture console, network, trace/video if supported, use `keyboard.down/up`, touch emulation, browser context fresh. Test actual Chrome Android/iOS Safari and physical controller when available; mark blocked if unavailable. Automated synthetic gamepad/headless is not physical validation.

## Functional test register

| ID | Skenario | Pass condition |
|---|---|---|
| A01 | Main title, 3 slots, explicit slot 2/3, empty vs saved | correct auth request & active slot, empty no false warning, occupied confirm twice only per actual policy, Batal no write |
| A02 | NewGame confirmed on occupied, save, auth fail or expired | fresh spawn (32,112) only for new, cancel preserve old, success only after ack, 401 actionable |
| W01 | World graph, all 8 region IDs and NPC/portal coords | map IDs same, portal relation and lock, no collision mismatch, logical save positions restored |
| W02 | Walk/sprint+camera, ice, obstacle/edge, held input, resize | same legacy movement/stamina and ice rules, no stuck/scale distortion, clear ice feedback |
| W03 | Start natural route Kakek, dialog/cutscene, Hutan | objective marker correct, skip/finish same quest, portal passage, NPC name and prompt readable, no page scroll |
| W04 | Hutan branch board/marker/pond/Penjaga Arus | clue reveals marker only after board, two selections max, wrong retry free, 20 coins once, reload persists, continue Kunci |
| W05 | Lake/pressure crate and old stuck save | no push into dead corner except intended plate, recovery or reset matches legacy, no gate softlock |
| C01 | Encounter natural or seeded fixture; turn scheduler, action selection | legacy turn state exact, correct skill/AP cost/target, guard and enemy phase; cancel returns focus |
| C02 | Click, Enter, Spasi confirm, hold 2.5s through transition | exactly one mutation/command per intended press, no duplicate from button/keyboard/pad; repeat safe |
| C03 | Boost/AP/BP/Break/weakness/status/timing assist | match golden legacy (damage, resource cap, timing windows and effects), unavailable actions do not consume |
| C04 | Win/defeat/retry | legacy recovery and rewards once, victory panel closes before field movement, feedback toast passive, JP once |
| M01 | Exact integer gate sum: (2,-1)+(3,2)+(-1,4)=(4,5) | both wrong, X-only, Y-only, blank, non-integer, overflow; valid only near, feedback axis/readable, answer not disclosed; vg once |
| M02 | Hutan (2,0)+(0,1)=(2,1), distractor (1,1) | correct path preview, wrong combination, max 2; fc=2 and coins persist |
| M03 | Dot in harbor (3,-1)·(2,4)=2 | signed math exact, invalid/near gating, correct stage, reward/claim exactly once after original quest conditions |
| M04 | Other mathematical mechanics | enumerate Rust formulas and edge cases (projection/zero vector etc only if source confirms); match old tests; teach concept without removing it |
| R01 | Initial party stats, status/job gear | 90/70/120/75 HP; ATK/DEF/SPD, skills and effective stats match probe. Preview subtract old + add new, cancel no write |
| R02 | Tonic merchant, full HP, 0 stock, 9 cap, cost5, heals20 | tie-break verified from legacy, stock/coins correct, no consumption when not needed, no battle use if legacy disallows |
| R03 | Secondary job and JP tree | cannot same base, resource validation, costs/prereqs match old, repeated learning no double spent, encode learned bitmask |
| R04 | Talisman, journal, bestiary, quest and map discovery | correct data/profile scope, unlocked only, old local data import conditional, restore separate context correct |
| S01 | Save from old disposable v1, import decode and reload, old slot unchanged | preserved legacy raw + map/pos/flags/coin/tonic/chest/learned local snapshot when available, no loss under corrupt/unknown schema |
| S02 | Godot save v2 local/server; two slot contexts; clean browser | correct slot, acknowledged revision, distinct profile, clean context state from server only as promised; local fallback if storage absent |
| U01 | Open menu from field at 1280×720, 844×390, 390×844 | all 8 nav reachable, header/body/footer, content not clipped, no DOM page scroll or old duplicated controls |
| U02 | Inventory/Eq/Job, character switch, selected item, cancel/confirm | UI state uses real data, no player resource fake, portrait doesn't take excessive space, focus restoration, no double mutation |
| U03 | 20 rapid open/close/page switches; reduced motion; zoom/text scale | motion feedback ≤50ms goal, open ≤220/submenu ≤160/close ≤180, no stuck input; text readable at 200% or accessible equivalent |
| U04 | Controller physical if available, synthetic pad, touchscreen; disconnected/held, browser blur | one owner; remap/keyboard works; no movement when menu open; tap areas usable; report physical status |
| D01 | Dialogue/cinematic full and skip with keys/touch | speaker/text/continue visible, same flags, fields returned, skip during each phase, no repeated finish event |
| AU01 | Master/music/SFX, mute, first gesture, browser pause/resume | no autoplay error, cue per action, sliders persist, no overlapping field/battle music |
| P01 | Web export cold/warm, offline/slow network/storage failure | correct loader/error/legacy fallback, no mismatched artifacts, local persistence correctly indicated |
| P02 | 30–60s traversal and one battle on desktop/mobile baseline and Godot A/B | measured artifacts, render >=60/30 FPS target, p95 budget and memory, visual depth; record device/software and tier |
| P03 | 20 menu cycles / 5 scene transitions, resize and tab background | no monotonic resource growth beyond cache bound, no duplicate listeners/state, frame pacing and responsiveness |

## Quality gates and evidence

Minimum screenshots named `{build}-{scene}-{viewport}-{phase}.png`, actual content validated with vision (previous vgate-grid names were combat). Hub, inventory, gear, skills, journal/grid, save, field before/after, battle commands/skill/target/victory. Include controller and mobile proof with device name, recording motion when possible. Save fixture evidence hashes, logs and time/metrics; no credentials or production DB screenshots. Golden diff failing stops parity; visually failing (even DOM green) triggers implementation fix then screenshots. Full deployment requires feature parity, no P1 softlock/save/input/data-loss, no missing learning mechanic, documented web/physical constraints and approved rollback. For POC only gate phase 2/3, no need implement remaining features yet.

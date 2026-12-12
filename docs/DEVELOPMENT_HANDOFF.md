# Vector Valley - development handoff (fresh session)

Concise, verified handoff so a new agent can resume without the old
conversation. Written at checkpoint `5499642`+ (see "Git checkpoint").

## 1. Project architecture

Educational JRPG, Godot 4.7.2, GDScript, Compatibility renderer, WebAssembly
export. Gameplay logic is a faithful port of a legacy web build whose contract
lives in `data/legacy/v1/` (`maps.json`, `entities.json`, `party.json`,
`items_skills.tres`, movement traces). Those files are authoritative and must
not be changed for presentation work.

Layers:

- `core/combat/battle_state.gd` - pure battle engine (AP, Break, Boost,
  damage, turn order). `core/tuning/game_tuning.gd` - tuning values.
- `scripts/world/` - world controller/state/view, region layout, player
  movement. `scripts/battle/` - battle UI and arena. `scripts/ui/` - Vector
  Flow menu (legacy) and `scripts/ui/v2/` - V2 presentation.
- `scenes/world/regions/*.tscn` - region scenes: `Terrain`/`Water` are the
  authoritative collision layers; `VisualTerrain`/`Decor` are presentation.
- `scenes/ui/` legacy menu, `scenes/ui/v2/` V2 menu, `scenes/battle/` battle.
- `resources/characters/` SpriteFrames; `assets/source/` untouched artwork
  packs; `docs/` manifests and checklists; `tests/` suites and capture
  runners; `tools/` bake/build tools.

## 2. Git checkpoint

- Branch `godot-engine`; latest local checkpoint before this handoff was
  `2358fe5` "Checkpoint pengembangan Vol.5-Vol.7B dan halaman Inventori V2".
- This handoff adds a new checkpoint (see the session report for its hash);
  nothing is pushed.
- `project.godot` has an uncommitted machine-generated diff (features 4.7 ->
  4.8 and a reformatted InputMap) that was NOT created by the agent; it is
  left untouched and uncommitted.

## 3. Completed development milestones

- Phases 1-15 core game: 8 regions, story, combat, math puzzles, RPG systems,
  save/load, cinematic/audio, web performance, continuous playthrough.
- Asset pipeline Vol.1-2 + editor-first refactor of world/menu/entities.
- Vol.3 combat assets (props, enemy/boss SpriteFrames, VFX), Vol.4A party
  battle animations, Vol.5 battle backgrounds, Vol.6/6BC Vector Flow artwork
  and shell rebuild, Vol.7A forest props, Vol.7B forest path atlas.
- Hutan Titik visual terrain migration (Vol.3 atlases, collision untouched).

## 4. Vector Flow V2 architecture

- `scenes/ui/v2/VectorFlowMenuV2.tscn` - full-viewport composition
  (navigation x40-270, content x300-750, artwork x720-1280 at 1280x720),
  `VectorFlowNavigationV2.tscn`, `VectorFlowTransitionsV2.tscn`,
  `VectorFlowPartyV2.tscn`, `pages/VectorFlow{Inventory,Settings,Journal,Map}V2.tscn`.
- `scripts/ui/v2/vf_menu_v2.gd` - routing (`_pages` dict), meta, layout,
  artwork wipe, `goto_page()`, open/close; `vf_navigation_v2.gd` - rail with a
  per-frame wedge; `vf_party_v2.gd`, `vf_inventory_v2.gd`, `vf_settings_v2.gd`,
  `vf_journal_v2.gd`, `vf_map_v2.gd`.
- `resources/ui/vector_flow_v2_theme.tres` - reusable theme.
- V2 is a presentation layer over the same services; the legacy menu stays the
  production fallback (`vector_flow/use_v2` ProjectSetting, default false,
  wired in `scripts/boot/field.gd` and `scripts/world/world_proof.gd`).

## 5. Important scene and script paths

| Purpose | Path |
| --- | --- |
| Battle engine | `core/combat/battle_state.gd` |
| Battle UI | `scenes/battle/BattleScene.tscn`, `scripts/battle/battle_scene.gd` |
| Battle actor | `scenes/battle/ActorSlot.tscn`, `scripts/battle/actor_slot.gd` |
| Battle background | `scenes/battle/BattleBackground.tscn`, `scripts/battle/battle_background.gd` |
| Region layout | `scripts/world/region_layout.gd` |
| World view | `scripts/world/world_view.gd` |
| Legacy menu | `scenes/ui/VectorFlowMenu.tscn`, `scripts/ui/vf_menu.gd` |
| Legacy pages | `scripts/ui/vf_pages_world.gd`, `vf_pages_data.gd`, `vf_pages_system.gd` |
| V2 menu | `scenes/ui/v2/VectorFlowMenuV2.tscn`, `scripts/ui/v2/vf_menu_v2.gd` |
| Parity checklist | `docs/V2_PARITY_CHECKLIST.md` |
| Asset docs | `docs/ASSET_MANIFEST.md`, `docs/ASSET_PRODUCTION_REQUESTS.md` |

## 6. Implemented V2 menu pages

Regu, Inventori, Setelan, Jurnal, Peta.

## 7. Remaining V2 menu pages

Perlengkapan, Skill & Job, Simpan (currently disabled in the V2 navigation;
the legacy menu is their functional fallback).

## 8. Legacy gameplay services to reuse

- `VfData.shared()` - menu snapshot (allies, hp, equipment, coins, tonics,
  `map_info`, `main_quest_text`, `portrait_path`, `menu_illustration`).
- `RpgSession.shared()` - `party` (hp, max_hp, effective_stats, primary_job,
  secondary, equipped, talisman, skill_list, jobs.to_dict()), `catalog`
  (job_name, skill_by_id, equipment_entry, talisman_entry, map_name,
  mastery_threshold, jp_per_level), `inventory` (use_preview, use_tonic,
  buy_preview, buy_tonic, coins, tonics), `journal` (main_quest, side_quest,
  puzzles, bestiary_entries, map_entries, discovered_maps), `stage`.
- AudioService.director for music/SFX volume; `VfMotion` for reduced motion.

## 9. Known bugs and limitations

- V2: only 5/8 pages; no browser re-verification of the newest pages; buy
  tonic wired but untested; text scale and cue audio are session-level (same
  as legacy, no persistent config).
- 1920x1080 V2 layout has unused vertical space; the editor preview clips the
  third skill row.
- Hutan Titik rectangular clearings remain (map topology); the forest path
  edge family has no variants for water adjacency.
- Rejected Vol.4A states keep static fallbacks (Vektor attack, Lina attack,
  Bram defeat, Sari cast).
- Battle interface is still the legacy dashboard layout.
- `project.godot` carries an unexplained editor-written diff (see section 2).

## 10. WebAssembly status

- Web QA export works; V2 menu open/switch/close was verified in Chromium
  earlier (logs in `evidence/continuation/web/`).
- The newest V2 pages were not re-exported/tested in the browser yet.
- Native viewport strategy: project keeps a 1280x720 logical viewport
  (canvas_items + expand); compact-layout tests disable content scaling.

## 11. Testing commands

Always set `VV_QA_SAVE_ROOT` to a disposable native Windows path first
(e.g. `E:/Hermes/cache/scratch/vv_qa_saves`).

```
godot --headless --path . -s res://tests/world/run_tests.gd            # 444
godot --headless --path . -s res://tests/world/run_region_layout_tests.gd  # 671
godot --headless --path . -s res://tests/world/run_region_terrain_tests.gd # 335922
godot --headless --path . res://tests/combat/CombatTestRunner.tscn        # 154
godot --headless --path . res://tests/ui/TestRunner.tscn                  # 271
godot --headless --path . res://tests/ui/ModernBattleRunner.tscn          # 39
godot --headless --path . -s res://tests/math/run_tests.gd                # 199
godot --headless --path . -s res://tests/assets/run_pack_asset_tests.gd   # 475
godot --headless --path . res://tests/world/PlaythroughRunner.tscn -- --plan=main
# V2 visual capture:
godot --path . res://tests/benchmark/V2Capture.tscn -- --shot-dir=<dir> --page=party
```

## 12. Artwork inventory and pending requests

Accepted: Vol.1-2 pack art, Vol.3 enemies/VFX/props revision, Vol.4A party
battle animations (partial), Vol.5 battle backgrounds (4 regions), Vol.6 menu
illustrations (4), Vol.7A forest props (14), Vol.7B path atlas.

Pending from the art team (see `docs/ASSET_PRODUCTION_REQUESTS.md`):
party walk/run, revised Vektor attack / Lina attack / Bram defeat / Sari cast,
enemy/boss battle art matching identities, battle backgrounds for regions 4-7,
complete forest/dungeon/interior terrain libraries, wildflower/mushroom 1x
revisions, forest path water-adjacent variants.

## 13. Editor-first requirements

Static content in `.tscn`/`.tres`, behaviour in GDScript, tuning in
`@export`/Resources. Native Control/TextureRect/TileMapLayer/SpriteFrames/
AnimationPlayer nodes. Runtime must read saved editor scenes and never
overwrite them. Tools that regenerate content need `--force`.

## 14. Exact next implementation tasks

1. Perlengkapan V2: member select, equipment slots, equipped items, available
   equipment with attribute compare, equip/unequip, talisman (reuse
   `rpg.party.equipped`, `rpg.catalog.equipment_entry`, the legacy GearPage
   handlers).
2. Skill & Job V2: member select, skill tree rows with JP state, learn
   action, secondary job (reuse `rpg.party.jobs`, `skill_state`,
   `secondary_options`).
3. Simpan V2: 3 slots, metadata, save/load/clear, confirmation.
4. Re-test all pages in the browser after a fresh Web QA export; then decide
   on enabling V2 by default.
5. Battle Interface V2 (contextual commands, compact resources, turn order,
   targeting, Break/Boost readability).

## 15. Prioritized backlog

- **M1**: Complete Equipment, Skill & Job, and Save V2 pages.
- **M2**: Complete V2 interaction testing, WebAssembly verification, and
  production activation.
- **M3**: Battle Interface V2.
- **M4**: Exploration HUD and game feel.
- **M5**: Regional environment completion.
- **M6**: Character animation completion.
- **M7**: Audio and final polishing.

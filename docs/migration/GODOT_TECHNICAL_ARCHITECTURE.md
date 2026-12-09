# Godot technical architecture Vector Valley

Proposal target, belum implementasi. Baseline Godot 4.7.2 Standard, GDScript typed, Compatibility, single-thread web. Gunakan editor/CLI release dan templates yang sama; native desktop untuk debug, Web untuk seluruh gate. Dunia baseline layered 2D, optional 3D slice sebagai scene presentation terpisah. `TileMapLayer` menggantikan TileMap lama pada Godot modern. [Godot TileMapLayer](https://docs.godotengine.org/en/4.7/classes/class_tilemaplayer.html).

![Target hierarchy dan arus data](visuals/architecture-diagram.png)

## Project tree

```text
vector-valley-godot/                  # project terpisah; jangan overwrite web lama
  project.godot  export_presets.cfg  .gitignore
  autoload/       app.gd input_router.gd audio_service.gd save_service.gd settings.gd
  core/           game_session.gd world_state.gd party_state.gd rng.gd result.gd
  data/           definitions/ maps/ actors/ skills/ quests/ items/ puzzles/ cinematics/
  domain/         combat/ vector_math/ quests/ progression/ inventory/ world/
  scenes/         boot/ title/ world/ battle/ ui/ cinematics/ shared/
  scripts/        presenters/ components/ adapters/ importers/
  assets/         pixel/ atlases/ art/ icons/ fonts/ audio/ models/ shaders/
  source_art/     aseprite/ blender/ comfyui/         # di luar runtime pack atau filter export
  tests/          unit/ integration/ golden/ fixtures/ web/
  tools/          export/ asset_validate/ parity/ qa/
  docs/           migration-log.md decisions.md license-manifest.md
  build/          web/                                 # output ignored
```

Keep script small by responsibilities, no single global `Game` with entire mechanics. Autoload limited to App (scene/session lifecycle), Settings (profile-local prefs), InputRouter (input context), Audio (bus and music), SaveService (IO/transport). Immutable definitions loaded as `.tres` Resources with stable string IDs. Mutable session uses `RefCounted` models or plain typed Dictionaries with schema and explicit serialization; avoid writing shared Resources. `GameSession` owns `WorldState`, `PartyState`, `QuestState`, `InventoryState`, current `BattleState` only while in battle. WorldManager/BattleManager/QuestController are session-owned nodes/services, not permanent singleton dependencies. UI manager is scene-local, subscribes to state and actions. Signals typed, no polling UI each frame. Keep deterministic rules independent of Node, clock animation or IO.

## Scene hierarchy

```text
Main (Node)                          process_mode ALWAYS only for coordination
  TitleOrGame (Node)                 swap by App at controlled transitions
    Loading/Title (Control)          slot flow, user consent and credentials via backend
    GameRoot (Node)
      Simulation (Node, pausable)
        WorldHost (Node2D)            one active Region scene
          Terrain (TileMapLayer)
          PropsYSort (Node2D y_sort_enabled)
          Collision (TileMapLayer/StaticBody2D)
          Actors (Node2D; Player/NPC/Enemy)
          PortalSensors (Area2D)
          Foreground (TileMapLayer/Node2D)
          CameraRig (Camera2D)
        BattleHost (Node or empty)    instantiates one encounter; field held frozen
        WorldDirector, QuestController, EncounterDirector
      CanvasLayer: HUD (Control)     anchors, independent resolution
      CanvasLayer: Dialogue (Control) and Cinematic overlay
      CanvasLayer: MenuFlow (Control) process WHEN_PAUSED; focus/modal ownership
      CanvasLayer: Transition (Control + AnimationPlayer)
      CanvasLayer: Toasts (Control)  passive, no pointer interception
```

Alternative rendering PoC: `WorldHost3D (Node3D)` + Camera3D orthogonal/fixed tilt + Sprite3D billboard plane + StaticBody3D/3D visual-only props; keep gameplay tile coordinates via projection adapter from `Vector2i` into x/z. Use one main view and UI CanvasLayer, no competing camera. For 3D branch use `CharacterBody3D` only if mapping/physics parity proven, or keep domain collision as grid and present position in 3D. Desktop 3D fallback does not justify Web-only incompatibility.

## Data ownership and events

| Model | State | Readers/commands |
|---|---|---|
| WorldState | `region_id`, logical position, gate/chest/enemy/crate/visited flags, world time, clue state, encounter seed | WorldController validates move/interact, then emits `region_changed`, `objective_changed`, `actor_moved` only on change. |
| PartyState | member id, HP, job id, equipment id, talisman, JP, learned skills, downed | CombatRules/Progression authorize mutation. `party_changed` snapshot; UI preview never mutates. |
| InventoryState | coins, tonic count, quest reward markers | buy/use/reward transaction id; item and currency once. |
| QuestState | stable quest IDs, stage/flags, sidequest/puzzle states | QuestController command validates prereq (near puzzle etc), emits quest_changed, objective descriptor. |
| BattleState | phase, actor/order, HP, AP/BP, Boost, break/weakness, selected skill/target/status, timing resolution | CombatController validates command by phase; domain advances exactly once; signals for animation and feedback. |
| Runtime settings | volume master/music/SFX, text speed, reduced motion, visual tier, control mapping | Settings service, native `user://` cache with persistence check, defaults versioned. |

Gameplay rules are pure typed GDScript with deterministic test RNG. Use event/mutation result pattern `try_use_tonic() -> Result` with reason, diff and optional toast; `confirm_target(action_id, target_id, expected_phase)` exactly one; `try_solve_puzzle(puzzle_id, answer, position)` validates adjacency, integer domain and previous success. Presenters subscribe to state_changed, maintain local preview selection only. `TransitionDirector` has token/cancellation and exclusive scene ownership; batch resource preloads, disable field advance while modal/battle/cutscene. Resume no accumulated dt/jump.

## Input ownership

Actions via InputMap `move_up/down/left/right`, `sprint`, `interact`, `attack_or_dodge`, `guard_or_parry`, `menu`, `ui_accept`, `ui_cancel`, `cycle_member`, `boost_more/less`. Context stack `TITLE > FIELD > DIALOGUE > MENU (PAGE/CONFIRM) > BATTLE > CINEMATIC` where exactly one owns overlapping actions. Godot `_unhandled_input` handles field after GUI consumption; Control `gui_input` keeps native buttons and numeric form unambiguous. On context change clear held state, require release for new confirm and cancel. Signals to focus default, back and resume. Gamepad deadzone/remap, touch on-screen actions, virtual keyboard. User UI remapping does not accidentally set A/D boost while focused number/text. Browser blur/visibility clears state.

## World and content

Actual IDs from WASM: 0 Kampung Vektor ↔ 1 Hutan Titik ↔ 2 Danau Titik ↔ 3 Gua Proyeksi ↔ 4 Reruntuhan Resonansi ↔ 5 Menara Prisma; Danau ↔ 6 Pasar Titik ↔ 7 Pelabuhan Titik. Maintain IDs/save DTO mapping. `RegionDef` typed includes size/tileset references, scene, spawn anchor coordinates, portal destinations/required flags, NPC ids, encounter table, quest markers, puzzle/chest definitions, backdrop/music id. `MapImporter` generates repeatable `.tscn/.tres` from legacy Rust map data and checked metadata, not raw minimap alone (minimap tile ID is display, not collision). Legacy logical tile 16 confirmed by spawn (32,112)→(2,7); verify coordinate units and origin of each actor before migration. Preserve exact top-left/pivot conversion and fractional pos f32. Load one region; release prior after transition unless measured benefit caching one neighbor. ResourceLoader background threading optional only after web validation; for baseline single-thread use async-friendly staged loads or preloading small next scene across frames. Region state persists offscene, no global 8-map Node tree. Introduce NPC schedules, fast travel, weather only after parity with data-driven definitions and no soft-lock. Fast travel uses discovered/valid portals, not hidden/locked areas; new rule if approved. Exploration path must be meaningful: Kampung Kakek → Hutan board & optional lake currents → Kunci → story traversal, local reward and landmark guidance.

## Combat, math and progression

Domain modules `battle_rules.gd`, `turn_scheduler.gd`, `action_validator.gd`, `damage_rules.gd`, `status_rules.gd`, `reward_rules.gd`, `timing_rules.gd`, `enemy_decision.gd` port legacy Rust against golden tests. Explicit phases `choose_command`, `choose_skill`, `choose_target`, `confirm`, `timing`, `resolve`, `enemy`, `victory`, `defeat`, `return`. These are target names; capture exact old transitions first. AnimationPlayer/Tween only present resolved rules; stable hit event timed relative to phase. Simulation clock fixed dt/monotonic within active phase, no catch-up on browser tab resume. Preserve Break/Boost semantics and AP/BP caps/damage from Rust; never infer formula from mockup. Rewards once per encounter id, defeat recovery and victory return order from source. Golden compare state snapshots, input/replay trace, not pixel equality. Educational systems as separate `vector_math.gd`, `puzzle_def.gd`, puzzle-specific controller with Vector2i exact arithmetic for integer sum/dot; Vector2/3 for render/project, no float equality for integer puzzle. Input bounds from legacy i32, parse `is_valid_int` and guard product overflow where applicable. UI axis feedback without answer leak. Master prompt has exact puzzle fixtures.

## Save contract and migration

Legacy web: active account and Slot 1–3, server `POST /api/login` username/password/slot returning `user_id`, `slot`, `slot_has_save`, pos_x,pos_y,map_id,spotted_count,stage_state. Save POST same-origin `{slot,pos_x,pos_y,spotted_count,map_id:String(map),stage_state}`. Source frontend confirms backend response status handling incl 401. Legacy string fresh `v1|f=0|e=000000000000000000000000|t=000000000|c=//5,8/////|coins=10|tonics=1|chart=0|report=0|sq=0|vg=0|fc=0`. Do not guess semantics of bitfields. Job progress separate `{v:2,jp:4x4,learned:4x4}`; `localStorage` keys per profile, profile = user_id or `user_id.slotN`. Equipment/talisman/story/journal/bestiary local. Read all source storage keys and merge precedence, export a copy of disposable legacy profile data only with consent. New schema proposal `version:2`, `profile_ref` nonsecret stable, `slot`, `revision`, `world`, `quest`, `party`, `inventory`, `journal`, `settings_ref` plus `legacy_raw` preserved in adapter as needed. Never serialize password/session token. JSON numeric validation, unknown legacy fields never discarded silently. Use `LegacySaveCodec.decode()/encode()` only after exact Rust codec tests. If reverse translation lossy, retain old save read-only and import to new slot/version store. `SaveService` abstract `LocalSaveBackend`, `LegacyHttpAdapter`, `GodotVersionedHttpAdapter` when approved. Prototype local `user://` (IndexedDB web) validated; for parity use disposable backend with same-origin routing; production server schema changes deferred. Atomic/revision checked server save or two-step temp file + rename on local; report ack only, prevent concurrent double writes. Test cancellations, expired session, mismatched slot, corrupted save, database snapshot. See deployment plan.

## Cinematic and audio

`CinematicDef` Resource has cue list (`at_ms`, shot, subtitle, actor pose, audio), lifecycle id and completion callback; `CinematicPlayer.tscn` CanvasLayer with AnimationPlayer, optional Tween camera, TextureRect three existing SVG/derived PNGs, letterbox, localized subtitles. Active cinematic disables field/menu. Skip and finish run same idempotent completion, restore camera/player input, update quest once. Legacy `get_cutscene_phase` 1 shift, 2 insert, 3 return; 12s, marks 0/3000/7000. Use exact original assets and text verified. AudioService buses Master/Music/SFX/Voice (optional when assets exist); pre-render short legacy procedural cues/BGM using original owned sources if necessary because default Web sample audio lacks procedural/effects. Respect click unlock, mute, settings, field/battle fades and browser visibility. See web plan for constraints.

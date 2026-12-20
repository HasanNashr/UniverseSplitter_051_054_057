class_name GameTuning
extends Resource
## Shared gameplay tuning, editable in the Godot inspector
## (res://core/tuning/game_tuning.tres) without touching code.
##
## Every default here is the exact value that was previously hardcoded
## (legacy contract data/legacy/v1/formulas.json and the Rust source). Moving a
## value into this resource must never change behaviour: keep the numbers
## identical unless a designer deliberately rebalances the game.
##
## Scripts read the shared instance through:
##   const TUNING := preload("res://core/tuning/game_tuning.tres")
##
## Port ke Rust (gdext): tabel default kanonik ada di VvGameTuning. _init
## menuliskan default itu lewat ClassDB bila ekstensi dimuat; .tres lalu
## memulihkan nilai yang tersimpan, jadi nilai hasil edit selalu menang.
## Tanpa ekstensi, deklarasi @export di bawah adalah fallback GDScript asli.

# --- Movement (PlayerMover) ------------------------------------------------

@export_group("Movement")
## Player collision box offsets inside the 16x16 tile box.
@export var box_min := Vector2(2.0, 2.0)
@export var box_max := Vector2(13.9, 13.9)
## Pixels per 60 Hz tick (legacy 0.9 walk / 1.5 sprint).
@export var walk_speed := 0.9
@export var sprint_speed := 1.5
## Ice has its own, slightly faster target speed (legacy contract
## movement.ice_target_speed: 1.1 walk / 1.9 sprint).
@export var ice_walk_speed := 1.1
@export var ice_sprint_speed := 1.9
## Sprint only starts at this stamina, and drains/regenerates per tick.
@export var sprint_start_min := 8.0
@export var sprint_drain := 0.15
@export var stamina_regen := 0.1
@export var stamina_max := 100.0
## Below this speed the player counts as standing still.
@export var moving_threshold := 0.25
## Logical camera view (legacy 240x160 framebuffer).
@export var cam_view := Vector2(240.0, 160.0)
@export var cam_lerp := 0.18
@export var cam_snap := 0.4

# --- World interaction / encounters (WorldController) ---------------------

@export_group("World")
## Radius in pixels for "E - interact" on NPCs, signs and chests.
@export var interact_radius := 24.0
## Ticks the player ignores a portal after entering a map.
@export var portal_lock_ticks := 24
## Walk-into enemy contact and trainer sight/engage distances.
@export var encounter_contact := 14.0
@export var trainer_engage := 40.0
@export var trainer_range := 72.0
@export var trainer_fov_cos := 0.8660254
## Radius around a puzzle board where F opens the puzzle panel.
@export var puzzle_radius := 44.0
## Crate pushing: cooldown ticks between pushes and the forward probe offset.
@export var crate_push_cooldown := 12
@export var crate_probe_offset := 3.0
## Normal-route follower tolerances (QA demo route).
@export var route_waypoint_tolerance := 1.5
@export var route_direction_threshold := 0.35
@export var route_stuck_ticks := 180
@export var route_stuck_distance := 0.02

# --- Battle (BattleRules / BattleState) -----------------------------------

@export_group("Battle")
@export var max_ap := 5
@export var max_bp := 5
@export var max_boost := 3
@export var break_max := 3
@export var max_job_jp := 12
@export var jp_per_level := 4
## Strike lock length and the "precise" window inside it.
@export var strike_time := 24
@export var strike_window_min := 6
@export var strike_window_max := 12
@export var dodge_window := 10
@export var parry_window := 5
## Timing-assist alternatives.
@export var assist_strike_min := 3
@export var assist_strike_max := 18
@export var assist_parry_window := 13
@export var assist_dodge_window := 21
## Fallback enemy profile when the kind has no table entry.
@export var enemy_default_speed := 7.5
@export var enemy_default_atk := 11
## Trainer encounter stats.
@export var trainer_hp := 50
@export var trainer_atk := 8
@export var trainer_speed := 6.5

# --- Battle pacing (BattleState) ------------------------------------------

@export_group("Battle pacing")
## AP/BP a battle starts with (before talisman bonuses).
@export var battle_start_ap := 3
@export var battle_start_bp := 1
## Overworld opening strike: HP removed before the battle starts (never kills).
@export var opening_strike_damage := 15
## Damage bases of the quick attack and the parry counter.
@export var quick_attack_power := 8
@export var parry_counter_power := 5
## Phase timers in ticks.
@export var intro_timer := 50
@export var strike_anim_timer := 30
@export var quick_attack_timer := 25
@export var guard_timer := 20
@export var enemy_attack_anim_timer := 35
@export var break_timer := 35
@export var enemy_windup_timer := 45
@export var victory_timer := 40
@export var defeat_timer := 50
## Boss second phase (kind 4-6 below half HP).
@export var boss_awaken_atk_bonus := 4
@export var boss_awaken_speed_bonus := 1.5

@export_group("Vector combat")
## Zero restores legacy damage and preview.
@export_range(0, 100) var vector_bonus_cap := 0
## Stable skill ID -> direction and strength.
@export var skill_vectors: Dictionary = {}
## Enemy kind -> ambient vector and favorable axis.
@export var encounter_vectors: Dictionary = {}
## Skill ID -> poison follow-up, Break pressure, or Break follow-up.
@export var vector_synergies: Dictionary = {}
@export_range(0, 20) var vector_synergy_damage := 2
@export_range(0, 3) var vector_synergy_pressure := 1


func _init() -> void:
	if not ClassDB.class_exists("VvGameTuning"):
		return
	ClassDB.class_call_static("VvGameTuning", "apply_defaults", self)

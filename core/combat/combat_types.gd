class_name CombatTypes
extends RefCounted
## Shared vocabulary for the Phase 6 combat core.
##
## Everything here is a direct port of the legacy Rust enums/constants in
## `game_wasm/src/lib.rs` and `game_wasm/src/party.rs`. The Godot side keeps the
## same names and numeric behaviour so golden replays can compare states.
##
## Port ke Rust (gdext): fungsi publik memanggil VvCombatTypes lewat ClassDB
## bila ekstensi dimuat; jika tidak, jatuh ke implementasi GDScript asli
## (akhiran _gd). Enum, PHASE_NAMES dan BTN_* tetap hidup di file ini.

enum SkillKind { ATTACK, HEAVY, HEAL, GUARD }
enum Phase { INTRO, MENU, PLAYER_PREP, PLAYER_ANIM, ENEMY_WINDUP, ENEMY_ANIM, BROKEN, WON, LOST }
enum Reaction { PENDING, MISS, DODGE, PARRY }
enum Status { NONE, BURN, POISON }

## Legacy `get_battle_ui().phase` strings, indexed by Phase.
const PHASE_NAMES: Array[String] = [
	"intro", "menu", "strike", "player", "enemy", "resolve", "broken", "won", "lost",
]

## Legacy input bitmask (`BTN_*` in lib.rs, `mask_bits` in the trace contract).
const BTN_UP := 1
const BTN_DOWN := 2
const BTN_LEFT := 4
const BTN_RIGHT := 8
const BTN_A := 16
const BTN_B := 32
const BTN_P := 64
const BTN_SPRINT := 128


static func phase_name(phase: int) -> String:
	if ClassDB.class_exists("VvCombatTypes"):
		return ClassDB.class_call_static("VvCombatTypes", "phase_name", phase)
	return _gd_phase_name(phase)


static func phase_from_name(name: String) -> int:
	if ClassDB.class_exists("VvCombatTypes"):
		return ClassDB.class_call_static("VvCombatTypes", "phase_from_name", name)
	return _gd_phase_from_name(name)


static func skill_kind_name(kind: int) -> String:
	if ClassDB.class_exists("VvCombatTypes"):
		return ClassDB.class_call_static("VvCombatTypes", "skill_kind_name", kind)
	return _gd_skill_kind_name(kind)


## Parse the contract's Rust-debug status field, e.g.
## `{'__some__': {'__path__': 'StatusEffect::Burn'}}`.
static func status_from_contract(value: Variant) -> int:
	if ClassDB.class_exists("VvCombatTypes"):
		return ClassDB.class_call_static("VvCombatTypes", "status_from_contract", value)
	return _gd_status_from_contract(value)


static func status_name(status: int) -> String:
	if ClassDB.class_exists("VvCombatTypes"):
		return ClassDB.class_call_static("VvCombatTypes", "status_name", status)
	return _gd_status_name(status)


static func status_label(status: int) -> String:
	if ClassDB.class_exists("VvCombatTypes"):
		return ClassDB.class_call_static("VvCombatTypes", "status_label", status)
	return _gd_status_label(status)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


static func _gd_phase_name(phase: int) -> String:
	if phase < 0 or phase >= PHASE_NAMES.size():
		return "unknown"
	return PHASE_NAMES[phase]


static func _gd_phase_from_name(name: String) -> int:
	return PHASE_NAMES.find(name)


static func _gd_skill_kind_name(kind: int) -> String:
	match kind:
		SkillKind.ATTACK:
			return "Attack"
		SkillKind.HEAVY:
			return "Heavy"
		SkillKind.HEAL:
			return "Heal"
		SkillKind.GUARD:
			return "Guard"
	return "?"


static func _gd_status_from_contract(value: Variant) -> int:
	if value == null:
		return Status.NONE
	var text := str(value)
	if text.contains("Burn"):
		return Status.BURN
	if text.contains("Poison"):
		return Status.POISON
	return Status.NONE


static func _gd_status_name(status: int) -> String:
	match status:
		Status.BURN:
			return "Burn"
		Status.POISON:
			return "Poison"
	return "None"


static func _gd_status_label(status: int) -> String:
	match status:
		Status.BURN:
			return "Bakar"
		Status.POISON:
			return "Racun"
	return ""

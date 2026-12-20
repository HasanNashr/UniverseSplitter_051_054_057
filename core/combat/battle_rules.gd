class_name BattleRules
extends RefCounted
## Numeric battle rules ported one-to-one from `game_wasm/src/lib.rs`.
## Source symbols are named per rule so parity can be audited.
##
## The numeric values live in the shared GameTuning resource
## (res://core/tuning/game_tuning.tres); the names below stay unchanged so
## every caller and test keeps reading `BattleRules.<NAME>`.
##
## Port ke Rust (gdext): fungsi publik memanggil VvBattleRules lewat ClassDB
## bila ekstensi dimuat; jika tidak, jatuh ke implementasi GDScript asli
## (akhiran _gd). Konstanta dan static var tetap hidup di file ini.

const TUNING := preload("res://core/tuning/game_tuning.tres")
const MathRules = preload("res://core/math_model/math_rules.gd")

const WEAK_ATTACK := 1 << 0
const WEAK_HEAVY := 1 << 1

## Enemy battle profiles: kind -> [speed, atk] (`start_enemy_battle`).
const ENEMY_PROFILES := {
	1: [8.0, 13],
	2: [8.5, 15],
	5: [9.0, 16],
	6: [9.5, 18],
}

const FOE_NAMES := {
	0: "Lumut Liar",
	1: "Roh Danau",
	2: "Kelelawar Gua",
	3: "Pengawas",
	4: "Penjaga Prisma",
	5: "Arus Penjaga",
	6: "Gema Karang",
}

## Public aliases kept at the legacy names; the values come from TUNING.
static var MAX_AP: int = TUNING.max_ap
static var MAX_BP: int = TUNING.max_bp
static var MAX_BOOST: int = TUNING.max_boost
static var BREAK_MAX: int = TUNING.break_max
static var MAX_JOB_JP: int = TUNING.max_job_jp
static var JP_PER_LEVEL: int = TUNING.jp_per_level
static var STRIKE_TIME: int = TUNING.strike_time
static var STRIKE_WINDOW_MIN: int = TUNING.strike_window_min
static var STRIKE_WINDOW_MAX: int = TUNING.strike_window_max
static var DODGE_WINDOW: int = TUNING.dodge_window
static var PARRY_WINDOW: int = TUNING.parry_window
static var ASSIST_STRIKE_MIN: int = TUNING.assist_strike_min
static var ASSIST_STRIKE_MAX: int = TUNING.assist_strike_max
static var ASSIST_PARRY_WINDOW: int = TUNING.assist_parry_window
static var ASSIST_DODGE_WINDOW: int = TUNING.assist_dodge_window
static var ENEMY_DEFAULT_SPEED: float = TUNING.enemy_default_speed
static var ENEMY_DEFAULT_ATK: int = TUNING.enemy_default_atk
static var TRAINER_HP: int = TUNING.trainer_hp
static var TRAINER_ATK: int = TUNING.trainer_atk
static var TRAINER_SPEED: float = TUNING.trainer_speed


## `boosted(v, b) = v * (10 + 5b) / 10` with Rust integer division.
static func boosted(value: int, boost: int) -> int:
	if ClassDB.class_exists("VvBattleRules"):
		return ClassDB.class_call_static("VvBattleRules", "boosted", value, boost)
	return _gd_boosted(value, boost)


## `weakness_for(kind)`.
static func weakness_for(kind: int) -> int:
	if ClassDB.class_exists("VvBattleRules"):
		return ClassDB.class_call_static("VvBattleRules", "weakness_for", kind)
	return _gd_weakness_for(kind)


static func weakness_bit(skill_kind: int) -> int:
	if ClassDB.class_exists("VvBattleRules"):
		return ClassDB.class_call_static("VvBattleRules", "weakness_bit", skill_kind)
	return _gd_weakness_bit(skill_kind)


static func foe_name(kind: int) -> String:
	if ClassDB.class_exists("VvBattleRules"):
		return ClassDB.class_call_static("VvBattleRules", "foe_name", kind)
	return _gd_foe_name(kind)


## `foe_coin_reward(kind)`.
static func foe_coin_reward(kind: int) -> int:
	if ClassDB.class_exists("VvBattleRules"):
		return ClassDB.class_call_static("VvBattleRules", "foe_coin_reward", kind)
	return _gd_foe_coin_reward(kind)


static func enemy_profile(kind: int) -> Array:
	if ClassDB.class_exists("VvBattleRules"):
		return ClassDB.class_call_static(
			"VvBattleRules", "enemy_profile", kind, ENEMY_DEFAULT_SPEED, ENEMY_DEFAULT_ATK
		)
	return _gd_enemy_profile(kind)


## Ringkasan kelemahan seperti `weakness_text`; "?" sampai ikon terungkap.
static func weakness_text(weak: int, revealed: int) -> String:
	if ClassDB.class_exists("VvBattleRules"):
		return ClassDB.class_call_static("VvBattleRules", "weakness_text", weak, revealed)
	return _gd_weakness_text(weak, revealed)


static func job_level(jp: int) -> int:
	if ClassDB.class_exists("VvBattleRules"):
		return ClassDB.class_call_static("VvBattleRules", "job_level", jp, JP_PER_LEVEL)
	return _gd_job_level(jp)


## Damage helpers shared by the core and the UI preview.

static func preview_damage(power: int, atk: int, boost: int, broken: bool) -> Dictionary:
	if ClassDB.class_exists("VvBattleRules"):
		return ClassDB.class_call_static("VvBattleRules", "preview_damage", power, atk, boost, broken)
	return _gd_preview_damage(power, atk, boost, broken)


static func incoming_damage(enemy_atk: int, target_def: int, talisman: int, guarding: bool) -> int:
	if ClassDB.class_exists("VvBattleRules"):
		return ClassDB.class_call_static(
			"VvBattleRules", "incoming_damage", enemy_atk, target_def, talisman, guarding
		)
	return _gd_incoming_damage(enemy_atk, target_def, talisman, guarding)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


static func _gd_vector_effect(skill: Vector2, field: Vector2, axis: Vector2, boost: int, cap: int) -> Dictionary:
	if cap <= 0 or boost < 0 or not skill.is_finite() or not field.is_finite() or not axis.is_finite():
		return {}
	var scalar := 1.0 + 0.5 * boost
	var result := field + skill * scalar
	var unit := MathRules._gd_normalize(axis)
	var signed := MathRules._gd_dot(result, unit)
	var projection := MathRules._gd_project_onto(result, axis)
	if unit == Vector2.ZERO or not result.is_finite() or not is_finite(signed) or not projection.is_finite():
		return {}
	return {
		"backend": "gdscript", "skill": skill, "field": field, "scalar": scalar,
		"result": result, "unit": unit, "signed": signed, "projection": projection,
		"bonus": int(clampf(floor(signed + 1e-6), 0, mini(cap, 100))),
	}


static func _gd_boosted(value: int, boost: int) -> int:
	return _gd_idiv(value * (10 + 5 * boost), 10)


static func _gd_weakness_for(kind: int) -> int:
	match kind:
		0:
			return WEAK_ATTACK
		1:
			return WEAK_HEAVY
		2:
			return WEAK_ATTACK | WEAK_HEAVY
		4, 5, 6:
			return WEAK_HEAVY
	return 0


static func _gd_weakness_bit(skill_kind: int) -> int:
	match skill_kind:
		CombatTypes.SkillKind.ATTACK:
			return WEAK_ATTACK
		CombatTypes.SkillKind.HEAVY:
			return WEAK_HEAVY
	return 0


static func _gd_foe_name(kind: int) -> String:
	return str(FOE_NAMES.get(kind, "Makhluk Liar"))


static func _gd_foe_coin_reward(kind: int) -> int:
	if kind == 6:
		return 20
	if kind == 5:
		return 15
	return 5


static func _gd_enemy_profile(kind: int) -> Array:
	return ENEMY_PROFILES.get(kind, [ENEMY_DEFAULT_SPEED, ENEMY_DEFAULT_ATK])


static func _gd_weakness_text(weak: int, revealed: int) -> String:
	var parts: Array[String] = []
	for entry in [[WEAK_ATTACK, "Serang"], [WEAK_HEAVY, "Berat"]]:
		var bit: int = entry[0]
		if weak & bit == 0:
			continue
		parts.append("%s %s" % [entry[1], "v" if revealed & bit != 0 else "?"])
	if parts.is_empty():
		return "tidak ada"
	return " · ".join(parts)


static func _gd_job_level(jp: int) -> int:
	return 1 + jp / JP_PER_LEVEL


## Rust-style truncating integer division (Rust `i32 / i32` truncates toward
## zero; GDScript `/` on ints also truncates, but this helper keeps intent clear
## for negative values and is used by every formula).
static func _gd_idiv(a: int, b: int) -> int:
	return int(a / b) if a >= 0 else -int(-a / b)


static func _gd_preview_damage(power: int, atk: int, boost: int, broken: bool) -> Dictionary:
	var dmg := _gd_boosted(power + atk / 2, boost)
	var normal := dmg * 3 / 2 if broken else dmg
	return {"normal": normal, "precise": dmg * 5 / 4 * 3 / 2 if broken else dmg * 5 / 4}


static func _gd_incoming_damage(
	enemy_atk: int, target_def: int, talisman: int, guarding: bool
) -> int:
	var armor := 3 if talisman == 2 else 0
	var dmg := maxi(1, enemy_atk - target_def / 2 - armor)
	if guarding:
		dmg = maxi(1, dmg / 2)
	return dmg

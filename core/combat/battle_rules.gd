class_name BattleRules
extends RefCounted
## Numeric battle rules ported one-to-one from `game_wasm/src/lib.rs`.
## Source symbols are named per rule so parity can be audited.

const MAX_AP := 5
const MAX_BP := 5
const MAX_BOOST := 3
const BREAK_MAX := 3
const MAX_JOB_JP := 12
const JP_PER_LEVEL := 4
const STRIKE_TIME := 24
const STRIKE_WINDOW_MIN := 6
const STRIKE_WINDOW_MAX := 12
const DODGE_WINDOW := 10
const PARRY_WINDOW := 5
const ASSIST_STRIKE_MIN := 3
const ASSIST_STRIKE_MAX := 18
const ASSIST_PARRY_WINDOW := 13
const ASSIST_DODGE_WINDOW := 21

const WEAK_ATTACK := 1 << 0
const WEAK_HEAVY := 1 << 1

## Enemy battle profiles: kind -> [speed, atk] (`start_enemy_battle`).
const ENEMY_PROFILES := {
	1: [8.0, 13],
	2: [8.5, 15],
	5: [9.0, 16],
	6: [9.5, 18],
}
const ENEMY_DEFAULT_SPEED := 7.5
const ENEMY_DEFAULT_ATK := 11
const TRAINER_HP := 50
const TRAINER_ATK := 8
const TRAINER_SPEED := 6.5

const FOE_NAMES := {
	0: "Lumut Liar",
	1: "Roh Danau",
	2: "Kelelawar Gua",
	3: "Pengawas",
	4: "Penjaga Prisma",
	5: "Arus Penjaga",
	6: "Gema Karang",
}

## `boosted(v, b) = v * (10 + 5b) / 10` with Rust integer division.
static func boosted(value: int, boost: int) -> int:
	return _idiv(value * (10 + 5 * boost), 10)


## `weakness_for(kind)`.
static func weakness_for(kind: int) -> int:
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


static func weakness_bit(skill_kind: int) -> int:
	match skill_kind:
		CombatTypes.SkillKind.ATTACK:
			return WEAK_ATTACK
		CombatTypes.SkillKind.HEAVY:
			return WEAK_HEAVY
	return 0


static func foe_name(kind: int) -> String:
	return str(FOE_NAMES.get(kind, "Makhluk Liar"))


## `foe_coin_reward(kind)`.
static func foe_coin_reward(kind: int) -> int:
	if kind == 6:
		return 20
	if kind == 5:
		return 15
	return 5


static func enemy_profile(kind: int) -> Array:
	return ENEMY_PROFILES.get(kind, [ENEMY_DEFAULT_SPEED, ENEMY_DEFAULT_ATK])


## Ringkasan kelemahan seperti `weakness_text`; "?" sampai ikon terungkap.
static func weakness_text(weak: int, revealed: int) -> String:
	var parts: Array[String] = []
	for entry in [[WEAK_ATTACK, "Serang"], [WEAK_HEAVY, "Berat"]]:
		var bit: int = entry[0]
		if weak & bit == 0:
			continue
		parts.append("%s %s" % [entry[1], "v" if revealed & bit != 0 else "?"])
	if parts.is_empty():
		return "tidak ada"
	return " · ".join(parts)


static func job_level(jp: int) -> int:
	return 1 + jp / JP_PER_LEVEL


## Rust-style truncating integer division (Rust `i32 / i32` truncates toward
## zero; GDScript `/` on ints also truncates, but this helper keeps intent clear
## for negative values and is used by every formula).
static func _idiv(a: int, b: int) -> int:
	return int(a / b) if a >= 0 else -int(-a / b)


## Damage helpers shared by the core and the UI preview.

static func preview_damage(power: int, atk: int, boost: int, broken: bool) -> Dictionary:
	var dmg := boosted(power + atk / 2, boost)
	var normal := dmg * 3 / 2 if broken else dmg
	return {"normal": normal, "precise": dmg * 5 / 4 * 3 / 2 if broken else dmg * 5 / 4}


static func incoming_damage(enemy_atk: int, target_def: int, talisman: int, guarding: bool) -> int:
	var armor := 3 if talisman == 2 else 0
	var dmg := maxi(1, enemy_atk - target_def / 2 - armor)
	if guarding:
		dmg = maxi(1, dmg / 2)
	return dmg

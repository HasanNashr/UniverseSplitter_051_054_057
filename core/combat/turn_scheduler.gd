class_name TurnScheduler
extends RefCounted
## Turn order for the battle round, ported from `GameEngine::build_order`.
##
## Actors are ally indexes (0..n-1) or `ENEMY` (-1). Rust sorts by speed
## descending with a stable sort, so equal speeds keep insertion order: all
## allies in party order first, then the enemy. Godot's sort_custom is not
## guaranteed stable, so the comparator falls back to the original index.

const ENEMY := -1
const RustBridge = preload("res://core/rust_bridge.gd")


static func build_order(allies: Array, enemy_speed: float) -> Array:
	if ClassDB.class_exists("VvTurnScheduler"):
		return ClassDB.class_call_static(
			"VvTurnScheduler", "build_order", RustBridge.plain(allies), enemy_speed
		)
	return _gd_build_order(allies, enemy_speed)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


static func _gd_build_order(allies: Array, enemy_speed: float) -> Array:
	## `allies` is an Array of AllyState-like objects with `speed` and `downed`.
	var entries: Array = []
	for i in allies.size():
		var ally: Object = allies[i]
		if ally.downed:
			continue
		entries.append({"actor": i, "speed": float(ally.speed), "slot": entries.size()})
	entries.append({"actor": ENEMY, "speed": enemy_speed, "slot": entries.size()})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["speed"] == b["speed"]:
			return a["slot"] < b["slot"]
		return a["speed"] > b["speed"]
	)
	var order: Array = []
	for entry in entries:
		order.append(entry["actor"])
	return order


static func actor_speed(actor: int, allies: Array, enemy_speed: float) -> float:
	if ClassDB.class_exists("VvTurnScheduler"):
		return ClassDB.class_call_static(
			"VvTurnScheduler", "actor_speed", actor, RustBridge.plain(allies), enemy_speed
		)
	return _gd_actor_speed(actor, allies, enemy_speed)


static func _gd_actor_speed(actor: int, allies: Array, enemy_speed: float) -> float:
	if actor == ENEMY:
		return enemy_speed
	return float(allies[actor].speed)

extends Node
## Focused integration check for the optional ice/wind movement zones.
##
##   godot --headless --path . res://tests/world/MovementZoneCheck.tscn
##
## Runs the REAL world controller (autoloads required, so it is a scene, not a
## `-s` script): it places the player on real map tiles, enables the opt-in
## zone exports and measures the movement they produce. The pure math is
## covered by run_movement_zone_tests.gd; this covers the controller path
## (_ice_at / _wind_at / momentum / wall projection) that the math tests miss.

const WORLD := preload("res://scenes/world/WorldPhase9.tscn")
const PlayerMover = preload("res://scripts/world/player_mover.gd")
const RustBridge = preload("res://core/rust_bridge.gd")

var failures := 0
var world: Node


func _ready() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await get_tree().process_frame
	world.controller.encounters_enabled = false
	_check_scene_config()
	_check_ice()
	_check_wind()
	_check_wind_on_ice()
	print("MOVEMENT ZONE INTEGRATION: %d failures" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _check_scene_config() -> void:
	var c: Variant = world.controller
	_check(c.ice_tiles == _ids([2]), "ice tile 2 is enabled in the world scene")
	_check(c.wind_tiles == _ids([3]), "wind tile 3 is enabled in the world scene")
	_check(c.wind_force == Vector2(0.65, 0.0), "wind force uses the legacy 0.65 px/tick push")


func _check_ice() -> void:
	var found := _find_run(2, 2, 10)
	if found == Vector2i(-1, -1):
		_check(false, "found an ice run to test")
		return
	var c: Variant = world.controller
	c.enter_map(2, Vector2(found * 16))
	c.ice_tiles = _ids([2])
	c.external_mask = PlayerMover.BTN_RIGHT
	for i in 10:
		c.fixed_tick()
	var held: Vector2 = c.state.player_pos
	c.external_mask = 0
	for i in 6:
		c.fixed_tick()
	var after: Vector2 = c.state.player_pos
	_check(after.x > held.x + 0.5, "ice keeps sliding after the input is released (%.2f -> %.2f)" % [held.x, after.x])
	for i in 240:
		c.fixed_tick()
	_check(absf(c._ice_velocity.x) < 0.05, "ice momentum eventually stops")
	# Wall projection through the real collision path: a diagonal slide into a
	# vertical wall drops the blocked X component but keeps the tangential Y.
	var corner := _find_ice_wall_corner()
	if corner != Vector2i(-1, -1):
		c.enter_map(2, Vector2(corner * 16))
		c.external_mask = PlayerMover.BTN_RIGHT | PlayerMover.BTN_DOWN
		for i in 12:
			c.fixed_tick()
		var before_slide: Vector2 = c.state.player_pos
		var velocity: Vector2 = c._ice_velocity
		for i in 6:
			c.fixed_tick()
		var slid: Vector2 = c.state.player_pos
		_check(absf(velocity.x) < 0.05 or absf(slid.x - before_slide.x) < 1.0,
			"ice into a wall drops the blocked X velocity (vx=%.2f dx=%.2f)" % [velocity.x, slid.x - before_slide.x])
		_check(slid.y > before_slide.y + 0.5, "ice keeps the tangential Y slide along the wall (%.2f -> %.2f)" % [before_slide.y, slid.y])
	else:
		_check(false, "found an ice corner against a wall")
	c.ice_tiles = _ids([2])
	c.external_mask = -1


func _check_wind() -> void:
	var found := _find_open_cell(3, 3)
	if found == Vector2i(-1, -1):
		_check(false, "found a wind tile to test")
		return
	var c: Variant = world.controller
	c.enter_map(3, Vector2(found * 16))
	c.wind_tiles = _ids([3])
	c.wind_force = Vector2(1.0, 0.0)
	c.external_mask = 0
	var start: Vector2 = c.state.player_pos
	for i in 5:
		c.fixed_tick()
	var moved: Vector2 = c.state.player_pos
	_check(moved.x > start.x + 1.0, "wind pushes the player with no input (%.2f -> %.2f)" % [start.x, moved.x])
	c.wind_force = Vector2.ZERO
	var idle: Vector2 = c.state.player_pos
	for i in 5:
		c.fixed_tick()
	_check((c.state.player_pos as Vector2).x <= idle.x + 0.01, "zero wind force stops the push")
	c.wind_tiles = _ids([3])
	c.wind_force = Vector2(0.65, 0.0)
	c.external_mask = -1


## Documents the current interaction rule: the ice branch replaces the wind
## motion, so a cell that is BOTH ice and wind only slides.
func _check_wind_on_ice() -> void:
	var found := _find_run(2, 2, 6)
	if found == Vector2i(-1, -1):
		return
	var c: Variant = world.controller
	c.enter_map(2, Vector2(found * 16))
	c.ice_tiles = _ids([2])
	c.wind_tiles = _ids([2])
	c.wind_force = Vector2(1.0, 0.0)
	c.external_mask = 0
	var start: Vector2 = c.state.player_pos
	for i in 6:
		c.fixed_tick()
	var moved: Vector2 = c.state.player_pos
	print("INFO ice+wind overlap: dx=%.2f (ice momentum replaces wind)" % (moved.x - start.x))
	c.ice_tiles = _ids([2])
	c.wind_tiles = _ids([3])
	c.wind_force = Vector2(0.65, 0.0)
	c.external_mask = -1


## Typed helper: WorldController exports Array[int], so a plain [] literal is
## rejected by the dynamic setter.
func _ids(values: Array) -> Array[int]:
	var out: Array[int] = []
	for v in values:
		out.append(int(v))
	return out


## First cell with tile id `id` and two open cells to the right.
func _find_open_cell(map_index: int, id: int) -> Vector2i:
	if ClassDB.class_exists("VvRunMovementZoneCheck"):
		var map: Dictionary = world.defs.map_def(map_index)
		var w := int(map.get("w", 0))
		var h := int(map.get("h", 0))
		return ClassDB.class_call_static("VvRunMovementZoneCheck", "find_open_cell",
			RustBridge.plain(map.get("tiles", [])), _solid_grid(map_index, w, h), w, h, id)
	return _gd_find_open_cell(map_index, id)


## First cell of a horizontal run of `length` cells with tile id `id`.
func _find_run(map_index: int, id: int, length: int) -> Vector2i:
	if ClassDB.class_exists("VvRunMovementZoneCheck"):
		var map: Dictionary = world.defs.map_def(map_index)
		var w := int(map.get("w", 0))
		var h := int(map.get("h", 0))
		return ClassDB.class_call_static("VvRunMovementZoneCheck", "find_run",
			RustBridge.plain(map.get("tiles", [])), _solid_grid(map_index, w, h), w, h, id, length)
	return _gd_find_run(map_index, id, length)


## An ice cell with a solid tile to the right and open space below, for the
## tangential slide check.
func _find_ice_wall_corner() -> Vector2i:
	if ClassDB.class_exists("VvRunMovementZoneCheck"):
		var map: Dictionary = world.defs.map_def(2)
		var w := int(map.get("w", 0))
		var h := int(map.get("h", 0))
		return ClassDB.class_call_static("VvRunMovementZoneCheck", "find_ice_wall_corner",
			RustBridge.plain(map.get("tiles", [])), _solid_grid(2, w, h), w, h, 2)
	return _gd_find_ice_wall_corner()


## Solid grid (row-major) for one map; WorldDefs stays the source.
func _solid_grid(map_index: int, w: int, h: int) -> Array:
	var solid: Array = []
	for y in h:
		for x in w:
			solid.append(world.defs.is_solid_tile(map_index, x, y))
	return solid


func _gd_find_open_cell(map_index: int, id: int) -> Vector2i:
	var map: Dictionary = world.defs.map_def(map_index)
	var w := int(map.get("w", 0))
	var h := int(map.get("h", 0))
	var tiles: Array = map.get("tiles", [])
	for y in range(1, h - 1):
		for x in range(1, w - 3):
			if int(tiles[y * w + x]) != id:
				continue
			if world.defs.is_solid_tile(map_index, x + 1, y) or world.defs.is_solid_tile(map_index, x + 2, y):
				continue
			return Vector2i(x, y)
	return Vector2i(-1, -1)


func _gd_find_run(map_index: int, id: int, length: int) -> Vector2i:
	var map: Dictionary = world.defs.map_def(map_index)
	var w := int(map.get("w", 0))
	var h := int(map.get("h", 0))
	var tiles: Array = map.get("tiles", [])
	for y in range(1, h - 1):
		for x in range(1, w - length - 1):
			var ok := true
			for i in length:
				var cell := Vector2i(x + i, y)
				if int(tiles[cell.y * w + cell.x]) != id or world.defs.is_solid_tile(map_index, cell.x, cell.y):
					ok = false
					break
			if ok:
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func _gd_find_ice_wall_corner() -> Vector2i:
	var map: Dictionary = world.defs.map_def(2)
	var w := int(map.get("w", 0))
	var h := int(map.get("h", 0))
	var tiles: Array = map.get("tiles", [])
	for y in range(1, h - 3):
		for x in range(1, w - 2):
			if int(tiles[y * w + x]) != 2:
				continue
			if not world.defs.is_solid_tile(2, x + 1, y):
				continue
			if world.defs.is_solid_tile(2, x, y + 1) or world.defs.is_solid_tile(2, x, y + 2):
				continue
			return Vector2i(x, y)
	return Vector2i(-1, -1)


func _check(passed: bool, description: String) -> void:
	if not passed:
		failures += 1
	print("%s %s" % ["PASS" if passed else "FAIL", description])

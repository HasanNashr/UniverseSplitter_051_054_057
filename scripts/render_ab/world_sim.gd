extends RefCounted
## Authoritative world simulation for the Phase 3 renderer A/B proof.
##
## Owns player movement, tile collision, portals, flags and the scripted test
## route. Both renderers (layered 2D and orthographic 3D) only read this state,
## so coordinates, pivots and collision are identical by construction and can
## be verified independently (see parity_check.gd).
##
## Conventions are copied from the legacy Rust engine:
## - player_pos is the TOP-LEFT of the 16x16 actor cell (center = pos + 8,8)
## - collision box is pos + (2,2) .. pos + (13.9,13.9)
## - solid tiles are 1 and 6, out of bounds is solid, closed gates block
## - map origin is (0,0) top-left, 16px logical tiles

const TILE := 16
const SOLID_TILES: Array[int] = [1, 6]
const BOX_MIN := Vector2(2.0, 2.0)
const BOX_MAX := Vector2(13.9, 13.9)
const ROUTE_SPEED := 90.0  # legacy sprint speed 1.5 px/frame @60fps

const MAPS_PATH := "res://data/legacy/v1/maps.json"
const ENTITIES_PATH := "res://data/legacy/v1/entities.json"

var maps: Array = []
var entities: Dictionary = {}
var map_index := 0
var player_pos := Vector2.ZERO
var flags: Dictionary = {}
var chest_taken: Dictionary = {}

var route_legs: Array[Dictionary] = []
var route_index := 0
var route_loops := 0
var path: Array[Vector2] = []
var path_index := 0
var auto_route := false
var arrived := false
var portal_uses := 0
var portal_lock := 0.0
var station := "kampung-spawn"
var station_index := 0
var stuck_time := 0.0

var _rng_seed := 7
var _rust: Object = null


func _init() -> void:
	var maps_raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(MAPS_PATH))
	var ent_raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(ENTITIES_PATH))
	assert(maps_raw is Dictionary, "maps.json must parse")
	assert(ent_raw is Dictionary, "entities.json must parse")
	maps = (maps_raw as Dictionary)["maps"]
	entities = ent_raw as Dictionary
	_ensure_rust()
	_load_map(0, Vector2(maps[0]["spawn"][0], maps[0]["spawn"][1]))
	_build_route()


func _ensure_rust() -> void:
	if _rust != null:
		return
	if ClassDB.class_exists("VvWorldSim"):
		_rust = ClassDB.class_call_static("VvWorldSim", "create")


## Kirim field publik ke VvWorldSim sebelum tiap panggilan: skrip lain menulis
## field ini langsung (player_pos, flags, auto_route, ...).
func _sync() -> void:
	if _rust == null:
		return
	_rust.call("sync", {
		"maps": maps, "entities": entities, "map_index": map_index,
		"player_pos": player_pos, "flags": flags, "chest_taken": chest_taken,
		"route_legs": route_legs, "route_index": route_index,
		"route_loops": route_loops, "path": path, "path_index": path_index,
		"auto_route": auto_route, "arrived": arrived,
		"portal_uses": portal_uses, "portal_lock": portal_lock,
		"station": station, "station_index": station_index,
		"stuck_time": stuck_time,
	})


## Tarik hasil mutasi kembali ke field publik.
func _pull() -> void:
	if _rust == null:
		return
	var st: Dictionary = _rust.call("pull")
	map_index = int(st["map_index"])
	player_pos = st["player_pos"]
	flags = st["flags"]
	chest_taken = st["chest_taken"]
	route_legs.assign(st["route_legs"])
	route_index = int(st["route_index"])
	route_loops = int(st["route_loops"])
	path.assign(st["path"])
	path_index = int(st["path_index"])
	auto_route = bool(st["auto_route"])
	arrived = bool(st["arrived"])
	portal_uses = int(st["portal_uses"])
	portal_lock = float(st["portal_lock"])
	station = str(st["station"])
	station_index = int(st["station_index"])
	stuck_time = float(st["stuck_time"])


# --- Map and collision ---------------------------------------------------

func map_def() -> Dictionary:
	if _rust != null:
		_sync()
		return _rust.call("map_def")
	return _gd_map_def()


func _gd_map_def() -> Dictionary:
	return maps[map_index]


func map_name() -> String:
	if _rust != null:
		_sync()
		return str(_rust.call("map_name"))
	return _gd_map_name()


func _gd_map_name() -> String:
	return str(map_def()["name"])


func map_size() -> Vector2i:
	if _rust != null:
		_sync()
		return _rust.call("map_size")
	return _gd_map_size()


func _gd_map_size() -> Vector2i:
	var d := map_def()
	return Vector2i(int(d["w"]) * TILE, int(d["h"]) * TILE)


func tile_at(tx: int, ty: int) -> int:
	if _rust != null:
		_sync()
		return _rust.call("tile_at", tx, ty)
	return _gd_tile_at(tx, ty)


func _gd_tile_at(tx: int, ty: int) -> int:
	var d := map_def()
	var w := int(d["w"])
	var h := int(d["h"])
	if tx < 0 or ty < 0 or tx >= w or ty >= h:
		return 1
	var tiles: Array = d["tiles"]
	return int(tiles[ty * w + tx])


func is_solid_tile(tx: int, ty: int) -> bool:
	if _rust != null:
		_sync()
		return _rust.call("is_solid_tile", tx, ty)
	return _gd_is_solid_tile(tx, ty)


func _gd_is_solid_tile(tx: int, ty: int) -> bool:
	return SOLID_TILES.has(tile_at(tx, ty))


func gate_closed_at(px: float, py: float) -> bool:
	if _rust != null:
		_sync()
		return _rust.call("gate_closed_at", px, py)
	return _gd_gate_closed_at(px, py)


func _gd_gate_closed_at(px: float, py: float) -> bool:
	for g in entities.get("gates", []):
		if int(g["map"]) != map_index:
			continue
		if _gate_open(g):
			continue
		var r: Array = g["rect_px"]
		if px >= float(r[0]) and px < float(r[0] + r[2]) and py >= float(r[1]) and py < float(r[1] + r[3]):
			return true
	return false


func _gate_open(g: Dictionary) -> bool:
	var req: Variant = g.get("requires_flag")
	if req == null:
		return true
	var name := str((req as Dictionary).get("name", ""))
	return bool(flags.get(name, false))


func is_solid_point(px: float, py: float) -> bool:
	if _rust != null:
		_sync()
		return _rust.call("is_solid_point", px, py)
	return _gd_is_solid_point(px, py)


func _gd_is_solid_point(px: float, py: float) -> bool:
	var tx := int(floor(px / TILE))
	var ty := int(floor(py / TILE))
	if is_solid_tile(tx, ty):
		return true
	return gate_closed_at(px, py)


func hits_wall(pos: Vector2) -> bool:
	if _rust != null:
		_sync()
		return _rust.call("hits_wall", pos)
	return _gd_hits_wall(pos)


func _gd_hits_wall(pos: Vector2) -> bool:
	var corners := [
		pos + BOX_MIN,
		pos + Vector2(BOX_MAX.x, BOX_MIN.y),
		pos + Vector2(BOX_MIN.x, BOX_MAX.y),
		pos + BOX_MAX,
	]
	for c in corners:
		if is_solid_point(c.x, c.y):
			return true
	return false


func center() -> Vector2:
	if _rust != null:
		_sync()
		return _rust.call("center")
	return _gd_center()


func _gd_center() -> Vector2:
	return player_pos + Vector2(8.0, 8.0)


## Camera target shared by both renderers: player center clamped to the map
## like the legacy camera (view 640x360 logical in this PoC).
func camera_target() -> Vector2:
	if _rust != null:
		_sync()
		return _rust.call("camera_target")
	return _gd_camera_target()


func _gd_camera_target() -> Vector2:
	var half := Vector2(320.0, 180.0)
	var size := Vector2(map_size())
	var c := center()
	var x := c.x
	var y := c.y
	if size.x > half.x * 2.0:
		x = clampf(x, half.x, size.x - half.x)
	else:
		x = size.x * 0.5
	if size.y > half.y * 2.0:
		y = clampf(y, half.y, size.y - half.y)
	else:
		y = size.y * 0.5
	return Vector2(x, y)


# --- Actors / entities as data ------------------------------------------

func actors_on_map() -> Array[Dictionary]:
	if _rust != null:
		_sync()
		var out: Array[Dictionary] = []
		out.assign(_rust.call("actors_on_map"))
		return out
	return _gd_actors_on_map()


func _gd_actors_on_map() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for npc in entities.get("npcs", []):
		if int(npc["map"]) != map_index:
			continue
		out.append({
			"stable_id": str(npc["stable_id"]), "kind": "npc", "name": str(npc["name"]),
			"center": Vector2(npc["center"][0], npc["center"][1]),
			"sprite": "npc", "variant": int(npc.get("variant", 0)),
		})
	for enemy in entities.get("enemies", []):
		if int(enemy["map"]) != map_index:
			continue
		out.append({
			"stable_id": str(enemy["stable_id"]), "kind": "enemy", "name": str(enemy.get("visual_kind_name", "Musuh")),
			"center": Vector2(enemy["center"][0], enemy["center"][1]),
			"sprite": "enemy", "variant": 0,
		})
	for tr in entities.get("trainers", []):
		if int(tr["map"]) != map_index:
			continue
		var a: Array = tr["patrol"]["a"]
		out.append({
			"stable_id": str(tr["stable_id"]), "kind": "trainer", "name": "Pelatih",
			"center": Vector2(a[0], a[1]),
			"sprite": "trainer", "variant": 0,
		})
	return out


func portals_on_map() -> Array[Dictionary]:
	if _rust != null:
		_sync()
		var out: Array[Dictionary] = []
		out.assign(_rust.call("portals_on_map"))
		return out
	return _gd_portals_on_map()


func _gd_portals_on_map() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in entities.get("portals", []):
		if int(p["map"]) == map_index:
			out.append(p)
	return out


func landmarks_on_map() -> Array[Dictionary]:
	if _rust != null:
		_sync()
		var out: Array[Dictionary] = []
		out.assign(_rust.call("landmarks_on_map"))
		return out
	return _gd_landmarks_on_map()


func _gd_landmarks_on_map() -> Array[Dictionary]:
	# Visual landmarks anchored in legacy data: the crystal sits near the
	# village sign plaza / forest pond clue board.
	var out: Array[Dictionary] = []
	if map_index == 0:
		out.append({"kind": "crystal", "center": Vector2(216.0, 440.0)})
		out.append({"kind": "crystal_light", "center": Vector2(216.0, 440.0)})
	elif map_index == 1:
		out.append({"kind": "crystal", "center": Vector2(704.0, 288.0)})
		out.append({"kind": "crystal_light", "center": Vector2(704.0, 288.0)})
	return out


func chests_on_map() -> Array[Dictionary]:
	if _rust != null:
		_sync()
		var out: Array[Dictionary] = []
		out.assign(_rust.call("chests_on_map"))
		return out
	return _gd_chests_on_map()


func _gd_chests_on_map() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in entities.get("chests", []):
		if int(c["map"]) != map_index:
			continue
		var sid := str(c["stable_id"])
		out.append({
			"stable_id": sid,
			"center": Vector2(c["center"][0], c["center"][1]),
			"taken": bool(chest_taken.get(sid, false)),
		})
	return out


func gates_on_map() -> Array[Dictionary]:
	if _rust != null:
		_sync()
		var out: Array[Dictionary] = []
		out.assign(_rust.call("gates_on_map"))
		return out
	return _gd_gates_on_map()


func _gd_gates_on_map() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for g in entities.get("gates", []):
		if int(g["map"]) != map_index:
			continue
		var r: Array = g["rect_px"]
		out.append({
			"stable_id": str(g["stable_id"]),
			"rect": Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3])),
			"open": _gate_open(g),
		})
	return out


# --- Route ---------------------------------------------------------------

func _build_route() -> void:
	route_legs = [
		{"name": "kampung-road", "map": 0, "goal": Vector2i(10, 20)},
		{"name": "kampung-crystal", "map": 0, "goal": Vector2i(13, 28)},
		{"name": "kampung-portal", "map": 0, "goal": Vector2i(11, 47), "expect_portal": true},
		{"name": "hutan-arrival", "map": 1, "goal": Vector2i(7, 3)},
		{"name": "hutan-sign", "map": 1, "goal": Vector2i(11, 4)},
		{"name": "hutan-board", "map": 1, "goal": Vector2i(40, 21)},
		{"name": "hutan-penjaga", "map": 1, "goal": Vector2i(43, 19)},
		{"name": "hutan-water", "map": 1, "goal": Vector2i(44, 21)},
		{"name": "hutan-chest", "map": 1, "goal": Vector2i(2, 7)},
		{"name": "hutan-gate", "map": 1, "goal": Vector2i(12, 8)},
		{"name": "hutan-portal-back", "map": 1, "goal": Vector2i(7, 0), "expect_portal": true},
		{"name": "kampung-return", "map": 0, "goal": Vector2i(10, 45)},
	]
	route_index = 0
	_start_leg()


func _start_leg() -> void:
	if _rust != null:
		_sync()
		_rust.call("start_leg")
		_pull()
		return
	_gd_start_leg()


func _gd_start_leg() -> void:
	if route_legs.is_empty():
		return
	var leg: Dictionary = route_legs[route_index]
	if int(leg["map"]) != map_index:
		return  # waiting for a portal to finish
	_build_path(leg["goal"])


func _build_path(goal: Vector2i) -> void:
	if _rust != null:
		_sync()
		_rust.call("build_path", goal)
		_pull()
		return
	_gd_build_path(goal)


func _gd_build_path(goal: Vector2i) -> void:
	var start := Vector2i(int(player_pos.x) / TILE, int(player_pos.y) / TILE)
	var goal_t := goal
	var came: Dictionary = {}
	var queue: Array[Vector2i] = [start]
	var visited: Dictionary = {start: true}
	var found := false
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		if cur == goal_t:
			found = true
			break
		for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt: Vector2i = cur + dir
			if visited.has(nxt):
				continue
			if not _walkable_for_path(nxt):
				continue
			visited[nxt] = true
			came[nxt] = cur
			queue.append(nxt)
	path.clear()
	path_index = 0
	if not found:
		push_warning("AB route: no path to %s on map %d" % [str(goal), map_index])
		path.append(Vector2(goal.x * TILE, goal.y * TILE))
		return
	var node: Vector2i = goal_t
	var reversed: Array[Vector2i] = []
	while node != start:
		reversed.append(node)
		node = came[node]
	for i in range(reversed.size() - 1, -1, -1):
		# player_pos is the TOP-LEFT of the 16x16 cell; its center is pos+8.
		path.append(Vector2(reversed[i].x * TILE, reversed[i].y * TILE))


func _walkable_for_path(t: Vector2i) -> bool:
	if _rust != null:
		_sync()
		return _rust.call("walkable_for_path", t)
	return _gd_walkable_for_path(t)


func _gd_walkable_for_path(t: Vector2i) -> bool:
	if is_solid_tile(t.x, t.y):
		return false
	var px := t.x * TILE + 8.0
	var py := t.y * TILE + 8.0
	return not gate_closed_at(px, py)


# --- Per-frame step ------------------------------------------------------

func step(delta: float) -> void:
	if _rust != null:
		_sync()
		_rust.call("step", delta)
		_pull()
		return
	_gd_step(delta)


func _gd_step(delta: float) -> void:
	if portal_lock > 0.0:
		portal_lock = maxf(0.0, portal_lock - delta)
	if not auto_route or arrived:
		return
	var remaining := ROUTE_SPEED * delta
	var guard := 0
	while remaining > 0.0 and guard < 64:
		guard += 1
		if path_index >= path.size():
			_complete_leg()
			if arrived or path_index >= path.size():
				return
		var target: Vector2 = path[path_index]
		var to := target - player_pos
		var dist := to.length()
		if dist < 0.5:
			path_index += 1
			continue
		var travel := minf(remaining, dist)
		var before := player_pos
		_move_with_collision((to / dist) * travel)
		remaining -= travel
		if player_pos.distance_to(before) < travel * 0.2:
			stuck_time += delta
			if stuck_time > 1.0:
				path_index = path.size()
				stuck_time = 0.0
		else:
			stuck_time = 0.0


func _move_with_collision(motion: Vector2) -> void:
	if _rust != null:
		_sync()
		_rust.call("move_with_collision", motion)
		_pull()
		return
	_gd_move_with_collision(motion)


func _gd_move_with_collision(motion: Vector2) -> void:
	# Legacy axis order: X first, then Y, sliding along walls.
	var nx := player_pos.x + motion.x
	if not hits_wall(Vector2(nx, player_pos.y)):
		player_pos.x = nx
	var ny := player_pos.y + motion.y
	if not hits_wall(Vector2(player_pos.x, ny)):
		player_pos.y = ny
	_check_portal()
	_check_chests()


func _check_portal() -> void:
	if _rust != null:
		_sync()
		_rust.call("check_portal")
		_pull()
		return
	_gd_check_portal()


func _gd_check_portal() -> void:
	if portal_lock > 0.0:
		return
	var c := center()
	for p in portals_on_map():
		var r: Array = p["rect"]
		if c.x >= float(r[0]) and c.x < float(r[0] + r[2]) and c.y >= float(r[1]) and c.y < float(r[1] + r[3]):
			var leg: Dictionary = route_legs[route_index]
			_load_map(int(p["target_map"]), Vector2(p["spawn"][0], p["spawn"][1]))
			portal_uses += 1
			portal_lock = 0.5
			if bool(leg.get("expect_portal", false)):
				_complete_leg(false)
			return


func _check_chests() -> void:
	if _rust != null:
		_sync()
		_rust.call("check_chests")
		_pull()
		return
	_gd_check_chests()


func _gd_check_chests() -> void:
	var c := center()
	for chest in chests_on_map():
		if bool(chest["taken"]):
			continue
		var cc: Vector2 = chest["center"]
		if c.distance_to(cc) < 28.0:
			chest_taken[chest["stable_id"]] = true
			flags["FLAG_KEY"] = true  # chest 01-hutan:00 grants FLAG_KEY (bit 4)
			flags["key"] = true


func _load_map(index: int, pos: Vector2) -> void:
	if _rust != null:
		_sync()
		_rust.call("load_map", index, pos)
		_pull()
		return
	_gd_load_map(index, pos)


func _gd_load_map(index: int, pos: Vector2) -> void:
	map_index = index
	player_pos = pos
	path.clear()
	path_index = 0


func _complete_leg(advance := true) -> void:
	if _rust != null:
		_sync()
		_rust.call("complete_leg", advance)
		_pull()
		return
	_gd_complete_leg(advance)


func _gd_complete_leg(advance := true) -> void:
	if route_legs.is_empty():
		return
	station = str(route_legs[route_index]["name"])
	station_index += 1
	route_index += 1
	if route_index >= route_legs.size():
		route_index = 0
		route_loops += 1
		flags.erase("FLAG_KEY")  # replay loop: gate closes again
		flags.erase("key")
		chest_taken.clear()
	_start_leg()


func reset_route(full := true) -> void:
	if _rust != null:
		_sync()
		_rust.call("reset_route", full)
		_pull()
		return
	_gd_reset_route(full)


func _gd_reset_route(full := true) -> void:
	if full:
		_load_map(0, Vector2(maps[0]["spawn"][0], maps[0]["spawn"][1]))
		flags.clear()
		chest_taken.clear()
		portal_uses = 0
		route_loops = 0
		station_index = 0
		station = "kampung-spawn"
	route_index = 0
	portal_lock = 0.0
	stuck_time = 0.0
	_start_leg()


# --- QA state ------------------------------------------------------------

func get_state() -> Dictionary:
	if _rust != null:
		_sync()
		return _rust.call("get_state")
	return _gd_get_state()


func _gd_get_state() -> Dictionary:
	return {
		"map": map_index,
		"map_name": map_name(),
		"player_x": player_pos.x,
		"player_y": player_pos.y,
		"center_x": center().x,
		"center_y": center().y,
		"tile_x": int(player_pos.x) / TILE,
		"tile_y": int(player_pos.y) / TILE,
		"station": station,
		"station_index": station_index,
		"route_index": route_index,
		"route_loops": route_loops,
		"portal_uses": portal_uses,
		"auto_route": auto_route,
		"path_index": path_index,
		"path_size": path.size(),
		"key_flag": bool(flags.get("FLAG_KEY", false)),
		"map_w": int(map_def()["w"]),
		"map_h": int(map_def()["h"]),
	}


func route_leg_names() -> Array[String]:
	if _rust != null:
		_sync()
		var out: Array[String] = []
		out.assign(_rust.call("route_leg_names"))
		return out
	return _gd_route_leg_names()


func _gd_route_leg_names() -> Array[String]:
	var names: Array[String] = []
	for leg in route_legs:
		names.append(str(leg["name"]))
	return names

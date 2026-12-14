extends Node
## Headless parity verification for the Phase 3 renderer A/B proof.
##
## Verifies, independently of the renderers' own code paths:
## 1. legacy map contract: 16px tiles, spawn, size
## 2. collision: solid tiles {1,6}, out-of-bounds solid, gates blocked until
##    FLAG_KEY, and the legacy 12x12 collision box [pos+2 .. pos+13.9]
## 3. actor pivot: both renderers anchor every actor at the SAME feet pivot
##    (cell center + 8 on Y / Z) with the same sprite offset
## 4. player pivot and camera target in both renderers
## 5. the scripted Kampung/Hutan route actually completes a full loop
##
## Port ke Rust (gdext): VvParityCheck memegang referensi tabrakan independen
## dan proyeksi anchor 3D; scene, node lookup dan pembukuan _expect tetap di
## sini. Bila ekstensi tidak dimuat, fungsi jatuh ke implementasi GDScript
## asli (_gd).

const ABWorldSim = preload("res://scripts/render_ab/world_sim.gd")
const Renderer2D = preload("res://scripts/render_ab/renderer_2d.gd")
const Renderer3D = preload("res://scripts/render_ab/renderer_3d.gd")

const MAPS_PATH := "res://data/legacy/v1/maps.json"
const ENTITIES_PATH := "res://data/legacy/v1/entities.json"

var failures: Array[String] = []
var checks := 0


func _ready() -> void:
	var sim: RefCounted = ABWorldSim.new()
	var raw_maps: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MAPS_PATH))
	var raw_entities: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ENTITIES_PATH))
	_check_map_contract(sim, raw_maps)
	_check_collision(sim, raw_maps, raw_entities)
	_check_actor_pivots(sim)
	_check_render_fx(sim)
	_check_route_legs(sim)
	_check_route_runs(sim)
	print("PARITY RESULT: %d checks, %d failures" % [checks, failures.size()])
	for f in failures:
		print("  FAIL ", f)
	if failures.is_empty():
		print("PARITY OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _expect(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)


func _check_map_contract(sim: RefCounted, raw: Dictionary) -> void:
	for i in [0, 1]:
		sim._load_map(i, Vector2(sim.maps[i]["spawn"][0], sim.maps[i]["spawn"][1]))
		var m: Dictionary = raw["maps"][i]
		_expect(sim.map_size() == Vector2i(int(m["w"]) * 16, int(m["h"]) * 16), "map %d pixel size" % i)
		_expect(sim.player_pos == Vector2(m["spawn"][0], m["spawn"][1]), "map %d spawn pivot" % i)
		_expect(sim.center() == sim.player_pos + Vector2(8, 8), "map %d center = pos + 8" % i)


func _check_collision(sim: RefCounted, raw: Dictionary, ents: Dictionary) -> void:
	for i in [0, 1]:
		sim._load_map(i, Vector2(sim.maps[i]["spawn"][0], sim.maps[i]["spawn"][1]))
		sim.flags.clear()
		var m: Dictionary = raw["maps"][i]
		var w := int(m["w"])
		var h := int(m["h"])
		var tiles: Array = m["tiles"]
		var mismatch := 0
		for ty in range(h):
			for tx in range(w):
				var t := int(tiles[ty * w + tx])
				var expect_solid := t == 1 or t == 6
				if sim.is_solid_tile(tx, ty) != expect_solid:
					mismatch += 1
		_expect(mismatch == 0, "map %d solid tile mismatch %d" % [i, mismatch])
		_expect(sim.is_solid_tile(-1, 0) and sim.is_solid_tile(0, -1) and sim.is_solid_tile(w, h), "map %d out-of-bounds solid" % i)
		# Independent box check at tile centers.
		var box_bad := 0
		for ty in range(0, h, 7):
			for tx in range(0, w, 7):
				var p := Vector2(tx * 16 + 8, ty * 16 + 8)
				var expected := _ref_hits(p, w, h, tiles, i, ents, {})
				if sim.hits_wall(p) != expected:
					box_bad += 1
		_expect(box_bad == 0, "map %d collision box mismatch %d" % [i, box_bad])
		# Gates: closed unless the required flag is set.
		for g in ents.get("gates", []):
			if int(g["map"]) != i:
				continue
			var r: Array = g["rect_px"]
			var gp := Vector2(float(r[0]) + float(r[2]) * 0.5, float(r[1]) + float(r[3]) * 0.5)
			_expect(sim.is_solid_point(gp.x, gp.y), "map %d gate closed blocks" % i)
			sim.flags["FLAG_KEY"] = true
			_expect(not sim.is_solid_point(gp.x, gp.y), "map %d gate open after FLAG_KEY" % i)
			sim.flags.clear()


func _ref_hits(p: Vector2, w: int, h: int, tiles: Array, map_idx: int, ents: Dictionary, flags: Dictionary) -> bool:
	if ClassDB.class_exists("VvParityCheck"):
		return ClassDB.class_call_static("VvParityCheck", "ref_hits", p, w, h, tiles, map_idx, ents, flags)
	return _gd_ref_hits(p, w, h, tiles, map_idx, ents, flags)


func _gd_ref_hits(p: Vector2, w: int, h: int, tiles: Array, map_idx: int, ents: Dictionary, flags: Dictionary) -> bool:
	var corners := [p + Vector2(2, 2), p + Vector2(13.9, 2), p + Vector2(2, 13.9), p + Vector2(13.9, 13.9)]
	for c in corners:
		var tx := int(floor(c.x / 16.0))
		var ty := int(floor(c.y / 16.0))
		if tx < 0 or ty < 0 or tx >= w or ty >= h:
			return true
		var t := int(tiles[ty * w + tx])
		if t == 1 or t == 6:
			return true
		for g in ents.get("gates", []):
			if int(g["map"]) != map_idx:
				continue
			if bool(flags.get("FLAG_KEY", false)):
				continue
			var r: Array = g["rect_px"]
			if c.x >= float(r[0]) and c.x < float(r[0] + r[2]) and c.y >= float(r[1]) and c.y < float(r[1] + r[3]):
				return true
	return false


func _check_actor_pivots(sim: RefCounted) -> void:
	var r2: Node2D = Renderer2D.new()
	add_child(r2)
	var r3: Node3D = Renderer3D.new()
	add_child(r3)
	for map_idx in [0, 1]:
		sim._load_map(map_idx, Vector2(sim.maps[map_idx]["spawn"][0], sim.maps[map_idx]["spawn"][1]))
		r2.build(sim)
		r3.build(sim)
		r2.sync(0.016)
		r3.sync(0.016)
		var actors: Array = sim.actors_on_map()
		_expect(not actors.is_empty(), "map %d has actors" % map_idx)
		for a in actors:
			var sid: String = a["stable_id"]
			var c: Vector2 = a["center"]
			var anchor2: Vector2 = Vector2(c.x, c.y + 8)
			var anchor3: Vector3 = Vector3(c.x, 0, c.y + 8)
			var n2: Node2D = r2.actor_nodes.get(sid)
			var n3: Node3D = r3.actor_nodes.get(sid)
			_expect(n2 != null and n3 != null, "actor %s exists in both renderers" % sid)
			if n2 == null or n3 == null:
				continue
			_expect(n2.position.is_equal_approx(anchor2), "2D anchor %s %s != %s" % [sid, str(n2.position), str(anchor2)])
			_expect(Vector2(n3.position.x, n3.position.z).is_equal_approx(anchor3_xz(anchor3)) and is_zero_approx(n3.position.y),
				"3D anchor %s %s != %s" % [sid, str(n3.position), str(anchor3)])
			var s2 := _find_2d_sprite(n2)
			var s3 := _find_3d_sprite(n3)
			_expect(s2 != null and s2.offset.is_equal_approx(Vector2(0, -8)), "2D sprite offset %s" % sid)
			_expect(s3 != null and s3.offset.is_equal_approx(Vector2(0, 8)) and is_equal_approx(s3.pixel_size, 1.0), "3D sprite offset/pixel_size %s" % sid)
		# Player pivot + camera target parity.
		var c: Vector2 = sim.center()
		_expect(r2.player_node.position.is_equal_approx(Vector2(c.x, c.y + 8)), "2D player anchor map %d" % map_idx)
		_expect(Vector2(r3.player_node.position.x, r3.player_node.position.z).is_equal_approx(Vector2(c.x, c.y + 8)) and is_zero_approx(r3.player_node.position.y),
			"3D player anchor map %d" % map_idx)
		_expect(r2.camera.position.is_equal_approx(sim.camera_target().round()), "2D camera target map %d" % map_idx)
		var cam_target: Vector3 = r3.camera.position + (-r3.camera.transform.basis.z) * r3.CAM_DIST
		_expect(Vector2(cam_target.x, cam_target.z).is_equal_approx(sim.camera_target()), "3D camera target map %d (%s)" % [map_idx, str(cam_target)])
	r2.queue_free()
	r3.queue_free()


func anchor3_xz(v: Vector3) -> Vector2:
	if ClassDB.class_exists("VvParityCheck"):
		return ClassDB.class_call_static("VvParityCheck", "anchor3_xz", v)
	return _gd_anchor3_xz(v)


func _gd_anchor3_xz(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _find_2d_sprite(n: Node) -> Sprite2D:
	for ch in n.get_children():
		if ch is Sprite2D and is_equal_approx((ch as Sprite2D).offset.y, -8.0):
			return ch
	return null


func _find_3d_sprite(n: Node) -> Sprite3D:
	for ch in n.get_children():
		if ch is Sprite3D:
			return ch
	return null


func _check_render_fx(sim: RefCounted) -> void:
	var r2: Node2D = Renderer2D.new()
	add_child(r2)
	var r3: Node3D = Renderer3D.new()
	add_child(r3)
	sim._load_map(1, Vector2(sim.maps[1]["spawn"][0], sim.maps[1]["spawn"][1]))
	r2.build(sim)
	r3.build(sim)
	# Foreground/canopy fade when the player walks under a canopy.
	var spot: Vector2 = r2.CANOPY_SPOTS[0]
	sim.player_pos = spot - Vector2(8, 8)
	for i in range(30):
		r2.sync(0.1)
		r3.sync(0.1)
	_expect(r2.canopy_sprites[0].modulate.a < 0.9, "2D canopy fades under player (%.2f)" % r2.canopy_sprites[0].modulate.a)
	_expect(r3.canopy_mats[0].albedo_color.a < 0.9, "3D canopy fades under player (%.2f)" % r3.canopy_mats[0].albedo_color.a)
	# Animated water materials exist in both renderers.
	_expect(r2.water.material is ShaderMaterial, "2D water uses animated shader")
	_expect(r3.water_mi.material_override is ShaderMaterial, "3D water uses animated shader")
	# Local crystal light/glow in both renderers.
	_expect(r2.crystal_node != null, "2D crystal light node exists")
	_expect(r3.crystal_light != null, "3D crystal OmniLight3D exists")
	r2.queue_free()
	r3.queue_free()


func _check_route_legs(sim: RefCounted) -> void:
	var names := {}
	for leg in sim.route_legs:
		var n := str(leg["name"])
		_expect(not names.has(n), "route station name unique: " + n)
		names[n] = true
		var goal: Vector2i = leg["goal"]
		_expect(not sim.is_solid_tile(goal.x, goal.y) or goal == Vector2i(11, 47), "route goal walkable %s" % n)


func _check_route_runs(sim: RefCounted) -> void:
	sim.reset_route(true)
	sim.auto_route = true
	var reached_order: Array[String] = []
	var max_steps := 60 * 180  # up to 180 simulated seconds
	for i in range(max_steps):
		sim.step(1.0 / 60.0)
		if sim.station_index > reached_order.size() and reached_order.size() < sim.route_legs.size():
			reached_order.append(sim.station)
		if sim.route_loops >= 1:
			break
	sim.auto_route = false
	var st: Dictionary = sim.get_state()
	_expect(sim.route_loops >= 1, "route completes a full loop (loops=%d station=%s idx=%d map=%d pos=%.0f,%.0f)" % [
		sim.route_loops, st["station"], st["station_index"], st["map"], st["player_x"], st["player_y"]])
	_expect(reached_order.size() == sim.route_legs.size(), "route reached all %d stations (got %d: %s)" % [
		sim.route_legs.size(), reached_order.size(), str(reached_order)])
	_expect(sim.portal_uses >= 2, "route uses portals (uses=%d)" % sim.portal_uses)

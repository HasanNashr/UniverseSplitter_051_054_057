extends SceneTree
## Headless test suite for the Phase 4 world systems.
##
## Run:
##   godot --headless --path . -s tests/world/run_tests.gd
##
## Covers: legacy contract queries, 12x12 collision, 8-direction movement and
## sprint math, the seeded legacy movement trace (golden parity), camera rules,
## NPC dialogue/flags, chest/gate, minimap encoding, save round-trip, resize math
## and the full normal route Kampung -> Kakek -> portal -> Hutan.

const WorldDefs = preload("res://scripts/world/world_defs.gd")
const WorldState = preload("res://scripts/world/world_state.gd")
const WorldController = preload("res://scripts/world/world_controller.gd")
const PlayerMover = preload("res://scripts/world/player_mover.gd")
const Minimap = preload("res://scripts/world/minimap.gd")
const WorldView = preload("res://scripts/world/world_view.gd")
const RustBridge = preload("res://core/rust_bridge.gd")

const TRACE_PATH := "res://data/legacy/v1/traces/movement.seed1.json"

var passed := 0
var failed := 0
var _current := ""


func _init() -> void:
	_test_defs()
	_test_collision()
	_test_movement_math()
	_test_golden_trace()
	_test_stamina()
	_test_camera()
	_test_npc_dialogue_flags()
	_test_chest_gate()
	_test_minimap()
	_test_state_roundtrip()
	_test_resize_math()
	_test_normal_route()
	_test_region_contract()
	_test_region_reachability()
	_test_region_routes()
	_test_gates()
	_test_phase9_puzzles()
	_test_basis_bridge_world()
	_test_markov_world()
	_test_bab45_persistence()
	_test_side_quest_and_boss()
	_test_save_reload_no_drift()
	_test_full_story_checkpoints()
	_test_entity_scenes()
	_test_atmosphere_presets()
	_test_footstep_surfaces()
	_test_region_environment()
	_test_party_battle_frames()
	print("")
	print("WORLD TESTS: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _begin(name: String) -> void:
	_current = name


func _check(cond: bool, what: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("FAIL [%s] %s" % [_current, what])


func _check_near(actual: float, expected: float, tol: float, what: String) -> void:
	if absf(actual - expected) <= tol:
		passed += 1
	else:
		failed += 1
		print("FAIL [%s] %s: actual=%f expected=%f tol=%f" % [_current, what, actual, expected, tol])


func _check_eq(actual: Variant, expected: Variant, what: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		print("FAIL [%s] %s: actual=%s expected=%s" % [_current, what, str(actual), str(expected)])


# --- 1. Legacy contract --------------------------------------------------

func _test_defs() -> void:
	_begin("defs")
	var defs := WorldDefs.new()
	_check(defs.map_count() == 8, "8 maps in the contract")
	_check(defs.map_size_tiles(0) == Vector2i(64, 48), "Kampung is 64x48 tiles")
	_check(defs.map_size_tiles(1) == Vector2i(160, 160), "Hutan is 160x160 tiles")
	_check(defs.spawn(0) == Vector2(112, 96), "Kampung spawn (112,96)")
	_check(defs.spawn(1) == Vector2(112, 24), "Hutan spawn (112,24)")
	_check(defs.map_pixel_size(0) == Vector2i(1024, 768), "Kampung pixel size")
	_check(not defs.is_solid_tile(0, 7, 6), "spawn tile is walkable")
	_check(defs.tile_at(0, -1, 0) == 1, "out of bounds reads solid tile 1")

	var portals := defs.portals_on(0)
	_check(portals.size() == 1, "Kampung has one portal")
	if portals.size() == 1:
		var r: Array = portals[0]["rect"]
		_check(r.size() == 4, "south portal rect has 4 values")
		_check_near(float(r[0]), 160.0, 0.001, "portal x")
		_check_near(float(r[1]), 752.0, 0.001, "portal y")
		_check_near(float(r[2]), 32.0, 0.001, "portal w")
		_check_near(float(r[3]), 16.0, 0.001, "portal h")
		_check(int(portals[0]["target_map"]) == 1, "south portal targets Hutan")
		_check(Vector2(portals[0]["spawn"][0], portals[0]["spawn"][1]) == Vector2(112, 24), "portal spawn (112,24)")

	var kakek := defs.npc_by_stable_id("npc:00-kampung-vektor:00-kakek-vektor")
	_check(not kakek.is_empty(), "Kakek exists")
	_check(Vector2(kakek["position"][0], kakek["position"][1]) == Vector2(64, 64), "Kakek position (64,64)")
	_check(defs.dialogue_pages(str(kakek["dialogue_id"])).size() == 4, "Kakek has 4 dialogue pages")
	_check(defs.dialogue_speaker(str(kakek["dialogue_id"])) == "Kakek Vektor", "Kakek speaker")

	var gates := defs.gates_on(1)
	_check(gates.size() == 1, "Hutan has one gate")
	if gates.size() == 1:
		_check(not defs.gate_open(gates[0], 0), "gate closed without FLAG_KEY")
		_check(defs.gate_open(gates[0], 4), "gate open with FLAG_KEY")

	_check(defs.main_quest_text(0) == "Bicaralah dengan Kakek Vektor di Kampung Vektor.", "quest default stage")
	_check(defs.main_quest_text(1) == "Cari Kunci Danau di peti tua hutan selatan.", "quest after Kakek")
	_check(defs.main_quest_text(1 | 4) == "Buka gerbang timur hutan, lalu cari Kristal di Gua Proyeksi.", "quest after key")
	_check(defs.main_quest_text(2) == "Selesai: Kristal Proyeksi telah ditemukan.", "quest ending wins priority")
	_check(defs.minimap_value(1) == 1 and defs.minimap_value(6) == 2 and defs.minimap_value(0) == 0, "minimap encoding {1:1,6:2,other:0}")


# --- 2. Collision --------------------------------------------------------

func _test_collision() -> void:
	_begin("collision")
	var defs := WorldDefs.new()
	var solid := func(px: float, py: float) -> bool:
		var tx := int(floor(px / 16.0))
		var ty := int(floor(py / 16.0))
		return defs.is_solid_tile(0, tx, ty)
	_check(not PlayerMover.hits_wall(Vector2(112, 96), solid), "spawn box is free")
	_check(PlayerMover.hits_wall(Vector2(-10, 0), solid), "out of bounds blocks")
	# Find a solid tile in map 0 and place the box inside it.
	var found := false
	for ty in range(48):
		for tx in range(64):
			if defs.is_solid_tile(0, tx, ty):
				found = true
				_check(PlayerMover.hits_wall(Vector2(tx * 16, ty * 16), solid), "solid tile blocks at %d,%d" % [tx, ty])
				break
		if found:
			break
	_check(found, "map 0 has solid tiles")
	# Axis slide: wall on the lower Y edge only blocks Y, never X.
	var floor_only := func(_px: float, py: float) -> bool: return py >= 20.0
	var moved := PlayerMover.move_with_collision(Vector2.ZERO, Vector2(10, 10), floor_only)
	_check_near(moved.x, 10.0, 0.0001, "blocked Y still moves X")
	_check_near(moved.y, 0.0, 0.0001, "Y blocked by wall")


# --- 3. Movement math ----------------------------------------------------

func _test_movement_math() -> void:
	_begin("movement")
	_check(PlayerMover.dir_from_mask(0) == Vector2.ZERO, "no input")
	_check(PlayerMover.dir_from_mask(5) == Vector2(-1, -1), "up+left mask")
	var v := PlayerMover.velocity(Vector2(1, 0), false)
	_check_near(v.length(), 0.9, 0.0001, "walk speed 0.9")
	v = PlayerMover.velocity(Vector2(1, 0), true)
	_check_near(v.length(), 1.5, 0.0001, "sprint speed 1.5")
	var diag := PlayerMover.velocity(Vector2(1, 1), false)
	_check_near(diag.length(), 0.9, 0.0001, "diagonal is normalized")
	_check_near(absf(diag.x), absf(diag.y), 0.0001, "diagonal components equal")
	var eight := PlayerMover.velocity(Vector2(-1, 1), true)
	_check_near(eight.length(), 1.5, 0.0001, "8-dir sprint normalized")


# --- 4. Golden movement trace -------------------------------------------

func _test_golden_trace() -> void:
	_begin("golden-trace")
	var defs := WorldDefs.new()
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(TRACE_PATH))
	if not (raw is Dictionary):
		_check(false, "trace loads")
		return
	var trace: Dictionary = raw
	var setup: Dictionary = trace["setup"]
	var pos := Vector2(float(setup["position"][0]), float(setup["position"][1]))
	var stamina := 100.0
	var sprinting := false
	var solid := func(px: float, py: float) -> bool:
		var tx := int(floor(px / 16.0))
		var ty := int(floor(py / 16.0))
		return defs.is_solid_tile(int(setup["map"]), tx, ty)
	var max_dx := 0.0
	var max_dy := 0.0
	var max_ds := 0.0
	var bad_frames := 0
	var frames: Array = trace["frames"]
	for frame in frames:
		var mask := int(frame[1])
		var dir := PlayerMover.dir_from_mask(mask)
		var st := PlayerMover.tick_stamina(stamina, (mask & PlayerMover.BTN_SPRINT) != 0 and dir != Vector2.ZERO, sprinting)
		stamina = float(st["stamina"])
		sprinting = bool(st["sprinting"])
		var vel := PlayerMover.velocity(dir, sprinting)
		pos = PlayerMover.move_with_collision(pos, vel, solid)
		var ex := float(frame[2]) / 1000.0
		var ey := float(frame[3]) / 1000.0
		var es := float(frame[4]) / 1000.0
		max_dx = maxf(max_dx, absf(pos.x - ex))
		max_dy = maxf(max_dy, absf(pos.y - ey))
		max_ds = maxf(max_ds, absf(stamina - es))
		if absf(pos.x - ex) > 0.02 or absf(pos.y - ey) > 0.02:
			bad_frames += 1
	_check(bad_frames == 0, "360 frames match the legacy trace (max dx=%.4f dy=%.4f, bad=%d)" % [max_dx, max_dy, bad_frames])
	_check(max_ds <= 0.001, "stamina matches the legacy trace (max ds=%.6f)" % max_ds)
	var fin: Dictionary = trace["final"]
	_check_near(pos.x, float(fin["x"]), 0.02, "final x")
	_check_near(pos.y, float(fin["y"]), 0.02, "final y")
	_check_near(stamina, float(fin["stamina"]), 0.001, "final stamina")


# --- 5. Stamina ----------------------------------------------------------

func _test_stamina() -> void:
	_begin("stamina")
	var st := PlayerMover.tick_stamina(100.0, true, false)
	_check(bool(st["sprinting"]), "sprint starts at full stamina")
	_check_near(float(st["stamina"]), 99.85, 0.0001, "sprint drains 0.15")
	st = PlayerMover.tick_stamina(7.9, true, false)
	_check(not bool(st["sprinting"]), "cannot start sprint below 8")
	_check_near(float(st["stamina"]), 8.0, 0.0001, "regenerates 0.1")
	st = PlayerMover.tick_stamina(0.05, true, true)
	_check(bool(st["sprinting"]), "continues sprint while stamina > 0")
	st = PlayerMover.tick_stamina(0.0, true, true)
	_check(not bool(st["sprinting"]), "stops at zero stamina")
	st = PlayerMover.tick_stamina(50.0, false, false)
	_check_near(float(st["stamina"]), 50.1, 0.0001, "walking regenerates")
	st = PlayerMover.tick_stamina(99.95, false, false)
	_check_near(float(st["stamina"]), 100.0, 0.0001, "stamina caps at 100")


# --- 6. Camera ----------------------------------------------------------

func _test_camera() -> void:
	_begin("camera")
	var map := Vector2(1024, 768)
	_check(PlayerMover.camera_target(Vector2(8, 8), map) == Vector2(0, 0), "clamps to top-left")
	_check(PlayerMover.camera_target(Vector2(500, 400), map) == Vector2(380, 320), "follows at centre")
	_check(PlayerMover.camera_target(Vector2(1020, 760), map) == Vector2(784, 608), "clamps to bottom-right")
	var followed := PlayerMover.camera_follow(Vector2(0, 0), Vector2(100, 100))
	_check_near(followed.x, 18.0, 0.0001, "0.18 lerp")
	var snapped := PlayerMover.camera_follow(Vector2(10, 10), Vector2(10.2, 10))
	_check(snapped == Vector2(10.2, 10), "snaps within 0.4 px")


# --- 7. NPC dialogue and flags -----------------------------------------

func _test_npc_dialogue_flags() -> void:
	_begin("npc-dialogue")
	var defs := WorldDefs.new()
	var state := WorldState.new()
	var ctl := WorldController.new()
	ctl.setup(defs, state)
	ctl.reset_world()
	# Stand south of Kakek (tile 4,5): centres are 16 px apart.
	ctl.enter_map(0, Vector2(64, 80))
	ctl.fixed_tick()
	_check(str(ctl.nearest.get("kind", "")) == "npc", "Kakek is the nearest target")
	_check(str(ctl.nearest.get("name", "")) == "Kakek Vektor", "target is Kakek")
	ctl.interact()
	_check(ctl.dialogue_active, "dialogue opens")
	_check(ctl.dialogue_pages.size() == 4, "4 pages")
	for i in range(4):
		ctl.advance_dialogue()
	_check(not ctl.dialogue_active, "dialogue closes")
	_check(state.has_flag_name("FLAG_QUEST"), "Kakek sets FLAG_QUEST")
	_check(ctl.objective_text() == "Cari Kunci Danau di peti tua hutan selatan.", "objective advances")
	# Dialogue freezes movement.
	ctl.open_dialogue("dlg:npc:00-kampung-vektor:00", "npc:00-kampung-vektor:00-kakek-vektor")
	var before := state.player_pos
	ctl.external_mask = PlayerMover.BTN_RIGHT
	for i in range(10):
		ctl.fixed_tick()
	_check(state.player_pos == before, "movement frozen during dialogue")
	ctl.advance_dialogue()
	ctl.advance_dialogue()
	ctl.advance_dialogue()
	ctl.advance_dialogue()
	ctl.external_mask = -1
	ctl.free()


# --- 8. Chest and gate ---------------------------------------------------

func _test_chest_gate() -> void:
	_begin("chest-gate")
	var defs := WorldDefs.new()
	var state := WorldState.new()
	var ctl := WorldController.new()
	ctl.setup(defs, state)
	ctl.reset_world()
	ctl.enter_map(1, Vector2(32, 112))
	for i in range(3):
		ctl.fixed_tick()
	_check(not ctl.nearest.is_empty(), "chest is nearest")
	_check(str(ctl.nearest.get("kind", "")) == "chest", "target is the chest")
	_check(ctl.closed_gate_at(216, 120), "gate blocks before the key")
	ctl.interact()
	_check(state.has_flag_name("FLAG_KEY"), "chest grants FLAG_KEY")
	_check(state.chest_taken.has("chest:01-hutan-titik:00"), "chest marked taken")
	_check(not ctl.closed_gate_at(216, 120), "gate opens with the key")
	_check(not state.set_flag_name("FLAG_KEY"), "flag re-set is a no-op")
	ctl.free()


# --- 9. Minimap ---------------------------------------------------------

func _test_minimap() -> void:
	_begin("minimap")
	var defs := WorldDefs.new()
	var map := Minimap.new()
	map.setup(defs)
	map.set_map(0)
	_check(map.size == Vector2(128, 96), "Kampung minimap 2x (128x96)")
	map.set_map(1)
	_check(map.size == Vector2(160, 160), "Hutan minimap 1x (160x160)")
	_check(defs.minimap_value(defs.tile_at(0, 0, 0)) == 1, "corner tile is a solid wall on the minimap")
	_check(defs.minimap_value(0) == 0, "grass encodes as ground")
	map.free()


# --- 10. World state round-trip -----------------------------------------

func _test_state_roundtrip() -> void:
	_begin("state-roundtrip")
	var state := WorldState.new()
	state.map_index = 1
	state.player_pos = Vector2(112, 24)
	state.facing = Vector2.UP
	state.stamina = 42.5
	state.flags = 1 | 4
	state.chest_taken["chest:01-hutan-titik:00"] = true
	state.visited[0] = true
	state.visited[1] = true
	state.add_clue("dlg:sign:01-hutan-titik:00", "peti di barat")
	state.portal_uses = 1
	state.ticks = 77
	var json_text := JSON.stringify(state.to_dict())
	var parsed: Dictionary = JSON.parse_string(json_text)
	var restored := WorldState.new()
	_check(restored.from_dict(parsed), "from_dict accepts the payload")
	_check(restored.map_index == 1, "map restored")
	_check(restored.player_pos == Vector2(112, 24), "position restored")
	_check(restored.flags == 5, "flags restored")
	_check(restored.chest_taken.has("chest:01-hutan-titik:00"), "chest restored")
	_check(restored.visited.has(0) and restored.visited.has(1), "visited restored")
	_check(restored.clues.size() == 1, "clue restored")
	_check(restored.ticks == 77, "ticks restored")
	_check(not restored.from_dict({}), "empty payload rejected")


# --- 11. Resize math ----------------------------------------------------

func _test_resize_math() -> void:
	_begin("resize")
	var a := PlayerMover.fit_rect(Vector2(1280, 720), Vector2(240, 160))
	_check(a.size == Vector2(1080, 720), "1280x720 fits height")
	_check(a.position == Vector2(100, 0), "1280x720 centred")
	var b := PlayerMover.fit_rect(Vector2(844, 390), Vector2(240, 160))
	_check_near(b.size.y, 390.0, 0.001, "844x390 fits height")
	_check_near(b.size.x / b.size.y, 1.5, 0.001, "aspect kept (844x390)")
	var c := PlayerMover.fit_rect(Vector2(390, 844), Vector2(240, 160))
	_check_near(c.size.x, 390.0, 0.001, "390x844 fits width")
	_check_near(c.size.x / c.size.y, 1.5, 0.001, "aspect kept (390x844)")
	_check_near(c.position.y, (844.0 - c.size.y) * 0.5, 0.001, "390x844 vertically centred")


# --- 12. Normal route Kampung -> Kakek -> portal -> Hutan ----------------

func _test_normal_route() -> void:
	_begin("normal-route")
	var defs := WorldDefs.new()
	var state := WorldState.new()
	var ctl := WorldController.new()
	ctl.setup(defs, state)
	ctl.reset_world()
	ctl.start_normal_route()
	var max_ticks := 60 * 600
	var ticks := 0
	while ticks < max_ticks and ctl.route_stage != "arrived" and ctl.route_stage != "stuck":
		ctl.fixed_tick()
		ticks += 1
	_check(ctl.route_stage == "arrived", "route arrives (stage=%s ticks=%d)" % [ctl.route_stage, ticks])
	_check(state.map_index == 1, "route ends in Hutan Titik")
	_check(state.player_pos.distance_to(Vector2(112, 24)) < 0.01, "arrival at exact portal spawn (112,24), got %s" % str(state.player_pos))
	_check(state.has_flag_name("FLAG_QUEST"), "Kakek was talked to")
	_check(state.portal_uses == 1, "one portal use")
	_check(state.visited.has(0) and state.visited.has(1), "both regions visited")
	# The route must have crossed the village: more than one screen.
	_check(ticks > 120, "route took real movement (%d ticks)" % ticks)
	ctl.free()


# =========================================================================
# Phase 9 - all eight regions, story content, gates, boss, no drift
# =========================================================================

func _fresh_world() -> Array:
	var defs := WorldDefs.new()
	var state := WorldState.new()
	var ctl := WorldController.new()
	ctl.setup(defs, state)
	ctl.reset_world()
	ctl.encounters_enabled = false
	return [defs, state, ctl]


func _drain_dialogue(ctl: Node) -> void:
	var guard := 0
	while ctl.dialogue_active and guard < 200:
		ctl.advance_dialogue()
		guard += 1


func _stand_near_npc(ctl: Node, defs: RefCounted, stable_id: String) -> void:
	var npc: Dictionary = defs.entity_by_stable_id("npcs", stable_id)
	var map_index := int(npc.get("map", 0))
	var tile: Array = npc["tile"]
	# Stand exactly on the NPC tile so proximity ties always pick this NPC.
	ctl.enter_map(map_index, Vector2(float(tile[0]) * 16.0, float(tile[1]) * 16.0))
	ctl.fixed_tick()


func _stand_near_tile(ctl: Node, defs: RefCounted, map_index: int, tile: Vector2i) -> void:
	# Tests teleport: standing on the exact tile guarantees < 24 px to the target
	# even when the tile itself is a prop/solid cell.
	ctl.enter_map(map_index, Vector2(float(tile.x) * 16.0, float(tile.y) * 16.0))
	ctl.fixed_tick()


func _walk_to(ctl: Node, goal: Vector2i, max_ticks: int, expect_portal := false) -> int:
	var start_map := int(ctl.state.map_index)
	ctl.route_to(goal)
	var ticks := 0
	while ticks < max_ticks:
		if expect_portal and int(ctl.state.map_index) != start_map:
			return ticks
		if ctl.route_remaining() == 0:
			break
		ctl.route_follow()
		ctl.fixed_tick()
		ticks += 1
	var target_center := Vector2(float(goal.x) * 16.0 + 8.0, float(goal.y) * 16.0 + 8.0)
	if ctl.player_center().distance_to(target_center) < 20.0:
		return ticks
	return -1


func _entity_tile(rec: Dictionary) -> Vector2i:
	if ClassDB.class_exists("VvWorldRunTests"):
		return ClassDB.class_call_static("VvWorldRunTests", "entity_tile", rec)
	return _gd_entity_tile(rec)


func _gd_entity_tile(rec: Dictionary) -> Vector2i:
	if rec.has("tile"):
		var t: Array = rec["tile"]
		return Vector2i(int(t[0]), int(t[1]))
	if rec.has("center"):
		var c: Array = rec["center"]
		return Vector2i(int(floor(float(c[0]) / 16.0)), int(floor(float(c[1]) / 16.0)))
	if rec.has("position"):
		var p: Array = rec["position"]
		return Vector2i(int(floor(float(p[0]) / 16.0)), int(floor(float(p[1]) / 16.0)))
	if rec.has("center_tile"):
		var ct: Array = rec["center_tile"]
		return Vector2i(int(ct[0]), int(ct[1]))
	if rec.has("patrol"):
		var a: Array = (rec["patrol"] as Dictionary).get("a", [0, 0])
		return Vector2i(int(floor(float(a[0]) / 16.0)), int(floor(float(a[1]) / 16.0)))
	return Vector2i(-1, -1)


func _entity_reachable(rec: Dictionary, reach: Dictionary) -> bool:
	if ClassDB.class_exists("VvWorldRunTests"):
		return ClassDB.class_call_static("VvWorldRunTests", "entity_reachable", rec, reach)
	return _gd_entity_reachable(rec, reach)


func _gd_entity_reachable(rec: Dictionary, reach: Dictionary) -> bool:
	var t := _gd_entity_tile(rec)
	if t.x < 0:
		return false
	if reach.has(t):
		return true
	for off in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if reach.has(t + off):
			return true
	return false


func _plate_tile(defs: RefCounted, map_index: int) -> Vector2i:
	if ClassDB.class_exists("VvWorldRunTests"):
		return ClassDB.class_call_static("VvWorldRunTests", "plate_tile", RustBridge.plain(defs.plates_on(map_index)))
	return _gd_plate_tile(defs, map_index)


func _gd_plate_tile(defs: RefCounted, map_index: int) -> Vector2i:
	var plates: Array = defs.plates_on(map_index)
	if plates.is_empty():
		return Vector2i(-1, -1)
	var t: Array = plates[0]["tile"]
	return Vector2i(int(t[0]), int(t[1]))


func _gate_blocks(defs: RefCounted, map_index: int, tile: Vector2i, flags: int, vg: bool, plate: bool) -> bool:
	if ClassDB.class_exists("VvWorldRunTests"):
		return ClassDB.class_call_static("VvWorldRunTests", "gate_blocks", RustBridge.plain(defs.gates_on(map_index)), map_index, tile, flags, vg, plate)
	return _gd_gate_blocks(defs, map_index, tile, flags, vg, plate)


func _gd_gate_blocks(defs: RefCounted, map_index: int, tile: Vector2i, flags: int, vg: bool, plate: bool) -> bool:
	var center := Vector2(float(tile.x) * 16.0 + 8.0, float(tile.y) * 16.0 + 8.0)
	for g in defs.gates_on(map_index):
		var open := true
		var req: Variant = g.get("requires_flag")
		if req is Dictionary and (req as Dictionary).get("name") != null and str((req as Dictionary).get("name")) != "":
			open = (flags & int((req as Dictionary).get("bit", 0))) != 0
		elif map_index == 2:
			open = plate
		elif map_index == 5:
			open = vg
		if open:
			continue
		var r: Array = g["rect_px"]
		if center.x >= float(r[0]) and center.x < float(r[0] + r[2]) and center.y >= float(r[1]) and center.y < float(r[1] + r[3]):
			return true
	return false


func _reachable_tiles(defs: RefCounted, map_index: int, flags: int, vg: bool, plate: bool) -> Dictionary:
	if ClassDB.class_exists("VvWorldRunTests"):
		var size: Vector2i = defs.map_size_tiles(map_index)
		var spawn_px: Vector2 = defs.spawn(map_index)
		var start := Vector2i(int(spawn_px.x / 16.0), int(spawn_px.y / 16.0))
		var solid: Array = []
		for y in size.y:
			for x in size.x:
				solid.append(defs.is_solid_tile(map_index, x, y))
		return ClassDB.class_call_static("VvWorldRunTests", "reachable_tiles", size, start,
			RustBridge.plain(solid), RustBridge.plain(defs.gates_on(map_index)), map_index, flags, vg, plate)
	return _gd_reachable_tiles(defs, map_index, flags, vg, plate)


func _gd_reachable_tiles(defs: RefCounted, map_index: int, flags: int, vg: bool, plate: bool) -> Dictionary:
	var size: Vector2i = defs.map_size_tiles(map_index)
	var spawn_px: Vector2 = defs.spawn(map_index)
	var start := Vector2i(int(spawn_px.x / 16.0), int(spawn_px.y / 16.0))
	var visited: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		for off in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt: Vector2i = cur + off
			if nxt.x < 0 or nxt.y < 0 or nxt.x >= size.x or nxt.y >= size.y:
				continue
			if visited.has(nxt):
				continue
			if defs.is_solid_tile(map_index, nxt.x, nxt.y):
				continue
			if _gd_gate_blocks(defs, map_index, nxt, flags, vg, plate):
				continue
			visited[nxt] = true
			queue.append(nxt)
	return visited


# --- 13. Whole contract ---------------------------------------------------

func _test_region_contract() -> void:
	_begin("region-contract")
	var defs := WorldDefs.new()
	_check(defs.map_count() == 8, "8 regions in the contract")
	var names := ["Kampung Vektor", "Hutan Titik", "Danau Titik", "Gua Proyeksi",
		"Reruntuhan Resonansi", "Menara Prisma", "Pasar Titik", "Pelabuhan Titik"]
	for i in range(8):
		_check(defs.map_name(i) == names[i], "region %d is %s" % [i, names[i]])
	var flat: Array = []
	for e in defs.graph_edges():
		flat.append([int(e[0]), int(e[1])])
	_check(flat == [[0, 1], [1, 2], [2, 3], [2, 6], [3, 4], [4, 5], [6, 7]], "world graph edges match legacy")
	_check(defs.all_entities("npcs").size() == 33, "33 NPCs")
	_check(defs.all_entities("signs").size() == 20, "20 signs")
	_check(defs.all_entities("chests").size() == 4, "4 chests")
	_check(defs.all_entities("portals").size() == 14, "14 portals")
	_check(defs.all_entities("gates").size() == 4, "4 gates")
	_check(defs.all_entities("enemies").size() == 24, "24 enemies")
	_check(defs.all_entities("trainers").size() == 9, "9 trainers")
	_check(defs.all_entities("plates").size() == 1, "1 plate")
	_check(defs.all_entities("crates").size() == 1, "1 crate")
	var missing := 0
	for kind in ["npcs", "signs", "chests"]:
		for rec in defs.all_entities(kind):
			var id := str(rec.get("dialogue_id", "")) if kind == "npcs" else str(rec.get("text_id", ""))
			if defs.dialogue_pages(id).is_empty():
				missing += 1
	_check(missing == 0, "every NPC/sign/chest has dialogue pages")
	_check(defs.dialogue_repeat_pages("dlg:npc:00-kampung-vektor:00").size() == 2, "Kakek has repeat pages")
	_check(not defs.side_quest_def().is_empty(), "side quest contract")
	_check(not defs.vector_gate_def().is_empty(), "vector gate contract")
	_check(not defs.forest_current_def().is_empty(), "forest current contract")
	_check(not defs.harbor_chart_def().is_empty(), "harbor chart contract")
	_check(str(defs.cutscene_east_def().get("completion_flag", "")) == "FLAG_CUTSCENE_EAST", "cutscene completion flag")
	for flag_name in ["FLAG_QUEST", "FLAG_ENDING", "FLAG_KEY", "FLAG_RELIC", "FLAG_TOKEN",
			"FLAG_BLESSING", "FLAG_SHELL", "FLAG_CUTSCENE_EAST"]:
		_check(defs.flag_bit(flag_name) != 0, "flag bit %s" % flag_name)


# --- 14. Reachability per region ------------------------------------------

func _test_region_reachability() -> void:
	_begin("region-reachability")
	var defs := WorldDefs.new()
	for m in range(8):
		var reach := _reachable_tiles(defs, m, 0, false, false)
		var reach_open := _reachable_tiles(defs, m, 0xFF, true, true)
		_check(reach.size() > 10, "region %d has walkable area (%d tiles)" % [m, reach.size()])
		for rec in defs.npcs_on(m):
			_check(_entity_reachable(rec, reach), "NPC %s reachable in region %d" % [rec.get("name", "?"), m])
		for rec in defs.signs_on(m):
			_check(_entity_reachable(rec, reach) or _entity_reachable(rec, reach_open),
				"sign %s reachable in region %d" % [rec.get("stable_id", "?"), m])
		for kind in ["portals", "chests", "enemies", "trainers", "plates", "crates"]:
			for rec in defs.entities_on(kind, m):
				_check(_entity_reachable(rec, reach_open),
					"%s %s reachable with gates open in region %d" % [kind, rec.get("stable_id", "?"), m])


# --- 15. Real movement route per region -----------------------------------

func _test_region_routes() -> void:
	_begin("region-routes")
	var made := _fresh_world()
	var defs: WorldDefs = made[0]
	var state: WorldState = made[1]
	var ctl: WorldController = made[2]
	state.flags = 0xFF
	state.stage.vg = true
	state.set_crate_tile(2, _plate_tile(defs, 2))
	for m in range(8):
		for portal in defs.portals_on(m):
			ctl.enter_map(m, defs.spawn(m))
			ctl.portal_lock = 0
			var ct: Array = portal["center_tile"]
			var goal := Vector2i(int(ct[0]), int(ct[1]))
			var ticks := _walk_to(ctl, goal, 80000, true)
			_check(ticks >= 0, "portal route %d -> %d arrives (%s ticks)" % [m, int(portal["target_map"]), str(ticks)])
	for m in range(8):
		for npc in defs.npcs_on(m):
			ctl.enter_map(m, defs.spawn(m))
			ctl.portal_lock = 1000000
			var goal: Vector2i = ctl._goal_near_npc(npc)
			var ticks := _walk_to(ctl, goal, 80000, false)
			_check(ticks >= 0, "NPC route %s in region %d (%s ticks)" % [npc.get("name", "?"), m, str(ticks)])
	ctl.free()


# --- 16. Gates ------------------------------------------------------------

func _test_gates() -> void:
	_begin("gates")
	var made := _fresh_world()
	var defs: WorldDefs = made[0]
	var state: WorldState = made[1]
	var ctl: WorldController = made[2]
	ctl.enter_map(1, defs.spawn(1))
	var g1: Dictionary = defs.gate_by_id(1, 1)
	_check(not ctl.gate_open(g1), "forest gate closed without the key")
	var r: Array = g1["rect_px"]
	_check(ctl.closed_gate_at(float(r[0]) + 4.0, float(r[1]) + 4.0), "forest gate blocks movement")
	state.set_flag_name("FLAG_KEY")
	_check(ctl.gate_open(g1), "forest gate opens with FLAG_KEY")
	_check(not ctl.closed_gate_at(float(r[0]) + 4.0, float(r[1]) + 4.0), "forest gate no longer blocks")
	ctl.enter_map(2, defs.spawn(2))
	var g2: Dictionary = defs.gate_by_id(2, 2)
	_check(not ctl.gate_open(g2), "lake gate closed without the crate")
	state.set_crate_tile(2, _plate_tile(defs, 2))
	_check(ctl.gate_open(g2), "lake gate opens with the crate on the plate")
	state.set_crate_tile(2, Vector2i(5, 8))
	_check(not ctl.gate_open(g2), "lake gate closes when the crate leaves")
	ctl.enter_map(5, defs.spawn(5))
	var g3: Dictionary = defs.gate_by_id(5, 3)
	_check(not ctl.gate_open(g3), "tower gate closed without vg")
	state.stage.vg = true
	_check(ctl.gate_open(g3), "tower gate opens with vg")
	ctl.enter_map(7, defs.spawn(7))
	var g7: Dictionary = defs.gate_by_id(7, 1)
	_check(not ctl.gate_open(g7), "cove gate closed without the blessing")
	state.set_flag_name("FLAG_BLESSING")
	_check(ctl.gate_open(g7), "cove gate opens with FLAG_BLESSING")
	ctl.free()


# --- 17. Educational puzzles ---------------------------------------------

func _test_phase9_puzzles() -> void:
	_begin("puzzles-9")
	var made := _fresh_world()
	var defs: WorldDefs = made[0]
	var state: WorldState = made[1]
	var ctl: WorldController = made[2]

	# Vector gate: far away rejected, near + wrong rejected, near + exact once.
	ctl.enter_map(0, defs.spawn(0))
	ctl.run_command("vg:4,5")
	_check(not state.stage.vg, "vector gate rejects far from the sign")
	ctl.enter_map(5, Vector2(12 * 16, 4 * 16))
	ctl.run_command("vg:1,1")
	_check(not state.stage.vg, "vector gate rejects a wrong resultant")
	ctl.run_command("vg:4,5")
	_check(state.stage.vg, "vector gate accepts the exact resultant near the sign")
	var coins_after_vg := int(state.stage.coins)
	ctl.run_command("vg:4,5")
	_check(int(state.stage.coins) == coins_after_vg, "vector gate cannot be solved twice")

	# Forest current: locked before reading, two currents, wrong free, reward once.
	_stand_near_tile(ctl, defs, 1, Vector2i(43, 20))
	ctl.run_command("fc:try")
	_check(int(state.stage.fc) == 0, "forest puzzle locked before reading the board")
	_stand_near_tile(ctl, defs, 1, Vector2i(40, 21))
	ctl.interact()
	_drain_dialogue(ctl)
	_check(int(state.stage.fc) == 1, "reading the board activates fc")
	_stand_near_tile(ctl, defs, 1, Vector2i(43, 20))
	var coins_before_fc := int(state.stage.coins)
	ctl.run_command("fc:0")
	ctl.run_command("fc:1")
	ctl.run_command("fc:try")
	_check(int(state.stage.fc) == 2, "correct current sum completes the puzzle")
	_check(int(state.stage.coins) == coins_before_fc + 20, "forest puzzle pays 20 once")
	ctl.run_command("fc:try")
	_check(int(state.stage.coins) == coins_before_fc + 20, "forest puzzle does not pay again")

	# Harbor chart: near the captain, exact dot, report only after the guard.
	_stand_near_npc(ctl, defs, "npc:07-pelabuhan-titik:04-kapten-perahu")
	ctl.run_command("chart:1")
	_check(not state.stage.chart, "harbor chart rejects a wrong dot")
	ctl.run_command("chart:2")
	_check(state.stage.chart, "harbor chart accepts the exact dot")
	ctl.run_command("report")
	_check(not state.stage.report, "harbor report blocked before the guard falls")
	ctl.free()


# --- 17b. Basis bridge (Bab 4) -------------------------------------------

func _test_basis_bridge_world() -> void:
	_begin("basis-bridge-world")
	var made := _fresh_world()
	var defs: WorldDefs = made[0]
	var state: WorldState = made[1]
	var ctl: WorldController = made[2]
	var director = ctl.director
	# The board anchor comes from the Hutan region scene when the layout is
	# wired (world_proof does; bare test harnesses fall back to the resource).
	var authored: Variant = defs.puzzle_point(1, "puzzle:basis-bridge")
	if authored is Vector2:
		_check_eq(director.basis_board_tile(), Vector2i(floori((authored as Vector2).x / 16.0), floori((authored as Vector2).y / 16.0)),
			"board tile follows the authored marker")
	else:
		var fallback: Vector2 = director.basis_data.board_fallback
		_check_eq(director.basis_board_tile(), Vector2i(floori(fallback.x / 16.0), floori(fallback.y / 16.0)),
			"board tile falls back to the resource position")
	var board: Vector2i = director.basis_board_tile()
	_stand_near_tile(ctl, defs, 1, board)
	_check_eq(ctl.puzzle_kind(), "basis", "F opens the basis puzzle at the board")
	# A parallel pair is rejected with det 0 and stays selected for feedback.
	ctl.run_command("basis_pair:0,1")
	_check_eq(state.basis_pair, [0, 1], "dependent pair stays selected")
	ctl.run_command("basis:3,1")
	_check(not state.basis_open, "coordinates without a valid pair do not open the bridge")
	ctl.run_command("basis_pair:2,3")
	_check_eq(state.basis_pair, [2, 3], "basis pair stored in the world state")
	var coins := int(state.stage.coins)
	_stand_near_tile(ctl, defs, 1, Vector2i(0, 0))
	ctl.run_command("basis:3,1")
	_check(not state.basis_open, "coordinates far from the board are rejected")
	_stand_near_tile(ctl, defs, 1, board)
	ctl.run_command("basis:1,3")
	_check(not state.basis_open, "swapped coordinates are rejected")
	ctl.run_command("basis:3,1")
	_check(state.basis_open, "c = (3,1) opens the bridge")
	_check(director.bridge_open(), "director reports the bridge open")
	_check(int(state.stage.coins) == coins + int(director.basis_data.reward_coins), "bridge pays its reward once")
	ctl.run_command("basis:3,1")
	_check(int(state.stage.coins) == coins + int(director.basis_data.reward_coins), "bridge cannot pay twice")
	# The water tiles under the bridge become walkable once it is open.
	var rect: Rect2i = director.basis_data.bridge_rect
	var cell := Vector2i(rect.position.x, rect.position.y)
	_check(defs.is_solid_tile(1, cell.x, cell.y), "bridge cells are water (solid) in the map data")
	_check(not ctl._is_solid_point(float(cell.x) * 16.0 + 8.0, float(cell.y) * 16.0 + 8.0), "open bridge is walkable")
	_check(ctl._walkable_tile(cell), "pathfinding crosses the open bridge")
	# Closing again (fresh state) restores the water collision.
	director.basis_bridge.from_dict({"basis_open": 0, "basis_pair": []})
	_check(ctl._is_solid_point(float(cell.x) * 16.0 + 8.0, float(cell.y) * 16.0 + 8.0), "closed bridge stays solid")
	ctl.free()


# --- 17c. Markov weather and stance (Bab 5) -------------------------------

func _test_markov_world() -> void:
	_begin("markov-world")
	var made := _fresh_world()
	var defs: WorldDefs = made[0]
	var state: WorldState = made[1]
	var ctl: WorldController = made[2]
	var director = ctl.director
	_check_eq(state.weather_index, 0, "weather starts clear")
	_stand_near_tile(ctl, defs, 0, Vector2i(10, 10))
	var map_before := int(state.map_index)
	ctl.run_command("weather:0.71")
	_check_eq(state.weather_index, 1, "roll 0.71 turns clear into drizzle")
	_check_eq(state.weather_turn, 1, "weather step counted")
	_check_eq(director.weather_label(), "Gerimis", "HUD label follows the weather state")
	ctl.run_command("weather:0.1")
	_check_eq(state.weather_index, 0, "roll 0.1 brings the drizzle back to clear")
	# Crossing a region advances the chain exactly once; a same-map teleport does not.
	var turn_before := int(state.weather_turn)
	ctl.enter_map(1, defs.spawn(1))
	_check_eq(state.weather_turn, turn_before + 1, "crossing a region advances the weather")
	ctl.enter_map(1, defs.spawn(1))
	_check_eq(state.weather_turn, turn_before + 1, "same-map teleport does not advance the weather")
	# Battle stance chain: enabled only for real field battles.
	ctl.start_battle({"kind": 0, "hp": 40, "stable_id": "enemy:01-hutan-titik:00", "trainer": false, "trainer_index": 0, "boss": false})
	var bs = ctl.battle_controller.state
	_check(bs.markov_enabled, "field battle enables the stance chain")
	var odds: Dictionary = bs.stance_odds()
	_check_near(float(odds.get("attack", 0.0)), 0.8, 1e-5, "first stance odds attack = 0.8")
	_check_near(float(odds.get("defend", 0.0)), 0.2, 1e-5, "first stance odds defend = 0.2")
	ctl.resolve_battle_auto()
	_check(not ctl.battle_active, "auto battle finishes")
	_check(state.battle_log_size() > 0, "battle stance log is stored under unique keys")
	var size := state.battle_log_size()
	# Resolving the same encounter log twice never appends duplicates.
	for key in state.battle_log.keys():
		_check(not state.record_battle_entry(str(key), {}), "unique key %s rejects a duplicate" % key)
	_check_eq(state.battle_log_size(), size, "log size unchanged after retried saves")
	_check_eq(map_before, 0, "weather checks did not move the world")
	ctl.free()


# --- 17d. Bab 4/5 save round-trip -----------------------------------------

func _test_bab45_persistence() -> void:
	_begin("bab45-persistence")
	var made := _fresh_world()
	var state: WorldState = made[1]
	var ctl: WorldController = made[2]
	state.basis_open = true
	state.basis_pair = []
	state.weather_index = 2
	state.weather_turn = 5
	state.record_battle_entry("enemy:1#1:1", {"turn": 1, "stance": 1})
	var payload: Dictionary = JSON.parse_string(JSON.stringify(ctl.save_payload()))
	var made2 := _fresh_world()
	var state2: WorldState = made2[1]
	var ctl2: WorldController = made2[2]
	_check(ctl2.load_payload(payload), "Bab 4/5 payload loads")
	_check(state2.basis_open, "basis bridge restored")
	_check_eq(state2.weather_index, 2, "weather index restored")
	_check_eq(state2.weather_turn, 5, "weather turn restored")
	_check(state2.battle_log.has("enemy:1#1:1"), "battle log restored")
	_check(ctl2.director.bridge_open(), "director rebuilt the open bridge after reload")
	_check(not state2.record_battle_entry("enemy:1#1:1", {"turn": 9}), "restored key still dedupes")
	ctl.free()
	ctl2.free()




func _test_side_quest_and_boss() -> void:
	_begin("side-quest-boss")
	var made := _fresh_world()
	var defs: WorldDefs = made[0]
	var state: WorldState = made[1]
	var ctl: WorldController = made[2]
	var boss: Dictionary = defs.entity_by_stable_id("enemies", "enemy:07-pelabuhan-titik:01")
	_check(not boss.is_empty(), "boss exists in the contract")
	_check(not ctl.director.enemy_spawn_allowed(boss), "boss hidden before the quest")
	_stand_near_npc(ctl, defs, "npc:07-pelabuhan-titik:05-penjaga-mercusuar")
	ctl.path_interact()
	_drain_dialogue(ctl)
	_check(int(state.stage.sq) == 1, "Bantu accepts the side quest")
	_check(ctl.director.enemy_spawn_allowed(boss), "boss spawns while the quest is active")
	ctl.start_battle({"kind": 6, "hp": int(boss.get("hp", 160)), "stable_id": "enemy:07-pelabuhan-titik:01",
		"trainer": false, "trainer_index": 0, "boss": true})
	var result: Dictionary = ctl.resolve_battle_auto()
	_check(str(result.get("outcome", "")) == "won", "boss battle won by the deterministic policy")
	_check(int(state.stage.sq) == 2, "boss defeat advances sq to boss_down")
	_check(state.enemy_cleared("enemy:07-pelabuhan-titik:01"), "boss bit is stored in e=")
	var coins := int(state.stage.coins)
	var tonics := int(state.stage.tonics)
	ctl.path_interact()
	_drain_dialogue(ctl)
	_check(int(state.stage.sq) == 3, "turn-in completes the side quest")
	_check(int(state.stage.coins) == coins + 25, "turn-in pays 25 coins")
	_check(int(state.stage.tonics) == tonics + 1, "turn-in pays one tonic")
	ctl.path_interact()
	_drain_dialogue(ctl)
	_check(int(state.stage.coins) == coins + 25, "turn-in cannot pay twice")
	ctl.free()


# --- 19. Save/reload and revisit drift -----------------------------------

func _test_save_reload_no_drift() -> void:
	_begin("no-drift")
	var made := _fresh_world()
	var defs: WorldDefs = made[0]
	var state: WorldState = made[1]
	var ctl: WorldController = made[2]
	for flag_name in ["FLAG_QUEST", "FLAG_KEY", "FLAG_RELIC", "FLAG_TOKEN", "FLAG_BLESSING", "FLAG_SHELL"]:
		state.set_flag_name(flag_name)
	state.mark_enemy_cleared("enemy:01-hutan-titik:00")
	state.mark_enemy_cleared("enemy:07-pelabuhan-titik:01")
	state.mark_trainer_cleared("trainer:01-hutan-titik:00")
	state.set_crate_tile(2, _plate_tile(defs, 2))
	state.stage.sq = 3
	state.stage.vg = true
	state.stage.fc = 2
	state.stage.chart = true
	state.stage.report = true
	state.stage.coins = 123
	state.stage.tonics = 7
	state.chest_taken["chest:01-hutan-titik:00"] = true
	state.add_clue("no-drift", "petunjuk")
	state.map_index = 3
	state.player_pos = Vector2(100, 100)
	var text := state.stage_state_text()
	var payload: Dictionary = ctl.save_payload()
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(payload))

	var made2 := _fresh_world()
	var defs2: WorldDefs = made2[0]
	var state2: WorldState = made2[1]
	var ctl2: WorldController = made2[2]
	_check(ctl2.load_payload(parsed), "saved payload loads")
	_check(state2.stage_state_text() == text, "stage_state is identical after reload")
	_check(state2.stage.cleared_enemy_ids() == state.stage.cleared_enemy_ids(), "cleared enemies identical")
	_check(state2.stage.cleared_trainer_ids() == state.stage.cleared_trainer_ids(), "cleared trainers identical")
	_check(state2.crate_tile(2) == _plate_tile(defs2, 2), "crate position identical")
	_check(ctl2.gate_open(defs2.gate_by_id(2, 2)), "plate gate still open after reload")
	_check(ctl2.gate_open(defs2.gate_by_id(5, 3)), "vector gate still open after reload")
	for m in range(8):
		ctl2.enter_map(m, defs2.spawn(m))
		_check(state2.stage_state_text() == text, "revisit region %d does not drift" % m)

	# Phase 4 payloads (top-level flags/progress_fc) still migrate.
	var old := WorldState.new()
	_check(old.from_dict({"flags": 5, "progress_fc": 2, "map_index": 1}), "Phase 4 payload accepted")
	_check(old.flags == 5 and old.progress_fc == 2, "Phase 4 fields migrate into the stage")
	ctl.free()
	ctl2.free()


# --- 20. Full story from documented checkpoints --------------------------

func _test_full_story_checkpoints() -> void:
	_begin("full-story")
	var made := _fresh_world()
	var defs: WorldDefs = made[0]
	var state: WorldState = made[1]
	var ctl: WorldController = made[2]

	# 1. Kakek gives the main quest.
	_stand_near_npc(ctl, defs, "npc:00-kampung-vektor:00-kakek-vektor")
	ctl.interact()
	_drain_dialogue(ctl)
	_check(state.has_flag_name("FLAG_QUEST"), "story: Kakek sets FLAG_QUEST")
	_check(ctl.objective_text().contains("Kunci Danau"), "story: objective moves to the key")

	# 2. Key chest in the forest.
	_stand_near_tile(ctl, defs, 1, Vector2i(2, 7))
	ctl.interact()
	_drain_dialogue(ctl)
	_check(state.has_flag_name("FLAG_KEY"), "story: forest chest grants FLAG_KEY")

	# 3. Forest current puzzle.
	_stand_near_tile(ctl, defs, 1, Vector2i(40, 21))
	ctl.interact()
	_drain_dialogue(ctl)
	_stand_near_tile(ctl, defs, 1, Vector2i(43, 20))
	ctl.run_command("fc:0")
	ctl.run_command("fc:1")
	ctl.run_command("fc:try")
	_check(int(state.stage.fc) == 2, "story: forest puzzle solved")
	_check(ctl.gate_open(defs.gate_by_id(1, 1)), "story: east forest gate opens")

	# 4. Lake crate onto the plate.
	ctl.enter_map(2, defs.spawn(2))
	var pushes := 0
	for i in range(8):
		var push: Dictionary = ctl.director.crate_push(Vector2i(1, 0), ctl._solid_callable)
		if not bool(push.get("moved", false)):
			break
		pushes += 1
		if state.crate_tile(2) == _plate_tile(defs, 2):
			break
	_check(pushes > 0, "story: crate is pushable (%d pushes)" % pushes)
	_check(state.crate_tile(2) == _plate_tile(defs, 2), "story: crate reaches the plate")
	_check(ctl.gate_open(defs.gate_by_id(2, 2)), "story: lake gate opens")

	# 5. Relic and market token chests.
	_stand_near_tile(ctl, defs, 4, Vector2i(12, 2))
	ctl.interact()
	_drain_dialogue(ctl)
	_check(state.has_flag_name("FLAG_RELIC"), "story: ruins chest grants FLAG_RELIC")
	_stand_near_tile(ctl, defs, 6, Vector2i(13, 8))
	ctl.interact()
	_drain_dialogue(ctl)
	_check(state.has_flag_name("FLAG_TOKEN"), "story: market chest grants FLAG_TOKEN")

	# 6. Juru Catat opens the cove after all four stories.
	_stand_near_npc(ctl, defs, "npc:07-pelabuhan-titik:02-juru-catat-pelabuhan")
	ctl.path_interact()
	_drain_dialogue(ctl)
	_check(state.has_flag_name("FLAG_BLESSING"), "story: Juru Catat grants the blessing")
	_check(ctl.gate_open(defs.gate_by_id(7, 1)), "story: cove gate opens")

	# 7. Harbor chart, guard, report.
	_stand_near_npc(ctl, defs, "npc:07-pelabuhan-titik:04-kapten-perahu")
	ctl.run_command("chart:2")
	_check(state.stage.chart, "story: harbor chart solved")
	var guard: Dictionary = defs.entity_by_stable_id("enemies", "enemy:07-pelabuhan-titik:00")
	ctl.start_battle({"kind": int(guard.get("visual_kind", 0)), "hp": int(guard.get("hp", 145)),
		"stable_id": "enemy:07-pelabuhan-titik:00", "trainer": false, "trainer_index": 0, "boss": false})
	var guard_result: Dictionary = ctl.resolve_battle_auto()
	_check(str(guard_result.get("outcome", "")) == "won", "story: harbor guard defeated")
	var coins_before_report := int(state.stage.coins)
	ctl.run_command("report")
	_check(state.stage.report, "story: harbor report accepted")
	_check(int(state.stage.coins) == coins_before_report + 30, "story: report pays 30")

	# 8. Side quest: accept, boss, turn in.
	_stand_near_npc(ctl, defs, "npc:07-pelabuhan-titik:05-penjaga-mercusuar")
	ctl.path_interact()
	_drain_dialogue(ctl)
	_check(int(state.stage.sq) == 1, "story: side quest accepted")
	ctl.start_battle({"kind": 6, "hp": 160, "stable_id": "enemy:07-pelabuhan-titik:01",
		"trainer": false, "trainer_index": 0, "boss": true})
	var boss_result: Dictionary = ctl.resolve_battle_auto()
	_check(str(boss_result.get("outcome", "")) == "won", "story: boss defeated")
	_check(int(state.stage.sq) == 2, "story: boss advances the side quest")
	ctl.path_interact()
	_drain_dialogue(ctl)
	_check(int(state.stage.sq) == 3, "story: side quest turned in")

	# 9. Vector gate and crystal ending.
	_stand_near_tile(ctl, defs, 5, Vector2i(12, 4))
	ctl.run_command("vg:4,5")
	_check(state.stage.vg, "story: vector gate solved")
	_check(ctl.gate_open(defs.gate_by_id(5, 3)), "story: tower gate opens")
	_stand_near_npc(ctl, defs, "npc:03-gua-proyeksi:00-penjaga-kristal")
	ctl.interact()
	_drain_dialogue(ctl)
	_check(state.has_flag_name("FLAG_ENDING"), "story: crystal ending reached")
	_check(ctl.objective_text().begins_with("Selesai"), "story: objective shows the ending")
	_check(ctl.director.ending_reached(), "story: ending flag readable")
	ctl.free()


# --- Entity scenes -------------------------------------------------------

## Every editable entity scene must exist, carry the shared visual script, and
## provide the Sprite2D/Shadow/Glow parts the world view binds by name.
func _test_entity_scenes() -> void:
	_begin("entity scenes")
	var expected := {
		"portal": {"Glow": "Sprite2D", "Sprite": "Sprite2D", "Anim": "AnimatedSprite2D"},
		"sign": {"Sprite": "Sprite2D"},
		"chest": {"Sprite": "Sprite2D"},
		"gate": {"Sprite": "Sprite2D"},
		"plate": {"Sprite": "Sprite2D"},
		"crate": {"Sprite": "Sprite2D"},
		"actor": {"Shadow": "Sprite2D", "Sprite": "Sprite2D"},
		"npc": {"Shadow": "Sprite2D", "Sprite": "Sprite2D"},
		"enemy": {"Shadow": "Sprite2D", "Sprite": "Sprite2D"},
		"trainer": {"Shadow": "Sprite2D", "Sprite": "Sprite2D"},
		"player": {"Shadow": "Sprite2D", "Anim": "AnimatedSprite2D"},
	}
	for kind in WorldView.ENTITY_SCENES:
		var path := str(WorldView.ENTITY_SCENES[kind])
		_check(ResourceLoader.exists(path), "%s scene exists" % kind)
		var packed := load(path) as PackedScene
		_check(packed != null, "%s loads as PackedScene" % kind)
		if packed == null:
			continue
		var root := packed.instantiate() as Node2D
		_check(root != null and root.get_script() != null, "%s root has the visual script" % kind)
		if root != null:
			for part in expected.get(kind, {}):
				var node := root.get_node_or_null(part)
				_check(node != null and node.is_class(str(expected[kind][part])), "%s has %s %s" % [kind, part, str(expected[kind][part])])
			root.free()
	_check(WorldView.ENTITY_SCENES.size() == expected.size(), "all editable kinds registered")


# --- Atmosphere presets --------------------------------------------------

func _test_atmosphere_presets() -> void:
	_begin("atmosphere presets")
	var presets := load("res://resources/world/atmosphere_presets.tres") as WorldAtmospherePresets
	_check(presets != null, "presets resource loads")
	if presets == null:
		return
	_check(presets.region_top_tints.size() == 8, "one top tint per region")
	for i in 8:
		_check(presets.top_tint(i) == presets.region_top_tints[i], "top tint %d readable" % i)
		_check(presets.top_tint(i).a > 0.0, "top tint %d visible" % i)
	_check(presets.tint_strength >= 0.0 and presets.tint_strength <= 1.0, "tint strength in range")
	_check(presets.vignette_strength >= 0.0 and presets.vignette_strength <= 1.0, "vignette strength in range")


# --- Terrain-aware footsteps ---------------------------------------------

func _test_footstep_surfaces() -> void:
	_begin("footstep surfaces")
	var set_res := load("res://resources/world/footsteps.tres") as FootstepSurfaceSet
	_check(set_res != null, "footstep set loads")
	if set_res == null:
		return
	_check(set_res.surfaces.size() >= 5, "at least five surfaces authored")
	_check(set_res.surface_name(0) == "grass", "grass tile")
	_check(set_res.surface_name(4) == "grass", "tall grass tile")
	_check(set_res.surface_name(5) == "dirt", "road tile")
	_check(set_res.surface_name(8) == "stone", "ruins tile")
	_check(set_res.surface_name(9) == "wood", "stall tile")
	_check(set_res.surface_name(10) == "wood", "dock tile")
	_check(set_res.surface_name(11) == "sand", "sand tile")
	_check(set_res.surface_name(2) == "ice", "ice tile")
	_check(set_res.surface_name(99) == set_res.default_surface, "unknown tile falls back to default")
	var grass := set_res.find(0)
	_check(grass.step_interval(true) < grass.step_interval(false), "sprint steps faster than walk")
	_check(grass.step_pitch(true, 0.0) > grass.step_pitch(false, 0.0), "sprint step is higher")
	_check(grass.step_pitch(false, 0.0) > 0.0, "pitch is positive")
	_check(grass.volume_db <= 0.0, "volume is an attenuation")


## M7: every hero must keep the mandatory battle states. Optional/outstanding
## states (Vektor attack, Lina attack, Bram defeat, Sari cast) are documented in
## the agent handoff and must arrive as approved artwork, never a fabricated one.
func _test_party_battle_frames() -> void:
	_begin("party battle frames")
	var required: Array[StringName] = [&"battle_idle", &"guard", &"hit", &"victory"]
	for hero in ["vektor", "lina", "bram", "sari"]:
		var frames := load("res://resources/characters/party_%s_battle_frames.tres" % hero) as SpriteFrames
		_check(frames != null, hero + " battle frames load")
		if frames == null:
			continue
		for animation in required:
			_check(frames.has_animation(animation) and frames.get_frame_count(animation) > 0,
				"%s has %s" % [hero, animation])

func _test_region_environment() -> void:
	_begin("region environment")
	var set_res := load("res://resources/world/region_environment.tres") as RegionEnvironmentSet
	_check(set_res != null, "environment set loads")
	if set_res == null:
		return
	_check(set_res.profiles.size() == 8, "one profile per region")
	for i in 8:
		var profile := set_res.profile_for(i)
		_check(profile != null, "profile %d exists" % i)
		if profile == null:
			continue
		_check(profile.map_index == i, "profile %d map index" % i)
		_check(profile.region_name != "", "profile %d named" % i)
		_check(profile.particle_preset != "", "profile %d has a particle preset" % i)
		_check(profile.ambient_color.a > 0.0, "profile %d ambient colour visible" % i)
	_check(set_res.profile_for(1).particle_preset != set_res.profile_for(2).particle_preset, "regions do not share one look")
	_check(set_res.profile_for(2).water_shimmer, "lake shimmers its water")
	_check(not set_res.profile_for(1).water_shimmer, "forest does not shimmer water")
	_check(set_res.profile_for(3).glow_points.size() > 0, "cave has crystal glow points")
	_check(set_res.profile_for(99) == null, "unknown region has no profile")
	_test_region_environment_lifecycle(set_res)


## Region changes rebuild the environment; cycling maps must not accumulate
## nodes (clear() frees the old emitters).
func _test_region_environment_lifecycle(set_res: RegionEnvironmentSet) -> void:
	var env := RegionEnvironment.new()
	env.profile_set = set_res
	env.tier = VfxTier.Tier.MEDIUM
	root.add_child(env)
	env.apply_region(0, Rect2(0, 0, 240, 160), null)
	var first := _live_children(env)
	var first_particles := env.particle_total()
	_check(first_particles > 0, "environment builds particles for the village")
	for cycle in 4:
		for map_index in [1, 2, 3, 0]:
			env.apply_region(map_index, Rect2(0, 0, 240, 160), null)
	env.apply_region(0, Rect2(0, 0, 240, 160), null)
	_check(_live_children(env) <= first, "region cycles do not accumulate nodes (%d -> %d)" % [first, _live_children(env)])
	_check(env.particle_total() == first_particles, "region return rebuilds the same particle budget")
	env.reduced_motion = true
	var layers: AmbientParticles = null
	for child in env.get_children():
		if not child.is_queued_for_deletion() and child is AmbientParticles:
			layers = child
	if layers != null:
		var still := true
		for child in layers.get_children():
			if child.is_queued_for_deletion():
				continue
			if child is CPUParticles2D and (child as CPUParticles2D).emitting:
				still = false
		_check(still, "reduced motion stops ambient emission")
	env.queue_free()


## queue_free() nodes stay children until the frame ends; the test has no
## frames, so count only the live set.
func _live_children(node: Node) -> int:
	var live := 0
	for child in node.get_children():
		if not child.is_queued_for_deletion():
			live += 1
	return live

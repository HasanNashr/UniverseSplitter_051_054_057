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

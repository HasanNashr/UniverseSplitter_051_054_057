extends Node
## Continuous "Game Baru -> ending" auto-play proof (headless).
##
## The runner boots the real game through its normal entry scene (Main ->
## Title -> the Play button), then plays the world with the same APIs a player
## uses:
##   * movement and field interaction through the real InputMap actions,
##   * dialogue advanced with the interact button,
##   * the three math puzzles through WorldController's public puzzle entry
##     points (the in-game panel calls exactly the same functions),
##   * battles through the integrated BattleScene command API.
##
## It never teleports, never writes the player position and never sets a flag
## or stage field directly: every bit of progress comes from an in-game event.
## The only thing the runner controls is the clock (it calls the controller's
## fixed tick itself) so the run is deterministic and fast.
##
## Run:
##   VV_QA_SAVE_ROOT=<dir> godot --headless --path . \
##     res://tests/world/PlaythroughRunner.tscn -- --plan=main
##
## Options (after `--`):
##   --plan=main|full     story scope (default main: the critical path to the
##                        ending; full: every region, puzzle and side quest)
##   --trace=<path>       write the event trace as JSON
##   --skip-cutscene      skip the opening cinematic (a normal player action)
##   --max-ticks=<n>      global watchdog (default 900000)
##   --verbose            per-tick diagnostics

const WorldScene = preload("res://scenes/world/WorldPhase9.tscn")

const TICKS_PER_FRAME := 240
const WALK_MAX_TICKS := 30000

var world = null
var controller = null
var defs = null
var state = null

var _plan_name := "main"
var _trace_path := ""
var _skip_cutscene := false
var _verbose := false
var _max_ticks := 900000

var _trace: Array = []
var _tick_count := 0
var _ticks_since_frame := 0
var _failed_step := ""
var _done := false
var _battles_fought := 0
var _battles_won := 0
var _battles_lost := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_parse_args()
	await get_tree().process_frame
	var ok: bool = await _boot_title()
	if ok:
		ok = await _start_world()
	if ok:
		ok = await _run_plan()
	_finish(ok)


func _parse_args() -> void:
	if ClassDB.class_exists("VvRunPlaythrough"):
		var parsed: Dictionary = ClassDB.class_call_static("VvRunPlaythrough", "parse_args", OS.get_cmdline_user_args())
		_plan_name = str(parsed.get("plan", "main"))
		_trace_path = str(parsed.get("trace", ""))
		_skip_cutscene = bool(parsed.get("skip_cutscene", false))
		_verbose = bool(parsed.get("verbose", false))
		_max_ticks = int(parsed.get("max_ticks", 900000))
		return
	_gd_parse_args()


func _gd_parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--plan="):
			_plan_name = arg.substr(7)
		elif arg.begins_with("--trace="):
			_trace_path = arg.substr(8)
		elif arg == "--skip-cutscene":
			_skip_cutscene = true
		elif arg == "--verbose":
			_verbose = true
		elif arg.begins_with("--max-ticks="):
			_max_ticks = int(arg.substr(12))


# --- Trace ---------------------------------------------------------------

func _log(kind: String, text: String) -> void:
	print("[%s] %s" % [kind, text])
	_trace.append({"tick": _tick_count, "kind": kind, "text": text})


func _flags_text() -> String:
	if ClassDB.class_exists("VvRunPlaythrough"):
		return ClassDB.class_call_static("VvRunPlaythrough", "flags_text", int(state.flags), int(state.stage.sq),
			bool(state.stage.vg), int(state.stage.fc), bool(state.stage.chart), bool(state.stage.report),
			int(state.chest_taken.size()), int(state.stage.coins))
	return _gd_flags_text()


func _gd_flags_text() -> String:
	return "f=%d sq=%d vg=%d fc=%d chart=%d report=%d keys=%d coins=%d" % [
		int(state.flags), int(state.stage.sq), 1 if state.stage.vg else 0,
		int(state.stage.fc), 1 if state.stage.chart else 0, 1 if state.stage.report else 0,
		int(state.chest_taken.size()), int(state.stage.coins),
	]


## Gate state of the current region, for the trace (id:open/closed).
func _gates_text() -> String:
	var parts: Array = []
	for g in defs.gates_on(int(state.map_index)):
		parts.append("%d:%s" % [int(g.get("id", -1)), "open" if controller.gate_open(g) else "closed"])
	return "none" if parts.is_empty() else ",".join(parts)


# --- Boot through the real title ----------------------------------------

## Main.tscn mounts the title exactly like a real launch; the Play button is
## then pressed through the viewport's normal ui_accept path.
func _boot_title() -> bool:
	var main = load("res://scenes/boot/Main.tscn").instantiate()
	add_child(main)
	App.mount(main)
	for i in 5:
		await get_tree().process_frame
	var title = App.current_scene
	if title == null:
		_log("FAIL", "title scene did not load")
		return false
	var play = title.get_node_or_null("Margin/Row/Deck/ButtonBox/PlayButton")
	if play == null:
		_log("FAIL", "title has no PlayButton")
		return false
	_log("BOOT", "title ready (%s)" % str(title.name))
	var pressed := InputEventAction.new()
	pressed.action = "ui_accept"
	pressed.pressed = true
	get_viewport().push_input(pressed)
	var released := InputEventAction.new()
	released.action = "ui_accept"
	released.pressed = false
	get_viewport().push_input(released)
	for i in 5:
		await get_tree().process_frame
	if App.current_scene == title:
		# Headless focus activation is not always delivered; press the button
		# signal the same way the headless UI tests do.
		play.pressed.emit()
		for i in 5:
			await get_tree().process_frame
	if App.current_scene == title:
		_log("FAIL", "Play button did not open the world")
		return false
	_log("BOOT", "Game Baru: Play pressed, world loading")
	return true


func _start_world() -> bool:
	world = App.current_scene
	if world == null or world.get("controller") == null:
		_log("FAIL", "world scene is not the playable world")
		return false
	controller = world.controller
	defs = world.defs
	state = world.state
	# Prove this is a fresh Game Baru, not a loaded save.
	if int(state.flags) != 0 or int(state.map_index) != 0:
		_log("FAIL", "world did not start from a fresh New Game (flags=%d map=%d)" % [int(state.flags), int(state.map_index)])
		return false
	# The runner owns the clock so the run is deterministic and fast; the
	# physics tick is the same fixed_tick the game normally calls.
	controller.set_physics_process(false)
	controller.map_changed.connect(func(index: int) -> void:
		_log("REGION", "map %d %s gates=%s" % [index, defs.map_name(index), _gates_text()]))
	controller.portal_used.connect(func(from_map: int, to_map: int) -> void:
		_log("PORTAL", "%d -> %d" % [from_map, to_map]))
	controller.battle_started.connect(func(info: Dictionary) -> void:
		_log("BATTLE", "start foe=%s trainer=%s boss=%s" % [
			str(info.get("stable_id", "")), str(info.get("trainer", false)), str(info.get("boss", false))]))
	controller.dialogue_opened.connect(func(speaker: String, pages: Array, source: String) -> void:
		_log("DIALOGUE", "%s (%d pages) from %s" % [speaker, pages.size(), source]))
	controller.clue_added.connect(func(id: String, _text: String) -> void:
		_log("CLUE", id))
	controller.quest_changed.connect(func() -> void:
		_log("QUEST", _flags_text()))
	_log("REGION", "start map %d %s at %s" % [int(state.map_index), defs.map_name(state.map_index), str(state.player_pos)])
	return true


# --- Clock ---------------------------------------------------------------

## One authoritative simulation tick (WorldController.fixed_tick), the same
## call the node's _physics_process makes in the live game.
func _tick_once() -> void:
	if get_tree().paused:
		return
	controller.fixed_tick()
	_tick_count += 1


## Run n ticks, yielding to the scene tree now and then so the view, HUD and
## battle presentation keep updating.
func _ticks(n: int) -> void:
	for i in n:
		if _done:
			return
		_tick_once()
		_ticks_since_frame += 1
		if _ticks_since_frame >= TICKS_PER_FRAME:
			_ticks_since_frame = 0
			await get_tree().process_frame


# --- Input (real InputMap actions) ---------------------------------------

func _release_all() -> void:
	for action in ["move_up", "move_down", "move_left", "move_right", "interact"]:
		Input.action_release(action)


func _press_dir(dir: Vector2) -> void:
	_set_action("move_left", dir.x < 0.0)
	_set_action("move_right", dir.x > 0.0)
	_set_action("move_up", dir.y < 0.0)
	_set_action("move_down", dir.y > 0.0)


func _set_action(action: String, pressed: bool) -> void:
	if pressed:
		if not Input.is_action_pressed(action):
			Input.action_press(action)
	elif Input.is_action_pressed(action):
		Input.action_release(action)


## One interact press through the touch/QA button entry point (the on-screen A
## button and the browser QA bridge call the same controller method).
func _tap_interact() -> void:
	controller.press_interact()
	_tick_once()
	_tick_once()


# --- Interrupts ----------------------------------------------------------

## Resolve anything that takes over the field (cinematic, dialogue, battle).
## Returns true when something was handled, so callers re-plan afterwards.
func _resolve_interrupts() -> bool:
	if world.cinematic_layer != null or get_tree().paused:
		await _wait_cinematic()
		return true
	if controller.dialogue_active:
		await _drain_dialogue()
		return true
	if controller.battle_active or world.battle_layer != null:
		await _fight_battle()
		return true
	return false


func _wait_cinematic() -> void:
	var guard := 0
	while (world.cinematic_layer != null or get_tree().paused) and guard < 60 * 180:
		if _skip_cutscene and world.cinematic != null and world.cinematic.is_playing():
			world.cinematic.request_skip("bot")
		await get_tree().process_frame
		guard += 1
	_log("CINEMATIC", "finished")


func _drain_dialogue() -> void:
	var guard := 0
	while controller.dialogue_active and guard < 600:
		if world.cinematic_layer != null or get_tree().paused:
			await _wait_cinematic()
			continue
		_tap_interact()
		await _ticks(1)
		guard += 1
	if controller.dialogue_active:
		_log("FAIL", "dialogue did not close after %d presses" % guard)


# --- Navigation ----------------------------------------------------------

func _tile_of(pos: Vector2) -> Vector2i:
	if ClassDB.class_exists("VvRunPlaythrough"):
		return ClassDB.class_call_static("VvRunPlaythrough", "tile_of", pos)
	return _gd_tile_of(pos)


func _gd_tile_of(pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(pos.x / 16.0)), int(floor(pos.y / 16.0)))


func _center_of_tile(t: Vector2i) -> Vector2:
	if ClassDB.class_exists("VvRunPlaythrough"):
		return ClassDB.class_call_static("VvRunPlaythrough", "center_of_tile", t)
	return _gd_center_of_tile(t)


func _gd_center_of_tile(t: Vector2i) -> Vector2:
	return Vector2(float(t.x) * 16.0 + 8.0, float(t.y) * 16.0 + 8.0)


## A tile the player box can stand on: not a wall, not behind a closed gate,
## not the crate (the crate step drives the crate on purpose) and not a portal
## (unless the current walk is heading for one).
func _walkable(t: Vector2i) -> bool:
	if defs.is_solid_tile(state.map_index, t.x, t.y):
		return false
	var c := _center_of_tile(t)
	if controller.closed_gate_at(c.x, c.y):
		return false
	var crate: Vector2i = state.crate_tile(state.map_index)
	if crate.x >= 0 and t == crate:
		return false
	if not _nav_allow_portal and _portal_at(t):
		return false
	return true


func _portal_at(t: Vector2i) -> bool:
	var c := _center_of_tile(t)
	for p in defs.portals_on(state.map_index):
		var r: Array = p["rect"]
		if c.x >= float(r[0]) and c.x < float(r[0] + r[2]) and c.y >= float(r[1]) and c.y < float(r[1] + r[3]):
			return true
	return false


func _bfs(from: Vector2i, goal: Vector2i) -> Array:
	if from == goal:
		return []
	var queue: Array[Vector2i] = [from]
	var head := 0
	var came: Dictionary = {from: from}
	var found := false
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		if cur == goal:
			found = true
			break
		for off in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
				Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var nxt: Vector2i = cur + off
			if came.has(nxt) or not _walkable(nxt):
				continue
			if off.x != 0 and off.y != 0:
				if not _walkable(cur + Vector2i(off.x, 0)) or not _walkable(cur + Vector2i(0, off.y)):
					continue
			came[nxt] = cur
			queue.append(nxt)
	if not found:
		return []
	var path: Array = []
	var node := goal
	while node != from:
		path.append(node)
		node = came[node]
	path.reverse()
	return path


## Walk to a tile using only real movement input. Battles/dialogue that start on
## the way are played out, then the path is rebuilt from the new position.
func _walk_to_tile(goal: Vector2i, max_ticks := WALK_MAX_TICKS) -> bool:
	var spent := 0
	var attempts := 0
	while spent < max_ticks:
		attempts += 1
		if attempts > 24:
			_log("FAIL", "cannot reach tile %s from %s (too many replans)" % [str(goal), str(_tile_of(state.player_pos))])
			return false
		var start_map := int(state.map_index)
		var path := _bfs(_tile_of(state.player_pos), goal)
		if path.is_empty():
			if _tile_of(state.player_pos) == goal:
				return true
			_log("FAIL", "no walkable path to %s from %s on map %d" % [str(goal), str(_tile_of(state.player_pos)), start_map])
			return false
		var result: String = await _follow(path)
		spent += _last_follow_ticks
		match result:
			"ok":
				return true
			"interrupt":
				await _resolve_interrupts()
				if int(state.map_index) != start_map:
					return true
				continue
			"stuck":
				_verbose_log("stuck near %s, replanning (pos=%s next=%s mask=%d paused=%s battle=%s dlg=%s)" % [
					str(_tile_of(state.player_pos)), str(state.player_pos), str(_follow_waypoint),
					controller.read_mask(), str(get_tree().paused), str(controller.battle_active), str(controller.dialogue_active)])
				await _ticks(30)
				continue
			_:
				return false
	return false


var _last_follow_ticks := 0
var _follow_waypoint := Vector2i.ZERO
var _nav_allow_portal := false


func _follow(path: Array) -> String:
	var index := 0
	var stuck := 0
	var last: Vector2 = state.player_pos
	var ticks := 0
	var start_map := int(state.map_index)
	_last_follow_ticks = 0
	while index < path.size():
		if int(state.map_index) != start_map:
			# A portal fired mid-path: the old waypoints belong to another map.
			_release_all()
			_last_follow_ticks = ticks
			return "ok"
		if _is_interrupted():
			_release_all()
			_last_follow_ticks = ticks
			return "interrupt"
		var target: Vector2i = path[index]
		_follow_waypoint = target
		var to: Vector2 = _center_of_tile(target) - controller.player_center()
		if to.length() < 1.5:
			index += 1
			continue
		var dir := Vector2.ZERO
		# One axis at a time: align the axis with the smaller remaining offset
		# first (within half a pixel) so the 12x12 hitbox fits through one-tile
		# gaps before crossing them, then move the main axis.
		var tol := 0.5
		var ax := absf(to.x)
		var ay := absf(to.y)
		if ax <= tol and ay <= tol:
			index += 1
			continue
		if ax <= tol:
			dir.y = signf(to.y)
		elif ay <= tol:
			dir.x = signf(to.x)
		elif ay >= ax:
			dir.x = signf(to.x)
		else:
			dir.y = signf(to.y)
		if dir == Vector2.ZERO:
			index += 1
			continue
		_press_dir(dir)
		_tick_once()
		ticks += 1
		if ticks >= WALK_MAX_TICKS:
			_release_all()
			_last_follow_ticks = ticks
			return "timeout"
		if state.player_pos.distance_to(last) < 0.02:
			stuck += 1
			if stuck > 120:
				_release_all()
				_last_follow_ticks = ticks
				return "stuck"
		else:
			stuck = 0
			last = state.player_pos
		if ticks % TICKS_PER_FRAME == 0:
			await get_tree().process_frame
	_release_all()
	_last_follow_ticks = ticks
	return "ok"


func _is_interrupted() -> bool:
	return controller.dialogue_active or controller.battle_active or world.battle_layer != null \
		or world.cinematic_layer != null or get_tree().paused


func _verbose_log(text: String) -> void:
	if _verbose:
		print("[DEBUG] ", text)


# --- Entity helpers ------------------------------------------------------

func _entity_center(rec: Dictionary) -> Vector2:
	if ClassDB.class_exists("VvRunPlaythrough"):
		return ClassDB.class_call_static("VvRunPlaythrough", "entity_center", rec)
	return _gd_entity_center(rec)


func _gd_entity_center(rec: Dictionary) -> Vector2:
	if rec.has("center"):
		var c: Array = rec["center"]
		return Vector2(float(c[0]), float(c[1]))
	if rec.has("tile"):
		var t: Array = rec["tile"]
		return Vector2(float(t[0]) * 16.0 + 8.0, float(t[1]) * 16.0 + 8.0)
	if rec.has("position"):
		var p: Array = rec["position"]
		return Vector2(float(p[0]) + 8.0, float(p[1]) + 8.0)
	if rec.has("center_tile"):
		var ct: Array = rec["center_tile"]
		return Vector2(float(ct[0]) * 16.0 + 8.0, float(ct[1]) * 16.0 + 8.0)
	if rec.has("patrol"):
		# Trainers carry only their patrol segment; the actor is drawn at "a".
		var a: Array = (rec["patrol"] as Dictionary).get("a", [0, 0])
		return Vector2(float(a[0]) + 8.0, float(a[1]) + 8.0)
	return Vector2.ZERO


## Walk to the entity's tile when it is walkable (guarantees it is the nearest
## target), else to the closest reachable neighbour.
func _walk_near_entity(rec: Dictionary) -> bool:
	var center := _entity_center(rec)
	var tile := Vector2i(int(floor(center.x / 16.0)), int(floor(center.y / 16.0)))
	var candidates: Array = [tile]
	for off in [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1),
			Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		candidates.append(tile + off)
	# Prefer candidates that land closest to the entity centre.
	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return _center_of_tile(a).distance_to(center) < _center_of_tile(b).distance_to(center))
	for c in candidates:
		if not _walkable(c):
			continue
		if await _walk_to_tile(c):
			return true
	return false


func _nearest_id() -> String:
	return str(controller.nearest.get("id", ""))


## Interact with the expected entity; if something else is nearer, step onto
## the entity tile first.
func _ensure_nearest(expected_id: String, rec: Dictionary) -> bool:
	if _nearest_id() == expected_id:
		return true
	var center := _entity_center(rec)
	var tile := Vector2i(int(floor(center.x / 16.0)), int(floor(center.y / 16.0)))
	if _walkable(tile):
		await _walk_to_tile(tile)
	var guard := 0
	while _nearest_id() != expected_id and guard < 40:
		if not await _resolve_interrupts():
			await _ticks(1)
		guard += 1
	if _nearest_id() != expected_id:
		_log("FAIL", "nearest is %s, expected %s" % [_nearest_id(), expected_id])
		return false
	return true


func _interact_with(expected_id: String, rec: Dictionary) -> bool:
	if not await _ensure_nearest(expected_id, rec):
		return false
	_tap_interact()
	await _drain_dialogue()
	return true


# --- Map travel ----------------------------------------------------------

func _next_map_towards(from_map: int, target: int) -> int:
	if ClassDB.class_exists("VvRunPlaythrough"):
		return ClassDB.class_call_static("VvRunPlaythrough", "next_map_towards", defs.graph_edges(), from_map, target)
	return _gd_next_map_towards(from_map, target)


func _gd_next_map_towards(from_map: int, target: int) -> int:
	if from_map == target:
		return -1
	var queue: Array[int] = [from_map]
	var head := 0
	var came: Dictionary = {from_map: from_map}
	while head < queue.size():
		var cur: int = queue[head]
		head += 1
		for n in defs.neighbors(cur):
			var nxt := int(n)
			if came.has(nxt):
				continue
			came[nxt] = cur
			if nxt == target:
				var node := target
				while int(came[node]) != from_map:
					node = int(came[node])
				return node
			queue.append(nxt)
	return -1


func _travel_to_map(target: int) -> bool:
	var guard := 0
	while int(state.map_index) != target and guard < 16:
		guard += 1
		var from_map := int(state.map_index)
		var next := _next_map_towards(from_map, target)
		if next < 0:
			_log("FAIL", "no world route %d -> %d" % [from_map, target])
			return false
		var portal: Dictionary = defs.portal_between(from_map, next)
		if portal.is_empty():
			_log("FAIL", "no portal %d -> %d" % [from_map, next])
			return false
		var ct: Array = portal["center_tile"]
		var goal := Vector2i(int(ct[0]), int(ct[1]))
		_log("TRAVEL", "map %d -> %d through %s" % [from_map, next, str(portal.get("stable_id", ""))])
		_nav_allow_portal = true
		var walked: bool = await _walk_to_tile(goal)
		_nav_allow_portal = false
		if not walked:
			_log("FAIL", "walk to portal %s failed" % str(portal.get("stable_id", "")))
			return false
		var wait := 0
		while int(state.map_index) == from_map and wait < 240:
			if _is_interrupted():
				await _resolve_interrupts()
			else:
				await _ticks(1)
			wait += 1
		if int(state.map_index) == from_map:
			_log("FAIL", "portal %s did not trigger" % str(portal.get("stable_id", "")))
			return false
	return int(state.map_index) == target


# --- Battle --------------------------------------------------------------

func _heal_skill_index(s) -> int:
	if int(s.injured_ally()) < 0:
		return -1
	var skills: Array = s.skills_for(int(s.active_ally()))
	for i in skills.size():
		var sk = skills[i]
		if int(sk.kind) == CombatTypes.SkillKind.HEAL and int(sk.cost) <= int(s.ap):
			return i
	return -1


## Play the integrated battle to its result with normal command inputs
## (quick attack / skill / strike timing / parry), then dismiss the result
## overlay like clicking its button.
func _fight_battle() -> void:
	_release_all()
	_battles_fought += 1
	var guard := 0
	while controller.battle_active and guard < 200000:
		var bc = controller.battle_controller
		if bc == null:
			break
		var s = bc.state
		if bool(s.ended):
			break
		match int(s.phase):
			CombatTypes.Phase.MENU:
				var heal := _heal_skill_index(s)
				if heal >= 0:
					controller.battle_ui_command("skill:%d" % heal)
				else:
					controller.battle_ui_command("quick")
			CombatTypes.Phase.PLAYER_PREP:
				if s.strike_timing == null and bool(s.strike_ready(int(s.timer))):
					controller.battle_ui_command("confirm")
			CombatTypes.Phase.ENEMY_WINDUP:
				if int(s.reaction) == CombatTypes.Reaction.PENDING and int(s.timer) <= int(s.parry_window()):
					controller.battle_ui_command("parry")
		_tick_once()
		guard += 1
		if guard % 40 == 0:
			await get_tree().process_frame
	if controller.battle_active:
		_log("FAIL", "battle did not finish in %d ticks" % guard)
	var outcome := "?"
	if controller.battle_controller != null:
		outcome = str(controller.battle_controller.state.outcome)
	if outcome == "won":
		_battles_won += 1
	elif outcome == "lost":
		_battles_lost += 1
	_log("BATTLE", "end outcome=%s ticks=%d party_hp=%s" % [outcome, guard, str(state.party.hp)])
	# Dismiss the presentation overlay exactly like pressing its button.
	var dismiss := 0
	while world.battle_layer != null and dismiss < 600:
		await get_tree().process_frame
		dismiss += 1
		var bs = world.battle_scene
		if bs != null and bs._overlay != null and bs._overlay.visible:
			bs._overlay_button.pressed.emit()
	controller.set_physics_process(false)
	_release_all()


# --- Story plan ----------------------------------------------------------

func _build_plan() -> Array:
	if _plan_name == "full":
		return [
			{"op": "talk", "npc": "npc:00-kampung-vektor:00-kakek-vektor"},
			{"op": "travel", "map": 1},
			{"op": "chest", "id": "chest:01-hutan-titik:00"},
			{"op": "puzzle_forest"},
			{"op": "battle", "kind": "trainers", "id": "trainer:01-hutan-titik:00"},
			{"op": "travel", "map": 2},
			{"op": "crate"},
			{"op": "travel", "map": 3},
			{"op": "travel", "map": 4},
			{"op": "chest", "id": "chest:04-reruntuhan-resonansi:00"},
			{"op": "travel", "map": 5},
			{"op": "puzzle_vector"},
			{"op": "travel", "map": 4},
			{"op": "travel", "map": 3},
			{"op": "travel", "map": 2},
			{"op": "travel", "map": 6},
			{"op": "chest", "id": "chest:06-pasar-titik:00"},
			{"op": "travel", "map": 7},
			{"op": "path", "npc": "npc:07-pelabuhan-titik:02-juru-catat-pelabuhan"},
			{"op": "puzzle_harbor"},
			{"op": "battle", "id": "enemy:07-pelabuhan-titik:00"},
			{"op": "report"},
			{"op": "path", "npc": "npc:07-pelabuhan-titik:05-penjaga-mercusuar"},
			{"op": "battle", "id": "enemy:07-pelabuhan-titik:01"},
			{"op": "chest", "id": "chest:07-pelabuhan-titik:00"},
			{"op": "path", "npc": "npc:07-pelabuhan-titik:05-penjaga-mercusuar"},
			{"op": "travel", "map": 6},
			{"op": "travel", "map": 2},
			{"op": "travel", "map": 3},
			{"op": "talk", "npc": "npc:03-gua-proyeksi:00-penjaga-kristal", "final": true},
		]
	return [
		{"op": "talk", "npc": "npc:00-kampung-vektor:00-kakek-vektor"},
		{"op": "travel", "map": 1},
		{"op": "chest", "id": "chest:01-hutan-titik:00"},
		{"op": "travel", "map": 2},
		{"op": "crate"},
		{"op": "travel", "map": 3},
		{"op": "talk", "npc": "npc:03-gua-proyeksi:00-penjaga-kristal", "final": true},
	]


func _run_plan() -> bool:
	var plan := _build_plan()
	_log("PLAN", "%s plan with %d steps" % [_plan_name, plan.size()])
	for i in plan.size():
		var step: Dictionary = plan[i]
		if _tick_count > _max_ticks:
			_log("FAIL", "global tick watchdog hit")
			return false
		_log("STEP", "%d/%d %s %s" % [i + 1, plan.size(), str(step.get("op", "")), str(step)])
		var ok: bool = await _run_step(step)
		if not ok:
			_failed_step = "%s %s" % [str(step.get("op", "")), str(step)]
			_log("FAIL", "step failed: %s" % _failed_step)
			return false
		_log("STEP", "done %d/%d | gates=%s | %s" % [i + 1, plan.size(), _gates_text(), _flags_text()])
		if bool(step.get("final", false)):
			if not state.has_flag_name("FLAG_ENDING"):
				_log("FAIL", "crystal dialogue did not set FLAG_ENDING")
				return false
			_log("ENDING", "FLAG_ENDING set by Penjaga Kristal dialogue")
	return state.has_flag_name("FLAG_ENDING")


func _run_step(step: Dictionary) -> bool:
	match str(step.get("op", "")):
		"talk":
			return await _do_talk(step)
		"path":
			return await _do_path(step)
		"chest":
			return await _do_chest(step)
		"crate":
			return await _do_crate()
		"puzzle_forest":
			return await _do_puzzle_forest()
		"puzzle_vector":
			return await _do_puzzle_vector()
		"puzzle_harbor":
			return await _do_puzzle_harbor()
		"report":
			return await _do_report()
		"battle":
			return await _do_battle(step)
		"travel":
			return await _travel_to_map(int(step.get("map", 0)))
	return false


func _find_entity(kind: String, stable_id: String) -> Dictionary:
	return defs.entity_by_stable_id(kind, stable_id)


func _find_sign(text_id: String) -> Dictionary:
	for rec in defs.all_entities("signs"):
		if str(rec.get("text_id", "")) == text_id:
			return rec
	return {}


func _do_talk(step: Dictionary) -> bool:
	var npc_id := str(step.get("npc", ""))
	var npc := _find_entity("npcs", npc_id)
	if npc.is_empty():
		_log("FAIL", "unknown NPC %s" % npc_id)
		return false
	if not await _travel_to_map(int(npc.get("map", 0))):
		return false
	if not await _walk_near_entity(npc):
		return false
	return await _interact_with(npc_id, npc)


func _do_path(step: Dictionary) -> bool:
	var npc_id := str(step.get("npc", ""))
	var npc := _find_entity("npcs", npc_id)
	if npc.is_empty():
		_log("FAIL", "unknown NPC %s" % npc_id)
		return false
	if not await _travel_to_map(int(npc.get("map", 0))):
		return false
	if not await _walk_near_entity(npc):
		return false
	if not await _ensure_nearest(npc_id, npc):
		return false
	controller.press_path()
	_tick_once()
	await _drain_dialogue()
	return true


func _do_chest(step: Dictionary) -> bool:
	var chest_id := str(step.get("id", ""))
	var chest := _find_entity("chests", chest_id)
	if chest.is_empty():
		_log("FAIL", "unknown chest %s" % chest_id)
		return false
	if not await _travel_to_map(int(chest.get("map", 0))):
		return false
	if not await _walk_near_entity(chest):
		return false
	return await _interact_with(chest_id, chest)


func _do_crate() -> bool:
	if not await _travel_to_map(2):
		return false
	var plate: Vector2i = _plate_tile(2)
	var guard := 0
	while state.crate_tile(2) != plate and guard < 24:
		guard += 1
		var crate: Vector2i = state.crate_tile(2)
		var stand := crate + Vector2i(-1, 0)
		if not _walkable(stand):
			stand = crate + Vector2i(0, -1)
		if not await _walk_to_tile(stand):
			_log("FAIL", "cannot stand next to the crate at %s" % str(crate))
			return false
		var before: Vector2i = crate
		var dx := 0
		var dy := 0
		if plate.x != crate.x:
			dx = 1 if plate.x > crate.x else -1
		else:
			dy = 1 if plate.y > crate.y else -1
		var action := "move_right" if dx > 0 else ("move_left" if dx < 0 else ("move_down" if dy > 0 else "move_up"))
		Input.action_press(action)
		var wait := 0
		while state.crate_tile(2) == before and wait < 120:
			_tick_once()
			wait += 1
			if _is_interrupted():
				await _resolve_interrupts()
		Input.action_release(action)
		_release_all()
		_log("CRATE", "pushed %s -> %s" % [str(before), str(state.crate_tile(2))])
	var ok: bool = state.crate_tile(2) == plate
	_log("CRATE", "crate %s plate %s (%s)" % [str(state.crate_tile(2)), str(plate), "ok" if ok else "FAILED"])
	return ok


func _plate_tile(map_index: int) -> Vector2i:
	var plates: Array = defs.plates_on(map_index)
	if plates.is_empty():
		return Vector2i(-1, -1)
	var t: Array = plates[0]["tile"]
	return Vector2i(int(t[0]), int(t[1]))


func _do_puzzle_forest() -> bool:
	if not await _travel_to_map(1):
		return false
	var fc_def: Dictionary = defs.forest_current_def()
	var sign := _find_sign(str(fc_def.get("sign_dialogue_id", "")))
	if sign.is_empty():
		_log("FAIL", "forest current sign missing")
		return false
	if not await _walk_near_entity(sign):
		return false
	if not await _interact_with(str(sign["stable_id"]), sign):
		return false
	# Stand at the pond, then experiment with pairs through the public puzzle
	# API until the model accepts the sum (wrong pairs are free and reset).
	var pond_tile := Vector2i(int(fc_def.get("pond_tile", [43, 19])[0]), int(fc_def.get("pond_tile", [43, 19])[1]))
	if not await _walk_to_tile(pond_tile + Vector2i(0, 1)):
		return false
	if controller.puzzle_kind() != "forest":
		_log("FAIL", "not at the forest puzzle after walking (%s)" % controller.puzzle_kind())
		return false
	var currents: Array = controller.director.forest_current.currents()
	for i in currents.size():
		for j in range(i + 1, currents.size()):
			controller.toggle_forest_current(i)
			await _ticks(2)
			controller.toggle_forest_current(j)
			await _ticks(2)
			controller.try_forest_current()
			await _ticks(2)
			_log("PUZZLE", "forest tried %d+%d -> fc=%d" % [i, j, int(state.stage.fc)])
			if int(state.stage.fc) >= 2:
				return true
	_log("FAIL", "forest current puzzle not solved")
	return false


func _do_puzzle_vector() -> bool:
	if not await _travel_to_map(5):
		return false
	var vg_def: Dictionary = defs.vector_gate_def()
	var sign := _find_sign(str(vg_def.get("sign_dialogue_id", "")))
	if not sign.is_empty():
		if not await _walk_near_entity(sign):
			return false
		if not await _interact_with(str(sign["stable_id"]), sign):
			return false
	var sign_tile: Array = vg_def.get("sign_tile", [12, 3])
	if not await _walk_to_tile(Vector2i(int(sign_tile[0]), int(sign_tile[1]))):
		return false
	if controller.puzzle_kind() != "vector_gate":
		_log("FAIL", "not at the vector gate puzzle (%s)" % controller.puzzle_kind())
		return false
	var total := Vector2i.ZERO
	for term in controller.director.vector_gate.terms():
		total += term
	_log("PUZZLE", "vector resultant from the terms = (%d, %d)" % [total.x, total.y])
	controller.submit_vector_gate(total)
	await _ticks(2)
	_log("PUZZLE", "vector gate solved=%s" % str(state.stage.vg))
	return bool(state.stage.vg)


func _do_puzzle_harbor() -> bool:
	var hc_def: Dictionary = defs.harbor_chart_def()
	var captain := _find_entity("npcs", "npc:07-pelabuhan-titik:04-kapten-perahu")
	if captain.is_empty():
		_log("FAIL", "captain missing")
		return false
	if not await _travel_to_map(int(captain.get("map", 7))):
		return false
	if not await _walk_near_entity(captain):
		return false
	if controller.puzzle_kind() != "harbor":
		_log("FAIL", "not near the captain for the harbor chart (%s)" % controller.puzzle_kind())
		return false
	var terms: Array = controller.director.harbor_chart.terms()
	if terms.size() != 2:
		_log("FAIL", "harbor chart needs two terms")
		return false
	var answer: int = int(terms[0].x) * int(terms[1].x) + int(terms[0].y) * int(terms[1].y)
	_log("PUZZLE", "harbor dot product = %d" % answer)
	controller.submit_harbor_chart(answer)
	await _ticks(2)
	_log("PUZZLE", "harbor chart solved=%s" % str(state.stage.chart))
	return bool(state.stage.chart)


func _do_report() -> bool:
	var captain := _find_entity("npcs", "npc:07-pelabuhan-titik:04-kapten-perahu")
	if captain.is_empty():
		_log("FAIL", "captain missing")
		return false
	if not await _travel_to_map(int(captain.get("map", 7))):
		return false
	if not await _walk_near_entity(captain):
		return false
	if controller.puzzle_kind() != "harbor":
		_log("FAIL", "not near the captain for the harbor report (%s)" % controller.puzzle_kind())
		return false
	# Press F (same entry point as the key binding) and use the panel's Lapor
	# button, exactly like a player handing the chart in.
	world._open_puzzle()
	await get_tree().process_frame
	var puzzle = null
	if world.puzzle_layer != null:
		puzzle = world.puzzle_layer.get_child(0)
	if puzzle != null and puzzle.report_button != null:
		puzzle.report_button.pressed.emit()
		await get_tree().process_frame
		puzzle._close()
		await get_tree().process_frame
	else:
		if puzzle != null:
			puzzle._close()
		controller.submit_harbor_report()
	await _ticks(2)
	_log("PUZZLE", "harbor report=%s" % str(state.stage.report))
	return bool(state.stage.report)


func _do_battle(step: Dictionary) -> bool:
	var kind := str(step.get("kind", "enemies"))
	var enemy_id := str(step.get("id", ""))
	var enemy := _find_entity(kind, enemy_id)
	if enemy.is_empty():
		_log("FAIL", "unknown %s %s" % [kind, enemy_id])
		return false
	if not await _travel_to_map(int(enemy.get("map", 0))):
		return false
	var cleared: bool = state.enemy_cleared(enemy_id) if kind == "enemies" else state.trainer_cleared(enemy_id)
	if cleared:
		_log("BATTLE", "%s already cleared" % enemy_id)
		return true
	# Walk onto the entity's tile; contact starts the integrated battle, which
	# _walk_to_tile plays out. Stop as soon as it is cleared.
	var center := _entity_center(enemy)
	var tile := Vector2i(int(floor(center.x / 16.0)), int(floor(center.y / 16.0)))
	var guard := 0
	while not cleared and guard < 6:
		guard += 1
		await _walk_to_tile(tile, 6000)
		cleared = state.enemy_cleared(enemy_id) if kind == "enemies" else state.trainer_cleared(enemy_id)
		if cleared:
			break
		# Not contact yet: press toward the centre a bit closer.
		var to: Vector2 = center - controller.player_center()
		_press_dir(to.normalized())
		await _ticks(60)
		_release_all()
	var ok: bool = state.enemy_cleared(enemy_id) if kind == "enemies" else state.trainer_cleared(enemy_id)
	_log("BATTLE", "%s cleared=%s" % [enemy_id, str(ok)])
	return ok


# --- Finish --------------------------------------------------------------

func _finish(ok: bool) -> void:
	_done = true
	_release_all()
	var ending: bool = state != null and state.has_flag_name("FLAG_ENDING")
	_log("SUMMARY", "ticks=%d battles=%d won=%d lost=%d ending=%s plan=%s" % [
		_tick_count, _battles_fought, _battles_won, _battles_lost, str(ending), _plan_name])
	if _trace_path != "":
		var file := FileAccess.open(_trace_path, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(_trace, "\t"))
			file.close()
			print("trace written to ", _trace_path)
	if ok and ending:
		print("PLAYTHROUGH: PASS - Game Baru reached the ending with no teleport or state writes")
		get_tree().quit(0)
	else:
		print("PLAYTHROUGH: FAIL - %s" % (_failed_step if _failed_step != "" else "ending not reached"))
		get_tree().quit(1)

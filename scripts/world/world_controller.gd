extends Node
## Fixed-step world controller: movement, collision, portals, NPC interaction,
## world state, objectives/clues and the scripted normal route.
##
## Runs at a fixed 60 Hz tick. All rules come from the legacy contract via
## WorldDefs and the pure math in PlayerMover; this node only owns sequencing,
## interaction and the mutable WorldState.

signal map_changed(map_index: int)
signal flags_changed(flags: int)
signal objective_changed(text: String)
signal clue_added(id: String, text: String)
signal dialogue_opened(speaker: String, pages: Array, source_id: String)
signal dialogue_page_changed(page_index: int, page_count: int)
signal dialogue_closed(source_id: String)
signal toast(text: String)
signal portal_used(from_map: int, to_map: int)
signal nearest_changed(target: Dictionary)
signal route_stage_changed(stage: String)
signal world_reset()
signal save_requested()
signal load_requested()

const WorldDefs = preload("res://scripts/world/world_defs.gd")
const WorldState = preload("res://scripts/world/world_state.gd")
const PlayerMover = preload("res://scripts/world/player_mover.gd")

const INTERACT_RADIUS := 24.0
const PORTAL_LOCK_TICKS := 24

## Reading these signs reveals a clue (id -> clue text). The forest board is
## the gate for the pond puzzle: reveal only after reading, never before.
const CLUE_SIGNS := {
	"dlg:sign:01-hutan-titik:00": "Hutan: peti tua di barat, gerbang timur menuju gua.",
	"dlg:sign:01-hutan-titik:02": "Kolam arus: timur menambah X, utara menambah Y.",
}

var defs: WorldDefs
var state: WorldState

## -1 reads the real keyboard; >= 0 is a QA/route override (legacy mask bits).
var external_mask := -1
var portal_lock := 0
var nearest: Dictionary = {}

var dialogue_active := false
var dialogue_id := ""
var dialogue_speaker := ""
var dialogue_pages: Array = []
var dialogue_index := 0
var dialogue_source := ""
var _dialogue_flag_name := ""
var last_dialogue_id := ""

var route_active := false
var route_stage := ""
var route_path: Array[Vector2i] = []
var route_index := 0
var route_wait := 0
var route_goal := Vector2i.ZERO
var route_stuck_ticks := 0
var route_last_pos := Vector2.ZERO
var route_arrival := Vector2.ZERO

var _interact_pressed := false
var _prev_mask := 0
var _solid_callable: Callable


func setup(p_defs: WorldDefs, p_state: WorldState) -> void:
	defs = p_defs
	state = p_state
	_solid_callable = Callable(self, "_is_solid_point")


# --- Tick ----------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if defs == null:
		return
	fixed_tick()


func fixed_tick() -> void:
	if defs == null:
		return
	portal_lock = maxi(0, portal_lock - 1)
	if route_active:
		_route_tick()
	var mask := read_mask()
	var interact_now := _consume_interact(mask)
	if dialogue_active:
		state.sprinting = false
		if interact_now:
			advance_dialogue()
		_prev_mask = mask
		state.ticks += 1
		return
	var dir := PlayerMover.dir_from_mask(mask)
	var sprint_held := (mask & PlayerMover.BTN_SPRINT) != 0 and dir != Vector2.ZERO
	var stam := PlayerMover.tick_stamina(state.stamina, sprint_held, state.sprinting)
	state.stamina = float(stam["stamina"])
	state.sprinting = bool(stam["sprinting"])
	var motion := PlayerMover.velocity(dir, state.sprinting)
	if motion != Vector2.ZERO:
		state.player_pos = PlayerMover.move_with_collision(state.player_pos, motion, _solid_callable)
		if absf(dir.x) >= absf(dir.y) and dir.x != 0.0:
			state.facing = Vector2(signf(dir.x), 0.0)
		elif dir.y != 0.0:
			state.facing = Vector2(0.0, signf(dir.y))
	_check_portal()
	_update_nearest()
	if interact_now:
		interact()
	_prev_mask = mask
	state.ticks += 1


func _consume_interact(mask: int) -> bool:
	var pressed := false
	if external_mask >= 0:
		pressed = (mask & PlayerMover.BTN_P) != 0 and (_prev_mask & PlayerMover.BTN_P) == 0
	if _interact_pressed:
		pressed = true
		_interact_pressed = false
	return pressed


func read_mask() -> int:
	if external_mask >= 0:
		return external_mask
	var m := 0
	if Input.is_action_pressed("move_up"):
		m |= PlayerMover.BTN_UP
	if Input.is_action_pressed("move_down"):
		m |= PlayerMover.BTN_DOWN
	if Input.is_action_pressed("move_left"):
		m |= PlayerMover.BTN_LEFT
	if Input.is_action_pressed("move_right"):
		m |= PlayerMover.BTN_RIGHT
	if _sprint_held():
		m |= PlayerMover.BTN_SPRINT
	return m


## "sprint" is not in project.godot InputMap yet (reported), so Shift is read
## directly; a runtime-registered sprint action is honoured when present.
func _sprint_held() -> bool:
	if InputMap.has_action("sprint") and Input.is_action_pressed("sprint"):
		return true
	return Input.is_key_pressed(KEY_SHIFT)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		_interact_pressed = true
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("quick_save"):
		save_requested.emit()
	elif event.is_action_pressed("quick_load"):
		load_requested.emit()


# --- Coordinates / collision ---------------------------------------------

func player_center() -> Vector2:
	return state.player_pos + Vector2(8.0, 8.0)


func tile_of(px: Vector2) -> Vector2i:
	return Vector2i(int(floor(px.x / 16.0)), int(floor(px.y / 16.0)))


func _is_solid_point(px: float, py: float) -> bool:
	var tx := int(floor(px / 16.0))
	var ty := int(floor(py / 16.0))
	if defs.is_solid_tile(state.map_index, tx, ty):
		return true
	return closed_gate_at(px, py)


func closed_gate_at(px: float, py: float) -> bool:
	for g in defs.gates_on(state.map_index):
		if defs.gate_open(g, state.flags):
			continue
		var r: Array = g["rect_px"]
		if px >= float(r[0]) and px < float(r[0] + r[2]) and py >= float(r[1]) and py < float(r[1] + r[3]):
			return true
	return false


# --- Portals -------------------------------------------------------------

func _check_portal() -> void:
	if portal_lock > 0:
		return
	var c := player_center()
	for p in defs.portals_on(state.map_index):
		var r: Array = p["rect"]
		if c.x >= float(r[0]) and c.x < float(r[0] + r[2]) and c.y >= float(r[1]) and c.y < float(r[1] + r[3]):
			var from := state.map_index
			var pspawn: Array = p["spawn"]
			enter_map(int(p["target_map"]), Vector2(float(pspawn[0]), float(pspawn[1])))
			state.portal_uses += 1
			portal_used.emit(from, state.map_index)
			return


func enter_map(index: int, pos: Vector2) -> void:
	state.map_index = index
	state.player_pos = pos
	state.mark_visited(index)
	portal_lock = PORTAL_LOCK_TICKS
	route_path.clear()
	route_index = 0
	_close_dialogue(false)
	nearest = {}
	map_changed.emit(index)


# --- Interaction ---------------------------------------------------------

func _update_nearest() -> void:
	var c := player_center()
	var best: Dictionary = {}
	var best_dist := INTERACT_RADIUS
	for npc in defs.npcs_on(state.map_index):
		var nc := _center_of(npc)
		var d := c.distance_to(nc)
		if d < best_dist:
			best_dist = d
			best = {"kind": "npc", "id": str(npc["stable_id"]), "name": str(npc["name"]), "data": npc}
	for sign in defs.signs_on(state.map_index):
		var sc := _center_of(sign)
		var d := c.distance_to(sc)
		if d < best_dist:
			best_dist = d
			best = {"kind": "sign", "id": str(sign["stable_id"]), "name": "Papan", "data": sign}
	for chest in defs.chests_on(state.map_index):
		if state.chest_taken.has(str(chest["stable_id"])):
			continue
		var cc := _center_of(chest)
		var d := c.distance_to(cc)
		if d < best_dist:
			best_dist = d
			best = {"kind": "chest", "id": str(chest["stable_id"]), "name": "Peti tua", "data": chest}
	var changed: bool = str(best.get("id", "")) != str(nearest.get("id", "")) or best.get("kind") != nearest.get("kind")
	nearest = best
	if changed:
		nearest_changed.emit(nearest)


func _center_of(rec: Dictionary) -> Vector2:
	if rec.has("center"):
		var c: Array = rec["center"]
		return Vector2(float(c[0]), float(c[1]))
	if rec.has("tile"):
		var t: Array = rec["tile"]
		return Vector2(float(t[0]) * 16.0 + 8.0, float(t[1]) * 16.0 + 8.0)
	if rec.has("position"):
		var p: Array = rec["position"]
		return Vector2(float(p[0]) + 8.0, float(p[1]) + 8.0)
	return Vector2.ZERO


func interact() -> void:
	if nearest.is_empty():
		return
	match str(nearest["kind"]):
		"npc":
			var npc: Dictionary = nearest["data"]
			open_dialogue(str(npc["dialogue_id"]), str(npc["stable_id"]))
		"sign":
			var sign: Dictionary = nearest["data"]
			open_dialogue(str(sign["text_id"]), str(sign["stable_id"]))
		"chest":
			var chest: Dictionary = nearest["data"]
			var sid := str(chest["stable_id"])
			if state.chest_taken.has(sid):
				return
			state.chest_taken[sid] = true
			var grant: Dictionary = chest.get("grant_flag", {})
			var flag_name := str(grant.get("name", ""))
			if flag_name != "" and state.set_flag_name(flag_name):
				flags_changed.emit(state.flags)
				objective_changed.emit(objective_text())
			open_dialogue(str(chest["text_id"]), sid)


func open_dialogue(id: String, source_id: String) -> void:
	var pages := defs.dialogue_pages(id)
	if pages.is_empty():
		return
	dialogue_active = true
	dialogue_id = id
	dialogue_speaker = defs.dialogue_speaker(id)
	dialogue_pages = pages
	dialogue_index = 0
	dialogue_source = source_id
	last_dialogue_id = id
	_dialogue_flag_name = ""
	for npc in defs.npcs_on(state.map_index):
		if str(npc.get("stable_id", "")) == source_id:
			var sf: Dictionary = npc.get("set_flag", {})
			_dialogue_flag_name = str(sf.get("name", ""))
			break
	var clue_text := str(CLUE_SIGNS.get(id, ""))
	if clue_text != "" and state.add_clue(id, clue_text):
		clue_added.emit(id, clue_text)
	dialogue_opened.emit(dialogue_speaker, dialogue_pages, source_id)
	dialogue_page_changed.emit(dialogue_index, dialogue_pages.size())


func advance_dialogue() -> void:
	if not dialogue_active:
		return
	dialogue_index += 1
	if dialogue_index >= dialogue_pages.size():
		_close_dialogue(true)
	else:
		dialogue_page_changed.emit(dialogue_index, dialogue_pages.size())


func _close_dialogue(apply_flags: bool) -> void:
	if not dialogue_active:
		return
	var source := dialogue_source
	dialogue_active = false
	dialogue_pages = []
	dialogue_index = 0
	dialogue_source = ""
	if apply_flags and _dialogue_flag_name != "" and state.set_flag_name(_dialogue_flag_name):
		flags_changed.emit(state.flags)
		objective_changed.emit(objective_text())
	_dialogue_flag_name = ""
	dialogue_closed.emit(source)


# --- Objective / clue ----------------------------------------------------

func objective_text() -> String:
	return defs.main_quest_text(state.flags)


## Where the next objective is, for the HUD marker: map + world position.
func objective_target() -> Dictionary:
	var bit_quest := state.flag_bit("FLAG_QUEST")
	var bit_key := state.flag_bit("FLAG_KEY")
	if not state.has_flag(bit_quest):
		for npc in defs.npcs_on(0):
			if str(npc.get("name", "")).contains("Kakek"):
				return {"map": 0, "pos": _center_of(npc), "label": "Kakek Vektor"}
	if not state.has_flag(bit_key):
		for chest in defs.chests_on(1):
			return {"map": 1, "pos": _center_of(chest), "label": "Peti tua"}
	for gate in defs.gates_on(1):
		var r: Array = gate["rect_px"]
		return {"map": 1, "pos": Vector2(float(r[0]) + float(r[2]) * 0.5, float(r[1]) + float(r[3]) * 0.5), "label": "Gerbang timur"}
	return {"map": state.map_index, "pos": player_center(), "label": ""}


# --- Route ---------------------------------------------------------------

func start_normal_route(reset_first := true) -> void:
	if reset_first:
		reset_world()
	route_active = true
	route_stuck_ticks = 0
	route_last_pos = state.player_pos
	_set_route_stage("to_kakek")
	var goal := _goal_near_npc(_kakek())
	if goal.x >= 0:
		_build_path(goal)
	else:
		_set_route_stage("stuck")


func _kakek() -> Dictionary:
	for npc in defs.npcs_on(0):
		if str(npc.get("name", "")).contains("Kakek"):
			return npc
	return {}


func _goal_near_npc(npc: Dictionary) -> Vector2i:
	if npc.is_empty():
		return Vector2i(-1, -1)
	var t: Array = npc["tile"]
	var base := Vector2i(int(t[0]), int(t[1]))
	for off in [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1)]:
		if _walkable_tile(base + off):
			return base + off
	return Vector2i(-1, -1)


func _set_route_stage(stage: String) -> void:
	route_stage = stage
	route_wait = 0
	route_stage_changed.emit(stage)


func _route_tick() -> void:
	if route_stage == "arrived" or route_stage == "stuck":
		route_active = false
		return
	if state.player_pos.distance_to(route_last_pos) < 0.02:
		route_stuck_ticks += 1
		if route_stuck_ticks > 180:
			_set_route_stage("stuck")
			toast.emit("Rute berhenti: pemain tidak bergerak 3 detik.")
			return
	else:
		route_stuck_ticks = 0
		route_last_pos = state.player_pos

	match route_stage:
		"to_kakek":
			if _follow_path():
				_set_route_stage("talk_kakek")
				route_wait = 12
		"talk_kakek":
			external_mask = 0
			route_wait += 1
			if dialogue_active:
				if route_wait % 25 == 0:
					_interact_pressed = true
			else:
				if route_wait > 30 and route_wait % 20 == 0:
					_interact_pressed = true
				if route_wait > 400:
					_set_route_stage("stuck")
					return
				if state.has_flag_name("FLAG_QUEST"):
					_set_route_stage("to_portal")
					_build_path(_portal_tile(0))
		"to_portal":
			if state.map_index == 1:
				route_arrival = state.player_pos
				_set_route_stage("arrived")
				external_mask = 0
				return
			if _follow_path():
				# Path exhausted but the portal did not trigger: retry the tile.
				_build_path(_portal_tile(0))
		_:
			pass


func _portal_tile(map_index: int) -> Vector2i:
	for p in defs.portals_on(map_index):
		if int(p["target_map"]) == 1:
			var t: Array = p["center_tile"]
			return Vector2i(int(t[0]), int(t[1]))
	return Vector2i(-1, -1)


func _follow_path() -> bool:
	if route_path.is_empty():
		return true
	if route_index >= route_path.size():
		route_path.clear()
		route_index = 0
		external_mask = 0
		return true
	var target := route_path[route_index]
	var target_center := Vector2(float(target.x) * 16.0 + 8.0, float(target.y) * 16.0 + 8.0)
	var to := target_center - player_center()
	if to.length() < 1.5:
		route_index += 1
		return false
	var d := to.normalized()
	var mask := PlayerMover.BTN_SPRINT
	if d.y < -0.35:
		mask |= PlayerMover.BTN_UP
	if d.y > 0.35:
		mask |= PlayerMover.BTN_DOWN
	if d.x < -0.35:
		mask |= PlayerMover.BTN_LEFT
	if d.x > 0.35:
		mask |= PlayerMover.BTN_RIGHT
	external_mask = mask
	return false


func _build_path(goal: Vector2i) -> void:
	route_path.clear()
	route_index = 0
	route_goal = goal
	if goal.x < 0:
		return
	var start := tile_of(player_center())
	var came: Dictionary = {}
	var queue: Array[Vector2i] = [start]
	var visited: Dictionary = {start: true}
	var found := false
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		if cur == goal:
			found = true
			break
		for off in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
				Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var nxt: Vector2i = cur + off
			if visited.has(nxt) or not _walkable_tile(nxt):
				continue
			if off.x != 0 and off.y != 0:
				if not _walkable_tile(cur + Vector2i(off.x, 0)) or not _walkable_tile(cur + Vector2i(0, off.y)):
					continue
			visited[nxt] = true
			came[nxt] = cur
			queue.append(nxt)
	if not found:
		route_path.clear()
		_set_route_stage("stuck")
		toast.emit("Rute: tidak ada jalan ke %s." % str(goal))
		return
	var node := goal
	var reversed: Array[Vector2i] = []
	while node != start:
		reversed.append(node)
		node = came[node]
	for i in range(reversed.size() - 1, -1, -1):
		route_path.append(reversed[i])


func _walkable_tile(t: Vector2i) -> bool:
	if defs.is_solid_tile(state.map_index, t.x, t.y):
		return false
	var c := Vector2(float(t.x) * 16.0 + 8.0, float(t.y) * 16.0 + 8.0)
	return not closed_gate_at(c.x, c.y)


# --- Reset / save --------------------------------------------------------

func reset_world() -> void:
	state.reset()
	state.map_index = 0
	state.player_pos = defs.spawn(0)
	state.mark_visited(0)
	portal_lock = PORTAL_LOCK_TICKS
	dialogue_active = false
	dialogue_pages = []
	external_mask = -1
	nearest = {}
	route_path.clear()
	route_index = 0
	world_reset.emit()
	map_changed.emit(0)
	flags_changed.emit(0)
	objective_changed.emit(objective_text())


func apply_state(data: Dictionary) -> bool:
	if not state.from_dict(data):
		return false
	portal_lock = PORTAL_LOCK_TICKS
	dialogue_active = false
	dialogue_pages = []
	nearest = {}
	route_path.clear()
	map_changed.emit(state.map_index)
	flags_changed.emit(state.flags)
	objective_changed.emit(objective_text())
	return true


# --- QA commands ---------------------------------------------------------

func press_interact() -> void:
	_interact_pressed = true


func run_command(cmd: String) -> bool:
	var parts := cmd.split(":", true, 1)
	var head := parts[0]
	var arg := parts[1] if parts.size() > 1 else ""
	match head:
		"move":
			external_mask = int(arg)
		"input":
			if arg == "clear":
				external_mask = -1
		"interact":
			press_interact()
		"teleport":
			var nums := arg.split(",")
			if nums.size() == 3:
				enter_map(int(nums[0]), Vector2(float(nums[1]), float(nums[2])))
		"route":
			if arg == "start":
				start_normal_route()
			elif arg == "stop":
				route_active = false
			elif arg == "reset":
				reset_world()
		"flag":
			if state.set_flag_name(arg):
				flags_changed.emit(state.flags)
				objective_changed.emit(objective_text())
		"step":
			var n := int(arg)
			for _i in range(n):
				fixed_tick()
		"state":
			pass
		_:
			return false
	return true


func get_state() -> Dictionary:
	var target := objective_target()
	return {
		"map": state.map_index,
		"map_name": defs.map_name(state.map_index),
		"x": state.player_pos.x,
		"y": state.player_pos.y,
		"cx": player_center().x,
		"cy": player_center().y,
		"tile_x": tile_of(state.player_pos).x,
		"tile_y": tile_of(state.player_pos).y,
		"flags": state.flags,
		"flag_quest": state.has_flag_name("FLAG_QUEST"),
		"flag_key": state.has_flag_name("FLAG_KEY"),
		"stamina": state.stamina,
		"sprinting": state.sprinting,
		"objective": objective_text(),
		"objective_target": target.get("label", ""),
		"objective_map": target.get("map", -1),
		"clues": state.clues.size(),
		"dialogue": dialogue_active,
		"dialogue_id": dialogue_id,
		"dialogue_page": dialogue_index,
		"dialogue_pages": dialogue_pages.size(),
		"portal_uses": state.portal_uses,
		"chest_taken": state.chest_taken.size(),
		"visited": state.visited.keys(),
		"near": str(nearest.get("id", "")),
		"near_kind": str(nearest.get("kind", "")),
		"route": route_stage,
		"route_active": route_active,
		"ticks": state.ticks,
	}

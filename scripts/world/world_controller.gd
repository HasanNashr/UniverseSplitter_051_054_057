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
signal battle_started(info: Dictionary)
signal battle_ended(result: Dictionary)
signal coins_changed(coins: int)
signal quest_changed()
signal ending_reached()

const WorldDefs = preload("res://scripts/world/world_defs.gd")
const WorldState = preload("res://scripts/world/world_state.gd")
const PlayerMover = preload("res://scripts/world/player_mover.gd")
const StoryDirector = preload("res://core/world/story_director.gd")
## Gameplay tuning lives in the shared inspector-editable resource.
const TUNING := preload("res://core/tuning/game_tuning.tres")

var defs: WorldDefs
var state: WorldState
var director: StoryDirector

## -1 reads the real keyboard; >= 0 is a QA/route override (legacy mask bits).
var external_mask := -1
## Optional movement zones (Opsi Tantangan 1 & 3). Empty by default, so every
## legacy map keeps exactly its old movement; a region can opt in by listing
## tile ids in the Inspector.
@export var ice_tiles: Array[int] = []
@export var wind_tiles: Array[int] = []
## Constant wind force in pixels per tick applied while standing on a wind tile.
@export var wind_force := Vector2.ZERO
## Momentum carried on ice; reset the moment the player leaves an ice tile.
var _ice_velocity := Vector2.ZERO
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

## Battle session (core/combat via its public BattleController API).
var battle_controller: BattleController
var battle_active := false
## A battle presentation can dispatch discrete actions through battle_ui_command.
var battle_uses_ui_commands := false
var battle_info: Dictionary = {}
var battle_elapsed := 0
var _battle_prev_mask := 0
## Tests turn this off while walking long routes; the live game keeps it on.
var encounters_enabled := true

var route_active := false
var route_stage := ""
var route_path: Array[Vector2i] = []
var route_index := 0
var route_wait := 0
var route_goal := Vector2i.ZERO
var route_stuck_ticks := 0
var route_last_pos := Vector2.ZERO
var route_arrival := Vector2.ZERO
var _route_ticks := 0

var _interact_pressed := false
var _path_pressed := false
var _prev_mask := 0
var _crate_push_wait := 0
var _solid_callable: Callable

## Port ke Rust (gdext): VvWorldController memegang aturan murni per tick
## (tile/center, patrol trainer, merchant, konsumsi tombol, konteks interaksi,
## split perintah QA). Node, sinyal dan state tetap di sini; tanpa ekstensi
## metode jatuh ke implementasi GDScript asli (_gd).
var _rust: Object = null


func _ensure_rust() -> void:
	if _rust != null:
		return
	if ClassDB.class_exists("VvWorldController"):
		_rust = ClassDB.class_call_static("VvWorldController", "create")


func setup(p_defs: WorldDefs, p_state: WorldState) -> void:
	defs = p_defs
	state = p_state
	director = StoryDirector.new(defs, state)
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
	if battle_active:
		_battle_tick(0 if battle_uses_ui_commands else read_mask())
		state.ticks += 1
		return
	if route_active:
		_route_tick()
	var mask := read_mask()
	var interact_now := _consume_interact(mask)
	var path_now := _consume_path(mask)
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
	var motion := PlayerMover.with_wind(PlayerMover.velocity(dir, state.sprinting), _wind_at())
	var on_ice := _ice_at()
	if on_ice:
		_ice_velocity = PlayerMover.ice_velocity(_ice_velocity, dir, state.sprinting)
		var before := state.player_pos
		var next := PlayerMover.move_with_collision(before, _ice_velocity, _solid_callable)
		var delta := next - before
		# A blocked axis loses its velocity component: the slide keeps the
		# tangential speed along the wall instead of stopping dead.
		_ice_velocity = PlayerMover.project_on_normal(_ice_velocity,
			absf(_ice_velocity.x) > 0.001 and absf(delta.x) < absf(_ice_velocity.x) - 0.001,
			absf(_ice_velocity.y) > 0.001 and absf(delta.y) < absf(_ice_velocity.y) - 0.001)
		motion = _ice_velocity
		state.player_pos = next
	else:
		_ice_velocity = Vector2.ZERO
	if motion != Vector2.ZERO:
		if not on_ice:
			_try_push_crate(dir)
			state.player_pos = PlayerMover.move_with_collision(state.player_pos, motion, _solid_callable)
		if absf(dir.x) >= absf(dir.y) and dir.x != 0.0:
			state.facing = Vector2(signf(dir.x), 0.0)
		elif dir.y != 0.0:
			state.facing = Vector2(0.0, signf(dir.y))
	_check_portal()
	_update_nearest()
	if interact_now:
		interact()
	elif path_now:
		path_interact()
	_check_encounters()
	_prev_mask = mask
	state.ticks += 1


func _consume_interact(mask: int) -> bool:
	_ensure_rust()
	if _rust != null:
		var result: Dictionary = _rust.call("consume_press", mask, _prev_mask, external_mask, _interact_pressed, PlayerMover.BTN_A)
		_interact_pressed = bool(result["queued"])
		return bool(result["pressed"])
	return _gd_consume_interact(mask)


func _gd_consume_interact(mask: int) -> bool:
	var pressed := false
	if external_mask >= 0:
		var bit := PlayerMover.BTN_A
		pressed = (mask & bit) != 0 and (_prev_mask & bit) == 0
	if _interact_pressed:
		pressed = true
		_interact_pressed = false
	return pressed


func _consume_path(mask: int) -> bool:
	_ensure_rust()
	if _rust != null:
		var result: Dictionary = _rust.call("consume_press", mask, _prev_mask, external_mask, _path_pressed, PlayerMover.BTN_P)
		_path_pressed = bool(result["queued"])
		return bool(result["pressed"])
	return _gd_consume_path(mask)


func _gd_consume_path(mask: int) -> bool:
	var pressed := false
	if external_mask >= 0:
		var bit := PlayerMover.BTN_P
		pressed = (mask & bit) != 0 and (_prev_mask & bit) == 0
	if _path_pressed:
		pressed = true
		_path_pressed = false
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
	if Input.is_action_pressed("interact") or (battle_active and Input.is_action_pressed("ui_accept")):
		m |= PlayerMover.BTN_A
	if Input.is_key_pressed(KEY_X) or Input.is_key_pressed(KEY_J) or (battle_active and (Input.is_key_pressed(KEY_B) or Input.is_key_pressed(KEY_Q))):
		m |= PlayerMover.BTN_B
	if Input.is_key_pressed(KEY_P) or (battle_active and Input.is_key_pressed(KEY_G)):
		m |= PlayerMover.BTN_P
	if battle_active:
		if Input.is_action_pressed("ui_up"): m |= PlayerMover.BTN_UP
		if Input.is_action_pressed("ui_down"): m |= PlayerMover.BTN_DOWN
		if Input.is_action_pressed("ui_left"): m |= PlayerMover.BTN_LEFT
		if Input.is_action_pressed("ui_right"): m |= PlayerMover.BTN_RIGHT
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
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_P:
		_path_pressed = true
	elif event.is_action_pressed("quick_save"):
		save_requested.emit()
	elif event.is_action_pressed("quick_load"):
		load_requested.emit()


# --- Coordinates / collision ---------------------------------------------

func player_center() -> Vector2:
	return state.player_pos + Vector2(8.0, 8.0)


func tile_of(px: Vector2) -> Vector2i:
	_ensure_rust()
	if _rust != null:
		return _rust.call("tile_of", px)
	return _gd_tile_of(px)


func _gd_tile_of(px: Vector2) -> Vector2i:
	return Vector2i(int(floor(px.x / 16.0)), int(floor(px.y / 16.0)))


## Tile id under the player's centre, used by the optional ice/wind zones.
func _zone_tile() -> int:
	var t := tile_of(player_center())
	return defs.tile_at(state.map_index, t.x, t.y)


func _ice_at() -> bool:
	return ice_tiles.has(_zone_tile())


func _wind_at() -> Vector2:
	return wind_force if wind_tiles.has(_zone_tile()) else Vector2.ZERO


func _is_solid_point(px: float, py: float) -> bool:
	var tx := int(floor(px / 16.0))
	var ty := int(floor(py / 16.0))
	# An open basis bridge turns its water tiles into walkable planks.
	if director != null and director.bridge_walkable_tile(state.map_index, Vector2i(tx, ty)):
		return false
	if defs.is_solid_tile(state.map_index, tx, ty):
		return true
	var crate := state.crate_tile(state.map_index)
	if crate.x >= 0:
		var crate_rect := Rect2(Vector2(crate.x * 16.0, crate.y * 16.0), Vector2(16.0, 16.0))
		if crate_rect.has_point(Vector2(px, py)):
			return true
	return closed_gate_at(px, py)


## Push the region crate when the player walks straight into it. A short
## cooldown keeps one held direction from moving it every physics tick.
func _try_push_crate(dir: Vector2) -> void:
	if _crate_push_wait > 0:
		_crate_push_wait -= 1
		return
	var crate := state.crate_tile(state.map_index)
	if crate.x < 0:
		return
	var probe := Rect2(state.player_pos, Vector2(16.0, 16.0))
	var push_dir := Vector2i.ZERO
	if absf(dir.x) >= absf(dir.y) and dir.x != 0.0:
		probe.position.x += signf(dir.x) * TUNING.crate_probe_offset
		push_dir = Vector2i(int(signf(dir.x)), 0)
	elif dir.y != 0.0:
		probe.position.y += signf(dir.y) * TUNING.crate_probe_offset
		push_dir = Vector2i(0, int(signf(dir.y)))
	if push_dir == Vector2i.ZERO:
		return
	var crate_rect := Rect2(Vector2(crate.x * 16.0, crate.y * 16.0), Vector2(16.0, 16.0))
	if not crate_rect.intersects(probe):
		return
	var result: Dictionary = director.crate_push(push_dir, _solid_callable)
	if bool(result.get("moved", false)):
		_crate_push_wait = TUNING.crate_push_cooldown
		toast.emit("Peti bergeser.")


func closed_gate_at(px: float, py: float) -> bool:
	for g in defs.gates_on(state.map_index):
		if gate_open(g):
			continue
		var r: Array = g["rect_px"]
		if px >= float(r[0]) and px < float(r[0] + r[2]) and py >= float(r[1]) and py < float(r[1] + r[3]):
			return true
	return false


func gate_open(gate: Dictionary) -> bool:
	if director == null:
		return defs.gate_open(gate, state.flags)
	return director.gate_open(gate)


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
	var previous_map := state.map_index
	state.map_index = index
	state.player_pos = pos
	state.mark_visited(index)
	state.stage.set_map(index)
	portal_lock = TUNING.portal_lock_ticks
	# Momentum never crosses a map boundary (portal, teleport or save load).
	_ice_velocity = Vector2.ZERO
	# Bab 5: the weather takes one Markov step whenever the player crosses into
	# another region (not on a save/teleport inside the same map).
	if director != null and index != previous_map:
		director.advance_weather(randf())
	route_path.clear()
	route_index = 0
	_close_dialogue(false)
	nearest = {}
	# Legacy map-load rule: a deadlocked crate that is not on its plate goes
	# back to its initial tile; a crate on the plate is preserved.
	director.sanitize_crates(index)
	map_changed.emit(index)


# --- Interaction ---------------------------------------------------------

func _update_nearest() -> void:
	var c := player_center()
	var best: Dictionary = {}
	var best_dist := TUNING.interact_radius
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
	_ensure_rust()
	if _rust != null and not rec.has("patrol"):
		return _rust.call("center_of", rec)
	return _gd_center_of(rec)


func _gd_center_of(rec: Dictionary) -> Vector2:
	if rec.has("center"):
		var c: Array = rec["center"]
		return Vector2(float(c[0]), float(c[1]))
	if rec.has("tile"):
		var t: Array = rec["tile"]
		return Vector2(float(t[0]) * 16.0 + 8.0, float(t[1]) * 16.0 + 8.0)
	if rec.has("position"):
		var p: Array = rec["position"]
		return Vector2(float(p[0]) + 8.0, float(p[1]) + 8.0)
	if rec.has("patrol"):
		# Trainers carry only their patrol segment; the live position comes
		# from the shared patrol phase below.
		return trainer_position(rec)
	return Vector2.ZERO


## Trainer patrol speed in pixels per tick (same unit as PlayerMover speeds).
@export var trainer_patrol_speed := 0.9


## Trainer actor position: walks between patrol.a and patrol.b. The phase is
## derived from the global tick, so it is deterministic, needs no extra save
## state, and the encounter FOV, sprite and minimap agree with each other.
func trainer_position(rec: Dictionary) -> Vector2:
	_ensure_rust()
	var patrol: Dictionary = rec.get("patrol", {})
	if _rust != null and not patrol.is_empty():
		return _rust.call("trainer_position", rec, state.ticks, trainer_patrol_speed)
	return _gd_trainer_position(rec)


func _gd_trainer_position(rec: Dictionary) -> Vector2:
	var patrol: Dictionary = rec.get("patrol", {})
	if patrol.is_empty():
		return _center_of(rec)
	var pa := _patrol_point(patrol, "a")
	var pb := _patrol_point(patrol, "b")
	var span := pa.distance_to(pb)
	if span < 1.0:
		return pa
	var travel := fmod(float(state.ticks) * trainer_patrol_speed, span * 2.0)
	var t := travel / span if travel <= span else (span * 2.0 - travel) / span
	return pa.lerp(pb, t)


## Unit direction of the current patrol leg (used for facing and the FOV cone).
func trainer_direction(rec: Dictionary) -> Vector2:
	_ensure_rust()
	var patrol: Dictionary = rec.get("patrol", {})
	if _rust != null and not patrol.is_empty():
		return _rust.call("trainer_direction", rec, state.ticks, trainer_patrol_speed)
	return _gd_trainer_direction(rec)


func _gd_trainer_direction(rec: Dictionary) -> Vector2:
	var patrol: Dictionary = rec.get("patrol", {})
	if patrol.is_empty():
		return Vector2.ZERO
	var pa := _patrol_point(patrol, "a")
	var pb := _patrol_point(patrol, "b")
	var span := pa.distance_to(pb)
	if span < 1.0:
		return Vector2.ZERO
	var travel := fmod(float(state.ticks) * trainer_patrol_speed, span * 2.0)
	return (pb - pa).normalized() if travel <= span else (pa - pb).normalized()


func _patrol_point(patrol: Dictionary, key: String) -> Vector2:
	_ensure_rust()
	if _rust != null:
		return _rust.call("patrol_point", patrol, key)
	return _gd_patrol_point(patrol, key)


func _gd_patrol_point(patrol: Dictionary, key: String) -> Vector2:
	var p: Array = patrol.get(key, [0, 0])
	return Vector2(float(p[0]) + 8.0, float(p[1]) + 8.0)


func interact() -> void:
	if nearest.is_empty():
		return
	match str(nearest["kind"]):
		"npc":
			_apply_events(director.talk(nearest["data"]))
		"sign":
			_apply_events(director.read_sign(nearest["data"]))
		"chest":
			_apply_events(director.open_chest(nearest["data"]))


## P (path action) next to an NPC: Selidik, Kutil, Pulihkan, Istirahat,
## Coba arus, Lapor or Bantu, exactly as the legacy field input.
func path_interact() -> void:
	if nearest.is_empty() or str(nearest["kind"]) != "npc":
		return
	_apply_events(director.path_action(nearest["data"]))


# --- Player-facing puzzle input ------------------------------------------
# The HUD panel calls these exactly like the QA bridge does, so both paths
# share one rule implementation.

## Which puzzle the player can work on here ("" = none).
func puzzle_kind() -> String:
	var c := player_center()
	match state.map_index:
		5:
			if c.distance_to(Vector2(12 * 16 + 8, 3 * 16 + 8)) < TUNING.puzzle_radius:
				return "vector_gate"
			return advanced_puzzle_kind()
		7:
			var cap := director.captain_tile()
			if c.distance_to(Vector2(cap.x * 16 + 8, cap.y * 16 + 8)) < TUNING.puzzle_radius:
				return "harbor"
		1:
			if c.distance_to(Vector2(43 * 16 + 8, 20 * 16 + 8)) < TUNING.puzzle_radius:
				return "forest"
			var board := director.basis_board_tile()
			if c.distance_to(Vector2(board.x * 16 + 8, board.y * 16 + 8)) < TUNING.puzzle_radius:
				return "basis"
	return ""


## These two authored entrances are the current, independently playable
## part of the matrix lab / tower expansion. The other rooms will connect
## here when their puzzle implementations are available.
func advanced_puzzles_enabled() -> bool:
	if "--legacy-matrix-puzzles" in OS.get_cmdline_user_args():
		return false
	return OS.has_feature("editor") or OS.has_feature("vv_presentation") or OS.has_feature("qa_bridge") \
		or bool(ProjectSettings.get_setting("vector_flow/use_matrix_puzzles", false))


func advanced_puzzle_kind() -> String:
	if state.map_index != 5 or not advanced_puzzles_enabled():
		return ""
	var nearest_kind := ""
	var distance := TUNING.puzzle_radius
	for kind in ["vault", "spl", "lift", "rank", "mirror", "altar", "guardian"]:
		var point: Variant = defs.puzzle_point(state.map_index, kind)
		if point is Vector2:
			var next_distance := player_center().distance_to(point)
			if next_distance < distance:
				distance = next_distance
				nearest_kind = kind
	return nearest_kind


## Basement rooms form B1 -> B2 -> B3 -> B4; the tower starts again at L1.
## The authored prerequisite is only enforced on completion, so a room can
## still be inspected early.
const ADVANCED_PUZZLE_PREREQUISITES := {
	"vault": "", "spl": "vault", "lift": "spl", "rank": "lift",
	"altar": "", "mirror": "altar", "guardian": "mirror",
}


func advanced_puzzle_prerequisite(kind: String) -> String:
	var prerequisite := str(ADVANCED_PUZZLE_PREREQUISITES.get(kind, ""))
	if prerequisite.is_empty() or advanced_puzzle_completed(prerequisite):
		return ""
	return prerequisite


func advanced_puzzle_locked(kind: String) -> bool:
	# A finished room stays inspectable even if a prerequisite flag was lost
	# from an old save; the lock only guards new progress.
	if advanced_puzzle_completed(kind):
		return false
	return not advanced_puzzle_prerequisite(kind).is_empty()


## True once all three tower floors L1-L3 are verified.
func tower_puzzles_complete() -> bool:
	for kind in ["altar", "mirror", "guardian"]:
		if not advanced_puzzle_completed(kind):
			return false
	return true


## True once every basement room B1-B4 is verified; the exit ladder of the
## matrix laboratory hangs off this.
func basement_puzzles_complete() -> bool:
	for kind in ["vault", "spl", "lift", "rank"]:
		if not advanced_puzzle_completed(kind):
			return false
	return true


func advanced_puzzle_name(kind: String) -> String:
	return str({
		"vault": "B1 · Brankas Determinan",
		"mirror": "L2 · Ruang Cermin",
		"spl": "B2 · Kalibrasi SPL",
		"lift": "B3 · Lift Matriks",
		"rank": "B4 · Verifikasi Rank",
		"altar": "L1 · Altar Ortonormal",
		"guardian": "L3 · Guardian Eigen",
	}.get(kind, ""))


func advanced_puzzle_completed(kind: String) -> bool:
	match kind:
		"vault": return state.vault_unlocked
		"mirror": return state.mirror_puzzle_solved
		"spl": return state.spl_calibrated
		"lift": return state.lift_activated
		"rank": return state.skill_rank_verified
		"altar": return state.subspace_verified and state.ortho_gate_unlocked
		"guardian": return state.tower_boss_defeated
	return false


## Called by the verified room's solved signal. The recorded status is
## monotonic and only accessible in the matching room's interaction range.
func complete_advanced_puzzle(kind: String) -> bool:
	if kind != advanced_puzzle_kind() or kind.is_empty() or advanced_puzzle_completed(kind):
		return false
	if advanced_puzzle_locked(kind):
		return false
	match kind:
		"vault": state.vault_unlocked = true
		"mirror": state.mirror_puzzle_solved = true
		"spl": state.spl_calibrated = true
		"lift": state.lift_activated = true
		"rank": state.skill_rank_verified = true
		"altar":
			state.subspace_verified = true
			state.ortho_gate_unlocked = true
		"guardian": state.tower_boss_defeated = true
		_: return false
	return true


## Presentation readout of the same interaction targets used by field input.
func interaction_context() -> Dictionary:
	if dialogue_active or battle_active:
		return {}
	var puzzle := puzzle_kind()
	var puzzle_name := str({
		"vector_gate": "Gerbang Vektor",
		"harbor": "Peta Arus",
		"forest": "Teka-teki Arus",
		"vault": "B1 · Brankas Determinan",
		"mirror": "L2 · Ruang Cermin",
		"spl": "B2 · Kalibrasi SPL",
		"lift": "B3 · Lift Matriks",
		"rank": "B4 · Verifikasi Rank",
		"altar": "L1 · Altar Ortonormal",
		"guardian": "L3 · Guardian Eigen",
	}.get(puzzle, ""))
	_ensure_rust()
	if _rust != null:
		return _rust.call("interaction_context", nearest, puzzle_name)
	return _gd_interaction_context(puzzle_name)


func _gd_interaction_context(puzzle_name: String) -> Dictionary:
	if nearest.is_empty():
		if puzzle_name.is_empty():
			return {}
		return {"action": "Periksa", "name": puzzle_name, "key": "F"}
	var kind := str(nearest.get("kind", ""))
	var name := str(nearest.get("name", ""))
	var action := str({"npc": "Bicara", "sign": "Baca", "chest": "Buka"}.get(kind, ""))
	var context := {"action": action, "name": name, "key": "E"}
	var alternate: Array[String] = []
	if not puzzle_name.is_empty():
		alternate.append("F · " + puzzle_name)
	if is_near_merchant():
		alternate.append("M · Belanja di Inventori")
	elif kind == "npc":
		var npc: Dictionary = nearest["data"]
		var path: Dictionary = npc.get("path_action", {})
		if not str(path.get("name", "")).is_empty():
			alternate.append("P · " + str(path["name"]))
	if not alternate.is_empty():
		context["alternate"] = "   ".join(alternate)
	return context


func is_near_merchant() -> bool:
	_ensure_rust()
	if _rust != null:
		return bool(_rust.call("is_near_merchant", nearest))
	return _gd_is_near_merchant()


func _gd_is_near_merchant() -> bool:
	return nearest.get("kind", "") == "npc" and "pedagang" in str(nearest.get("name", "")).to_lower()


func _reward_toast(coins: int, tonics: int) -> String:
	_ensure_rust()
	if _rust != null:
		return str(_rust.call("reward_toast", coins, tonics))
	return _gd_reward_toast(coins, tonics)


func _gd_reward_toast(coins: int, tonics: int) -> String:
	return "Hadiah: %d koin%s" % [coins, ", %d tonik" % tonics if tonics > 0 else ""]


func submit_vector_gate(answer: Vector2i) -> void:
	_apply_events(director.submit_vector_gate(answer))


func submit_harbor_chart(answer: int) -> void:
	_apply_events(director.submit_harbor_chart(answer))


## Player-facing harbor report. The F panel near Kapten Perahu calls this, so a
## real player can hand the chart in (previously only the QA bridge could).
func submit_harbor_report() -> void:
	_apply_events(director.submit_harbor_report())


func toggle_forest_current(index: int) -> void:
	_apply_events(director.toggle_forest_current(index))


func try_forest_current() -> void:
	_apply_events(director.try_forest_current())


## Bab 4: pick the two columns of B = [a b].
func select_basis_pair(first: int, second: int) -> void:
	_apply_events(director.select_basis_pair(first, second))


## Bab 4: clear the columns when the player deselects one.
func clear_basis_pair() -> void:
	director.clear_basis_pair()


## Bab 4: submit c = (c1, c2) for B c = t.
func submit_basis_coordinates(coordinates: Vector2) -> void:
	_apply_events(director.submit_basis_coordinates(coordinates))


func _apply_events(events: Array) -> void:
	for event in events:
		if not (event is Dictionary):
			continue
		match str(event.get("type", "")):
			"dialogue":
				open_dialogue(
					str(event.get("id", "")), str(event.get("source", "")),
					event.get("pages", []), str(event.get("set_flag", ""))
				)
			"flag":
				flags_changed.emit(state.flags)
				quest_changed.emit()
				objective_changed.emit(objective_text())
			"toast":
				toast.emit(str(event.get("text", "")))
			"reward":
				coins_changed.emit(state.stage.coins)
				toast.emit(_reward_toast(int(event.get("coins", 0)), int(event.get("tonics", 0))))
			"heal":
				toast.emit("HP dan stamina regu pulih.")
			"quest":
				quest_changed.emit()
			"battle":
				start_battle(event)
			"clue":
				clue_added.emit(str(event.get("id", "")), str(event.get("text", "")))


func open_dialogue(id: String, source_id: String, pages_override: Array = [], set_flag_override: String = "") -> void:
	var pages: Array = pages_override if not pages_override.is_empty() else defs.dialogue_pages(id)
	if pages.is_empty():
		return
	dialogue_active = true
	dialogue_id = id
	dialogue_speaker = defs.dialogue_speaker(id)
	dialogue_pages = pages
	dialogue_index = 0
	dialogue_source = source_id
	last_dialogue_id = id
	_dialogue_flag_name = set_flag_override
	if _dialogue_flag_name == "":
		for npc in defs.npcs_on(state.map_index):
			if str(npc.get("stable_id", "")) == source_id:
				var sf: Dictionary = npc.get("set_flag", {})
				_dialogue_flag_name = str(sf.get("name", ""))
				break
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
		quest_changed.emit()
		objective_changed.emit(objective_text())
	_dialogue_flag_name = ""
	dialogue_closed.emit(source)


# --- Objective / clue ----------------------------------------------------

func objective_text() -> String:
	return director.objective_text()


## Where the next objective is, for the HUD marker: map + world position.
func objective_target() -> Dictionary:
	return director.objective_target()


# --- Encounters / battle -------------------------------------------------

## Walk-into enemies and spotted trainers start a real core/combat battle.
func _check_encounters() -> void:
	if not encounters_enabled or battle_active or dialogue_active:
		return
	var c := player_center()
	for enemy in defs.enemies_on(state.map_index):
		if not director.enemy_spawn_allowed(enemy):
			continue
		if c.distance_to(_center_of(enemy)) < TUNING.encounter_contact:
			start_battle({
				"kind": int(enemy.get("visual_kind", 0)),
				"hp": int(enemy.get("hp", 40)),
				"stable_id": str(enemy.get("stable_id", "")),
				"trainer": false,
				"trainer_index": 0,
				"boss": director.is_boss(enemy),
			})
			return
	for trainer in defs.trainers_on(state.map_index):
		if not director.trainer_spawn_allowed(trainer):
			continue
		var tc := trainer_position(trainer)
		var to := c - tc
		if to.length() > TUNING.trainer_range:
			continue
		var facing := trainer_direction(trainer)
		var spotted := true
		if facing.length() > 0.001 and to.length() > 0.001:
			spotted = to.normalized().dot(facing.normalized()) >= TUNING.trainer_fov_cos
		if to.length() < TUNING.trainer_engage or spotted:
			start_battle({
				"kind": 3,
				"hp": TUNING.trainer_hp,
				"stable_id": str(trainer.get("stable_id", "")),
				"trainer": true,
				"trainer_index": int(trainer.get("index", 0)),
				"boss": false,
			})
			return


func start_battle(info: Dictionary) -> void:
	if battle_active:
		return
	battle_uses_ui_commands = false
	battle_info = info.duplicate()
	battle_controller = BattleController.new()
	# One authoritative party: load chosen equipment, jobs, learned skills and talisman before AP/BP initialization.
	var combat_state := battle_controller.state
	combat_state.equipment.assign(state.party.equipped)
	combat_state.secondary_jobs.assign(state.party.secondary)
	combat_state.talisman = state.party.talisman
	combat_state.job_progress = state.party.jobs.jp.duplicate(true)
	combat_state.job_learned = state.party.jobs.learned.duplicate(true)
	# Bab 5: the enemy stance follows the Markov chain for real field battles
	# (the standalone combat tests keep their legacy deterministic baseline).
	combat_state.set_markov_stance(true, hash(str(info.get("stable_id", ""))) + state.ticks)
	state.party.in_battle = true
	var ally_hp: Array = []
	for hp in state.party.hp:
		ally_hp.append(int(hp))
	if bool(info.get("trainer", false)):
		battle_controller.start_trainer(int(info.get("trainer_index", 0)), ally_hp)
	else:
		battle_controller.start_enemy(int(info.get("kind", 0)), int(info.get("hp", 40)), int(info.get("hp", 40)), ally_hp)
	battle_active = true
	battle_elapsed = 0
	battle_started.emit(battle_info)
	toast.emit("Pertarungan: %s" % battle_controller.state.foe_name())


func _battle_tick(mask: int) -> void:
	if battle_controller == null:
		battle_active = false
		return
	var result := battle_controller.tick(mask)
	battle_elapsed += 1
	_sync_battle(result)


## Mouse/touch commands share the same active controller and reward ledger.
func battle_ui_command(command: String) -> void:
	if not battle_active or battle_controller == null:
		return
	var s := battle_controller.state
	var button := ""
	if command.begins_with("skill:"):
		if s.phase != CombatTypes.Phase.MENU:
			return
		var index := int(command.get_slice(":", 1))
		var skills := s.skills_for(s.active_ally())
		if index < 0 or index >= skills.size() or int(skills[index].cost) > s.ap:
			return
		s.menu = index
		button = "a"
	else:
		button = str({"confirm": "a", "timing": "a", "quick": "b", "guard": "p", "parry": "p", "dodge": "b", "left": "left", "right": "right", "up": "up", "down": "down"}.get(command, ""))
	if button != "":
		_sync_battle(battle_controller.press(button))


func _sync_battle(result: Dictionary) -> void:
	for i in mini(state.party.hp.size(), battle_controller.state.allies.size()):
		state.party.hp[i] = int((battle_controller.state.allies[i] as BattleState.AllyState).hp)
	if battle_controller.state.ended:
		_finish_battle(result)


func _finish_battle(result: Dictionary) -> void:
	battle_active = false
	state.party.in_battle = false
	state.party.jobs.jp = battle_controller.state.job_progress.duplicate(true)
	state.party.jobs.learned = battle_controller.state.job_learned.duplicate(true)
	var outcome := str(result.get("outcome", battle_controller.state.outcome))
	if outcome == "won":
		var reward: Dictionary = result.get("reward", {})
		state.stage.coins += int(reward.get("coins", 0))
		if bool(battle_info.get("trainer", false)):
			state.mark_trainer_cleared(str(battle_info.get("stable_id", "")))
		else:
			var enemy := defs.entity_by_stable_id("enemies", str(battle_info.get("stable_id", "")))
			if not enemy.is_empty():
				_apply_events(director.on_enemy_defeated(enemy))
		coins_changed.emit(state.stage.coins)
		toast.emit("Menang! +%d koin" % int(reward.get("coins", 0)))
	else:
		state.player_pos = defs.spawn(state.map_index)
		for i in range(state.party.hp.size()):
			state.party.hp[i] = state.party.max_hp(i)
		toast.emit("Kalah... regu bangkit di pintu masuk wilayah.")
	_record_stance_log(outcome)
	battle_ended.emit(result)


## Bab 5 persistence: one row per enemy turn, keyed by the unique encounter id.
## The unique key makes a retried save idempotent (no duplicate turn records).
func _record_stance_log(outcome: String) -> void:
	if battle_controller == null:
		return
	var bs: BattleState = battle_controller.state
	if bs == null or not bs.markov_enabled:
		return
	for row in bs.stance_history:
		var index := int(row.get("turn", 0))
		var key := "%s:%d" % [bs.encounter_id, index]
		state.record_battle_entry(key, {
			"encounter": bs.encounter_id,
			"turn": index,
			"stance": int(row.get("stance", 0)),
			"stance_name": str(row.get("stance_name", "")),
			"odds_attack": float(row.get("odds_attack", 0.0)),
			"odds_defend": float(row.get("odds_defend", 0.0)),
			"outcome": outcome,
			"weather": state.weather_index,
		})


## Deterministic battle policy used by the headless route/save tests.
func battle_auto_mask() -> int:
	if battle_controller == null:
		return 0
	var s: BattleState = battle_controller.state
	match s.phase:
		CombatTypes.Phase.MENU:
			return PlayerMover.BTN_B
		CombatTypes.Phase.PLAYER_PREP:
			return PlayerMover.BTN_A if s.strike_ready(s.timer) else 0
		CombatTypes.Phase.ENEMY_WINDUP:
			return PlayerMover.BTN_P if s.timer <= s.parry_window() else 0
	return 0


## Drive the active battle to its end with the deterministic policy.
func resolve_battle_auto(max_ticks := 40000) -> Dictionary:
	var ticks := 0
	while battle_active and ticks < max_ticks:
		external_mask = battle_auto_mask()
		fixed_tick()
		ticks += 1
	external_mask = -1
	if battle_active:
		return {"outcome": "timeout", "ticks": ticks}
	return {"outcome": battle_controller.state.outcome, "ticks": ticks}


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
	if state.player_pos.distance_to(route_last_pos) < TUNING.route_stuck_distance:
		route_stuck_ticks += 1
		if route_stuck_ticks > TUNING.route_stuck_ticks:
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
	if to.length() < TUNING.route_waypoint_tolerance:
		route_index += 1
		return false
	var d := to.normalized()
	var mask := PlayerMover.BTN_SPRINT
	if d.y < -TUNING.route_direction_threshold:
		mask |= PlayerMover.BTN_UP
	if d.y > TUNING.route_direction_threshold:
		mask |= PlayerMover.BTN_DOWN
	if d.x < -TUNING.route_direction_threshold:
		mask |= PlayerMover.BTN_LEFT
	if d.x > TUNING.route_direction_threshold:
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
	var head := 0
	var visited: Dictionary = {start: true}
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
		if director == null or not director.bridge_walkable_tile(state.map_index, t):
			return false
	var c := Vector2(float(t.x) * 16.0 + 8.0, float(t.y) * 16.0 + 8.0)
	return not closed_gate_at(c.x, c.y)


## Public route helpers for the Phase 9 region/story tests: build a path and
## follow it one tick at a time (the same BFS and collision as the normal route).
func route_to(goal: Vector2i) -> void:
	route_path.clear()
	route_index = 0
	_build_path(goal)


func route_follow() -> bool:
	return _follow_path()


func route_remaining() -> int:
	return maxi(0, route_path.size() - route_index)


# --- Reset / save --------------------------------------------------------

func reset_world() -> void:
	state.reset()
	state.map_index = 0
	state.player_pos = defs.spawn(0)
	state.mark_visited(0)
	state.stage.set_map(0)
	director.sync_from_stage()
	portal_lock = TUNING.portal_lock_ticks
	dialogue_active = false
	dialogue_pages = []
	external_mask = -1
	nearest = {}
	route_path.clear()
	route_index = 0
	battle_active = false
	battle_controller = null
	world_reset.emit()
	map_changed.emit(0)
	flags_changed.emit(0)
	coins_changed.emit(state.stage.coins)
	objective_changed.emit(objective_text())


func apply_state(data: Dictionary) -> bool:
	if not state.from_dict(data):
		return false
	director.sync_from_stage()
	portal_lock = TUNING.portal_lock_ticks
	dialogue_active = false
	dialogue_pages = []
	nearest = {}
	route_path.clear()
	battle_active = false
	battle_controller = null
	map_changed.emit(state.map_index)
	flags_changed.emit(state.flags)
	coins_changed.emit(state.stage.coins)
	objective_changed.emit(objective_text())
	return true


func save_payload() -> Dictionary:
	var payload := state.to_dict()
	payload["stage_state"] = state.stage_state_text()
	return payload


func load_payload(data: Dictionary) -> bool:
	return apply_state(data)


# --- QA commands ---------------------------------------------------------

func press_interact() -> void:
	_interact_pressed = true


func press_path() -> void:
	_path_pressed = true


func _split_command(cmd: String) -> Dictionary:
	_ensure_rust()
	if _rust != null:
		return _rust.call("split_command", cmd)
	var parts := cmd.split(":", true, 1)
	return {"head": parts[0], "arg": parts[1] if parts.size() > 1 else ""}


func run_command(cmd: String) -> bool:
	var parts := _split_command(cmd)
	var head := str(parts["head"])
	var arg := str(parts["arg"])
	match head:
		"move":
			external_mask = int(arg)
		"input":
			if arg == "clear":
				external_mask = -1
		"interact":
			press_interact()
		"path":
			press_path()
		"teleport":
			var nums := arg.split(",")
			if nums.size() == 3:
				enter_map(int(nums[0]), Vector2(float(nums[1]), float(nums[2])))
		"region":
			var index := int(arg)
			enter_map(index, defs.spawn(index))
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
		"vg":
			var xy := arg.split(",")
			if xy.size() == 2:
				submit_vector_gate(Vector2i(int(xy[0]), int(xy[1])))
		"fc":
			if arg == "try":
				try_forest_current()
			else:
				toggle_forest_current(int(arg))
		"basis_pair":
			if arg == "clear":
				clear_basis_pair()
			else:
				var ij := arg.split(",")
				if ij.size() == 2:
					select_basis_pair(int(ij[0]), int(ij[1]))
		"basis":
			var coord := arg.split(",")
			if coord.size() == 2:
				submit_basis_coordinates(Vector2(float(coord[0]), float(coord[1])))
		"weather":
			director.advance_weather(float(arg) if arg.is_valid_float() else randf())
		"chart":
			submit_harbor_chart(int(arg))
		"report":
			submit_harbor_report()
		"battle":
			if arg == "auto":
				resolve_battle_auto()
		"stage":
			state.apply_stage_state(arg)
			director.sync_from_stage()
			flags_changed.emit(state.flags)
			coins_changed.emit(state.stage.coins)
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
		"coins": state.stage.coins,
		"tonics": state.stage.tonics,
		"sq": state.stage.sq,
		"vg": 1 if state.stage.vg else 0,
		"fc": state.stage.fc,
		"chart": state.stage.chart,
		"report": state.stage.report,
		"stage_state": state.stage_state_text(),
		"objective": objective_text(),
		"objective_target": target.get("label", ""),
		"objective_map": target.get("map", -1),
		"side_quest": director.side_quest_state_name(),
		"side_objective": director.side_quest_objective(),
		"boss_active": director.boss_active(),
		"ending": director.ending_reached(),
		"party_hp": state.party.hp.duplicate(),
		"clues": state.clues.size(),
		"dialogue": dialogue_active,
		"dialogue_id": dialogue_id,
		"dialogue_page": dialogue_index,
		"dialogue_pages": dialogue_pages.size(),
		"battle": battle_active,
		"battle_phase": CombatTypes.phase_name(battle_controller.state.phase) if battle_controller != null else "",
		"battle_foe": battle_controller.state.foe_name() if battle_controller != null else "",
		"portal_uses": state.portal_uses,
		"chest_taken": state.chest_taken.size(),
		"visited": state.visited.keys(),
		"near": str(nearest.get("id", "")),
		"near_kind": str(nearest.get("kind", "")),
		"route": route_stage,
		"route_active": route_active,
		"ticks": state.ticks,
	}

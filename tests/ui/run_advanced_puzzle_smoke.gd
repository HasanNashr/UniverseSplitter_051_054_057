extends Node
## Focused integration smoke for Sprint 04 B1 and Sprint 05 L2. The runner
## visits the authored markers and uses the live room panels, then exercises
## both the quick-save payload and the RPG slot with a disposable save store.
##
## Run as a scene with a fresh absolute native Windows VV_QA_SAVE_ROOT:
##   godot --headless --path . res://tests/ui/AdvancedPuzzleSmoke.tscn

const WORLD := preload("res://scenes/world/WorldPhase9.tscn")
const VAULT_ANSWER := ["-2", "-1.5", "1", "0", "0.5", "0", "0", "-0.5", "0", "1"]
const MIRROR_ANSWER := ["3", "0", "7", "4", "5", "5"]
const SPL_ANSWER := ["unik", "tak hingga", "tidak konsisten", "2", "1", "2", "-1"]
const LIFT_ANSWER := ["-10", "7", "9"]
const RANK_ANSWER := ["2", "1", "2", "1", "3", "4", "2", "6", "1", "3", "4"]
## Zones A/B/C then an orthonormal basis for crystals (3,4,0), (7,1,0), (10,1,5).
const ALTAR_ANSWER := ["ya", "tidak", "tidak", "0.6", "0.8", "0", "0.8", "-0.6", "0", "0", "0", "1"]
## A = [[4, 1], [2, 3]]: eigenvalues 2 and 5 with paired eigenvectors.
const GUARDIAN_ANSWER := ["2", "5", "1", "-2", "1", "1"]
const ALL_KINDS := ["vault", "spl", "lift", "rank", "altar", "mirror", "guardian"]
## Group names accepted by --only=... for a focused route.
const ROOM_GROUPS := {
	"basement": ["vault", "spl", "lift", "rank"],
	"tower": ["altar", "mirror", "guardian"],
}

var _checks := 0
var _failures := 0
var _save_path := ""
var _shot_dir := ""
var _only := ""


func _ready() -> void:
	var root := OS.get_environment("VV_QA_SAVE_ROOT")
	if not root.is_absolute_path():
		push_error("Set VV_QA_SAVE_ROOT to a disposable absolute path.")
		get_tree().quit(2)
		return
	_save_path = root.path_join("advanced-puzzle-%d" % Time.get_ticks_usec())
	var created := DirAccess.make_dir_recursive_absolute(_save_path)
	if created != OK and created != ERR_ALREADY_EXISTS:
		push_error("Cannot create disposable save directory.")
		get_tree().quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-dir="):
			_shot_dir = arg.trim_prefix("--shot-dir=")
		elif arg == "--explore2":
			ProjectSettings.set_setting(App.EXPLORATION_V2_SETTING, true)
		elif arg == "--large-text":
			VfTheme.session_text_scale = 1.5
		elif arg == "--require-rust":
			_check(ClassDB.class_exists("VvMatrixLab"), "matrix operations use the rebuilt Rust extension")
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=")
	if not _only.is_empty() and _only not in ALL_KINDS and not ROOM_GROUPS.has(_only):
		push_error("Unknown room for --only: " + _only)
		get_tree().quit(2)
		return

	var world := await _new_world()
	_check(_no_progress(world), "new world has no matrix puzzle completed")
	_check(world.controller.advanced_puzzles_enabled(), "matrix puzzle entrances enabled in normal editor play")
	if not _only.is_empty():
		# Focused run: one room or one group only, so a single puzzle can be
		# checked in isolation (e.g. --only=vault for B1, --only=basement for
		# B1-B4) instead of the whole route.
		for kind in _only_rooms():
			await _exercise_room(world, kind, _canonical_answer(kind))
		await _drop_world(world)
		print("ADVANCED PUZZLE SMOKE: %d checks, %d failures" % [_checks, _failures])
		get_tree().quit(1 if _failures > 0 else 0)
		return
	world.controller.enter_map(5, Vector2(12 * 16, 3 * 16))
	_check(world.controller.puzzle_kind() == "vector_gate", "legacy Menara Prisma vector gate remains recognized")
	await _check_locked_room(world, "spl", "vault")
	await _check_locked_room(world, "mirror", "altar")
	await _check_locked_room(world, "guardian", "mirror")
	await _exercise_room(world, "vault", VAULT_ANSWER)
	_check(world.state.vault_unlocked and not world.state.spl_calibrated,
		"B1 progress is independent of B2")
	_check(not world.controller.advanced_puzzle_locked("spl"), "B1 unlocks B2")
	await _exercise_room(world, "spl", SPL_ANSWER)
	await _exercise_room(world, "lift", LIFT_ANSWER)
	await _exercise_room(world, "rank", RANK_ANSWER)
	_check(_basement_progress(world), "B1-B4 basement flags are complete")
	await _exercise_room(world, "altar", ALTAR_ANSWER)
	_check(world.state.subspace_verified and world.state.ortho_gate_unlocked,
		"L1 records the subspace and gate flags")
	_check(not world.controller.advanced_puzzle_locked("mirror"), "L1 unlocks L2")
	await _exercise_room(world, "mirror", MIRROR_ANSWER)
	_check(world.state.mirror_puzzle_solved, "L2 tower flag is complete")
	_check(not world.controller.advanced_puzzle_locked("guardian"), "L2 unlocks L3")
	await _exercise_room(world, "guardian", GUARDIAN_ANSWER)
	_check(world.state.tower_boss_defeated, "L3 Guardian defeat is recorded")
	_check(world.controller.tower_puzzles_complete(), "L1-L3 tower flags are complete")

	# Hidden cheat console: type the code, then submit coordinates in the form.
	var before_cheat: Vector2 = world.controller.state.player_pos
	_type_cheat(world, "hasan123hasan123")
	_check(world.get("_cheat_layer") != null, "cheat console opens after the code")
	world._on_cheat_submitted("99,0,0")
	_check(world.controller.state.player_pos.is_equal_approx(before_cheat),
		"cheat console rejects an out-of-range map")
	world._on_cheat_submitted("5,80,48")
	_check(world.controller.state.map_index == 5
		and world.controller.state.player_pos.is_equal_approx(Vector2(80, 48)),
		"cheat console teleports to the requested coordinate")

	var payload: Dictionary = world.quick_save_payload()
	var stored: Dictionary = JSON.parse_string(JSON.stringify(payload))
	for key in ["vault_unlocked", "spl_calibrated", "lift_activated", "skill_rank_verified",
			"mirror_puzzle_solved", "subspace_verified", "ortho_gate_unlocked", "tower_boss_defeated"]:
		_check(bool(stored["world"].get(key, false)), "quick save contains " + key)
	var saved: Dictionary = world.session.save_slot(1)
	_check(bool(saved.get("ok", false)), "RPG slot saved to disposable directory")

	await _drop_world(world)
	world = await _new_world()
	_check(_no_progress(world), "world restart starts without stale puzzle state")
	var loaded: Dictionary = world.session.load_slot(1)
	_check(bool(loaded.get("ok", false)), "RPG slot reload succeeds")
	_check(_basement_progress(world) and world.state.mirror_puzzle_solved
		and world.state.tower_boss_defeated, "RPG slot restores B1-B4 and L1-L3")
	for kind in ALL_KINDS:
		await _check_completed_room(world, kind)

	# An old save has no new progress fields. Loading it over a solved run
	# must clear every value, rather than preserving stale progress.
	var old_save := stored.duplicate(true)
	for key in ["vault_unlocked", "spl_calibrated", "lift_activated", "skill_rank_verified",
			"mirror_puzzle_solved", "subspace_verified", "ortho_gate_unlocked", "tower_boss_defeated"]:
		old_save["world"].erase(key)
	_check(world.apply_quick_save(old_save), "old quick save still loads")
	_check(_no_progress(world), "old quick save defaults every flag to false")
	_check(world.apply_quick_save(stored), "new quick save loads")
	_check(_basement_progress(world) and world.state.mirror_puzzle_solved
		and world.state.tower_boss_defeated, "quick save restores every flag after old save")
	for kind in ALL_KINDS:
		await _check_completed_room(world, kind)
	await _drop_world(world)

	print("ADVANCED PUZZLE SMOKE: %d checks, %d failures" % [_checks, _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _new_world() -> Node:
	var store := RpgSaveStore.new(_save_path)
	store.set_profile("advanced-puzzle-smoke")
	RpgSession.install_shared(RpgSession.new(RpgCatalog.from_legacy(), store))
	var world: Node = WORLD.instantiate()
	add_child(world)
	await get_tree().process_frame
	world.controller.encounters_enabled = false
	world.controller.set_physics_process(false)
	return world


func _drop_world(world: Node) -> void:
	get_tree().paused = false
	world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	RpgSession.reset_shared()
	VfData.reset_shared()


func _open_room(world: Node, kind: String, capture_entrance := false) -> Control:
	var anchor: Variant = world.defs.puzzle_point(5, kind)
	_check(anchor is Vector2, "%s has an authored Menara Prisma marker" % kind)
	if not anchor is Vector2:
		return null
	world.controller.enter_map(5, anchor - Vector2(8, 8))
	world.controller._update_nearest()
	await get_tree().process_frame
	_check(world.controller.puzzle_kind() == kind, "%s is recognized by field puzzle interaction" % kind)
	if capture_entrance:
		var tile: Vector2i = world.controller.tile_of(anchor)
		_check(not world.defs.is_solid_tile(5, tile.x, tile.y), "%s entrance is on traversable terrain" % kind)
		_check(not world.controller._is_solid_point(anchor.x, anchor.y), "%s entrance is free of field obstacles" % kind)
		await _capture(kind + "-entrance")
	world._open_puzzle()
	await get_tree().process_frame
	var layer: CanvasLayer = world.puzzle_layer
	var room: Control
	if layer != null:
		room = layer.get_node_or_null("AdvancedPuzzleRoom") as Control
	_check(room != null, "%s opens the advanced room scene" % kind)
	_check(get_tree().paused and layer != null, "%s owns the paused field modal" % kind)
	if room == null:
		world._close_puzzle()
	return room


func _exercise_room(world: Node, kind: String, answer: Array) -> void:
	var room := await _open_room(world, kind, true)
	if room == null:
		return
	_check(not _progress(world, kind), "%s initially incomplete" % kind)
	_check(not bool(room.get("completed")), "%s panel initially incomplete" % kind)
	_check_instrument(room, kind, false)
	await _capture(kind + "-initial")

	var wrong := answer.duplicate()
	wrong[0] = "999"
	var feedback := room.get_node_or_null("%Feedback") as Label
	var initial_feedback := feedback.text if feedback != null else ""
	_submit(room, wrong)
	await get_tree().process_frame
	_check(not _progress(world, kind), "%s rejects a wrong determinant/vector component" % kind)
	_check(feedback != null and not feedback.text.is_empty() and feedback.text != initial_feedback,
		"%s reports rejection" % kind)
	_check_instrument(room, kind, false)
	await _capture(kind + "-wrong")
	var wrong_matrix := answer.duplicate()
	wrong_matrix[wrong_matrix.size() - 1] = "999"
	_submit(room, wrong_matrix)
	await get_tree().process_frame
	_check(not _progress(world, kind), "%s rejects a wrong inverse/operator component" % kind)
	var malformed := answer.duplicate()
	malformed[1] = "NaN"
	_submit(room, malformed)
	await get_tree().process_frame
	_check(not _progress(world, kind), "%s rejects nonfinite input" % kind)
	if kind == "guardian":
		var attack := room.get_node_or_null("%GuardianAttack") as Button
		_check(attack != null, "L3 exposes the ordinary attack button")
		if attack != null:
			attack.pressed.emit()
			await get_tree().process_frame
			_check(not _progress(world, kind), "L3 ordinary attack leaves the Guardian standing")
			_check(feedback != null and feedback.text.contains("memantulkan"),
				"L3 ordinary attack is reflected by the shield")
	_submit(room, answer)
	await get_tree().process_frame
	if kind == "mirror":
		await get_tree().create_timer(0.7, true).timeout
	elif kind == "guardian":
		await _wait_guardian(room)
		_check(int(room.get("_guardian_hp_left")) == 0, "L3 three strikes defeat the Guardian")
	_check(_progress(world, kind), "%s accepts canonical answer through the room" % kind)
	_check(bool(room.get("completed")), "%s panel marks the puzzle complete" % kind)
	var submitted := room.get_node_or_null("%Submit") as Button
	_check(submitted != null and submitted.disabled, "%s disables duplicate submission" % kind)
	_check_instrument(room, kind, true)
	await _capture(kind + "-solved")
	await _close_room(world, room)


func _check_completed_room(world: Node, kind: String) -> void:
	var room := await _open_room(world, kind)
	if room == null:
		return
	_check(_progress(world, kind), "%s progress survives reopening" % kind)
	_check(bool(room.get("completed")), "%s reopened panel remembers completion" % kind)
	_check_instrument(room, kind, true)
	await _close_room(world, room)


func _close_room(world: Node, room: Control) -> void:
	room.emit_signal("closed")
	await get_tree().process_frame
	_check(not get_tree().paused and world.puzzle_layer == null,
		"closing the room restores field input")


func _only_rooms() -> Array:
	if ROOM_GROUPS.has(_only):
		return ROOM_GROUPS[_only]
	return [_only]


func _canonical_answer(kind: String) -> Array:
	match kind:
		"vault": return VAULT_ANSWER
		"spl": return SPL_ANSWER
		"lift": return LIFT_ANSWER
		"rank": return RANK_ANSWER
		"altar": return ALTAR_ANSWER
		"mirror": return MIRROR_ANSWER
		"guardian": return GUARDIAN_ANSWER
	return []


func _progress(world: Node, kind: String) -> bool:
	match kind:
		"vault": return world.state.vault_unlocked
		"mirror": return world.state.mirror_puzzle_solved
		"spl": return world.state.spl_calibrated
		"lift": return world.state.lift_activated
		"rank": return world.state.skill_rank_verified
		"altar": return world.state.subspace_verified and world.state.ortho_gate_unlocked
		"guardian": return world.state.tower_boss_defeated
	return false


func _no_progress(world: Node) -> bool:
	for kind in ALL_KINDS:
		if _progress(world, kind):
			return false
	return true


func _basement_progress(world: Node) -> bool:
	for kind in ["vault", "spl", "lift", "rank"]:
		if not _progress(world, kind):
			return false
	return true


func _check_locked_room(world: Node, kind: String, prerequisite: String) -> void:
	var anchor: Variant = world.defs.puzzle_point(5, kind)
	_check(anchor is Vector2, "%s has an authored Menara Prisma marker" % kind)
	if not anchor is Vector2:
		return
	world.controller.enter_map(5, anchor - Vector2(8, 8))
	world.controller._update_nearest()
	await get_tree().process_frame
	_check(world.controller.puzzle_kind() == kind, "%s is recognized by field puzzle interaction" % kind)
	_check(world.controller.advanced_puzzle_locked(kind), "%s is locked before %s" % [kind, prerequisite])
	world._open_puzzle()
	await get_tree().process_frame
	_check(world.puzzle_layer == null and not get_tree().paused, "%s does not open while locked" % kind)


func _submit(room: Control, answers: Array) -> void:
	var fields: Array = room.call("answer_fields")
	_check(fields.size() == answers.size(), "panel exposes the expected editable fields")
	if fields.size() != answers.size():
		return
	for i in fields.size():
		var field := fields[i] as LineEdit
		field.text = str(answers[i])
		field.text_changed.emit(field.text)
	var submit := room.get_node_or_null("%Submit") as Button
	_check(submit != null and not submit.disabled, "panel submit button is available")
	if submit != null and not submit.disabled:
		submit.pressed.emit()


func _check_instrument(room: Control, kind: String, completed: bool) -> void:
	match kind:
		"vault":
			var closed := room.get_node_or_null("%VaultClosed") as CanvasItem
			var open := room.get_node_or_null("%VaultOpen") as CanvasItem
			_check(closed != null and open != null and closed.visible != completed and open.visible == completed,
				"B1 vault reflects completion state %s" % completed)
		"mirror":
			var beam := room.get_node_or_null("%Beam") as Line2D
			_check(beam != null and beam.visible == completed, "L2 reflected laser matches completion state %s" % completed)
			if completed and beam != null:
				var receiver := room.get_node_or_null("%Receiver") as Control
				var points := beam.points
				_check(receiver != null and points.size() == 3 and receiver.get_rect().has_point(points[2]),
					"L2 reflected laser reaches the receiver")
				_check(points.size() == 3 and points[2].x > points[1].x and is_equal_approx(points[2].y, points[1].y),
					"L2 beam follows verified direction Av = (3, 0)")
		"spl":
			_check_stage_pair(room, "SplMachineOff", "SplMachineOn", completed, "B2 calibration machine")
		"lift":
			_check_stage_pair(room, "LiftClosed", "LiftOpen", completed, "B3 lift")
		"rank":
			_check_stage_pair(room, "LadderLocked", "LadderOpen", completed, "B4 rank ladder")
		"altar":
			_check_stage_pair(room, "AltarLeaning", "AltarAligned", completed, "L1 crystal altar")
		"guardian":
			var body := room.get_node_or_null("%GuardianBody") as CanvasItem
			var down := room.get_node_or_null("%GuardianDown") as CanvasItem
			_check(body != null and down != null and body.visible != completed and down.visible == completed,
				"L3 Guardian body reflects defeat state %s" % completed)


func _check_stage_pair(room: Control, closed_name: String, open_name: String, completed: bool, label: String) -> void:
	var closed := room.get_node_or_null("%" + closed_name) as CanvasItem
	var open := room.get_node_or_null("%" + open_name) as CanvasItem
	_check(closed != null and open != null and closed.visible != completed and open.visible == completed,
		"%s reflects completion state %s" % [label, completed])


## The three L3 strikes run on timed tweens; wait for the room to settle.
func _wait_guardian(room: Control) -> void:
	var frames := 0
	while bool(room.get("_guardian_striking")) and frames < 600:
		await get_tree().process_frame
		frames += 1


func _capture(name: String) -> void:
	if _shot_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await get_tree().create_timer(0.5, true).timeout
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_shot_dir)
	var result := get_viewport().get_texture().get_image().save_png(_shot_dir.path_join(name + ".png"))
	_check(result == OK, "capture " + name)


## Type into the hidden cheat console key by key ("\n" is Enter).
func _type_cheat(world: Node, text: String) -> void:
	for i in text.length():
		var event := InputEventKey.new()
		event.pressed = true
		if text[i] == "\n":
			event.keycode = KEY_ENTER
		else:
			event.unicode = text[i].unicode_at(0)
		world._unhandled_input(event)
	await get_tree().process_frame


func _check(passed: bool, description: String) -> void:
	_checks += 1
	if not passed:
		_failures += 1
	print("%s %s" % ["PASS" if passed else "FAIL", description])

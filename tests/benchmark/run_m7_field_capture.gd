extends Node
## M7.6/M7.7 Vektor field motion capture (development tool, not a test).
##
##   godot --path . --resolution 1280x720 \
##     res://tests/benchmark/M7FieldCapture.tscn \
##     -- --shot-dir=E:/path/shots [--legacy-art]
##
## Mounts the real world, drives the player through the existing
## controller.external_mask QA hook and records every animation frame that was
## actually shown, with its real timestamp. Field frames come from the
## WorldViewport (480x320) so the gait is readable; dialogue and portal evidence
## is captured from the full 1280x720 window. Stills alone are not enough for a
## gait review, so each sequence becomes a short GIF source.
##
## It uses disposable save data (VV_QA_SAVE_ROOT) and never touches user saves.

const WorldScene = preload("res://scenes/world/WorldPhase9.tscn")
const PlayerMover = preload("res://scripts/world/player_mover.gd")

var shot_dir := ""
var _world: Node
var _anim: AnimatedSprite2D
var _subviewport: SubViewport
var _capturing := false
var _captured: Array[Dictionary] = []
var _start_ms := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-dir="):
			shot_dir = arg.substr("--shot-dir=".length())
		elif arg == "--explore-v2":
			ProjectSettings.set_setting("vector_flow/use_exploration_v2", true)
	if shot_dir == "":
		push_error("Butuh --shot-dir=<path>")
		get_tree().quit(1)
		return
	if DisplayServer.get_name() == "headless":
		push_error("M7FieldCapture butuh display.")
		get_tree().quit(2)
		return
	await get_tree().process_frame
	_world = WorldScene.instantiate()
	add_child(_world)
	await get_tree().process_frame
	_world.controller.encounters_enabled = false
	_world.controller.enter_map(0, Vector2(112, 24))
	await get_tree().create_timer(0.6).timeout
	_anim = _world.view.player_anim
	_subviewport = _world.get_node("WorldViewport") as SubViewport
	_anim.frame_changed.connect(_on_frame_changed)
	print("FIELD frames=", _anim.sprite_frames.resource_path)
	print("FIELD animations=", _anim.sprite_frames.get_animation_names())
	_print_feature_state("start")
	if "--probe" in OS.get_cmdline_user_args():
		var probe_map := 0
		var probe_pos := Vector2(112, 24)
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--map="):
				probe_map = int(arg.trim_prefix("--map="))
			elif arg.begins_with("--pos="):
				var parts := arg.trim_prefix("--pos=").split(",")
				if parts.size() == 2:
					probe_pos = Vector2(float(parts[0]), float(parts[1]))
		_world.controller.enter_map(probe_map, probe_pos)
		await get_tree().create_timer(0.7).timeout
		if "--open-puzzle" in OS.get_cmdline_user_args():
			_world._open_puzzle()
			await get_tree().create_timer(0.5).timeout
			var layer: Node = _world.puzzle_layer
			var puzzle: Node = layer.get_child(0) if layer != null and layer.get_child_count() > 0 else null
			if puzzle != null:
				var buttons: Array[String] = []
				var edits: Array[String] = []
				for node in puzzle.find_children("*", "Button", true, false):
					buttons.append((node as Button).text)
				for node in puzzle.find_children("*", "LineEdit", true, false):
					edits.append((node as LineEdit).name)
				print("PUZZLE UI buttons=", buttons, " edits=", edits)
			await _save_window("basis_panel", {})
			if "--drive-puzzle" in OS.get_cmdline_user_args() and puzzle != null:
				await _drive_basis_puzzle(puzzle)
		await _save_window("hud_probe", {})
		get_tree().quit(0)
		return
	await _run("idle", 0, 6, 2000)
	await _run_direction("walk_right", Vector2i.RIGHT, PlayerMover.BTN_RIGHT, 8, 4)
	await _run_direction("walk_left", Vector2i.LEFT, PlayerMover.BTN_LEFT, 8, 4)
	await _run_direction("walk_up", Vector2i.UP, PlayerMover.BTN_UP, 8, 4)
	await _run_direction("walk_down", Vector2i.DOWN, PlayerMover.BTN_DOWN, 8, 4)
	await _run_direction("run_right", Vector2i.RIGHT, PlayerMover.BTN_RIGHT | PlayerMover.BTN_SPRINT, 10, 8)
	await _run_direction("run_left", Vector2i.LEFT, PlayerMover.BTN_LEFT | PlayerMover.BTN_SPRINT, 10, 8)
	await _run_direction("run_up", Vector2i.UP, PlayerMover.BTN_UP | PlayerMover.BTN_SPRINT, 10, 8)
	await _run_direction("run_down", Vector2i.DOWN, PlayerMover.BTN_DOWN | PlayerMover.BTN_SPRINT, 10, 8)
	await _run_sprint_release()
	await _run_blocked()
	_print_feature_state("mid")
	await _run_interaction()
	if "--only-portal" in OS.get_cmdline_user_args():
		await _run_portal()
		get_tree().quit(0)
		return
	await _run_portal()
	_print_feature_state("end")
	print("M7 FIELD CAPTURE DONE: ", shot_dir)
	get_tree().quit(0)


func _on_frame_changed() -> void:
	if not _capturing:
		return
	var index := _anim.frame
	var animation := _anim.animation
	var elapsed := Time.get_ticks_msec() - _start_ms
	_capture_frame(String(animation), index, elapsed)


## Minimal evidence for the patrol feature: trainer positions move with the
## tick (the facing overlay was removed at the user's request).
func _print_feature_state(tag: String) -> void:
	var trainers: Array = _world.defs.trainers_on(0)
	var positions: Array = []
	for trainer in trainers:
		positions.append(str(_world.controller.trainer_position(trainer)))
	# Map 0 has no trainer; sample the first one anywhere to show the patrol.
	for map in 8:
		var list: Array = _world.defs.trainers_on(map)
		if list.is_empty():
			continue
		var sample: Dictionary = list[0]
		positions.append("map%d %s dir=%s" % [map, str(_world.controller.trainer_position(sample)), str(_world.controller.trainer_direction(sample))])
		break
	var overlay: Node = _world.view.player_node.get_node_or_null("FacingVector")
	print("FIELD FEATURE %s ticks=%d trainers=%s facing_overlay=%s" % [
		tag, int(_world.controller.state.ticks), str(positions),
		"none" if overlay == null else str(overlay.get("_direction"))])


## Drives the basis puzzle UI through dependent pair -> valid basis with a
## wrong coordinate -> correct coordinate, capturing each state.
func _drive_basis_puzzle(puzzle: Node) -> void:
	var buttons: Dictionary = {}
	for node in puzzle.find_children("*", "Button", true, false):
		var button := node as Button
		buttons[button.text] = button
	var edits: Array[Node] = puzzle.find_children("*", "LineEdit", true, false)
	_press_button(buttons, "A")
	_press_button(buttons, "B")
	await get_tree().create_timer(0.35).timeout
	print("BASIS pair after A,B = ", _world.controller.director.basis_bridge.pair_indices())
	await _save_window("basis_dependent", {})
	_press_button(buttons, "C")
	_press_button(buttons, "D")
	await get_tree().create_timer(0.35).timeout
	print("BASIS pair after C,D = ", _world.controller.director.basis_bridge.pair_indices())
	if edits.size() >= 2:
		var c1 := edits[edits.size() - 2] as LineEdit
		var c2 := edits[edits.size() - 1] as LineEdit
		c1.text = "0"
		c2.text = "0"
	_press_button(buttons, "Kirim jawaban")
	await get_tree().create_timer(0.4).timeout
	await _save_window("basis_wrong", {})
	if edits.size() >= 2:
		var c1 := edits[edits.size() - 2] as LineEdit
		var c2 := edits[edits.size() - 1] as LineEdit
		c1.text = "3"
		c2.text = "1"
	_press_button(buttons, "Kirim jawaban")
	await get_tree().create_timer(0.5).timeout
	await _save_window("basis_correct", {})
	_press_button(buttons, "Tutup")
	await get_tree().create_timer(0.5).timeout
	await _save_window("bridge_open", {})
	var terrain_layer := _world.view.get_node_or_null("Terrain") as TileMapLayer
	var water_layer := _world.view.get_node_or_null("Water") as TileMapLayer
	if terrain_layer != null and water_layer != null:
		var cell := Vector2i(123, 138)
		print("BRIDGE cell terrain=", terrain_layer.get_cell_atlas_coords(cell), " source=", terrain_layer.get_cell_source_id(cell),
			" water=", water_layer.get_cell_atlas_coords(cell), " water_source=", water_layer.get_cell_source_id(cell))
	_world.controller.state.stamina = PlayerMover.STAMINA_MAX
	_world.controller.state.player_pos = Vector2(117 * 16, 138 * 16)
	await get_tree().create_timer(0.4).timeout
	var before_x: float = _world.controller.state.player_pos.x
	_world.controller.external_mask = PlayerMover.BTN_RIGHT | PlayerMover.BTN_SPRINT
	await get_tree().create_timer(2.2).timeout
	_world.controller.external_mask = 0
	await get_tree().create_timer(0.2).timeout
	var after_x: float = _world.controller.state.player_pos.x
	print("BRIDGE cross from_x=", before_x, " to_x=", after_x, " open=", _world.controller.director.bridge_open(),
		" mid_walkable=", _world.controller.director.bridge_walkable_tile(1, Vector2i(123, 138)))
	await _save_window("bridge_crossed", {})


func _press_button(buttons: Dictionary, prefix: String) -> void:
	for text in buttons:
		if str(text).begins_with(prefix):
			var button := buttons[text] as Button
			if button.toggle_mode:
				button.button_pressed = not button.button_pressed
			button.pressed.emit()
			return


func _capture_frame(animation: String, index: int, elapsed: int) -> void:
	await RenderingServer.frame_post_draw
	var image := _subviewport.get_texture().get_image()
	if image == null or image.is_empty():
		return
	_captured.append({"image": image, "animation": animation, "frame": index, "ms": elapsed})


func _start_capture() -> void:
	_captured.clear()
	_start_ms = Time.get_ticks_msec()
	_capturing = true


func _stop_capture() -> void:
	_capturing = false
	_world.controller.external_mask = 0


func _run(name: String, mask: int, wanted: int, timeout_ms: int) -> void:
	if (mask & PlayerMover.BTN_SPRINT) != 0:
		# QA fixture: full stamina so every run sequence is actually a run.
		_world.controller.state.stamina = PlayerMover.STAMINA_MAX
	_start_capture()
	var before: Vector2 = _world.controller.state.player_pos
	_world.controller.external_mask = mask
	var start := Time.get_ticks_msec()
	while _captured.size() < wanted and Time.get_ticks_msec() - start < timeout_ms:
		await get_tree().create_timer(0.04).timeout
	_stop_capture()
	await _save(name, {"mask": mask, "requested_frames": wanted, "from": str(before), "to": str(_world.controller.state.player_pos)})


func _run_direction(name: String, direction: Vector2i, mask: int, wanted: int, clearance: int) -> void:
	var spot := _find_open_spot(direction, clearance)
	_world.controller.state.player_pos = spot
	await get_tree().create_timer(0.6).timeout
	await _run(name, mask, wanted, 2500)


func _run_sprint_release() -> void:
	_world.controller.state.player_pos = _find_open_spot(Vector2i.RIGHT, 8)
	await get_tree().create_timer(0.6).timeout
	_world.controller.state.stamina = PlayerMover.STAMINA_MAX
	_start_capture()
	_world.controller.external_mask = PlayerMover.BTN_RIGHT | PlayerMover.BTN_SPRINT
	await _wait_frames(6, 2000)
	_world.controller.external_mask = PlayerMover.BTN_RIGHT
	await _wait_frames(6, 2000)
	_world.controller.external_mask = 0
	await _wait_frames(4, 2000)
	_stop_capture()
	await _save("sprint_release", {"note": "run 6 frames -> walk 6 -> idle 4"})


func _wait_frames(count: int, timeout_ms: int) -> void:
	var start := Time.get_ticks_msec()
	var target := _captured.size() + count
	while _captured.size() < target and Time.get_ticks_msec() - start < timeout_ms:
		await get_tree().create_timer(0.04).timeout


## Walk into a solid tile: the animation must fall back to idle and the
## position must not change.
func _run_blocked() -> void:
	var spot := _find_blocked_spot(Vector2i.RIGHT)
	if spot == Vector2.ZERO:
		await _save("blocked", {"skipped": "no wall found"})
		return
	_world.controller.state.player_pos = spot
	await get_tree().create_timer(0.4).timeout
	var before: Vector2 = _world.controller.state.player_pos
	_start_capture()
	_world.controller.external_mask = PlayerMover.BTN_RIGHT
	await _wait_frames(5, 1600)
	_stop_capture()
	var after: Vector2 = _world.controller.state.player_pos
	await _save("blocked_right", {"before": str(before), "after": str(after), "blocked": before.is_equal_approx(after)})


## Face and talk to an NPC, then close the dialogue.
func _run_interaction() -> void:
	var npcs: Array = _world.defs.npcs_on(0)
	if npcs.is_empty():
		await _save("interaction", {"skipped": "no NPC on map 0"})
		return
	var npc: Dictionary = npcs[0]
	var center := _center_of(npc)
	_world.controller.state.player_pos = center + Vector2(-20, 0)
	_world.controller.external_mask = 0
	await get_tree().create_timer(0.5).timeout
	_world.controller.external_mask = PlayerMover.BTN_RIGHT
	await get_tree().create_timer(0.15).timeout
	_world.controller.external_mask = PlayerMover.BTN_A
	await get_tree().create_timer(0.15).timeout
	_world.controller.external_mask = 0
	await get_tree().create_timer(0.35).timeout
	var dialogue: bool = _world.controller.dialogue_active
	await _save_window("interaction_dialogue", {"npc": str(npc.get("name", "")), "dialogue_active": dialogue})
	_world.controller.external_mask = PlayerMover.BTN_A
	await get_tree().create_timer(0.12).timeout
	_world.controller.external_mask = 0
	await get_tree().create_timer(0.2).timeout
	await _save_window("interaction_after", {"dialogue_active": _world.controller.dialogue_active})


## Portal out of map 0 and back through a reverse portal when one exists.
func _run_portal() -> void:
	# The interaction sequence may leave a dialogue open; fixed_tick ignores
	# portals while a dialogue is active.
	for i in 20:
		if not _world.controller.dialogue_active:
			break
		_world.controller.advance_dialogue()
	var portals: Array = _world.defs.portals_on(0)
	if portals.is_empty():
		await _save("portal", {"skipped": "no portal on map 0"})
		return
	var portal: Dictionary = portals[0]
	var rect: Array = portal["rect"]
	# The dialogue opened by the interaction sequence may leave the tree paused
	# in this harness; real gameplay unpauses when the dialogue closes.
	get_tree().paused = false
	_world.controller.state.player_pos = Vector2(float(rect[0]) + float(rect[2]) * 0.5 - 8.0, float(rect[1]) + float(rect[3]) * 0.5 - 8.0)
	var from := int(_world.controller.state.map_index)
	# Portals are checked only while moving, so hold a direction inside the rect.
	_world.controller.external_mask = PlayerMover.BTN_RIGHT
	for tick in 40:
		if int(_world.controller.state.map_index) != from:
			break
		await get_tree().create_timer(0.05).timeout
	_world.controller.external_mask = 0
	var target := int(_world.controller.state.map_index)
	await _save_window("portal_out", {"from": from, "to": target, "target_expected": int(portal.get("target_map", -1))})
	var back: Dictionary = _world.defs.portal_between(target, 0)
	if back.is_empty():
		await _save_window("portal_back", {"skipped": "no reverse portal"})
		return
	var back_rect: Array = back["rect"]
	_world.controller.state.player_pos = Vector2(float(back_rect[0]) + float(back_rect[2]) * 0.5 - 8.0, float(back_rect[1]) + float(back_rect[3]) * 0.5 - 8.0)
	for tick in 40:
		if int(_world.controller.state.map_index) == 0:
			break
		await get_tree().create_timer(0.05).timeout
	await _save_window("portal_back", {"from": target, "to": int(_world.controller.state.map_index)})


func _center_of(rec: Dictionary) -> Vector2:
	if rec.has("center"):
		var c: Array = rec["center"]
		return Vector2(float(c[0]), float(c[1]))
	if rec.has("tile"):
		var t: Array = rec["tile"]
		return Vector2(float(t[0]) * 16.0 + 8.0, float(t[1]) * 16.0 + 8.0)
	var p: Array = rec.get("position", [0, 0])
	return Vector2(float(p[0]), float(p[1]))


func _find_open_spot(direction: Vector2i, length: int) -> Vector2:
	var size: Vector2i = _world.defs.map_size_tiles(0)
	for ty in range(3, size.y - 3):
		for tx in range(3, size.x - 3):
			var spot := Vector2(tx * 16 + 8, ty * 16 + 8)
			if _path_clear(spot, direction, length):
				return spot
	return Vector2(112, 24)


## Uses the controller's real solid test (tiles, crate, closed gates) on the
## four corners of the 12 px hitbox along the path.
func _path_clear(spot: Vector2, direction: Vector2i, length: int) -> bool:
	var dir := Vector2(direction)
	var travel := 0.0
	while travel <= float(length * 16):
		for corner in [Vector2(2, 2), Vector2(13.9, 2), Vector2(2, 13.9), Vector2(13.9, 13.9)]:
			var point: Vector2 = spot + dir * travel + corner
			if _world.controller._is_solid_point(point.x, point.y):
				return false
		travel += 4.0
	return true


func _find_blocked_spot(direction: Vector2i) -> Vector2:
	var size: Vector2i = _world.defs.map_size_tiles(0)
	for ty in range(2, size.y - 2):
		for tx in range(2, size.x - 2):
			if _world.defs.is_solid_tile(0, tx, ty):
				continue
			if _world.defs.is_solid_tile(0, tx + direction.x, ty + direction.y):
				return Vector2(tx * 16 + 8, ty * 16 + 8)
	return Vector2.ZERO


func _save(name: String, extra: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(shot_dir)
	var frames: Array = []
	var previous := 0
	for index in _captured.size():
		var shot: Dictionary = _captured[index]
		var path := shot_dir.path_join("%s-%02d-%s-f%d.png" % [name, index, shot["animation"], int(shot["frame"])])
		(shot["image"] as Image).save_png(path)
		frames.append({
			"file": path.get_file(),
			"animation": shot["animation"],
			"frame": int(shot["frame"]),
			"at_ms": int(shot["ms"]),
			"duration_ms": int(shot["ms"]) - previous,
		})
		previous = int(shot["ms"])
	var data := {"sequence": name, "frame_count": frames.size(), "frames": frames}
	if _world.view != null and _world.view.player_node != null:
		var screen: Vector2 = _world.view.player_node.get_global_transform_with_canvas().origin
		data["player_screen"] = [int(screen.x), int(screen.y)]
	data.merge(extra, true)
	var file := FileAccess.open(shot_dir.path_join(name + "-meta.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data, "  "))
	print("FIELD SEQ %s: %d frames" % [name, frames.size()])


func _save_window(name: String, extra: Dictionary) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(shot_dir)
	image.save_png(shot_dir.path_join(name + ".png"))
	print("FIELD SHOT %s %s" % [name, str(extra)])

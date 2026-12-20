extends Node
## Port ke Rust (gdext): _fits memakai VvRunExplorationV2Smoke bila ekstensi
## dimuat; jika tidak, fallback implementasi GDScript asli (_gd_).

const WORLD := preload("res://scenes/world/WorldPhase9.tscn")

var _failures := 0
var _shot_dir := ""


func _ready() -> void:
	if not OS.get_environment("VV_QA_SAVE_ROOT").is_absolute_path():
		push_error("Set VV_QA_SAVE_ROOT to a disposable absolute path.")
		get_tree().quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-dir="):
			_shot_dir = arg.trim_prefix("--shot-dir=")
		elif arg == "--large-text":
			VfTheme.session_text_scale = 1.5
		elif arg == "--lighting9":
			ProjectSettings.set_setting(RegionEnvironment.LIGHTING_SETTING, true)
	var legacy := WORLD.instantiate()
	add_child(legacy)
	_check(not legacy.get("_exploration_v2"), "default world mounts the legacy HUD")
	legacy.queue_free()
	await get_tree().process_frame
	ProjectSettings.set_setting(App.EXPLORATION_V2_SETTING, true)
	var world := WORLD.instantiate()
	add_child(world)
	await get_tree().process_frame
	_check(bool(world.get("_exploration_v2")), "world mounts Exploration HUD V2")
	if not world.get("_exploration_v2"):
		get_tree().quit(1)
		return
	var controller := world.get("controller") as Node
	controller.set_physics_process(false)
	var hud := world.get("hud") as CanvasLayer
	var marker := hud.find_child("RegionEntranceV2", true, false) as Control
	_check(marker != null and marker.visible, "initial region reveal is present")
	await _capture("region-title")
	VfTheme.session_reduced_motion = true
	marker.call("present", "Kampung Vektor", true)
	_check(marker.visible and is_equal_approx(marker.modulate.a, 1.0), "region reveal respects reduced motion")
	if "--lighting9" in OS.get_cmdline_user_args():
		await get_tree().process_frame
		await get_tree().process_frame
		var ground_air := world.view.environment.get_node("GroundAir") as ColorRect
		_check(ground_air.visible == RegionEnvironment.lighting_enabled(), "ground air follows the M9 preview and legacy art gate")
		_check(bool(ground_air.material.get_shader_parameter("reduced_motion")), "M9 ground air freezes for reduced motion")
	VfTheme.session_reduced_motion = false
	marker.call("dismiss")
	for candidate: Dictionary in world.defs.npcs_on(6):
		if candidate.get("name") == "Pedagang Titik":
			controller.enter_map(6, controller._center_of(candidate) - Vector2(8, 8))
			break
	controller._update_nearest()
	await get_tree().process_frame
	await get_tree().process_frame
	var context := controller.interaction_context() as Dictionary
	_check(context.get("name") == "Pedagang Titik" and "Inventori" in str(context.get("alternate")),
		"authoritative nearest NPC exposes shop guidance")
	_check("Pasar Titik" in str(hud.region_label.text), "HUD updates after region change")
	await _capture("hud-region-shop")
	controller.interact()
	await get_tree().process_frame
	var dialogue := world.get("_exploration_dialogue") as Control
	_check(dialogue != null and dialogue.visible and controller.dialogue_speaker == "Pedagang Titik",
		"real dialogue opens in the themed panel")
	if not _shot_dir.is_empty():
		await get_tree().create_timer(0.32).timeout
	await _capture("dialogue")
	for page in controller.dialogue_pages.size():
		controller.advance_dialogue()
	_check(not controller.dialogue_active, "authoritative dialogue finishes")
	# The merchant shop is the existing Inventory page, reached through the
	# menu while the merchant context is live.
	controller.state.stage.coins = maxi(int(controller.state.stage.coins), 50)
	ProjectSettings.set_setting("vector_flow/use_v2", true)
	world.open_menu()
	await get_tree().process_frame
	var shop_menu := world.get("menu_layer") as Control
	var merchant_override := int(RpgSession.shared().get("merchant_override"))
	_check(shop_menu != null and merchant_override == 1,
		"merchant context reaches the inventory shop (menu %s, override %d)" % [shop_menu != null, merchant_override])
	if shop_menu != null:
		shop_menu.call("show_page", "inventory")
		await get_tree().process_frame
		# Let the page transition settle before the capture.
		await get_tree().create_timer(0.45).timeout
		await _capture("shop-inventory")
		var buy := shop_menu.find_child("Buy", true, false) as Button
		var rpg := RpgSession.shared()
		var coins_before := int(rpg.inventory.coins)
		var tonics_before := int(rpg.inventory.tonics)
		if buy != null and not buy.disabled:
			# On compact the buy button starts below the fold; scroll like a
			# player would before pressing it.
			var page_scroll := shop_menu.find_child("PageScroll", true, false) as ScrollContainer
			if page_scroll != null:
				page_scroll.ensure_control_visible(buy)
				await get_tree().process_frame
				await get_tree().process_frame
			_check(_fits(buy.get_global_rect(), Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)),
				"buy button is reachable on screen")
			_click(buy)
			await get_tree().process_frame
			_check(int(rpg.inventory.tonics) == tonics_before + 1 and int(rpg.inventory.coins) < coins_before,
				"shop purchase through the inventory button")
		shop_menu.call("set_reduced_motion", true)
		shop_menu.call("close")
		await get_tree().process_frame
		await get_tree().process_frame
		_check(not get_tree().paused and hud.visible, "shop closes back to exploration")
	await _puzzle_flow(world, hud, controller, "vector_gate", 5, Vector2(12 * 16, 3 * 16), true)
	var captain = controller.director.captain_tile()
	await _puzzle_flow(world, hud, controller, "harbor", 7, Vector2(int(captain.x) * 16, int(captain.y) * 16))
	await _puzzle_flow(world, hud, controller, "forest", 1, Vector2(43 * 16, 20 * 16))
	await _capture("hud-discovered")
	var mm := hud.find_child("Minimap", true, false) as Control
	if mm != null:
		print("[SMOKE] minimap rect=", mm.get_global_rect(), " tiles=", mm.get("_tiles"),
			" scale=", mm.get("_scale_factor"), " offset=", mm.get("_offset"),
			" player=", mm.get("_player"), " exits=", (mm.get("_exits") as PackedVector2Array).size(),
			" npcs=", (mm.get("_npcs") as PackedVector2Array).size(), " objective=", mm.get("_objective"))
	await _check_touch_controls(world)
	if DisplayServer.get_name() != "headless":
		_check_menu_return(world, hud)
	world.queue_free()
	await get_tree().process_frame
	print("EXPLORATION V2 SMOKE: %d failures" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


## Opens one puzzle through the world flow, submits a wrong answer and then
## the correct one through the puzzle panel's own submit path, capturing each
## state. Puzzle rules stay in StoryDirector; this only drives the real UI.
func _puzzle_flow(world: Node, hud: CanvasLayer, controller: Node, kind: String, map: int, at: Vector2, first := false) -> void:
	# The forest puzzle is locked until the player reads the current post; do
	# that through the real sign interaction first.
	if kind == "forest" and int(controller.state.stage.fc) == 0:
		controller.enter_map(1, Vector2(40 * 16, 21 * 16))
		controller._update_nearest()
		await get_tree().process_frame
		controller.interact()
		await get_tree().process_frame
		for page in controller.dialogue_pages.size():
			controller.advance_dialogue()
		_check(int(controller.state.stage.fc) == 1, "forest sign activates the current puzzle")
	controller.enter_map(map, at)
	controller._update_nearest()
	await get_tree().process_frame
	world._open_puzzle()
	await get_tree().process_frame
	var layer := world.get("puzzle_layer") as CanvasLayer
	var puzzle: Node = null
	if layer != null:
		puzzle = layer.get_node_or_null("VectorPuzzleV2")
	_check(puzzle != null and str(puzzle.get("kind")) == kind, "puzzle %s opens" % kind)
	if first:
		_check(puzzle != null and get_tree().paused and not hud.visible, "puzzle owns the modal and hides field HUD")
	if puzzle == null:
		return
	await _capture("puzzle-" + kind)
	var feedback := puzzle.get("feedback") as Label
	var terms: Array = puzzle.get("terms")
	if kind == "forest":
		puzzle.call("_toggle", 0)
		puzzle.call("_submit")
		_check(not bool(puzzle.get("solved")) and not feedback.text.is_empty(),
			"forest wrong selection keeps feedback")
		var attempts := 0
		while not bool(puzzle.get("solved")) and attempts < 9:
			var choices: Array = puzzle.get("choices")
			for index in choices.size():
				if (choices[index] as Button).button_pressed:
					puzzle.call("_toggle", index)
			puzzle.call("_toggle", attempts % choices.size())
			puzzle.call("_toggle", (attempts + 1) % choices.size())
			puzzle.call("_submit")
			attempts += 1
	else:
		var expected := Vector2i.ZERO
		if kind == "vector_gate":
			for index in terms.size():
				var term: Vector2i = terms[index]
				expected += term
		elif terms.size() >= 2:
			var left: Vector2i = terms[0]
			var right: Vector2i = terms[1]
			expected.x = left.x * right.x + left.y * right.y
		var x_input := puzzle.get("x_input") as LineEdit
		var y_input := puzzle.get("y_input") as LineEdit
		if x_input != null:
			x_input.text = "999"
		if y_input != null:
			y_input.text = "999"
		puzzle.call("_submit")
		await get_tree().process_frame
		_check(not bool(puzzle.get("solved")) and not feedback.text.is_empty(),
			"%s wrong answer keeps feedback" % kind)
		await _capture("puzzle-%s-wrong" % kind)
		if x_input != null:
			x_input.text = str(expected.x)
			x_input.text_changed.emit(x_input.text)
			_check(str(puzzle.get("_last_verdict")).is_empty(), "editing clears the previous %s verdict" % kind)
		if y_input != null:
			y_input.text = str(expected.y)
		puzzle.call("_submit")
	await get_tree().process_frame
	_check(bool(puzzle.get("solved")), "correct answer solves %s" % kind)
	await _capture("puzzle-%s-solved" % kind)
	puzzle.emit_signal("closed")
	await get_tree().process_frame
	_check(not get_tree().paused and hud.visible, "puzzle exit restores exploration")


func _check_menu_return(world: Node, hud: CanvasLayer) -> void:
	ProjectSettings.set_setting("vector_flow/use_v2", true)
	world.open_menu()
	var menu := world.get("menu_layer") as Control
	_check(menu != null and not hud.visible and get_tree().paused, "menu preserves exploration overlay ownership")
	if menu == null:
		return
	menu.set_reduced_motion(true)
	menu.close()
	_check(hud.visible and not get_tree().paused, "menu return restores the HUD")
	var expected := VfTheme.responsive_scale_factor() * VfTheme.session_text_scale
	_check(is_equal_approx(get_window().content_scale_factor, expected), "exploration retains session text scale")


## Real pointer press on the compact touch deck: verifies the directional
## buttons still drive the InputMap actions after the glyph change.
func _check_touch_controls(world: Node) -> void:
	var touch := world.get("touch_layer") as CanvasLayer
	if touch == null:
		return
	var up := touch.find_child("Up", true, false) as Button
	_check(up != null and up.get_node_or_null("Glyph") != null, "touch d-pad up button has a drawn glyph")
	if up == null:
		return
	var point := up.get_global_rect().get_center()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = point
	get_viewport().push_input(press, true)
	await get_tree().process_frame
	_check(Input.is_action_pressed("move_up"), "touch up button presses move_up")
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	get_viewport().push_input(release, true)
	await get_tree().process_frame
	_check(not Input.is_action_pressed("move_up"), "touch up button releases move_up")


func _click(control: Control) -> void:
	var point := control.get_global_rect().get_center()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = point
	get_viewport().push_input(press, true)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	get_viewport().push_input(release, true)


func _capture(name: String) -> void:
	if _shot_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_shot_dir)
	var result := get_viewport().get_texture().get_image().save_png(_shot_dir.path_join(name + ".png"))
	_check(result == OK, "capture " + name)


func _check(passed: bool, description: String) -> void:
	if not passed:
		_failures += 1
	print("%s %s" % ["PASS" if passed else "FAIL", description])


## Rect containment with a half-pixel tolerance for scaled layouts.
func _fits(rect: Rect2, bounds: Rect2) -> bool:
	if ClassDB.class_exists("VvRunExplorationV2Smoke"):
		return ClassDB.class_call_static("VvRunExplorationV2Smoke", "fits", rect, bounds)
	return _gd_fits(rect, bounds)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_fits(rect: Rect2, bounds: Rect2) -> bool:
	return bounds.grow(0.5).encloses(rect)

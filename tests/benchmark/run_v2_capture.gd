extends Node
## Capture and measure the Vector Flow V2 prototype (visual QA, not a game scene).
##
##   godot --resolution 1280x720 --path . res://tests/benchmark/V2Capture.tscn -- \
##       --shot-dir=E:/Hermes/cache/scratch/vv_v2_shots
##
## Instantiates the actual VectorFlowMenuV2 scene, prints runtime layout
## diagnostics (rects, effective font sizes, measured text width), drives real
## keyboard input through Input.parse_input_event(), and writes settled
## screenshots for the hub, all four characters, rapid input, reduced motion,
## close-during-transition/reopen, and the full actual viewport.
##
## Run once per resolution with --resolution; the viewport is never cropped or
## faked. Windowed run: headless has no rendering.

const MENU := preload("res://scenes/ui/v2/VectorFlowMenuV2.tscn")

var shot_dir := ""
var menu: VfMenuV2
var logical := Vector2i.ZERO
var page := "party"


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-dir="):
			shot_dir = arg.substr("--shot-dir=".length())
		elif arg.begins_with("--page="):
			page = arg.substr("--page=".length())
		elif arg.begins_with("--logical="):
			var parts := arg.substr("--logical=".length()).split("x")
			if parts.size() == 2:
				logical = Vector2i(int(parts[0]), int(parts[1]))
	if shot_dir == "":
		push_error("Butuh --shot-dir=<path>")
		get_tree().quit(1)
		return
	# The shipping project keeps a 1280x720 logical viewport (canvas_items,
	# expand). To test the compact layouts at small logical sizes (as the web
	# build gets), disable content scaling and set the real window size.
	if logical != Vector2i.ZERO:
		get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		get_window().size = logical
		await get_tree().process_frame
	await get_tree().process_frame
	menu = MENU.instantiate() as VfMenuV2
	add_child(menu)
	# The V2 menu is a pause menu (PROCESS_MODE_WHEN_PAUSED); mirror the game so
	# its tweens and entrance animations actually run in the capture.
	get_tree().paused = true
	await get_tree().create_timer(0.6).timeout
	_diagnose()
	await _shot("viewport_actual")

	# Real keyboard navigation: focus starts on the first rail entry while the
	# active page is Regu; five Down presses must reach Regu and Enter open it.
	var nav := menu.get_node("Navigation") as VfNavigationV2
	print("NAV before: focused=%s active=%s" % [nav.focused_page(), nav.active_page])
	for i in 5:
		await _press(KEY_DOWN)
	print("NAV after 5x Down: focused=%s active=%s" % [nav.focused_page(), nav.active_page])
	await _press(KEY_ENTER)
	await get_tree().create_timer(0.35).timeout
	print("NAV after Enter: page_host_visible=%s wedge_active=%s" % [str(menu.get_node("Content/PageScroll/PageHost").visible), nav.active_page])
	await _shot("nav_keyboard_party")

	# Settled character shots: always wait out the 0.22 s wipe first.
	menu.show_page(page)
	await get_tree().create_timer(0.3).timeout
	await _shot("%s_page" % page)
	for i in (range(VfData.shared().ally_count()) if page == "party" else []):
		menu.select_character(i)
		await get_tree().create_timer(0.4).timeout
		await _shot("party_%d_%s_settled" % [i, VfData.shared().ally_name(i).to_lower()])
		if i == 1:
			var burst: Array = []
			for step in 3:
				await get_tree().create_timer(0.03).timeout
				await RenderingServer.frame_post_draw
				burst.append(get_viewport().get_texture().get_image())
			for step in burst.size():
				DirAccess.make_dir_recursive_absolute(shot_dir)
				burst[step].save_png(shot_dir.path_join("switch_burst_%d.png" % step))
				print("SHOT switch_burst_%d" % step)

	if page == "inventory":
		await _inventory_interaction()
	elif page == "settings":
		await _settings_interaction()

	# Rapid repeated input: four switches back to back, then settle.
	menu.select_character(0)
	menu.select_character(3)
	menu.select_character(1)
	menu.select_character(2)
	await get_tree().create_timer(0.5).timeout
	await _shot("rapid_input_settled")
	print("RAPID INPUT: selected=%d art_progress=%s" % [VfData.shared().selected_ally, str(_art_progress())])

	# Reduced motion: instant swap.
	menu.set_reduced_motion(true)
	menu.select_character(3)
	await get_tree().create_timer(0.1).timeout
	await _shot("reduced_motion")
	print("REDUCED MOTION: art_progress=%s" % str(_art_progress()))
	menu.set_reduced_motion(false)

	# Close in the middle of a transition, then reopen.
	menu.select_character(0)
	menu.close()
	await get_tree().create_timer(0.4).timeout
	print("CLOSE during transition: visible=%s" % str(menu.visible))
	menu.open()
	await get_tree().create_timer(0.4).timeout
	print("REOPEN: visible=%s" % str(menu.visible))
	await _shot("reopened")

	# Pause menu composition with player-facing info and settled artwork.
	menu.show_page("journal")
	await get_tree().create_timer(0.4).timeout
	await _shot("hub_complete")
	menu.show_page("party")
	await get_tree().create_timer(0.4).timeout
	await _shot("party_final")

	# Real scrolling: wheel events over the page scroll area. Content below the
	# fold must be reachable, not merely present in the tree.
	var scroll := menu.get_node_or_null("Content/PageScroll") as ScrollContainer
	if scroll != null:
		var bar := scroll.get_v_scroll_bar()
		var before := scroll.scroll_vertical
		print("SCROLL content_h=%d viewport_h=%d max_scroll=%d" % [int(scroll.get_child(0).size.y), int(scroll.size.y), int(bar.max_value - bar.page)])
		for i in 6:
			var wheel := InputEventMouseButton.new()
			wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
			wheel.pressed = true
			wheel.factor = 1.0
			wheel.position = scroll.get_global_rect().get_center()
			Input.parse_input_event(wheel)
			await get_tree().process_frame
		await get_tree().create_timer(0.2).timeout
		print("SCROLL after wheel: %d -> %d" % [before, scroll.scroll_vertical])
		await _shot("scrolled_bottom")
	get_tree().quit(0)


## Real button interaction: focus "Use" and press Enter through the input
## pipeline, then read the resulting state from the RPG session.
func _inventory_interaction() -> void:
	var use := get_tree().root.find_child("Use", true, false) as Button
	if use == null:
		print("INVENTORY: tombol Use tidak ditemukan")
		return
	# The QA save starts at full HP, so the use button is correctly disabled.
	# Damage one ally first so the real use path can be exercised.
	var rpg := RpgSession.shared()
	rpg.party.hp[0] = maxi(1, int(rpg.party.hp[0]) - 30)
	var page_node := get_tree().root.find_child("VectorFlowInventoryV2", true, false) as VfInventoryV2
	if page_node != null:
		page_node.refresh()
	await get_tree().process_frame
	var tonics_before := rpg.inventory.tonics
	var hp_before := int(rpg.party.hp[0])
	use.grab_focus()
	await _press(KEY_ENTER)
	await get_tree().create_timer(0.3).timeout
	var note := get_tree().root.find_child("Note", true, false) as Label
	print("INVENTORY use: tonik %d -> %d, HP %d -> %d, catatan=%s" % [
		tonics_before, rpg.inventory.tonics, hp_before, int(rpg.party.hp[0]),
		note.text if note != null else "-"])
	await _shot("inventory_after_use")


## Settings interaction: toggle reduced motion through the real focus/Enter path.
func _settings_interaction() -> void:
	var toggle := get_tree().root.find_child("ReducedMotion", true, false) as CheckButton
	if toggle == null:
		print("SETTINGS: toggle tidak ditemukan")
		return
	var before := menu.reduced_motion
	toggle.grab_focus()
	await _press(KEY_SPACE)
	await get_tree().create_timer(0.2).timeout
	print("SETTINGS reduced motion: %s -> %s" % [str(before), str(menu.reduced_motion)])
	await _shot("settings_after_toggle")


func _art_progress() -> Variant:
	var art := menu.get_node_or_null("Artwork/Illustration") as TextureRect
	if art == null or not art.material is ShaderMaterial:
		return null
	return (art.material as ShaderMaterial).get_shader_parameter("progress")


## One real key press through the input pipeline (press + release frames).
func _press(code: Key) -> void:
	var down := InputEventKey.new()
	down.keycode = code
	down.physical_keycode = code
	down.pressed = true
	Input.parse_input_event(down)
	await get_tree().process_frame
	var up := InputEventKey.new()
	up.keycode = code
	up.physical_keycode = code
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().process_frame
	await get_tree().create_timer(0.06).timeout


func _diagnose() -> void:
	var nav := menu.get_node_or_null("Navigation") as Control
	var content := menu.get_node_or_null("Content") as Control
	var art := menu.get_node_or_null("Artwork") as Control
	var name_label := menu.get_node_or_null("Artwork/Name") as Label
	var nav_button := menu.get_node_or_null("Navigation/Entries/Navparty") as Button
	print("VIEWPORT window=%s visible=%s root=%s nav=%s content=%s art=%s" % [
		str(get_window().size), str(get_viewport().get_visible_rect().size), str(menu.size),
		str(nav.get_global_rect()) if nav != null else "-",
		str(content.get_global_rect()) if content != null else "-",
		str(art.get_global_rect()) if art != null else "-"])
	if name_label != null:
		var font := name_label.get_theme_font("font")
		var font_size := name_label.get_theme_font_size("font_size")
		print("  name font=%d measured_width=%.1f" % [font_size, font.get_string_size(name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x])
	if nav_button != null:
		var font := nav_button.get_theme_font("font")
		var font_size := nav_button.get_theme_font_size("font_size")
		var text_width := font.get_string_size(nav_button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		print("  nav 'Regu' rect=%s font=%d text_width=%.1f clipped=%s" % [
			str(nav_button.get_global_rect()), font_size, text_width,
			str(text_width > nav_button.size.x - 8.0)])


func _shot(key: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		push_error("Screenshot kosong: " + key)
		return
	DirAccess.make_dir_recursive_absolute(shot_dir)
	image.save_png(shot_dir.path_join(key + ".png"))
	print("SHOT ", key, " ", str(image.get_size()))

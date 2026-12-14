extends Node
## Exercises the production world/menu path; fixtures and files are disposable.

const WORLD := preload("res://scenes/world/WorldPhase9.tscn")
const PAGES := {
	"journal": "NavJournal", "map": "NavMap", "inventory": "NavInventory",
	"gear": "NavGear", "jobs": "NavJobs", "settings": "NavSettings",
	"party": "NavParty", "save": "NavSave",
}

var world
var menu: VfMenuV2
var session: RpgSession
var checks := 0
var failures := 0
var shot_dir := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := OS.get_environment("VV_QA_SAVE_ROOT")
	if not _save_root_valid(root):
		push_error("Set VV_QA_SAVE_ROOT to a new absolute native QA directory.")
		get_tree().quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-dir="):
			shot_dir = arg.trim_prefix("--shot-dir=")
	DirAccess.make_dir_recursive_absolute(root)
	session = RpgSession.new(null, RpgSaveStore.new(root))
	RpgSession.install_shared(session)
	world = WORLD.instantiate()
	add_child(world)
	await _settle()
	world.open_menu()
	await _settle()
	_check(not world.menu_layer is VfMenuV2 and world.menu_open and get_tree().paused, "default routes to legacy pause menu")
	world.close_menu()
	await _settle()
	_check(not world.menu_open and not get_tree().paused, "legacy returns to world")

	ProjectSettings.set_setting("vector_flow/use_v2", true)
	world.open_menu()
	await _settle()
	menu = world.menu_layer as VfMenuV2
	if menu == null:
		_check(false, "feature flag routes to V2")
		get_tree().quit(1)
		return
	menu.set_reduced_motion(true)
	_check(get_tree().paused, "V2 pauses world")
	var start := Time.get_ticks_usec()
	for page: String in PAGES:
		await _activate(PAGES[page])
		_check(menu.get("_current") == page, "keyboard activates %s" % page)
		var scroll := menu.get_node("Content/PageScroll") as ScrollContainer
		var host := scroll.get_child(0) as Control
		_check(scroll.size.y > 100 and scroll.scroll_vertical == 0, "%s opens with title in scroll viewport" % page)
		_check(host.size.x <= scroll.size.x + 1.0, "%s page fits horizontally (%s / %s)" % [page, host.size.x, scroll.size.x])
		await _shot(page)
	if menu.size.x >= 900.0:
		await _activate("NavParty")
		var portrait_width := (menu.get_node("Content") as Control).size.x
		var artwork := menu.get_node("Artwork") as Control
		_check(artwork.visible, "character composition includes artwork")
		await _activate("NavInventory")
		var hybrid_width := (menu.get_node("Content") as Control).size.x
		_check(artwork.visible and hybrid_width > portrait_width, "hybrid composition widens content")
		await _activate("NavMap")
		_check(not artwork.visible and (menu.get_node("Content") as Control).size.x > hybrid_width,
			"information composition gives the page the former portrait space")
	print("V2 PERF: eight keyboard page switches and frame waits %.1f ms, fps=%d, nodes=%d" % [
		(Time.get_ticks_usec() - start) / 1000.0, Engine.get_frames_per_second(), get_tree().get_node_count()])
	await _test_actions()
	await _test_save()
	world.queue_free()
	await _settle()
	print(_summary())
	get_tree().quit(0 if failures == 0 else 1)


## Port ke Rust (gdext): guard direktori QA dan baris laporan memakai
## VvRunV2Readiness bila ekstensi dimuat.
func _save_root_valid(root: String) -> bool:
	if ClassDB.class_exists("VvRunV2Readiness"):
		return ClassDB.class_call_static("VvRunV2Readiness", "save_root_is_valid", root)
	return _gd_save_root_valid(root)


func _summary() -> String:
	if ClassDB.class_exists("VvRunV2Readiness"):
		return ClassDB.class_call_static("VvRunV2Readiness", "summary", checks, failures)
	return _gd_summary()


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_save_root_valid(root: String) -> bool:
	return not root.is_empty() and root.is_absolute_path() and not root.begins_with("user://")


func _gd_summary() -> String:
	return "V2 READINESS: %d checks, %d failures" % [checks, failures]


func _test_actions() -> void:
	await _activate("NavParty")
	await _activate("PartyMember1")
	_check(VfData.shared().selected_ally == 1, "party button selects Lina")
	await _activate("PartyMember0")
	await _activate("NavGear")
	var expected := session.party.equipment_preview(0, 1)
	var current := int(session.party.equipped[0])
	await _activate("Item1")
	var preview := _visible("Preview") as Label
	_check(preview != null and str(expected["item"]) in preview.text, "gear UI names the previewed item")
	for stat in ["atk", "def"]:
		var prefix: String = stat.capitalize()
		var before := _visible(prefix + "Current") as Label
		var proposed := _visible(prefix + "Preview") as Label
		var difference := _visible(prefix + "Delta") as Label
		var delta := int(expected["delta"][stat])
		_check(before != null and proposed != null and difference != null
			and before.text == str(expected["now"][stat]) and proposed.text == str(expected["preview"][stat])
			and difference.text == ("+" if delta > 0 else "") + str(delta),
			"gear UI shows authoritative %s values and signed delta" % stat.to_upper())
	await _shot("gear-stat-preview")
	_check(int(session.party.equipped[0]) == current, "equipment preview keeps equipped item")
	await _activate("Cancel")
	_check(int(session.party.equipped[0]) == current and (_visible("Confirm") as Button).disabled, "equipment cancellation resets pending selection")
	await _activate("Item1")
	await _activate("Confirm")
	_check(int(session.party.equipped[0]) == 1, "equip applies selected item")
	await _activate("Item0")
	await _activate("Confirm")
	_check(int(session.party.equipped[0]) == 0, "unequip restores no equipment")
	await _activate("Item1")
	await _activate("Confirm")
	await _activate("Talisman1")
	await _activate("TalismanConfirm")
	_check(int(session.party.talisman) == 1, "equip talisman")
	await _shot("gear-equipped")

	await _activate("NavJobs")
	await _activate("Skill0")
	var learn := _visible("Learn") as Button
	var job := int(session.party.primary_job(0))
	_check(learn.disabled and int(session.party.jobs.learned[0][job]) == 0, "insufficient JP blocks skill learning")
	session.party.jobs.jp[0][job] = 6
	menu.show_page("jobs")
	await _settle()
	await _activate("Learn")
	_check(int(session.party.jobs.learned[0][job]) == 1 and session.party.jobs.available_jp(0, job) == 1, "skill learned and JP spent")
	var options := _visible("JobOptions") as HFlowContainer
	for child in options.get_children():
		var button := child as Button
		var option := int(button.get_meta("vf_job"))
		if option != 255 and not button.disabled:
			await _activate(str(button.name))
			await _activate("JobConfirm")
			_check(int(session.party.secondary[0]) == option, "secondary job equipped")
			break
	await _shot("jobs-learned")

	await _activate("NavInventory")
	var hp := session.party.max_hp(0) - 30
	session.party.hp[0] = hp
	session.stage.coins = 100
	session.stage.tonics = 1
	session.merchant_override = 1
	session.sync_supplies_from_stage()
	session.sync_context()
	menu.show_page("inventory")
	await _settle()
	var purchase := session.inventory.buy_preview()
	_check(bool(purchase["can_buy"]), "merchant fixture offers a tonic")
	await _activate("Buy")
	_check(session.inventory.coins == 100 - int(purchase["price"]) and session.inventory.tonics == 2, "tonic purchase debits coins and credits inventory")
	var use := session.inventory.use_preview(session.party)
	await _activate("Use")
	_check(session.inventory.tonics == 1 and int(session.party.hp[0]) == int(use["after"]), "tonic auto-target and healing match preview")
	await _shot("inventory-after-actions")

	await _activate("NavSettings")
	await _activate("ReducedMotion")
	_check(not menu.reduced_motion, "settings toggle reduced motion")
	await _activate("ReducedMotion")
	_check(menu.reduced_motion, "reduced motion restored for focused QA")
	var base := VfTheme.responsive_scale_factor()
	await _activate("TextScale125")
	_check(is_equal_approx(get_window().content_scale_factor, base * 1.25), "text scale remains 125% after viewport reflow")
	await _check_scaled_pages(125)
	await _activate("TextScale150")
	_check(is_equal_approx(get_window().content_scale_factor, base * 1.5), "text scale remains 150% after viewport reflow")
	await _check_scaled_pages(150)
	var panel := menu.get_node("Content/PageScroll") as ScrollContainer
	_check(panel.global_position.x >= 10.0 and panel.get_global_rect().end.x <= menu.size.x - 10.0,
		"settings at 150%% respects horizontal margins (%s / %s)" % [panel.get_global_rect(), menu.size])
	await _shot("settings-scale-150")
	await _activate("TextScale100")
	await _activate("NavMap")
	await _activate("MapChip1")
	var region := _visible("MapChip1") as Button
	_check(region != null and region.button_pressed, "map region selection remains marked")
	await _shot("map-selected-region")


func _check_scaled_pages(percent: int) -> void:
	for page: String in PAGES:
		await _activate(PAGES[page])
		var scroll := menu.get_node("Content/PageScroll") as ScrollContainer
		var host := scroll.get_child(0) as Control
		_check(host.size.x <= scroll.size.x + 1.0 and scroll.global_position.x >= 0.0,
			"%s fits at %d%% text scale (%s / %s)" % [page, percent, host.size.x, scroll.size.x])
	await _activate("NavSettings")


func _test_save() -> void:
	world.controller.run_command("teleport:6,192,112")
	await _settle()
	# Seed meaningful non-default data before the player-facing save actions.
	session.journal.visit_map(1)
	session.stage.fc = 1
	world.state.clues["qa_clue"] = true
	var pos: Vector2 = world.state.player_pos
	var expected_party := session.party.to_dict()
	var expected_journal := session.journal.to_dict()
	var expected_stage := session.stage.to_dict()
	await _activate("NavSave")
	await _activate("Slot2")
	await _activate("Save")
	_check(session.current_slot == 2 and session.revision == 1 and bool(session.store.read_slot(2)["ok"]), "new slot saved")
	var slot_line := _visible("SlotLine") as Label
	_check(slot_line != null and session.catalog.map_name(6) in slot_line.text,
		"slot displays persisted region outside Kampung Vektor")
	await _shot("save-occupied-slot")
	session.stage.coins -= 5
	session.sync_supplies_from_stage()
	await _activate("Slot1")
	await _activate("Save")
	_check(session.current_slot == 1 and session.store.read_slot(1)["envelope"]["world"] !=
		session.store.read_slot(2)["envelope"]["world"], "second slot saved independently")
	await _activate("Slot2")
	await _activate("Save")
	var dialog := _dialog()
	_check(dialog != null and dialog.title == "Ganti simpanan?", "write to another occupied slot asks for confirmation")
	if dialog != null:
		_check(dialog.gui_get_focus_owner() == dialog.get_cancel_button(), "overwrite confirmation focuses Cancel first")
		await _shot("save-overwrite-confirmation")
		await _key(KEY_ESCAPE)
		if _dialog() != null:
			print("QA modal remained after main input; attempting direct modal input")
			await _modal_key(dialog, KEY_ESCAPE)
		_check(_dialog() == null and session.current_slot == 1 and int(session.store.read_slot(2)["envelope"]["revision"]) == 1,
			"Escape dismisses dialog and leaves slot unchanged")
		if _dialog() != null:
			dialog.get_cancel_button().grab_focus()
			await _modal_key(dialog, KEY_ENTER)
	session.party.reset()
	session.journal.reset()
	session.stage.coins = 0
	session.stage.tonics = 0
	session.sync_supplies_from_stage()
	world.state.player_pos = pos + Vector2(16, 0)
	world.state.clues.clear()
	await _activate("Load")
	_check(not world.menu_open and not get_tree().paused, "menu load returns to live exploration")
	_check(session.current_slot == 2 and session.party.to_dict() == expected_party, "load restores entire party, equipment, talisman, JP and jobs")
	_check(session.journal.to_dict() == expected_journal, "load restores journal")
	_check(session.stage.to_dict() == expected_stage and world.state.player_pos.is_equal_approx(pos), "load restores stage and world position")
	_check(world.state.clues.has("qa_clue"), "load restores field clue history")
	world.open_menu()
	await _settle()
	menu = world.menu_layer as VfMenuV2
	menu.set_reduced_motion(true)
	await _activate("NavSave")
	await _activate("Slot1")
	await _activate("Clear")
	dialog = _dialog()
	_check(dialog != null and dialog.title == "Hapus simpanan?", "delete asks for confirmation")
	if dialog != null:
		dialog.get_ok_button().grab_focus()
		await _modal_key(dialog, KEY_ENTER)
		_check(not bool(session.store.read_slot(1)["ok"]) and bool(session.store.read_slot(2)["ok"]), "confirmation deletes selected QA slot only")
	await _click("CloseMenu")
	_check(not world.menu_open and not get_tree().paused, "pointer close returns to exploration")


func _dialog() -> ConfirmationDialog:
	if not is_instance_valid(menu):
		return null
	for child in menu.find_children("*", "ConfirmationDialog", true, false):
		if child.visible:
			return child as ConfirmationDialog
	return null


func _modal_key(dialog: Window, code: Key) -> void:
	# Embedded Window receives its own input pipeline while it owns the modal.
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	dialog.push_input(event)
	if is_instance_valid(dialog) and not dialog.is_queued_for_deletion():
		var released := event.duplicate() as InputEventKey
		released.pressed = false
		dialog.push_input(released)
	await _settle()


func _visible(node_name: String) -> Control:
	for child in menu.find_children(node_name, "Control", true, false):
		if child.is_visible_in_tree():
			return child as Control
	return null


func _activate(node_name: String) -> void:
	var button := _visible(node_name) as BaseButton
	if button == null or button.disabled:
		_check(false, "available button: " + node_name)
		return
	button.grab_focus()
	await _key(KEY_ENTER)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await get_tree().process_frame
	var released := event.duplicate() as InputEventKey
	released.pressed = false
	Input.parse_input_event(released)
	await _settle()


func _click(node_name: String) -> void:
	var button := _visible(node_name) as BaseButton
	if button == null:
		_check(false, "clickable button: " + node_name)
		return
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = button.get_global_rect().get_center()
	event.pressed = true
	get_viewport().push_input(event)
	await get_tree().process_frame
	var released := event.duplicate() as InputEventMouseButton
	released.pressed = false
	get_viewport().push_input(released)
	await _settle()


func _shot(name: String) -> void:
	if shot_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(shot_dir)
	var result := image.save_png(shot_dir.path_join(name + ".png"))
	_check(result == OK, "capture %s at %s" % [name, image.get_size()])


func _settle() -> void:
	for i in 3:
		await get_tree().process_frame


func _check(passed: bool, label: String) -> void:
	checks += 1
	if not passed:
		failures += 1
	print("%s %s" % ["PASS" if passed else "FAIL", label])

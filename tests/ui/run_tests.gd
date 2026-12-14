extends Node
## Phase 5 UI tests: legacy-derived previews, motion budget, focus/Esc ladder
## and single-control-per-action checks. Run headless through the project so
## autoloads (AudioService, SaveService, App) exist:
##   godot --headless --path . res://tests/ui/TestRunner.tscn
## The process exits with code 1 when any check fails.

var checks := 0
var failures := 0
var menu: VfMenu
var data: VfData


func _ready() -> void:
	print("== Vector Flow UI tests ==")
	_test_data()
	_test_motion()
	_test_saved_theme()
	# The root Window is still setting up its children during _ready; wait one
	# frame before adding test scenes to it.
	await get_tree().process_frame
	_test_scenes()
	_test_menu()
	print(_summary())
	get_tree().quit(1 if failures > 0 else 0)


func check(condition: bool, name: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		print("FAIL: ", name)


func eq(actual: Variant, expected: Variant, name: String) -> void:
	checks += 1
	if actual != expected:
		failures += 1
		print("FAIL: %s (expected %s, got %s)" % [name, str(expected), str(actual)])

## Port ke Rust (gdext): baris laporan memakai VvRunTests bila dimuat.
func _summary() -> String:
	if ClassDB.class_exists("VvRunTests"):
		return ClassDB.class_call_static("VvRunTests", "summary", checks, failures)
	return _gd_summary()

## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---

func _gd_summary() -> String:
	return "== %d checks, %d failures ==" % [checks, failures]


# --- Saved theme resource ------------------------------------------------

## The authored Theme must stay identical to the code theme; edit the .tres in
## the Inspector and regenerate with tools/bake_ui_theme.gd --force if needed.
func _test_saved_theme() -> void:
	check(ResourceLoader.exists(VfTheme.THEME_PATH), "saved theme exists")
	if not ResourceLoader.exists(VfTheme.THEME_PATH):
		return
	var saved := load(VfTheme.THEME_PATH) as Theme
	var code := VfTheme.build_theme()
	check(saved != null, "saved theme loads")
	if saved == null:
		return
	eq(saved.default_font_size, code.default_font_size, "theme default font size")
	var code_types := code.get_type_list()
	code_types.sort()
	var saved_types := saved.get_type_list()
	saved_types.sort()
	eq(saved_types, code_types, "theme type list")
	for type_name in code_types:
		for section in ["color", "constant", "font_size"]:
			var names: Array = code.call("get_%s_list" % section, type_name)
			names.sort()
			var saved_names: Array = saved.call("get_%s_list" % section, type_name)
			saved_names.sort()
			eq(saved_names, names, "theme %s %s names" % [type_name, section])
			for entry in names:
				eq(saved.call("get_%s" % section, entry, type_name),
					code.call("get_%s" % section, entry, type_name),
					"theme %s %s %s" % [type_name, section, entry])
		var boxes: Array = code.get_stylebox_list(type_name)
		boxes.sort()
		var saved_boxes: Array = saved.get_stylebox_list(type_name)
		saved_boxes.sort()
		eq(saved_boxes, boxes, "theme %s stylebox names" % type_name)
		for entry in boxes:
			_compare_stylebox(saved.get_stylebox(entry, type_name), code.get_stylebox(entry, type_name), "%s/%s" % [type_name, entry])


func _compare_stylebox(saved: StyleBox, code: StyleBox, label: String) -> void:
	check(saved != null and code != null, label + " exists")
	if saved == null or code == null:
		return
	eq(saved.get_class(), code.get_class(), label + " class")
	if saved is StyleBoxFlat and code is StyleBoxFlat:
		var a := saved as StyleBoxFlat
		var b := code as StyleBoxFlat
		eq(a.bg_color, b.bg_color, label + " bg")
		eq(a.border_color, b.border_color, label + " border")
		eq(a.draw_center, b.draw_center, label + " center")
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			eq(a.get_border_width(side), b.get_border_width(side), label + " border width %d" % side)
			eq(a.get_content_margin(side), b.get_content_margin(side), label + " margin %d" % side)
		for corner in [CORNER_TOP_LEFT, CORNER_TOP_RIGHT, CORNER_BOTTOM_RIGHT, CORNER_BOTTOM_LEFT]:
			eq(a.get_corner_radius(corner), b.get_corner_radius(corner), label + " corner %d" % corner)


# --- Data --------------------------------------------------------------

func _test_data() -> void:
	VfData.reset_shared()
	data = VfData.shared()
	eq(data.ally_count(), 4, "four allies")
	eq(data.jobs.size(), 4, "four jobs")
	eq(data.equipment.size(), 3, "three equipment entries")
	eq(data.talismans.size(), 4, "four talismans")
	eq(data.map_count(), 8, "eight maps")
	eq(data.skills.size(), 23, "23 deduplicated skills")
	eq(data.consumables.size(), 1, "one consumable")
	eq(data.ally_name(0), "Vektor", "first ally is Vektor")
	eq(data.ally_max_hp(2), 120, "Bram max HP")

	eq(data.hp[0], 77, "HP seeded from battle trace")
	eq(data.hp[3], 75, "Sari HP from battle trace")
	eq(data.most_injured(), 0, "most injured is Vektor")
	var tonic := data.tonic_preview()
	eq(int(tonic["target"]), 0, "tonic target Vektor")
	eq(int(tonic["before"]), 77, "tonic before")
	eq(int(tonic["after"]), 90, "tonic capped at max")
	eq(int(tonic["heal"]), 13, "tonic heal capped")

	# Tie-break: equal ratio keeps the first candidate (min_by semantics).
	var saved_hp := data.hp.duplicate()
	data.hp[0] = 45
	data.hp[1] = 35
	eq(data.most_injured(), 0, "tie keeps first candidate")
	data.hp = saved_hp

	var gear := data.equipment_preview(0, 1)
	eq(int(gear["now"]["atk"]), 12, "gear now ATK")
	eq(int(gear["preview"]["atk"]), 16, "gear preview ATK")
	eq(int(gear["delta"]["atk"]), 4, "gear delta ATK")
	eq(int(gear["preview"]["def"]), 4, "gear preview DEF unchanged")

	var jp0 := data.jp_state(0, 0)
	eq(int(jp0["jp"]), 5, "seed JP from v2-valid")
	eq(int(jp0["spent"]), 5, "spent JP from learned mask")
	eq(int(jp0["available"]), 0, "available JP")
	eq(int(jp0["level"]), 2, "level from jp/4")
	var learned := data.skill_state(0, 0, 0)
	eq(str(learned["reason"]), "learned", "first skill learned")
	eq(str(learned["reason_text"]), "Sudah dipelajari.", "learned text")
	var next := data.skill_state(0, 0, 1)
	eq(str(next["reason"]), "jp", "second skill needs JP")
	eq(str(next["reason_text"]), "JP kurang: butuh 7 JP.", "jp reason text")
	var locked := data.skill_state(0, 1, 1)
	eq(str(locked["reason"]), "requires", "prerequisite reason")
	check(str(locked["reason_text"]).begins_with("Terkunci: butuh"), "requires text names prerequisite")

	var options := data.secondary_options(0)
	check(options.size() == 5, "secondary options: 4 jobs + none")
	check(bool(options[0]["disabled"]), "primary job disabled as secondary")
	check(not bool(data.set_secondary(0, 0).get("ok", true)), "cannot set primary as secondary")
	check(bool(data.set_secondary(0, 1).get("ok", false)), "can set another job")
	eq(data.secondary[0], 1, "secondary stored")
	data.set_secondary(0, VfData.NO_JOB)

	eq(data.main_quest_title(), "Kristal di Timur", "quest title")
	check(data.main_quest_text().contains("Kakek Vektor"), "default objective text")
	var map0 := data.map_info(0)
	eq(int(map0["w"]), 64, "map 0 width")
	eq(int(map0["h"]), 48, "map 0 height")

	var snapshot := data.snapshot()
	data.hp[0] = 10
	data.apply_snapshot(snapshot)
	eq(data.hp[0], 77, "snapshot round-trip")

	# Tonic and shop mutations follow the documented rules.
	var before := data.tonics
	var result := data.use_tonic()
	check(bool(result.get("ok", false)), "use tonic succeeds")
	eq(data.tonics, before - 1, "tonic consumed")
	eq(data.hp[0], 90, "tonic healed Vektor")
	data.coins = 4
	check(not bool(data.buy_tonic().get("ok", true)), "cannot buy without coins")
	data.coins = 10
	check(bool(data.buy_tonic().get("ok", false)), "buy tonic with coins")
	# Restore a clean shared session for the menu tests.
	VfData.reset_shared()
	data = VfData.shared()


# --- Motion ------------------------------------------------------------

func _test_motion() -> void:
	eq(VfMotion.OPEN_MS, 220, "open target 220 ms")
	eq(VfMotion.CLOSE_MS, 180, "close target 180 ms")
	check(VfMotion.PAGE_MS >= VfMotion.PAGE_MIN_MS and VfMotion.PAGE_MS <= VfMotion.PAGE_MAX_MS, "submenu inside 120-160")
	check(VfMotion.PORTRAIT_MS >= VfMotion.PORTRAIT_MIN_MS and VfMotion.PORTRAIT_MS <= VfMotion.PORTRAIT_MAX_MS, "portrait inside 100-140")
	check(VfMotion.CLOSE_MS >= VfMotion.CLOSE_MIN_MS and VfMotion.CLOSE_MS <= VfMotion.CLOSE_MAX_MS, "close inside 140-180")
	check(VfMotion.SELECT_MS >= 60 and VfMotion.SELECT_MS <= 90, "selection inside 60-90")
	check(VfMotion.FEEDBACK_MS <= 50, "feedback <= 50")
	var motion := VfMotion.new()
	motion.reduced = false
	eq(motion.duration(VfMotion.OPEN_MS), 220, "normal open duration")
	motion.reduced = true
	eq(motion.duration(VfMotion.OPEN_MS), 80, "reduced open capped at 80")
	eq(motion.duration(VfMotion.PAGE_MS), 80, "reduced page capped at 80")
	eq(motion.duration(VfMotion.SELECT_MS), 70, "short selection untouched")
	var summary := motion.summary()
	check(bool(summary["reduced"]), "summary reports reduced")


# --- Scenes ------------------------------------------------------------

func _test_scenes() -> void:
	var title_scene := load("res://scenes/ui/TitleScreen.tscn") as PackedScene
	var title: Node = title_scene.instantiate()
	get_tree().root.add_child(title)
	check(title is VfTitle, "title scene has VfTitle")
	var play_button := _find_button(title, "Mulai petualangan")
	check(play_button != null, "title has real New Game button")
	title.queue_free()

	var hud_scene := load("res://scenes/ui/VectorFlowHud.tscn") as PackedScene
	var hud: Node = hud_scene.instantiate()
	get_tree().root.add_child(hud)
	check(hud is VfHud, "HUD scene has VfHud")
	check(hud.zone_label != null and hud.prompt_label != null, "HUD exposes field labels")
	hud.queue_free()


func _test_menu() -> void:
	var packed := load("res://scenes/ui/VectorFlowMenu.tscn") as PackedScene
	menu = packed.instantiate() as VfMenu
	menu.auto_open = false
	get_tree().root.add_child(menu)

	eq(menu._level, VfMenu.LEVEL_HUB, "menu starts at hub")
	menu.open()
	check(menu._is_open, "menu opens")
	eq(menu._nav_buttons.size(), 8, "eight nav destinations")
	_check_unique_actions("hub")

	# One control per action on every page, and the same member selection.
	for page_name in VfMenu.PAGE_ORDER:
		menu.goto_page(page_name, {"silent": true})
		eq(menu._level, VfMenu.LEVEL_PAGE, "page level for " + page_name)
		eq(menu._current_page, page_name, "current page " + page_name)
		check((menu._pages[page_name] as Control).visible, "page visible " + page_name)
		check(not menu._hub.visible, "hub hidden on " + page_name)
		_check_unique_actions(page_name)

	menu.goto_page("inventory", {"silent": true})
	var inventory: VfPage = menu._pages["inventory"]
	var targets := inventory.focusables()
	check(targets.size() >= 2, "inventory has focusable controls")

	# Esc ladder: page -> hub -> close (through the real input handler).
	menu.goto_page("gear", {"silent": true})
	data.select_ally(2)
	eq(data.selected_ally, 2, "shared member selection")
	_press_cancel()
	eq(menu._level, VfMenu.LEVEL_HUB, "Esc returns page to hub")
	eq(menu._current_page, "", "page cleared after Esc")
	_press_cancel()
	check(menu._closing, "second Esc starts close")
	menu._finish_close()
	check(not menu._is_open, "menu closed after animation")
	check(not menu.visible, "menu hidden after close")

	# Reduced motion toggle and cue counting.
	menu.open()
	var cues_before := int(menu._cue_counts.get("select", 0))
	menu.goto_page("jobs")
	eq(int(menu._cue_counts.get("select", 0)), cues_before + 1, "one select cue per page change")
	menu.apply_reduced_motion(true)
	check(menu.motion.reduced, "reduced motion applied")
	eq(menu.motion.duration(VfMotion.OPEN_MS), 80, "menu reduced duration <= 80")
	menu.apply_reduced_motion(false)

	# Focus restoration on back.
	menu.back_to_hub()
	var nav_button := menu._nav_buttons[4]
	nav_button.grab_focus()
	menu.goto_page("party", {"silent": true})
	menu.back_to_hub()
	var owner := menu.get_viewport().gui_get_focus_owner()
	check(owner == nav_button, "focus restored to nav button")

	menu._finish_close()


func _press_cancel() -> void:
	var event := InputEventAction.new()
	event.action = "ui_cancel"
	event.pressed = true
	menu._unhandled_input(event)


## Every focusable control that opted in must have a unique action id while
## its page is the only visible one (no duplicate old/new forms).
func _check_unique_actions(context: String) -> void:
	var seen := {}
	var duplicates: Array[String] = []
	_collect_actions(menu._root, seen, duplicates)
	check(duplicates.is_empty(), "no duplicate actions in %s: %s" % [context, ", ".join(duplicates)])


func _collect_actions(node: Node, seen: Dictionary, duplicates: Array[String]) -> void:
	for child in node.get_children():
		if child is Control:
			var control := child as Control
			var action := str(control.get_meta("vf_action", ""))
			if action != "" and control.is_visible_in_tree() and control.focus_mode != Control.FOCUS_NONE:
				if seen.has(action):
					duplicates.append(action)
				seen[action] = true
		_collect_actions(child, seen, duplicates)


func _find_button(node: Node, text: String) -> Button:
	if node is Button and (node as Button).text == text:
		return node
	for child in node.get_children():
		var found := _find_button(child, text)
		if found != null:
			return found
	return null

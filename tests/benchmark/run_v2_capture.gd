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
##
## Port ke Rust (gdext): VvRunV2Capture memegang logika murni (parse argumen,
## penamaan kunci shot, ambang layout, metrik scroll dan baris laporan). Node
## ini tetap memuat menu asli, mengirim input nyata dan mengambil gambar;
## tanpa ekstensi semua jatuh ke _gd_.

const MENU := preload("res://scenes/ui/v2/VectorFlowMenuV2.tscn")

var shot_dir := ""
var menu: VfMenuV2
var logical := Vector2i.ZERO
var page := "party"


func _ready() -> void:
	var parsed := _parse_args_plan(OS.get_cmdline_user_args())
	shot_dir = String(parsed["shot_dir"])
	page = String(parsed["page"])
	logical = parsed["logical"]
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
	# Keep the save page's writes out of the real player store: the QA run uses
	# a disposable root from VV_QA_SAVE_ROOT when it is set.
	var qa_root := OS.get_environment("VV_QA_SAVE_ROOT")
	if qa_root != "":
		RpgSession.install_shared(RpgSession.new(null, RpgSaveStore.new(qa_root)))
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
	await _shot(_page_shot_key(page))
	if page == "gear":
		var sc := menu.get_node_or_null("Content/PageScroll") as ScrollContainer
		var ph := sc.get_child(0) as Control if sc != null else null
		var gear_node := get_tree().root.find_child("VectorFlowGearV2", true, false) as Control
		var title := gear_node.get_node_or_null("PageTitle") as Control if gear_node != null else null
		print("NARROW DIAG: scroll_h=%d pagehost=%s gear=%s title=%s" % [
			int(sc.scroll_horizontal) if sc != null else -1,
			str(ph.get_global_rect()) if ph != null else "-",
			str(gear_node.get_global_rect()) if gear_node != null else "-",
			str(title.get_global_rect()) if title != null else "-"])
	for i in (range(VfData.shared().ally_count()) if page == "party" else []):
		menu.select_character(i)
		await get_tree().create_timer(0.4).timeout
		await _shot(_party_settled_key(i, VfData.shared().ally_name(i)))
		if i == 1:
			var burst: Array = []
			for step in 3:
				await get_tree().create_timer(0.03).timeout
				await RenderingServer.frame_post_draw
				burst.append(get_viewport().get_texture().get_image())
			for step in burst.size():
				DirAccess.make_dir_recursive_absolute(shot_dir)
				var key := _switch_burst_key(step)
				burst[step].save_png(shot_dir.path_join(key + ".png"))
				print("SHOT ", key)

	if page == "inventory":
		await _inventory_interaction()
	elif page == "settings":
		await _settings_interaction()
	elif page == "gear":
		await _gear_interaction()
	elif page == "jobs":
		await _jobs_interaction()
	elif page == "save":
		await _save_interaction()

	# Rapid repeated input: four switches back to back, then settle.
	menu.select_character(0)
	menu.select_character(3)
	menu.select_character(1)
	menu.select_character(2)
	await get_tree().create_timer(0.5).timeout
	await _shot("rapid_input_settled")
	print(_rapid_report(VfData.shared().selected_ally, str(_art_progress())))

	# Reduced motion: instant swap.
	menu.set_reduced_motion(true)
	menu.select_character(3)
	await get_tree().create_timer(0.1).timeout
	await _shot("reduced_motion")
	print(_reduced_motion_report(str(_art_progress())))
	menu.set_reduced_motion(false)

	# Close in the middle of a transition, then reopen.
	menu.select_character(0)
	menu.close()
	await get_tree().create_timer(0.4).timeout
	print(_close_report(menu.visible))
	menu.open()
	await get_tree().create_timer(0.4).timeout
	print(_reopen_report(menu.visible))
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
		print(_scroll_report(int(scroll.get_child(0).size.y), int(scroll.size.y), _scroll_max(bar.max_value, bar.page)))
		for i in 6:
			var wheel := InputEventMouseButton.new()
			wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
			wheel.pressed = true
			wheel.factor = 1.0
			wheel.position = scroll.get_global_rect().get_center()
			Input.parse_input_event(wheel)
			await get_tree().process_frame
		await get_tree().create_timer(0.2).timeout
		print(_scroll_after_report(before, scroll.scroll_vertical))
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
	print(_inventory_report(tonics_before, rpg.inventory.tonics, hp_before, int(rpg.party.hp[0]),
		note.text if note != null else "-"))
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
	print(_settings_report(before, menu.reduced_motion))
	await _shot("settings_after_toggle")


## Equipment interaction: select another item, equip it, then swap talisman,
## all through real focus + Enter events and the same services the page uses.
func _gear_interaction() -> void:
	var rpg := RpgSession.shared()
	var item1 := get_tree().root.find_child("Item1", true, false) as Button
	if item1 == null:
		print("GEAR: opsi item tidak ditemukan")
		return
	var before := int(rpg.party.equipped[0])
	item1.grab_focus()
	await _press(KEY_ENTER)
	await get_tree().create_timer(0.1).timeout
	var member0 := get_tree().root.find_child("Member0", true, false) as Button
	if member0 != null:
		print("GEAR style: variation=%s pressed=%s style=%s" % [
			member0.theme_type_variation, str(member0.button_pressed), member0.get_theme_stylebox("pressed").get_class()])
	var confirm := get_tree().root.find_child("Confirm", true, false) as Button
	if confirm != null:
		confirm.grab_focus()
		await _press(KEY_ENTER)
		await get_tree().create_timer(0.2).timeout
	print("GEAR equip: %d -> %d (pilih Item1), confirm_disabled=%s" % [
		before, int(rpg.party.equipped[0]), str(confirm.disabled) if confirm != null else "-"])
	await _shot("gear_after_equip")
	var talisman_before := int(rpg.party.talisman)
	var talisman1 := get_tree().root.find_child("Talisman1", true, false) as Button
	var talisman_confirm := get_tree().root.find_child("TalismanConfirm", true, false) as Button
	if talisman1 != null:
		talisman1.grab_focus()
		await _press(KEY_ENTER)
	if talisman_confirm != null:
		talisman_confirm.grab_focus()
		await _press(KEY_ENTER)
		await get_tree().create_timer(0.2).timeout
	print("GEAR talisman: %d -> %d" % [talisman_before, int(rpg.party.talisman)])
	await _shot("gear_after_talisman")


## Skill interaction: select a tree row, grant QA JP (fixture, printed), learn
## it, then install a secondary job through the real buttons.
func _jobs_interaction() -> void:
	var rpg := RpgSession.shared()
	var ally := VfData.shared().selected_ally
	var job := int(rpg.party.primary_job(ally))
	# Disposable QA fixture: the capture session starts with no earned JP and
	# the first Penebas skill costs 5, so grant 6 to exercise a real learn.
	rpg.party.jobs.jp[ally][job] = maxi(6, int(rpg.party.jobs.jp[ally][job]))
	menu.show_page("jobs")
	await get_tree().create_timer(0.2).timeout
	var skill0 := get_tree().root.find_child("Skill0", true, false) as Button
	var learn := get_tree().root.find_child("Learn", true, false) as Button
	var page_node := get_tree().root.find_child("VectorFlowJobsV2", true, false) as VfJobsV2
	var avail_before := int(rpg.party.jobs.available_jp(ally, job))
	var mask_before := int(rpg.party.jobs.learned[ally][job])
	if skill0 != null:
		skill0.grab_focus()
		await _press(KEY_ENTER)
	print("JOBS skill0: text=%s learn_disabled=%s learn_text=%s" % [
		skill0.text if skill0 != null else "-", str(learn.disabled) if learn != null else "-", learn.text if learn != null else "-"])
	if learn != null and not learn.disabled:
		learn.grab_focus()
		await _press(KEY_ENTER)
		await get_tree().create_timer(0.2).timeout
	print("JOBS learn: JP tersedia %d -> %d, mask %d -> %d, catatan=%s" % [
		avail_before, int(rpg.party.jobs.available_jp(ally, job)), mask_before, int(rpg.party.jobs.learned[ally][job]),
		(page_node.get_node("Note") as Label).text if page_node != null else "-"])
	await _shot("jobs_after_learn")
	var secondary_before := int(rpg.party.secondary[ally])
	var option: Button = null
	for child in (get_tree().root.find_child("JobOptions", true, false) as HFlowContainer).get_children():
		var chip := child as Button
		if chip != null and not chip.disabled and int(chip.get_meta("vf_job", 255)) != secondary_before and int(chip.get_meta("vf_job", 255)) != 255:
			option = chip
			break
	if option != null:
		option.grab_focus()
		await _press(KEY_ENTER)
		var job_confirm := get_tree().root.find_child("JobConfirm", true, false) as Button
		if job_confirm != null and not job_confirm.disabled:
			job_confirm.grab_focus()
			await _press(KEY_ENTER)
			await get_tree().create_timer(0.2).timeout
	print("JOBS secondary: %d -> %d" % [secondary_before, int(rpg.party.secondary[ally])])
	await _shot("jobs_after_secondary")


## Save interaction against the disposable QA root: clear slot 2, write it,
## then load it back through the real buttons.
func _save_interaction() -> void:
	var rpg := RpgSession.shared()
	rpg.clear_slot(2)
	menu.show_page("save")
	await get_tree().create_timer(0.2).timeout
	var slot2 := get_tree().root.find_child("Slot2", true, false) as Button
	if slot2 != null:
		slot2.grab_focus()
		await _press(KEY_ENTER)
	var save := get_tree().root.find_child("Save", true, false) as Button
	if save != null:
		save.grab_focus()
		await _press(KEY_ENTER)
		await get_tree().create_timer(0.3).timeout
	var status := get_tree().root.find_child("Status", true, false) as Label
	print("SAVE slot2: status=%s" % [status.text if status != null else "-"])
	await _shot("save_after_write")
	var load := get_tree().root.find_child("Load", true, false) as Button
	if load != null and not load.disabled:
		load.grab_focus()
		await _press(KEY_ENTER)
		await get_tree().create_timer(0.3).timeout
	print("SAVE load: status=%s, revisi=%d" % [status.text if status != null else "-", rpg.revision])
	await _shot("save_after_load")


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
			str(_nav_clipped(text_width, nav_button.size.x))])


func _shot(key: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		push_error("Screenshot kosong: " + key)
		return
	DirAccess.make_dir_recursive_absolute(shot_dir)
	image.save_png(_shot_path(shot_dir, key))
	print("SHOT ", key, " ", str(image.get_size()))


## --- Delegasi Rust + implementasi GDScript asli (fallback) ---


func _parse_args_plan(args: PackedStringArray) -> Dictionary:
	if ClassDB.class_exists("VvRunV2Capture"):
		return ClassDB.class_call_static("VvRunV2Capture", "parse_args", args)
	return _gd_parse_args(args)


func _page_shot_key(p_page: String) -> String:
	if ClassDB.class_exists("VvRunV2Capture"):
		return ClassDB.class_call_static("VvRunV2Capture", "page_shot_key", p_page)
	return _gd_page_shot_key(p_page)


func _party_settled_key(index: int, ally_name: String) -> String:
	if ClassDB.class_exists("VvRunV2Capture"):
		return ClassDB.class_call_static("VvRunV2Capture", "party_settled_key", index, ally_name)
	return _gd_party_settled_key(index, ally_name)


func _switch_burst_key(step: int) -> String:
	if ClassDB.class_exists("VvRunV2Capture"):
		return ClassDB.class_call_static("VvRunV2Capture", "switch_burst_key", step)
	return _gd_switch_burst_key(step)


func _shot_path(dir: String, key: String) -> String:
	if ClassDB.class_exists("VvRunV2Capture"):
		return ClassDB.class_call_static("VvRunV2Capture", "shot_path", dir, key)
	return _gd_shot_path(dir, key)


func _nav_clipped(text_width: float, button_width: float) -> bool:
	if ClassDB.class_exists("VvRunV2Capture"):
		return ClassDB.class_call_static("VvRunV2Capture", "nav_clipped", text_width, button_width)
	return _gd_nav_clipped(text_width, button_width)


func _scroll_max(max_value: float, bar_page: float) -> int:
	if ClassDB.class_exists("VvRunV2Capture"):
		return ClassDB.class_call_static("VvRunV2Capture", "scroll_max", max_value, bar_page)
	return _gd_scroll_max(max_value, bar_page)


func _scroll_report(content_h: int, viewport_h: int, max_scroll: int) -> String:
	if ClassDB.class_exists("VvRunV2Capture"):
		return ClassDB.class_call_static("VvRunV2Capture", "scroll_report", content_h, viewport_h, max_scroll)
	return _gd_scroll_report(content_h, viewport_h, max_scroll)


func _scroll_after_report(before: int, after: int) -> String:
	if ClassDB.class_exists("VvRunV2Capture"):
		return ClassDB.class_call_static("VvRunV2Capture", "scroll_after_report", before, after)
	return _gd_scroll_after_report(before, after)


func _inventory_report(tonics_before: int, tonics_after: int, hp_before: int, hp_after: int, note_text: String) -> String:
	if ClassDB.class_exists("VvRunV2Capture"):
		return ClassDB.class_call_static("VvRunV2Capture", "inventory_report", tonics_before, tonics_after, hp_before, hp_after, note_text)
	return _gd_inventory_report(tonics_before, tonics_after, hp_before, hp_after, note_text)


func _settings_report(before: bool, after: bool) -> String:
	if ClassDB.class_exists("VvRunV2Capture"):
		return ClassDB.class_call_static("VvRunV2Capture", "settings_report", before, after)
	return _gd_settings_report(before, after)


func _rapid_report(selected: int, art_progress: String) -> String:
	if ClassDB.class_exists("VvRunV2Capture"):
		return ClassDB.class_call_static("VvRunV2Capture", "rapid_report", selected, art_progress)
	return _gd_rapid_report(selected, art_progress)


func _reduced_motion_report(art_progress: String) -> String:
	if ClassDB.class_exists("VvRunV2Capture"):
		return ClassDB.class_call_static("VvRunV2Capture", "reduced_motion_report", art_progress)
	return _gd_reduced_motion_report(art_progress)


func _close_report(visible: bool) -> String:
	if ClassDB.class_exists("VvRunV2Capture"):
		return ClassDB.class_call_static("VvRunV2Capture", "close_report", visible)
	return _gd_close_report(visible)


func _reopen_report(visible: bool) -> String:
	if ClassDB.class_exists("VvRunV2Capture"):
		return ClassDB.class_call_static("VvRunV2Capture", "reopen_report", visible)
	return _gd_reopen_report(visible)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_parse_args(args: PackedStringArray) -> Dictionary:
	var parsed := {"shot_dir": "", "page": "party", "logical": Vector2i.ZERO}
	for arg in args:
		if arg.begins_with("--shot-dir="):
			parsed["shot_dir"] = arg.substr("--shot-dir=".length())
		elif arg.begins_with("--page="):
			parsed["page"] = arg.substr("--page=".length())
		elif arg.begins_with("--logical="):
			var parts := arg.substr("--logical=".length()).split("x")
			if parts.size() == 2:
				parsed["logical"] = Vector2i(int(parts[0]), int(parts[1]))
	return parsed


func _gd_page_shot_key(p_page: String) -> String:
	return "%s_page" % p_page


func _gd_party_settled_key(index: int, ally_name: String) -> String:
	return "party_%d_%s_settled" % [index, ally_name.to_lower()]


func _gd_switch_burst_key(step: int) -> String:
	return "switch_burst_%d" % step


func _gd_shot_path(dir: String, key: String) -> String:
	return dir.path_join(key + ".png")


func _gd_nav_clipped(text_width: float, button_width: float) -> bool:
	return text_width > button_width - 8.0


func _gd_scroll_max(max_value: float, bar_page: float) -> int:
	return int(max_value - bar_page)


func _gd_scroll_report(content_h: int, viewport_h: int, max_scroll: int) -> String:
	return "SCROLL content_h=%d viewport_h=%d max_scroll=%d" % [content_h, viewport_h, max_scroll]


func _gd_scroll_after_report(before: int, after: int) -> String:
	return "SCROLL after wheel: %d -> %d" % [before, after]


func _gd_inventory_report(tonics_before: int, tonics_after: int, hp_before: int, hp_after: int, note_text: String) -> String:
	return "INVENTORY use: tonik %d -> %d, HP %d -> %d, catatan=%s" % [tonics_before, tonics_after, hp_before, hp_after, note_text]


func _gd_settings_report(before: bool, after: bool) -> String:
	return "SETTINGS reduced motion: %s -> %s" % [str(before), str(after)]


func _gd_rapid_report(selected: int, art_progress: String) -> String:
	return "RAPID INPUT: selected=%d art_progress=%s" % [selected, art_progress]


func _gd_reduced_motion_report(art_progress: String) -> String:
	return "REDUCED MOTION: art_progress=%s" % art_progress


func _gd_close_report(visible: bool) -> String:
	return "CLOSE during transition: visible=%s" % str(visible)


func _gd_reopen_report(visible: bool) -> String:
	return "REOPEN: visible=%s" % str(visible)

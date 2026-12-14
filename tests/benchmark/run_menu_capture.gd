extends Node
## Capture the Vector Flow menu pages for visual QA (not a game scene).
##
##   godot --path . res://tests/benchmark/MenuCapture.tscn -- \
##       --shot-dir=E:/Hermes/cache/scratch/vv_menu_shots --page=party
##
## Opens the real MenuHub scene, goes to one page and, for the party page,
## cycles every member so the character-switch animation can be compared.
## Windowed run: headless has no rendering.
##
## Port ke Rust (gdext): VvRunMenuCapture memegang logika murni (parse argumen,
## format kunci shot, laporan inventory). Node ini tetap membuka menu asli,
## menekan tombol nyata dan menyimpan gambar; tanpa ekstensi semua jatuh ke _gd_.

const MENU_HUB := preload("res://scenes/boot/MenuHub.tscn")

var shot_dir := ""
var page := "party"


func _ready() -> void:
	var parsed := _parse_args_plan(OS.get_cmdline_user_args())
	shot_dir = String(parsed["shot_dir"])
	page = String(parsed["page"])
	if shot_dir == "":
		push_error("Butuh --shot-dir=<path>")
		get_tree().quit(1)
		return
	await get_tree().process_frame
	var menu := MENU_HUB.instantiate()
	add_child(menu)
	await get_tree().process_frame
	# The menu is a pause menu (PROCESS_MODE_WHEN_PAUSED); mirror the game so
	# its tweens and animations run exactly as in play.
	get_tree().paused = true
	menu.open()
	await get_tree().create_timer(0.6).timeout
	if page == "hub":
		await _shot("hub")
		get_tree().quit(0)
		return
	menu.goto_page(page)
	await get_tree().create_timer(0.6).timeout
	var vf := VfData.shared()
	for i in range(vf.ally_count()):
		vf.select_ally(i)
		if i == 1:
			# Frame sequence of the diagonal switch wipe (0.22 s), captured
			# right after the selection changes.
			for step in 3:
				await get_tree().create_timer(0.07).timeout
				await _shot(_switch_frame_key(step))
		await get_tree().create_timer(0.5).timeout
		await _shot(_party_shot_key(page, i, vf.ally_name(i)))
	if page == "inventory":
		await _inventory_interaction()
	get_tree().quit(0)


## Real button interaction: focus "Pakai tonik" and press Enter through the
## input pipeline, then read the resulting state from the RPG session.
func _inventory_interaction() -> void:
	var use := get_tree().root.find_child("Use", true, false) as Button
	if use == null:
		print("INVENTORY: tombol Use tidak ditemukan")
		return
	var tonics_before := RpgSession.shared().inventory.tonics
	use.grab_focus()
	await _press(KEY_ENTER)
	await get_tree().create_timer(0.3).timeout
	var note := get_tree().root.find_child("Note", true, false) as Label
	print(_inventory_report(tonics_before, RpgSession.shared().inventory.tonics, note.text if note != null else "-"))
	await _shot("inventory_after_use")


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


func _shot(key: String) -> void:
	await RenderingServer.frame_post_draw
	var art := get_tree().root.find_child("Art", true, false) as TextureRect
	if art == null:
		for node in get_tree().root.find_children("*", "TextureRect", true, false):
			if str(node.name).begins_with("Art") and node.get_parent() != null and str(node.get_parent().name) == "CharacterStage":
				var m := node.material as ShaderMaterial
				print("STAGE ART: tex=%s rect=%s size=%s vis=%s progress=%s" % [
					node.texture.resource_path if node.texture != null else "null",
					str(node.get_global_rect()), str(node.size), str(node.visible),
					str(m.get_shader_parameter("progress")) if m != null else "no-material"])
	if art != null:
		var mat := art.material as ShaderMaterial
		print("Art: tex=%s size=%s visible=%s progress=%s" % [
			art.texture.resource_path if art.texture != null else "null",
			str(art.size), str(art.visible),
			str(mat.get_shader_parameter("progress")) if mat != null else "no-material"])
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		push_error("Screenshot kosong: " + key)
		return
	DirAccess.make_dir_recursive_absolute(shot_dir)
	image.save_png(_shot_path(shot_dir, key))
	print("SHOT ", key)


## --- Delegasi Rust + implementasi GDScript asli (fallback) ---


func _parse_args_plan(args: PackedStringArray) -> Dictionary:
	if ClassDB.class_exists("VvRunMenuCapture"):
		return ClassDB.class_call_static("VvRunMenuCapture", "parse_args", args)
	return _gd_parse_args(args)


func _switch_frame_key(step: int) -> String:
	if ClassDB.class_exists("VvRunMenuCapture"):
		return ClassDB.class_call_static("VvRunMenuCapture", "switch_frame_key", step)
	return _gd_switch_frame_key(step)


func _party_shot_key(p_page: String, index: int, ally_name: String) -> String:
	if ClassDB.class_exists("VvRunMenuCapture"):
		return ClassDB.class_call_static("VvRunMenuCapture", "party_shot_key", p_page, index, ally_name)
	return _gd_party_shot_key(p_page, index, ally_name)


func _inventory_report(tonics_before: int, tonics_after: int, note_text: String) -> String:
	if ClassDB.class_exists("VvRunMenuCapture"):
		return ClassDB.class_call_static("VvRunMenuCapture", "inventory_report", tonics_before, tonics_after, note_text)
	return _gd_inventory_report(tonics_before, tonics_after, note_text)


func _shot_path(dir: String, key: String) -> String:
	if ClassDB.class_exists("VvRunMenuCapture"):
		return ClassDB.class_call_static("VvRunMenuCapture", "shot_path", dir, key)
	return _gd_shot_path(dir, key)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_parse_args(args: PackedStringArray) -> Dictionary:
	var parsed := {"shot_dir": "", "page": "party"}
	for arg in args:
		if arg.begins_with("--shot-dir="):
			parsed["shot_dir"] = arg.substr("--shot-dir=".length())
		elif arg.begins_with("--page="):
			parsed["page"] = arg.substr("--page=".length())
	return parsed


func _gd_switch_frame_key(step: int) -> String:
	return "switch_frame_%d" % step


func _gd_party_shot_key(p_page: String, index: int, ally_name: String) -> String:
	return "%s_%d_%s" % [p_page, index, ally_name.to_lower()]


func _gd_inventory_report(tonics_before: int, tonics_after: int, note_text: String) -> String:
	return "INVENTORY use: tonik %d -> %d, catatan=%s" % [tonics_before, tonics_after, note_text]


func _gd_shot_path(dir: String, key: String) -> String:
	return dir.path_join(key + ".png")

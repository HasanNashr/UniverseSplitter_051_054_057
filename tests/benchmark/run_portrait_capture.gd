extends Node
## Capture the real Vector Flow party page for portrait review (dev QA only).
##
##   godot --path . res://tests/benchmark/PortraitCapture.tscn -- \
##       --shot-dir=E:/Hermes/cache/scratch/portrait_ui/svg
##
## Opens the actual menu scene, goes to the party page, captures the default
## member and Sari (index 3), then quits. Runs windowed: headless has no
## rendering.
##
## Port ke Rust (gdext): VvRunPortraitCapture memegang logika murni (parse
## argumen, rencana shot berurutan, penamaan file). Node ini tetap membuka menu
## asli, memeriksa node portrait dan mengambil gambar; tanpa ekstensi semua
## jatuh ke _gd_.

const MENU := "res://scenes/ui/VectorFlowMenu.tscn"
const VfData := preload("res://scripts/ui/vf_data.gd")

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
	var menu := (load(MENU) as PackedScene).instantiate()
	add_child(menu)
	await get_tree().process_frame
	await get_tree().process_frame
	menu.open()
	await get_tree().create_timer(0.5).timeout
	menu.goto_page(page)
	await get_tree().create_timer(0.8).timeout
	var plan := _shot_plan(page)
	if page != "party":
		await _shot(String(plan[0]))
		get_tree().quit(0)
		return
	await _shot(String(plan[0]))
	VfData.shared().select_ally(3)
	print("PORTRAIT PATH: ", VfData.shared().portrait_path(3))
	var party_page: Variant = menu.get("_pages").get("party")
	var portrait_node: TextureRect = party_page.get("_portrait")
	if portrait_node != null and portrait_node.texture != null:
		print("PORTRAIT NODE TEX: ", portrait_node.texture.resource_path, " ", portrait_node.texture.get_size(), " rect=", portrait_node.get_global_rect())
	await get_tree().create_timer(0.8).timeout
	await _shot(String(plan[1]))
	get_tree().quit(0)


## --- Delegasi Rust + implementasi GDScript asli (fallback) ---


func _parse_args_plan(args: PackedStringArray) -> Dictionary:
	if ClassDB.class_exists("VvRunPortraitCapture"):
		return ClassDB.class_call_static("VvRunPortraitCapture", "parse_args", args)
	return _gd_parse_args(args)


func _shot_plan(p_page: String) -> Array:
	if ClassDB.class_exists("VvRunPortraitCapture"):
		return ClassDB.class_call_static("VvRunPortraitCapture", "shot_plan", p_page)
	return _gd_shot_plan(p_page)


func _shot_path(dir: String, key: String) -> String:
	if ClassDB.class_exists("VvRunPortraitCapture"):
		return ClassDB.class_call_static("VvRunPortraitCapture", "shot_path", dir, key)
	return _gd_shot_path(dir, key)


func _shot(key: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		push_error("Screenshot kosong: " + key)
		return
	DirAccess.make_dir_recursive_absolute(shot_dir)
	image.save_png(_shot_path(shot_dir, key))
	print("SHOT ", key)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_parse_args(args: PackedStringArray) -> Dictionary:
	var parsed := {"shot_dir": "", "page": "party"}
	for arg in args:
		if arg.begins_with("--shot-dir="):
			parsed["shot_dir"] = arg.substr("--shot-dir=".length())
		elif arg.begins_with("--page="):
			parsed["page"] = arg.substr("--page=".length())
	return parsed


func _gd_shot_plan(p_page: String) -> Array:
	if p_page == "party":
		return ["party_default", "party_sari"]
	return [p_page]


func _gd_shot_path(dir: String, key: String) -> String:
	return dir.path_join(key + ".png")

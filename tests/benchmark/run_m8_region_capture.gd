extends Node
## Matched landscape review frames through the real world presentation.
##
## Port ke Rust (gdext): VvRunM8RegionCapture memegang logika murni (parse
## argumen, geometri viewpoint, penamaan shot, posisi masuk portal). Node ini
## tetap memuat world asli, memeriksa komposisi region dan mengambil gambar;
## tanpa ekstensi semua jatuh ke _gd_.

const WORLD := preload("res://scenes/world/WorldPhase9.tscn")
const VIEWPOINTS := [
	Vector2i(8, 6), Vector2i(43, 20), Vector2i(7, 6), Vector2i(9, 6),
	Vector2i(7, 5), Vector2i(10, 5), Vector2i(10, 7), Vector2i(8, 5),
]


func _ready() -> void:
	var parsed := _parse_args_plan(OS.get_cmdline_user_args())
	var folder := String(parsed["shot_dir"])
	var upgraded := bool(parsed["upgraded"])
	if not folder.is_absolute_path() or not OS.get_environment("VV_QA_SAVE_ROOT").is_absolute_path():
		push_error("Set absolute --shot-dir and disposable VV_QA_SAVE_ROOT.")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	ProjectSettings.set_setting(App.EXPLORATION_V2_SETTING, true)
	ProjectSettings.set_setting("vector_flow/use_regional_composition", upgraded)
	ProjectSettings.set_setting("vector_flow/use_hd2d_lighting", bool(parsed["lighting"]))
	VfTheme.session_reduced_motion = true
	var world := WORLD.instantiate()
	add_child(world)
	world.controller.encounters_enabled = false
	for region in VIEWPOINTS.size():
		var point := _viewpoint_point(VIEWPOINTS[region], 16)
		world.controller.enter_map(region, point)
		await get_tree().process_frame
		await get_tree().process_frame
		if upgraded and not _check_composition(world, region):
			get_tree().quit(1)
			return
		world.hud.hide()
		await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		var path := _shot_path(folder, region)
		if shot == null or shot.save_png(path) != OK:
			push_error("Capture failed: " + path)
			get_tree().quit(1)
			return
		print("M8 CAPTURE ", path)
	var exit: Dictionary = world.defs.portals_on(0)[0]
	var rect: Array = exit["rect"]
	world.controller.enter_map(0, _portal_entry_position(rect))
	world.controller.portal_lock = 0
	world.controller._check_portal()
	if world.state.map_index != int(exit["target_map"]):
		push_error("Kampung portal did not reach its authoritative destination.")
		get_tree().quit(1)
		return
	print("M8 PORTAL PASS")
	world.queue_free()
	await get_tree().process_frame
	get_tree().quit()


func _check_composition(world: Node, region: int) -> bool:
	var template: Node = world.defs.region_layout.decor(region)
	var composition := template.get_node_or_null("RegionalComposition")
	if composition == null:
		push_error("Missing authored composition for region %d" % region)
		return false
	for prop in composition.get_children():
		if prop.get("prop_id") == null:
			continue
		var placed: Node = world.view.actors.get_node_or_null(NodePath(prop.name))
		if placed == null or placed.get("collision_enabled") != false:
			push_error("Missing or collidable visual prop: %s" % prop.name)
			return false
	return true


## --- Delegasi Rust + implementasi GDScript asli (fallback) ---


func _parse_args_plan(args: PackedStringArray) -> Dictionary:
	if ClassDB.class_exists("VvRunM8RegionCapture"):
		return ClassDB.class_call_static("VvRunM8RegionCapture", "parse_args", args)
	return _gd_parse_args(args)


func _viewpoint_point(cell: Vector2i, tile: int) -> Vector2:
	if ClassDB.class_exists("VvRunM8RegionCapture"):
		return ClassDB.class_call_static("VvRunM8RegionCapture", "viewpoint_point", cell, tile)
	return _gd_viewpoint_point(cell, tile)


func _shot_path(folder: String, region: int) -> String:
	if ClassDB.class_exists("VvRunM8RegionCapture"):
		return ClassDB.class_call_static("VvRunM8RegionCapture", "shot_path", folder, region)
	return _gd_shot_path(folder, region)


func _portal_entry_position(rect: Array) -> Vector2:
	if ClassDB.class_exists("VvRunM8RegionCapture"):
		return ClassDB.class_call_static("VvRunM8RegionCapture", "portal_entry_position", rect)
	return _gd_portal_entry_position(rect)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_parse_args(args: PackedStringArray) -> Dictionary:
	var parsed := {
		"shot_dir": "",
		"upgraded": "--baseline" not in args,
		"lighting": "--lighting9" in args,
	}
	for arg in args:
		if arg.begins_with("--shot-dir="):
			parsed["shot_dir"] = arg.trim_prefix("--shot-dir=")
	return parsed


func _gd_viewpoint_point(cell: Vector2i, tile: int) -> Vector2:
	return Vector2(cell * tile)


func _gd_shot_path(folder: String, region: int) -> String:
	return folder.path_join("%02d.png" % region)


func _gd_portal_entry_position(rect: Array) -> Vector2:
	return Vector2(rect[0] + 4, rect[1] - 4)

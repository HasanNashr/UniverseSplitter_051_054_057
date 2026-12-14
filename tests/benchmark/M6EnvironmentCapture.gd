extends Node
## M6 living-world capture: sequential frames per region plus an A/B pair.
##
## Native windowed run (needs real rendering):
##   godot --path . --resolution 1280x720 \
##     res://tests/benchmark/M6EnvironmentCapture.tscn \
##     -- --shot-dir=E:/Hermes/cache/scratch/m6_capture
##
## Writes region0..3 with three frames each (0.5 s apart) so particle motion is
## visible, plus kampung_env_on/off for the enabled/disabled comparison.
##
## Port ke Rust (gdext): VvM6EnvironmentCapture memegang perencanaan nama
## tangkapan; Node ini tetap memegang dunia, await dan penyimpanan PNG. Bila
## ekstensi tidak dimuat, metode jatuh ke implementasi GDScript asli (_gd).

const REGIONS := [0, 1, 2, 3]
const FRAMES := 3
const FRAME_GAP := 30 ## process frames between captures (~0.5 s at 60 fps)

var shot_dir := ""


func _ready() -> void:
	shot_dir = _shot_dir_from_args(OS.get_cmdline_user_args())
	DirAccess.make_dir_recursive_absolute(shot_dir)
	var world := (load("res://scenes/world/WorldPhase9.tscn") as PackedScene).instantiate()
	add_child(world)
	await get_tree().process_frame
	var env := world.find_child("RegionEnvironment", true, false) as RegionEnvironment
	for region in REGIONS:
		world.controller.enter_map(region, world.defs.spawn(region))
		for i in 6:
			await get_tree().process_frame
		for frame in FRAMES:
			await _save(_region_shot_name(region, frame))
			for i in FRAME_GAP:
				await get_tree().process_frame
	world.controller.enter_map(0, world.defs.spawn(0))
	for i in 6:
		await get_tree().process_frame
	await _save(_kampung_shot_name(true))
	if env != null:
		env.enabled = false
	for i in 12:
		await get_tree().process_frame
	await _save(_kampung_shot_name(false))
	if env != null:
		env.enabled = true
	get_tree().quit(0)


func _save(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		print("M6CAP empty ", file_name)
		return
	image.save_png(shot_dir.path_join(file_name))
	print("M6CAP ", file_name)


func _shot_dir_from_args(args: PackedStringArray) -> String:
	if ClassDB.class_exists("VvM6EnvironmentCapture"):
		return ClassDB.class_call_static("VvM6EnvironmentCapture", "shot_dir", _plain_args(args))
	return _gd_shot_dir(args)


func _region_shot_name(region: int, frame: int) -> String:
	if ClassDB.class_exists("VvM6EnvironmentCapture"):
		return ClassDB.class_call_static("VvM6EnvironmentCapture", "region_shot_name", region, frame)
	return _gd_region_shot_name(region, frame)


func _kampung_shot_name(enabled: bool) -> String:
	if ClassDB.class_exists("VvM6EnvironmentCapture"):
		return ClassDB.class_call_static("VvM6EnvironmentCapture", "kampung_shot_name", enabled)
	return _gd_kampung_shot_name(enabled)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _plain_args(args: PackedStringArray) -> Array:
	var plain: Array = []
	for arg in args:
		plain.append(arg)
	return plain


func _gd_shot_dir(args: PackedStringArray) -> String:
	var dir := ""
	for arg in args:
		if arg.begins_with("--shot-dir="):
			dir = arg.substr(11)
	if dir == "":
		dir = "user://m6_capture"
	return dir


func _gd_region_shot_name(region: int, frame: int) -> String:
	return "region%d_frame%d.png" % [region, frame]


func _gd_kampung_shot_name(enabled: bool) -> String:
	return "kampung_env_on.png" if enabled else "kampung_env_off.png"

extends Node
## Capture every Vol.3 VFX strip on a dark grid (visual QA, not a game scene).
##
##   godot --path . res://tests/benchmark/VfxPreview.tscn -- \
##       --shot-dir=E:/Hermes/cache/scratch/vv_vfx_preview
##
## One shot per effect, taken a few frames into the animation so the PNG shows
## a real mid-animation frame. Windowed run: headless has no rendering.
##
## Port ke Rust (gdext): VvRunVfxPreview memegang logika murni (parse argumen,
## geometri backdrop/strip, penamaan file shot). Node ini tetap memuat scene,
## mengambil gambar dan menyimpan PNG; tanpa ekstensi semua jatuh ke _gd_.

const STRIP := preload("res://scenes/vfx/VfxStrip.tscn")
const FRAMES := preload("res://resources/vfx/vfx_frames_vol3.tres")

var shot_dir := ""


func _ready() -> void:
	var parsed := _parse_args_plan(OS.get_cmdline_user_args())
	shot_dir = String(parsed["shot_dir"])
	if shot_dir == "":
		push_error("Butuh --shot-dir=<path>")
		get_tree().quit(1)
		return
	var spec := _backdrop_spec()
	var backdrop := ColorRect.new()
	backdrop.color = spec["color"]
	backdrop.size = spec["size"]
	add_child(backdrop)
	for id in FRAMES.get_animation_names():
		var strip := STRIP.instantiate() as VfxStrip
		strip.effect_id = StringName(id)
		var placement := _strip_transform()
		strip.position = placement["position"]
		strip.scale = placement["scale"]
		add_child(strip)
		await get_tree().create_timer(0.25).timeout
		await _shot(id)
		strip.queue_free()
	get_tree().quit(0)


## --- Delegasi Rust + implementasi GDScript asli (fallback) ---


func _parse_args_plan(args: PackedStringArray) -> Dictionary:
	if ClassDB.class_exists("VvRunVfxPreview"):
		return ClassDB.class_call_static("VvRunVfxPreview", "parse_args", args)
	return _gd_parse_args(args)


func _backdrop_spec() -> Dictionary:
	if ClassDB.class_exists("VvRunVfxPreview"):
		return ClassDB.class_call_static("VvRunVfxPreview", "backdrop_spec")
	return _gd_backdrop_spec()


func _strip_transform() -> Dictionary:
	if ClassDB.class_exists("VvRunVfxPreview"):
		return ClassDB.class_call_static("VvRunVfxPreview", "strip_transform")
	return _gd_strip_transform()


func _shot_path(dir: String, key: String) -> String:
	if ClassDB.class_exists("VvRunVfxPreview"):
		return ClassDB.class_call_static("VvRunVfxPreview", "shot_path", dir, key)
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
	var parsed := {"shot_dir": ""}
	for arg in args:
		if arg.begins_with("--shot-dir="):
			parsed["shot_dir"] = arg.substr("--shot-dir=".length())
	return parsed


func _gd_backdrop_spec() -> Dictionary:
	return {"color": Color(0.05, 0.06, 0.09), "size": Vector2(1280, 720)}


func _gd_strip_transform() -> Dictionary:
	return {"position": Vector2(320, 220), "scale": Vector2(3, 3)}


func _gd_shot_path(dir: String, key: String) -> String:
	return dir.path_join(key + ".png")

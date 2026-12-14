extends Node
## Capture benchmark screenshots for visual QA (not part of the game).
##
##   godot --path . res://tests/benchmark/BenchmarkCapture.tscn -- \
##       --shot-dir=E:/Hermes/cache/scratch/vv_bench_shots
##
## Writes one PNG per camera framing, then quits. Runs windowed: headless has
## no rendering, so the viewport texture would be empty.
##
## Port ke Rust (gdext): VvRunCapture memegang parsing argumen dan tabel
## framing kamera; Node ini tetap memegang scene, kamera dan penyimpanan PNG.
## Bila ekstensi tidak dimuat, metode jatuh ke implementasi GDScript asli (_gd).

const BENCHMARK := "res://scenes/world/benchmark/KampungBenchmark.tscn"

var shot_dir := ""
var hidden: PackedStringArray = []
var scene_path := BENCHMARK
var single := false
var burst := 0
var burst_gap := 0.13


func _ready() -> void:
	_apply_args(OS.get_cmdline_user_args())
	if shot_dir == "":
		push_error("Butuh --shot-dir=<path>")
		get_tree().quit(1)
		return
	var scene := (load(scene_path) as PackedScene).instantiate()
	add_child(scene)
	for node_name in hidden:
		var node := scene.get_node_or_null(node_name)
		if node != null and (node is CanvasItem or node is CanvasLayer):
			node.set("visible", false)
	await get_tree().create_timer(0.6).timeout

	var camera := scene.get_node_or_null("Camera2D") as Camera2D
	await _shot("01-overview")
	if burst > 0:
		for i in burst:
			await get_tree().create_timer(burst_gap).timeout
			await _shot("burst_%02d" % i)
	if single:
		get_tree().quit(0)
		return
	if camera != null:
		for entry in _camera_frames():
			camera.position = entry["position"]
			camera.zoom = entry["zoom"]
			await get_tree().create_timer(0.35).timeout
			await _shot(String(entry["name"]))
	get_tree().quit(0)


func _shot(key: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		push_error("Screenshot kosong: " + key)
		return
	DirAccess.make_dir_recursive_absolute(shot_dir)
	image.save_png(shot_dir.path_join(key + ".png"))
	print("SHOT ", key)


## --- Shim Rust (gdext) + implementasi GDScript asli ---


func _apply_args(args: PackedStringArray) -> void:
	var parsed := _parse_args_plan(args)
	shot_dir = String(parsed["shot_dir"])
	hidden.clear()
	for part in parsed["hidden"]:
		hidden.append(String(part))
	scene_path = String(parsed["scene"])
	burst = int(parsed["burst"])
	burst_gap = float(parsed["burst_gap"])
	single = bool(parsed["single"])


func _parse_args_plan(args: PackedStringArray) -> Dictionary:
	if ClassDB.class_exists("VvRunCapture"):
		return ClassDB.class_call_static("VvRunCapture", "parse_args", _plain_args(args), BENCHMARK)
	return _gd_parse_args(args)


func _camera_frames() -> Array:
	if ClassDB.class_exists("VvRunCapture"):
		return ClassDB.class_call_static("VvRunCapture", "camera_frames")
	return _gd_camera_frames()


func _plain_args(args: PackedStringArray) -> Array:
	var plain: Array = []
	for arg in args:
		plain.append(arg)
	return plain


func _gd_parse_args(args: PackedStringArray) -> Dictionary:
	var out := {
		"shot_dir": "",
		"hidden": [],
		"scene": BENCHMARK,
		"burst": 0,
		"burst_gap": 0.13,
		"single": false,
	}
	for arg in args:
		if arg.begins_with("--shot-dir="):
			out["shot_dir"] = arg.substr("--shot-dir=".length())
		elif arg.begins_with("--hide="):
			out["hidden"] = arg.substr("--hide=".length()).split(",", false)
		elif arg.begins_with("--scene="):
			out["scene"] = arg.substr("--scene=".length())
		elif arg.begins_with("--burst="):
			out["burst"] = int(arg.substr("--burst=".length()))
		elif arg.begins_with("--burst-gap="):
			out["burst_gap"] = float(arg.substr("--burst-gap=".length()))
		elif arg == "--single":
			out["single"] = true
	return out


func _gd_camera_frames() -> Array:
	return [
		{"name": "02-plaza", "position": Vector2(384, 310), "zoom": Vector2(3.0, 3.0)},
		{"name": "03-houses", "position": Vector2(380, 250), "zoom": Vector2(2.0, 2.0)},
		{"name": "04-pond", "position": Vector2(320, 396), "zoom": Vector2(2.0, 2.0)},
		{"name": "05-actors", "position": Vector2(386, 334), "zoom": Vector2(4.0, 4.0)},
	]

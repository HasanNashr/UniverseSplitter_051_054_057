extends Node
## Capture benchmark screenshots for visual QA (not part of the game).
##
##   godot --path . res://tests/benchmark/BenchmarkCapture.tscn -- \
##       --shot-dir=E:/Hermes/cache/scratch/vv_bench_shots
##
## Writes one PNG per camera framing, then quits. Runs windowed: headless has
## no rendering, so the viewport texture would be empty.

const BENCHMARK := "res://scenes/world/benchmark/KampungBenchmark.tscn"

var shot_dir := ""
var hidden: PackedStringArray = []
var scene_path := BENCHMARK
var single := false
var burst := 0
var burst_gap := 0.13


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-dir="):
			shot_dir = arg.substr("--shot-dir=".length())
		elif arg.begins_with("--hide="):
			hidden = arg.substr("--hide=".length()).split(",", false)
		elif arg.begins_with("--scene="):
			scene_path = arg.substr("--scene=".length())
		elif arg.begins_with("--burst="):
			burst = int(arg.substr("--burst=".length()))
		elif arg.begins_with("--burst-gap="):
			burst_gap = float(arg.substr("--burst-gap=".length()))
		elif arg == "--single":
			single = true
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
		var frames := [
			["02-plaza", Vector2(384, 310), Vector2(3.0, 3.0)],
			["03-houses", Vector2(380, 250), Vector2(2.0, 2.0)],
			["04-pond", Vector2(320, 396), Vector2(2.0, 2.0)],
			["05-actors", Vector2(386, 334), Vector2(4.0, 4.0)],
		]
		for entry in frames:
			camera.position = entry[1]
			camera.zoom = entry[2]
			await get_tree().create_timer(0.35).timeout
			await _shot(entry[0])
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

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

const REGIONS := [0, 1, 2, 3]
const FRAMES := 3
const FRAME_GAP := 30 ## process frames between captures (~0.5 s at 60 fps)

var shot_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-dir="):
			shot_dir = arg.substr(11)
	if shot_dir == "":
		shot_dir = "user://m6_capture"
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
			await _save("region%d_frame%d.png" % [region, frame])
			for i in FRAME_GAP:
				await get_tree().process_frame
	world.controller.enter_map(0, world.defs.spawn(0))
	for i in 6:
		await get_tree().process_frame
	await _save("kampung_env_on.png")
	if env != null:
		env.enabled = false
	for i in 12:
		await get_tree().process_frame
	await _save("kampung_env_off.png")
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

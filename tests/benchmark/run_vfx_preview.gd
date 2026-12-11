extends Node
## Capture every Vol.3 VFX strip on a dark grid (visual QA, not a game scene).
##
##   godot --path . res://tests/benchmark/VfxPreview.tscn -- \
##       --shot-dir=E:/Hermes/cache/scratch/vv_vfx_preview
##
## One shot per effect, taken a few frames into the animation so the PNG shows
## a real mid-animation frame. Windowed run: headless has no rendering.

const STRIP := preload("res://scenes/vfx/VfxStrip.tscn")
const FRAMES := preload("res://resources/vfx/vfx_frames_vol3.tres")

var shot_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-dir="):
			shot_dir = arg.substr("--shot-dir=".length())
	if shot_dir == "":
		push_error("Butuh --shot-dir=<path>")
		get_tree().quit(1)
		return
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.05, 0.06, 0.09)
	backdrop.size = Vector2(1280, 720)
	add_child(backdrop)
	for id in FRAMES.get_animation_names():
		var strip := STRIP.instantiate() as VfxStrip
		strip.effect_id = StringName(id)
		strip.position = Vector2(320, 220)
		strip.scale = Vector2(3, 3)
		add_child(strip)
		await get_tree().create_timer(0.25).timeout
		await _shot(id)
		strip.queue_free()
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

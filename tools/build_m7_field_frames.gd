extends SceneTree
## M7.6/M7.7 Vektor field walk/run frames builder (development tool).
##
## Copies the approved field SpriteFrames (keeping the idle/breath animations
## untouched) and adds the delivered four-direction walk (7 fps) and run
## (11 fps) cycles. The output is a reversible candidate resource; the approved
## resource is never modified.
##
##   godot --headless --path . -s tools/build_m7_field_frames.gd
##   godot --headless --path . -s tools/build_m7_field_frames.gd -- --force
##
## Output:
##   resources/characters/candidates/pack_vektor_frames_candidate.tres
##
## Port ke Rust (gdext): plan animasi (nama, fps, region sel) dihitung
## VvBuildM7FieldFrames bila ekstensi dimuat; jika tidak, jatuh ke
## implementasi GDScript asli (_gd_).

const ASSET_DIR := "res://assets/world/actors/pack_candidates/m7_vektor_field"
const APPROVED_PATH := "res://resources/characters/pack_vektor_frames.tres"
const OUTPUT_PATH := "res://resources/characters/candidates/pack_vektor_frames_candidate.tres"
const CELL := 96
## The approved pack regions are 96x88 so the feet sit on the region's bottom
## edge (opaque baseline y=87 in the delivered 96x96 cells).
const REGION_HEIGHT := 88
const DIRECTIONS := ["down", "left", "right", "up"]
const CYCLES := [
	{"state": "walk", "asset": "chr_vektor_walk", "fps": 7.0},
	{"state": "run", "asset": "chr_vektor_run", "fps": 11.0},
]

const RustBridge = preload("res://core/rust_bridge.gd")

var force := false
var failures := 0


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--force":
			force = true
	_build()
	quit(0 if failures == 0 else 1)


func _build() -> void:
	if not force and ResourceLoader.exists(OUTPUT_PATH):
		print("SKIP %s (sudah ada, pakai --force untuk menimpa)" % OUTPUT_PATH)
		quit(0)
		return
	var approved := load(APPROVED_PATH) as SpriteFrames
	if approved == null:
		push_error("M7 field: missing approved frames %s" % APPROVED_PATH)
		failures += 1
		return
	var candidate := SpriteFrames.new()
	candidate.remove_animation(&"default")
	for name in approved.get_animation_names():
		candidate.add_animation(name)
		candidate.set_animation_speed(name, approved.get_animation_speed(name))
		candidate.set_animation_loop(name, approved.get_animation_loop(name))
		for index in approved.get_frame_count(name):
			candidate.add_frame(name, approved.get_frame_texture(name, index), approved.get_frame_duration(name, index))
	for key in approved.get_meta_list():
		candidate.set_meta(key, approved.get_meta(key))
	for cycle: Dictionary in CYCLES:
		var strip := load(ASSET_DIR.path_join(cycle["asset"] + ".png")) as Texture2D
		var plan := _field_plan(strip, cycle)
		if not bool(plan["ok"]):
			push_error("M7 field: %s is not a 4x4 96px atlas" % cycle["asset"])
			failures += 1
			continue
		for animation: Dictionary in plan["animations"]:
			var name := StringName(animation["name"])
			if candidate.has_animation(name):
				candidate.clear(name)
			else:
				candidate.add_animation(name)
			candidate.set_animation_speed(name, float(animation["fps"]))
			candidate.set_animation_loop(name, true)
			for rect: Rect2 in animation["rects"]:
				candidate.add_frame(name, _atlas_texture(strip, rect), 1.0)
	candidate.set_meta("field_revision", "m7_vektor_field_rev1")
	candidate.set_meta("walk_atlas", ASSET_DIR.path_join("chr_vektor_walk.png"))
	candidate.set_meta("run_atlas", ASSET_DIR.path_join("chr_vektor_run.png"))
	DirAccess.make_dir_recursive_absolute(OUTPUT_PATH.get_base_dir())
	var err := ResourceSaver.save(candidate, OUTPUT_PATH)
	if err != OK:
		push_error("M7 field: save failed for %s: %s" % [OUTPUT_PATH, error_string(err)])
		failures += 1
		return
	print("BUILT %s (%d animations, walk 7 fps, run 11 fps)" % [OUTPUT_PATH, candidate.get_animation_names().size()])


func _field_plan(strip: Texture2D, cycle: Dictionary) -> Dictionary:
	if ClassDB.class_exists("VvBuildM7FieldFrames"):
		var width := strip.get_width() if strip != null else 0
		var height := strip.get_height() if strip != null else 0
		return ClassDB.class_call_static("VvBuildM7FieldFrames", "field_plan",
			width, height, CELL, REGION_HEIGHT, RustBridge.plain(DIRECTIONS), [cycle])
	return _gd_field_plan(strip, cycle)


func _atlas_texture(strip: Texture2D, rect: Rect2) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = strip
	texture.region = rect
	texture.filter_clip = true
	return texture


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_field_plan(strip: Texture2D, cycle: Dictionary) -> Dictionary:
	var ok := strip != null and strip.get_width() == CELL * 4 and strip.get_height() == CELL * 4
	var animations: Array = []
	for row in DIRECTIONS.size():
		var rects: Array = []
		for column in 4:
			rects.append(Rect2(column * CELL, row * CELL, CELL, REGION_HEIGHT))
		animations.append({
			"name": "%s_%s" % [cycle["state"], DIRECTIONS[row]],
			"fps": float(cycle["fps"]),
			"rects": rects,
		})
	return {"ok": ok, "animations": animations}

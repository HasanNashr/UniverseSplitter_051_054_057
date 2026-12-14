extends SceneTree
## M7.5 equipment overlay builder (development tool).
##
## Reads the staged equipment atlases and metadata, and writes one editable
## BattleEquipmentVisual per character/equipment pair at the delivery's target
## paths. Each visual embeds a SpriteFrames whose AtlasTexture regions follow
## the base battle animations 1:1 (same state names, frame counts, fps, loops),
## so ActorSlot can index them by the base frame - no independent clock.
##
##   godot --headless --path . -s tools/build_m7_equipment_visuals.gd
##   godot --headless --path . -s tools/build_m7_equipment_visuals.gd -- --force
##
## Existing files are skipped unless --force is given.
##
## Port ke Rust (gdext): plan metadata (id, path output, region atlas per
## state) dihitung VvBuildM7EquipmentVisuals bila ekstensi dimuat; jika tidak,
## jatuh ke implementasi GDScript asli (_gd_).

const ASSET_DIR := "res://assets/world/actors/vol4a_candidates/rev4_equipment"
const CANDIDATE_DIR := "res://resources/characters/candidates"
const CELL := 128

var force := false
var failures := 0


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--force":
			force = true
	_build_all()
	quit(0 if failures == 0 else 1)


func _build_all() -> void:
	var files := DirAccess.get_files_at(ASSET_DIR)
	var built := 0
	for file in files:
		if not file.ends_with(".json"):
			continue
		var data := _read_json(ASSET_DIR.path_join(file))
		if data.is_empty():
			failures += 1
			continue
		if _build_visual(data):
			built += 1
	print("M7 EQUIPMENT VISUALS: %d built, %d failures" % [built, failures])


func _build_visual(data: Dictionary) -> bool:
	var plan := _visual_plan(data)
	var asset_id: String = plan["asset_id"]
	var character: String = plan["character"]
	var output_path: String = plan["output_path"]
	if not bool(plan["valid"]):
		push_error("M7 equipment: incomplete metadata for %s" % asset_id)
		return false
	if not force and ResourceLoader.exists(output_path):
		print("SKIP %s (sudah ada, pakai --force untuk menimpa)" % output_path)
		return false
	var atlas := load(ASSET_DIR.path_join(asset_id + ".png")) as Texture2D
	if atlas == null:
		push_error("M7 equipment: missing atlas %s" % asset_id)
		return false
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	for state: Dictionary in plan["states"]:
		var animation := StringName(str(state["name"]))
		if animation.is_empty():
			continue
		frames.add_animation(animation)
		frames.set_animation_speed(animation, float(state["fps"]))
		frames.set_animation_loop(animation, bool(state["loop"]))
		var regions: Array = state["regions"]
		for index in int(state["frames"]):
			if index >= regions.size():
				push_error("M7 equipment: %s %s is missing region %d" % [asset_id, animation, index])
				return false
			frames.add_frame(animation, _atlas_texture(atlas, regions[index]), 1.0)
	frames.set_meta("anchor_margin", 8)
	frames.set_meta("source_revision", data.get("source_revision", ""))
	frames.set_meta("candidate_asset_id", asset_id)
	var visual := BattleEquipmentVisual.new()
	visual.equipment_id = StringName("equipment:%d" % int(data.get("equipment_id", 0)))
	visual.frames = frames
	visual.behind_body = bool(data.get("behind_body", false))
	visual.target_frames = load(CANDIDATE_DIR.path_join("party_%s_battle_frames_candidate.tres" % character)) as SpriteFrames
	visual.set_meta("source_revision", data.get("source_revision", ""))
	visual.set_meta("candidate_asset_id", asset_id)
	visual.set_meta("attachment", data.get("attachment", ""))
	DirAccess.make_dir_recursive_absolute(output_path.get_base_dir())
	var err := ResourceSaver.save(visual, output_path)
	if err != OK:
		push_error("M7 equipment: save failed for %s: %s" % [output_path, error_string(err)])
		return false
	print("BUILT %s (%s %s, %d states)" % [output_path, character, visual.equipment_id, frames.get_animation_names().size()])
	return true


func _visual_plan(data: Dictionary) -> Dictionary:
	if ClassDB.class_exists("VvBuildM7EquipmentVisuals"):
		return ClassDB.class_call_static("VvBuildM7EquipmentVisuals", "visual_plan", data)
	return _gd_visual_plan(data)


func _atlas_texture(atlas: Texture2D, region: Rect2) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = atlas
	texture.region = region
	texture.filter_clip = true
	return texture


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_visual_plan(data: Dictionary) -> Dictionary:
	var asset_id: String = data.get("asset_id", "")
	var character: String = data.get("character", "")
	var output_path := "res://" + str(data.get("target_resource", ""))
	var states: Array = []
	for state: Dictionary in data.get("states", []):
		var regions: Array = []
		for region: Array in state.get("regions", []):
			regions.append(Rect2(region[0], region[1], region[2], region[3]))
		var frames := int(state.get("frames", 0))
		states.append({
			"name": str(state.get("name", "")),
			"fps": float(state.get("fps", 4.0)),
			"loop": bool(state.get("loop", false)),
			"frames": frames,
			"regions": regions,
			"ok": frames <= regions.size(),
		})
	return {
		"asset_id": asset_id,
		"character": character,
		"output_path": output_path,
		"valid": not asset_id.is_empty() and not character.is_empty() and output_path.ends_with(".tres"),
		"states": states,
	}

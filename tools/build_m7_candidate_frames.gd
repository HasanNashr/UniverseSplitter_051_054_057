extends SceneTree
## M7.3 candidate animation frames builder (development tool).
##
## Copies each approved battle SpriteFrames into an isolated candidate resource
## and layers the delivered candidate strips on top. The Rev4 "complete armed"
## delivery (M7.3.4) provides all seven battle states per hero (battle_idle,
## attack, cast, guard, hit, victory, defeat), 28 strips / 88 frame slots.
## Approved resources are never modified: the candidate resources live under
## resources/characters/candidates/ and are fully reversible by deleting that
## folder plus the staged PNGs. Previous candidate revisions are archived under
## resources/characters/candidates/archive/<revision>/ before a rebuild.
##
##   godot --headless --path . -s tools/build_m7_candidate_frames.gd
##   godot --headless --path . -s tools/build_m7_candidate_frames.gd -- --force
##
## Existing candidate files are skipped unless --force is given.
##
## Outputs (per character):
##   resources/characters/candidates/party_<name>_battle_frames_candidate.tres
##
## Port ke Rust (gdext): plan frame strip, region atlas dan label senjata
## dihitung VvBuildM7CandidateFrames bila ekstensi dimuat; jika tidak, jatuh ke
## implementasi GDScript asli (_gd_).

const CANDIDATE_ASSET_DIR := "res://assets/world/actors/vol4a_candidates/rev4_complete_armed"
const OUTPUT_DIR := "res://resources/characters/candidates"
const CELL := 128
const STATES := ["battle_idle", "attack", "cast", "guard", "hit", "victory", "defeat"]
## Every delivered frame has its lowest opaque pixel at y=119 (the approved
## contract), so the existing 8 px margin is correct and no vertical
## correction is applied.
const ANCHOR_MARGIN := 8

const ENTRIES := [
	{"character": "vektor", "base": "res://resources/characters/party_vektor_battle_frames.tres"},
	{"character": "lina", "base": "res://resources/characters/party_lina_battle_frames.tres"},
	{"character": "bram", "base": "res://resources/characters/party_bram_battle_frames.tres"},
	{"character": "sari", "base": "res://resources/characters/party_sari_battle_frames.tres"},
]

var force := false
var failures := 0


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--force":
			force = true
	_build_all()
	quit(0 if failures == 0 else 1)


func _build_all() -> void:
	DirAccess.make_dir_recursive_absolute(OUTPUT_DIR)
	for entry: Dictionary in ENTRIES:
		_build_candidate(entry)
	print("M7 CANDIDATE FRAMES: %d entries, %d failures" % [ENTRIES.size(), failures])


func _build_candidate(entry: Dictionary) -> void:
	var character: String = entry["character"]
	var base_path: String = entry["base"]
	var output_path := OUTPUT_DIR.path_join("party_%s_battle_frames_candidate.tres" % character)
	if not force and ResourceLoader.exists(output_path):
		print("SKIP %s (sudah ada, pakai --force untuk menimpa)" % output_path)
		return
	var base := load(base_path) as SpriteFrames
	if base == null:
		push_error("M7 candidate: missing base frames for %s" % character)
		failures += 1
		return
	var candidate := SpriteFrames.new()
	candidate.remove_animation(&"default")
	for name in base.get_animation_names():
		candidate.add_animation(name)
		candidate.set_animation_speed(name, base.get_animation_speed(name))
		candidate.set_animation_loop(name, base.get_animation_loop(name))
		for index in base.get_frame_count(name):
			candidate.add_frame(name, base.get_frame_texture(name, index), base.get_frame_duration(name, index))
	# Replace every one of the seven battle states with its armed candidate.
	var armed := 0
	for state in STATES:
		var strip_path := CANDIDATE_ASSET_DIR.path_join("chr_%s_%s.png" % [character, state])
		var meta_path := CANDIDATE_ASSET_DIR.path_join("chr_%s_%s.json" % [character, state])
		var strip := load(strip_path) as Texture2D
		var meta := _read_metadata(meta_path)
		if strip == null or meta.is_empty():
			push_error("M7 candidate: missing strip or metadata for %s (%s)" % [character, state])
			failures += 1
			continue
		var plan := _strip_plan(meta, strip.get_width(), strip.get_height())
		if not bool(plan["ok"]):
			push_error("M7 candidate: %s is %s for %d frames" % [strip_path, str(strip.get_size()), int(plan["count"])])
			failures += 1
			continue
		_replace_animation(candidate, StringName(state), strip, int(plan["count"]),
			float(plan["fps"]), bool(plan["loop"]))
		armed += 1
	candidate.set_meta("anchor_margin", ANCHOR_MARGIN)
	candidate.set_meta("character", base.get_meta("character", ""))
	candidate.set_meta("source", "vol4b_4e_complete_armed_candidate")
	candidate.set_meta("candidate_of", base_path)
	candidate.set_meta("candidate_revision", "rev4_complete_armed")
	candidate.set_meta("candidate_state_source", CANDIDATE_ASSET_DIR)
	candidate.set_meta("candidate_armed_states", armed)
	candidate.set_meta("candidate_status", "pending_visual_and_runtime_approval")
	candidate.set_meta("candidate_anchor", Vector2i(64, 120))
	candidate.set_meta("candidate_opaque_baseline", 119)
	candidate.set_meta("candidate_weapon", _weapon_for(character))
	var err := ResourceSaver.save(candidate, output_path)
	if err != OK:
		push_error("M7 candidate: save failed for %s: %s" % [output_path, error_string(err)])
		failures += 1
		return
	print("BUILT %s (%d/7 armed states, %d animations)" % [
		output_path, armed, candidate.get_animation_names().size()])


func _strip_plan(meta: Dictionary, width: int, height: int) -> Dictionary:
	if ClassDB.class_exists("VvBuildM7CandidateFrames"):
		return ClassDB.class_call_static("VvBuildM7CandidateFrames", "strip_plan", meta, width, height, CELL)
	return _gd_strip_plan(meta, width, height)


func _weapon_for(character: String) -> String:
	if ClassDB.class_exists("VvBuildM7CandidateFrames"):
		return ClassDB.class_call_static("VvBuildM7CandidateFrames", "weapon_for", character)
	return _gd_weapon_for(character)


func _cell_region(index: int) -> Rect2:
	if ClassDB.class_exists("VvBuildM7CandidateFrames"):
		return ClassDB.class_call_static("VvBuildM7CandidateFrames", "cell_region", index, CELL)
	return _gd_cell_region(index)


func _read_metadata(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("M7 candidate: missing metadata %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	push_error("M7 candidate: invalid metadata %s" % path)
	return {}


func _replace_animation(frames: SpriteFrames, animation: StringName, strip: Texture2D, count: int, fps: float, loop: bool) -> void:
	if not frames.has_animation(animation):
		frames.add_animation(animation)
	frames.clear(animation)
	frames.set_animation_speed(animation, fps)
	frames.set_animation_loop(animation, loop)
	for index in count:
		frames.add_frame(animation, _cell_texture(strip, index), 1.0)


func _cell_texture(strip: Texture2D, index: int) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = strip
	texture.region = _cell_region(index)
	texture.filter_clip = true
	return texture


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_strip_plan(meta: Dictionary, width: int, height: int) -> Dictionary:
	var count := int(meta.get("frame_count", 0))
	return {
		"ok": count > 0 and width == CELL * count and height == CELL,
		"count": count,
		"fps": float(meta.get("fps", 4.0)),
		"loop": bool(meta.get("loop", false)),
	}


func _gd_weapon_for(character: String) -> String:
	match character:
		"vektor":
			return "sword"
		"lina":
			return "bow"
		"bram":
			return "shield+gauntlet"
		"sari":
			return "crystal_staff"
	return ""


func _gd_cell_region(index: int) -> Rect2:
	return Rect2(index * CELL, 0, CELL, CELL)

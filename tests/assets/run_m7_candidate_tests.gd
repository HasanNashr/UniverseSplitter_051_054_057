extends Node
## Focused M7 candidate checks (structural + reversible preview wiring).
##
##   godot --headless --path . res://tests/assets/M7CandidateTestRunner.tscn
##   godot --path . res://tests/assets/M7CandidateTestRunner.tscn
##   godot --path . res://tests/assets/M7CandidateTestRunner.tscn -- --legacy-art
##
## Headless runs keep the approved art (switch OFF). A normal editor run uses
## the armed candidates (switch ON) unless --legacy-art is passed. It never
## writes save files and never touches production resources.

## Delivered state contract: frame count, fps and loop per animation.
const STATES := [
	{"animation": &"battle_idle", "frames": 2, "fps": 4.0, "loop": true},
	{"animation": &"attack", "frames": 4, "fps": 10.0, "loop": false},
	{"animation": &"cast", "frames": 4, "fps": 8.0, "loop": false},
	{"animation": &"guard", "frames": 2, "fps": 6.0, "loop": true},
	{"animation": &"hit", "frames": 2, "fps": 8.0, "loop": false},
	{"animation": &"victory", "frames": 4, "fps": 8.0, "loop": false},
	{"animation": &"defeat", "frames": 4, "fps": 6.0, "loop": false},
]
const CHARACTERS := ["vektor", "lina", "bram", "sari"]
## Strips preserved byte-for-byte from the visually accepted anchor-fixed
## archive; their SHA-256 is also recorded in the delivery validation.json.
const PRESERVED := {
	"chr_vektor_battle_idle": "3ae3825b7bdc64c51459d1d6f25e698e0524ff83f63750c6de9f2cfb7bf01508",
	"chr_lina_battle_idle": "e7108c95b82647eb0945b72847af0c9162c6182f5e01a7fef9d82a8e555cc480",
	"chr_bram_battle_idle": "cddfefbdff5b766c6f6477651b1b3a442dce7d54c4f7c3e129f95dec69e6cf59",
	"chr_bram_defeat": "4c8e47bbde9f75bfe2497e8723fbf071150bb42e352aa52a3b9f61f329e7918b",
}
const CELL := 128
const ASSET_DIR := "res://assets/world/actors/vol4a_candidates/rev4_complete_armed"
const APPROVED_IDLE := "res://assets/world/actors/vol4a/chr_vektor_battle_idle.png"
const FRAMES_DIR := "res://resources/characters/candidates"
const BASE_DIR := "res://resources/characters"
const PREVIEW_SCENE := "res://tests/benchmark/M7AnimationPreview.tscn"

var failures := 0


func _ready() -> void:
	var legacy := OS.get_environment("VV_LEGACY_ART") == "1"
	for arg in OS.get_cmdline_user_args():
		if arg == "--legacy-art":
			legacy = true
	var expect_preview := DisplayServer.get_name() != "headless" and not legacy
	_check_assets()
	_check_resources()
	_check_equipment()
	_check_field_frames(expect_preview)
	_check_preview_switch(expect_preview)
	_check_preview_scene()
	print("M7 CANDIDATE TESTS: %d failures (preview expected %s)" % [failures, "ON" if expect_preview else "OFF"])
	get_tree().quit(0 if failures == 0 else 1)


func _check_assets() -> void:
	var strips := 0
	var slots := 0
	for character in CHARACTERS:
		for state: Dictionary in STATES:
			var id := "chr_%s_%s" % [character, state["animation"]]
			var path := ASSET_DIR.path_join(id + ".png")
			slots += _check_strip(path, int(state["frames"]))
			strips += 1
			if PRESERVED.has(id):
				_check(FileAccess.get_sha256(path) == PRESERVED[id],
					id + " is byte-identical to the accepted strip")
	_check(strips == 28, "28 candidate strips reviewed")
	_check(slots == 88, "88 frame slots reviewed")
	var approved := Image.load_from_file(ProjectSettings.globalize_path(APPROVED_IDLE))
	_check(approved != null and _bottom_pixel(approved) == CELL - 9,
		"approved idle baseline is y=119")


func _check_strip(path: String, cells: int) -> int:
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	_check(image != null and image.get_size() == Vector2i(CELL * cells, CELL),
		"%s is %dx128" % [path, CELL * cells])
	if image == null:
		return 0
	var alpha := _strip_alpha(image, CELL)
	_check(bool(alpha["binary"]), path + " has binary alpha")
	_check(not bool(alpha["boundary"]), path + " keeps content inside its cells")
	_check(_bottom_pixel(image) == CELL - 9, path + " opaque baseline is y=119")
	return cells


func _strip_alpha(image: Image, cell: int) -> Dictionary:
	if ClassDB.class_exists("VvM7CandidateRunTests"):
		return ClassDB.class_call_static("VvM7CandidateRunTests", "strip_alpha", image, cell)
	return _gd_strip_alpha(image, cell)


func _gd_strip_alpha(image: Image, cell: int) -> Dictionary:
	var binary := true
	var boundary := false
	for y in image.get_height():
		for x in image.get_width():
			var alpha := image.get_pixel(x, y).a8
			if alpha == 0:
				continue
			if alpha != 255:
				binary = false
			if x % cell == 0 or x % cell == cell - 1 or y == 0 or y == cell - 1:
				boundary = true
	return {"binary": binary, "boundary": boundary}


func _bottom_pixel(image: Image) -> int:
	if ClassDB.class_exists("VvM7CandidateRunTests"):
		return ClassDB.class_call_static("VvM7CandidateRunTests", "bottom_pixel", image)
	return _gd_bottom_pixel(image)


func _gd_bottom_pixel(image: Image) -> int:
	var bottom := 0
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a8 > 0:
				bottom = maxi(bottom, y)
	return bottom


func _check_resources() -> void:
	for character in CHARACTERS:
		var base_path := BASE_DIR.path_join("party_%s_battle_frames.tres" % character)
		var candidate_path := FRAMES_DIR.path_join("party_%s_battle_frames_candidate.tres" % character)
		var base := load(base_path) as SpriteFrames
		var candidate := load(candidate_path) as SpriteFrames
		_check(base != null and candidate != null, candidate_path + " loads")
		if base == null or candidate == null:
			continue
		for name in base.get_animation_names():
			_check(candidate.has_animation(name), "%s keeps '%s'" % [candidate_path, name])
			if candidate.has_animation(name):
				_check(candidate.get_frame_count(name) == base.get_frame_count(name),
					"%s '%s' keeps %d frames" % [candidate_path, name, base.get_frame_count(name)])
		for state: Dictionary in STATES:
			var animation: StringName = state["animation"]
			var count: int = state["frames"]
			_check(candidate.has_animation(animation), "%s contains '%s'" % [candidate_path, animation])
			if not candidate.has_animation(animation):
				continue
			_check(candidate.get_frame_count(animation) == count,
				"%s '%s' has %d frames" % [candidate_path, animation, count])
			_check(is_equal_approx(candidate.get_animation_speed(animation), state["fps"]),
				"%s '%s' runs at %.0f fps" % [candidate_path, animation, state["fps"]])
			_check(candidate.get_animation_loop(animation) == state["loop"],
				"%s '%s' loop=%s" % [candidate_path, animation, state["loop"]])
			for index in count:
				var texture := candidate.get_frame_texture(animation, index) as AtlasTexture
				_check(texture != null and texture.region == Rect2(index * CELL, 0, CELL, CELL),
					"%s '%s' frame %d is a 128x128 cell" % [candidate_path, animation, index])
				_check(texture != null and texture.atlas != null and texture.atlas.resource_path.contains("rev4_complete_armed"),
					"%s '%s' frame %d is armed" % [candidate_path, animation, index])
		_check(candidate.get_meta("candidate_revision", "") == "rev4_complete_armed",
			candidate_path + " records the Rev4 revision")
		_check(int(candidate.get_meta("candidate_armed_states", 0)) == 7,
			candidate_path + " covers all seven armed states")
		_check(int(candidate.get_meta("candidate_opaque_baseline", -1)) == 119,
			candidate_path + " records the y=119 baseline")
		_check(int(candidate.get_meta("anchor_margin", 0)) == 8, candidate_path + " keeps anchor_margin 8")
		_check(candidate.get_meta("candidate_of", "") == base_path, candidate_path + " records its approved source")
		_check(candidate.get_meta("candidate_status", "") == "pending_visual_and_runtime_approval",
			candidate_path + " stays pending approval")
		_check(not _references_candidate(base), base_path + " references no candidate texture")


func _references_candidate(frames: SpriteFrames) -> bool:
	if ClassDB.class_exists("VvM7CandidateRunTests"):
		return ClassDB.class_call_static("VvM7CandidateRunTests", "references_candidate", frames)
	return _gd_references_candidate(frames)


func _gd_references_candidate(frames: SpriteFrames) -> bool:
	for name in frames.get_animation_names():
		for index in frames.get_frame_count(name):
			var texture := frames.get_frame_texture(name, index)
			if texture != null and texture.resource_path.contains("vol4a_candidates"):
				return true
	return false


func _check_preview_switch(expect_preview: bool) -> void:
	var arena := BattleArena.new()
	add_child(arena)
	_check(arena._m7_candidate_preview_enabled() == expect_preview,
		"preview switch is %s" % ("ON in editor/qa_bridge" if expect_preview else "OFF (legacy override or headless)"))
	var resolved_path := str(arena._party_frames[0].resource_path)
	if expect_preview:
		_check(resolved_path.contains("candidates"), "party frames resolve to the candidates set")
		_check(arena._party_frames.size() == 4, "all four candidate resources resolve")
		for state: Dictionary in STATES:
			_check(arena._party_frames[0].has_animation(state["animation"]),
				"preview party frames contain '%s'" % state["animation"])
	else:
		_check(not resolved_path.contains("candidates") and resolved_path == "res://resources/characters/party_vektor_battle_frames.tres",
			"party frames resolve to the approved set")
	arena.queue_free()


func _check_preview_scene() -> void:
	var packed := load(PREVIEW_SCENE) as PackedScene
	_check(packed != null, "preview scene loads")
	if packed == null:
		return
	var preview := packed.instantiate()
	add_child(preview)
	var rows := 0
	for child in preview.get_node("Margin/Root/Rows").get_children():
		if child.has_method("play_cycle"):
			rows += 1
			_check(child.get_node("Panel/Margin/Content/IdleStage/IdleSlot/IdleActor") is BattleActorSlot,
				"%s idle slot is a BattleActorSlot" % child.name)
			_check(child.get_node("Panel/Margin/Content/CandidateStage/CandidateSlot/CandidateActor") is BattleActorSlot,
				"%s candidate slot is a BattleActorSlot" % child.name)
	_check(rows == 4, "preview shows four candidate rows")
	preview.queue_free()


## Focused field walk/run checks (M7.6/M7.7): approved idle preserved, four
## directions of walk 7 fps and dedicated run 11 fps, and the shared gate.
func _check_field_frames(expect_preview: bool) -> void:
	var approved := load("res://resources/characters/pack_vektor_frames.tres") as SpriteFrames
	var candidate := load("res://resources/characters/candidates/pack_vektor_frames_candidate.tres") as SpriteFrames
	_check(approved != null and candidate != null, "field candidate loads")
	if approved == null or candidate == null:
		return
	_check(bool(candidate.get_meta("pack_actor", false)), "field candidate stays a pack actor")
	var rows := ["down", "left", "right", "up"]
	for row in rows.size():
		var dir_name: String = rows[row]
		var idle := StringName("idle_" + dir_name)
		_check(candidate.has_animation(idle), "field candidate keeps '%s'" % idle)
		for index in approved.get_frame_count(idle):
			var a := approved.get_frame_texture(idle, index) as AtlasTexture
			var b := candidate.get_frame_texture(idle, index) as AtlasTexture
			_check(a != null and b != null and a.region == b.region and a.atlas != null and b.atlas != null \
				and a.atlas.resource_path == b.atlas.resource_path,
				"%s idle frame %d is unchanged" % [dir_name, index])
		for state in ["walk", "run"]:
			var animation := StringName("%s_%s" % [state, dir_name])
			_check(candidate.has_animation(animation), "field candidate has '%s'" % animation)
			if not candidate.has_animation(animation):
				continue
			_check(candidate.get_frame_count(animation) == 4, "'%s' has 4 frames" % animation)
			_check(is_equal_approx(candidate.get_animation_speed(animation), 7.0 if state == "walk" else 11.0),
				"'%s' runs at %d fps" % [animation, 7 if state == "walk" else 11])
			_check(candidate.get_animation_loop(animation), "'%s' loops" % animation)
			for index in 4:
				var texture := candidate.get_frame_texture(animation, index) as AtlasTexture
				_check(texture != null and texture.region == Rect2(index * 96, row * 96, 96, 88),
					"'%s' frame %d is a 96x88 cell" % [animation, index])
	_check(not approved.has_animation(&"run_down"), "approved field frames stay untouched")
	_check(DevelopmentPreview.candidates_enabled() == expect_preview,
		"development preview gate matches the run mode")


func _check_equipment() -> void:
	var equipment_dir := "res://assets/world/actors/vol4a_candidates/rev4_equipment"
	var rev4_dir := ASSET_DIR
	var total_frames := 0
	for character in CHARACTERS:
		var candidate := load(FRAMES_DIR.path_join("party_%s_battle_frames_candidate.tres" % character)) as SpriteFrames
		for item in [{"id": 1, "suffix": "daya"}, {"id": 2, "suffix": "jubah"}]:
			var item_id: int = item["id"]
			var suffix: String = item["suffix"]
			var visual_path := "res://resources/characters/equipment_%s_%s.tres" % [character, suffix]
			var visual := load(visual_path) as BattleEquipmentVisual
			_check(visual != null, visual_path + " loads")
			if visual == null or candidate == null:
				continue
			_check(visual.equipment_id == StringName("equipment:%d" % item_id), visual_path + " maps to equipment:%d" % item_id)
			_check(not visual.behind_body, visual_path + " draws on the front layer")
			_check(visual.target_frames == candidate, visual_path + " targets the Rev4 candidate body")
			_check(visual.frame_offsets.is_empty(), visual_path + " uses zero per-frame offsets")
			var frames := visual.frames
			_check(frames != null, visual_path + " has embedded SpriteFrames")
			if frames == null:
				continue
			for state: Dictionary in STATES:
				var animation: StringName = state["animation"]
				_check(frames.has_animation(animation), "%s has '%s'" % [visual_path, animation])
				if not frames.has_animation(animation):
					continue
				_check(frames.get_frame_count(animation) == int(state["frames"]),
					"%s '%s' matches %d base frames" % [visual_path, animation, state["frames"]])
				_check(is_equal_approx(frames.get_animation_speed(animation), state["fps"]),
					"%s '%s' uses the base fps" % [visual_path, animation])
				total_frames += frames.get_frame_count(animation)
			# Source hash chain: overlay metadata -> actual Rev4 strip.
			var meta := _read_json(equipment_dir.path_join("eq_%s_%s.json" % [character, suffix]))
			var seen: Dictionary = {}
			for frame: Dictionary in meta.get("frames", []):
				var key := str(frame.get("state", ""))
				if seen.has(key):
					continue
				seen[key] = true
				var expected := str(frame.get("source_sha256", ""))
				var actual := FileAccess.get_sha256(rev4_dir.path_join("chr_%s_%s.png" % [character, key]))
				_check(expected != "" and expected == actual,
					"%s %s overlay matches the staged Rev4 source hash" % [character, key])
	_check(total_frames == 176, "176 equipment overlay frames integrated")
	_check_equipment_sync()


## The overlay must follow the base frame index exactly, hide on unequip and
## hide when the base is the legacy unarmed artwork.
func _check_equipment_sync() -> void:
	var slot := (load("res://scenes/battle/ActorSlot.tscn") as PackedScene).instantiate() as BattleActorSlot
	add_child(slot)
	var visual := load("res://resources/characters/equipment_vektor_daya.tres") as BattleEquipmentVisual
	var candidate := load(FRAMES_DIR.path_join("party_vektor_battle_frames_candidate.tres")) as SpriteFrames
	var approved := load(BASE_DIR.path_join("party_vektor_battle_frames.tres")) as SpriteFrames
	if visual == null or candidate == null or approved == null:
		_check(false, "equipment sync fixture loads")
		slot.queue_free()
		return
	slot.equipment_visuals.append(visual)
	slot.set_frames(candidate, &"attack")
	slot.fit_frames(157.68)
	slot.set_equipment_visual_id(&"equipment:1")
	var overlay := slot.get_node("Motion/EquipmentFront") as Sprite2D
	for index in 4:
		slot.frames().set_frame_and_progress(index, 0.0)
		slot.call("_refresh_attachments")
		var expected := visual.frames.get_frame_texture(&"attack", index) as AtlasTexture
		var actual := overlay.texture as AtlasTexture
		_check(overlay.visible and expected != null and actual != null and actual.region == expected.region,
			"badge overlay follows attack frame %d" % index)
	slot.set_equipment_visual_id(&"equipment:0")
	_check(not overlay.visible, "badge overlay hides on unequip")
	slot.set_equipment_visual_id(&"equipment:1")
	slot.frames().set_frame_and_progress(1, 0.0)
	slot.set_frames(approved, &"battle_idle")
	slot.call("_refresh_attachments")
	_check(not overlay.visible, "badge overlay hides on legacy unarmed art")
	slot.queue_free()


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


func _check(passed: bool, description: String) -> void:
	if not passed:
		failures += 1
	print("%s %s" % ["PASS" if passed else "FAIL", description])

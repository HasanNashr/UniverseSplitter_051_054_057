extends SceneTree
## Build one editable SpriteFrames per party member from Asset Pack Vol. 4A.
##
##   godot --headless --path . -s tools/build_vol4a_party_frames.gd
##   godot --headless --path . -s tools/build_vol4a_party_frames.gd -- --force
##
## Output: resources/characters/party_<name>_battle_frames.tres
##
## Only the animations accepted by the visual QA are built (ACCEPTED below);
## rejected candidates stay in assets/source untouched. Frame size, FPS, loop
## policy and anchor come from the pack metadata, never from filenames.
## Existing output is skipped unless --force is passed.
##
## Port ke Rust (gdext): daftar animasi yang diterima, id aset dan region
## frame dihitung VvBuildVol4aPartyFrames bila ekstensi dimuat; jika tidak,
## metode jatuh ke implementasi GDScript asli (_gd_). Load/save resource
## tetap di sini.

const PACK := "res://assets/source/vector_valley_pack_vol4a_party_battle"
const RUNTIME := "res://assets/world/actors/vol4a"
const OUT_DIR := "res://resources/characters"

## Verified party identities (data/legacy/v1/party.json, ally index order).
const CHARACTERS := {
	"vektor": "ally:00-vektor",
	"lina": "ally:01-lina",
	"bram": "ally:02-bram",
	"sari": "ally:03-sari",
}

## Accepted animations per character after reviewing every strip at battle
## scale. Rejected: vektor attack (sword inconsistent/clipped), lina attack
## (blade instead of the canonical bow), bram defeat (frame clipped at the
## canvas edge), sari cast (indistinguishable from attack).
const ACCEPTED := {
	"vektor": ["battle_idle", "cast", "guard", "hit", "victory", "defeat"],
	"lina": ["battle_idle", "cast", "guard", "hit", "victory", "defeat"],
	"bram": ["battle_idle", "attack", "cast", "guard", "hit", "victory"],
	"sari": ["battle_idle", "attack", "guard", "hit", "victory", "defeat"],
}

var force := false


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--force":
			force = true
	for character in CHARACTERS:
		_build(character)
	quit(0)


func _build(character: String) -> void:
	var path := "%s/party_%s_battle_frames.tres" % [OUT_DIR, character]
	if not force and ResourceLoader.exists(path):
		print("SKIP %s (sudah ada, pakai --force)" % path)
		return
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for animation in _accepted_animations(ACCEPTED, character):
		var id := _animation_id(character, animation)
		var meta := _load_json("%s/metadata/%s.json" % [PACK, id])
		if meta.is_empty():
			continue
		var texture := load("%s/%s.png" % [RUNTIME, id]) as Texture2D
		if texture == null:
			push_error("Tekstur tidak ditemukan: " + id)
			continue
		var cell := Vector2i(int(meta["frame_w"]), int(meta["frame_h"]))
		var columns := int(meta["columns"])
		frames.add_animation(animation)
		frames.set_animation_speed(animation, float(meta.get("fps", 6)))
		frames.set_animation_loop(animation, bool(meta.get("loop", true)))
		for col in _column_indices(columns):
			var frame := AtlasTexture.new()
			frame.atlas = texture
			frame.region = _frame_region(col, cell)
			frame.filter_clip = true
			frames.add_frame(animation, frame)
	# Nominal ground anchor (64,120) of the 128 px cell: 8 px below the feet.
	frames.set_meta("anchor_margin", 8)
	frames.set_meta("character", CHARACTERS[character])
	frames.set_meta("source", "vol4a_party_battle")
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var err := ResourceSaver.save(frames, path)
	if err != OK:
		push_error("Gagal menyimpan %s (err %d)" % [path, err])
		return
	print("SAVED %s (%d animasi)" % [path, frames.get_animation_names().size()])


## --- Helper murni: Rust bila tersedia, fallback GDScript ---


func _accepted_animations(accepted: Dictionary, character: String) -> Array:
	if ClassDB.class_exists("VvBuildVol4aPartyFrames"):
		return ClassDB.class_call_static("VvBuildVol4aPartyFrames", "accepted_animations", accepted, character)
	return _gd_accepted_animations(accepted, character)


func _animation_id(character: String, animation: String) -> String:
	if ClassDB.class_exists("VvBuildVol4aPartyFrames"):
		return ClassDB.class_call_static("VvBuildVol4aPartyFrames", "animation_id", character, animation)
	return _gd_animation_id(character, animation)


func _column_indices(columns: int) -> Array:
	if ClassDB.class_exists("VvBuildVol4aPartyFrames"):
		return ClassDB.class_call_static("VvBuildVol4aPartyFrames", "column_indices", columns)
	return _gd_column_indices(columns)


func _frame_region(col: int, cell: Vector2i) -> Rect2:
	if ClassDB.class_exists("VvBuildVol4aPartyFrames"):
		return ClassDB.class_call_static("VvBuildVol4aPartyFrames", "frame_region", col, cell)
	return _gd_frame_region(col, cell)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_accepted_animations(accepted: Dictionary, character: String) -> Array:
	return accepted.get(character, [])


func _gd_animation_id(character: String, animation: String) -> String:
	return "chr_%s_%s" % [character, animation]


func _gd_column_indices(columns: int) -> Array:
	var out: Array = []
	for col in columns:
		out.append(col)
	return out


func _gd_frame_region(col: int, cell: Vector2i) -> Rect2:
	return Rect2(col * cell.x, 0, cell.x, cell.y)


func _load_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("JSON tidak bisa dibaca: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}

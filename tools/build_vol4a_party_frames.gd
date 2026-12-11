extends SceneTree
## Build one editable SpriteFrames per party member from Asset Pack Vol. 4A.
##
##   godot --headless --path . -s tools/build_vol4a_party_frames.gd
##   godot --headless --path . -s tools/build_vol4a_party_frames.gd -- --force
##
## Output: resources/characters/party_<name>_battle_frames.tres
##
## Only the animations accepted by the visual QA are built (ACCENTED below);
## rejected candidates stay in assets/source untouched. Frame size, FPS, loop
## policy and anchor come from the pack metadata, never from filenames.
## Existing output is skipped unless --force is passed.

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
	for animation in ACCEPTED[character]:
		var id := "chr_%s_%s" % [character, animation]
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
		for col in columns:
			var frame := AtlasTexture.new()
			frame.atlas = texture
			frame.region = Rect2(col * cell.x, 0, cell.x, cell.y)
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


func _load_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("JSON tidak bisa dibaca: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}

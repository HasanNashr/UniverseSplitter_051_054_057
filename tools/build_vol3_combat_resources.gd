extends SceneTree
## Build the editable SpriteFrames for Asset Pack Vol. 3 (combat P0).
##
##   godot --headless --path . -s tools/build_vol3_combat_resources.gd
##   godot --headless --path . -s tools/build_vol3_combat_resources.gd -- --force
##
## Output:
##   resources/characters/enemy_frames_vol3.tres
##       kind_0..kind_3 idle loops (slime, bat, golem, shade), boss_idle,
##       boss_attack, and the split slime battle idle/hurt animations.
##
## Cell sizes, columns, fps and anchors come from the pack metadata JSON, never
## from filenames. The old enemy_frames.tres stays untouched as the fallback.
## Existing output is skipped unless --force is passed.

const PACK := "res://assets/source/vector_valley_pack_vol3_combat_p0"
const RUNTIME := "res://assets/world/actors/vol3"
const OUT_PATH := "res://resources/characters/enemy_frames_vol3.tres"
const VFX_DIR := "res://assets/vfx/vol3"
const VFX_OUT := "res://resources/vfx/vfx_frames_vol3.tres"

## VFX strips: all 64x64 frames with the anchor in the middle (32,32).
const VFX := ["crystal_slash", "vector_math", "fire", "ice", "wind", "thunder", "healing", "shield", "impact"]

## animation name -> [png, json, columns to use or -1 for all]
const ANIMATIONS := {
	"kind_0": ["ene_slime_idle", -1],
	"kind_1": ["ene_bat_idle", -1],
	"kind_2": ["ene_golem_idle", -1],
	"kind_3": ["ene_shade_idle", -1],
	"boss_idle": ["boss_kristal_idle", -1],
	"boss_attack": ["boss_kristal_attack", -1],
	"slime_battle_idle": ["ene_slime_battle", 1],
	"slime_battle_hurt": ["ene_slime_battle", -1, 1],
}

var force := false


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--force":
			force = true
	var ok := true
	if force or not ResourceLoader.exists(OUT_PATH):
		ok = _build_enemy_frames() and ok
	else:
		print("SKIP %s (sudah ada, pakai --force untuk menimpa)" % OUT_PATH)
	if force or not ResourceLoader.exists(VFX_OUT):
		ok = _build_vfx_frames() and ok
	else:
		print("SKIP %s (sudah ada, pakai --force untuk menimpa)" % VFX_OUT)
	quit(0 if ok else 1)


func _build_enemy_frames() -> bool:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for animation in ANIMATIONS:
		var spec: Array = ANIMATIONS[animation]
		var base: String = spec[0]
		var count: int = int(spec[1])
		var first: int = int(spec[2]) if spec.size() > 2 else 0
		var meta := _load_json("%s/enemies/%s.json" % [PACK, base])
		if meta.is_empty():
			continue
		var texture := load("%s/%s.png" % [RUNTIME, base]) as Texture2D
		if texture == null:
			push_error("Tekstur tidak ditemukan: " + base)
			continue
		var cell := Vector2i(int(meta["frame_w"]), int(meta["frame_h"]))
		var columns := int(meta["columns"])
		var used := columns if count < 0 else count
		frames.add_animation(animation)
		frames.set_animation_speed(animation, float(meta.get("fps", 6)))
		# Partial strips are poses, not loops: only the 1-frame battle idle loops.
		var loop: bool = bool(meta.get("loop", true)) if count < 0 else animation == "slime_battle_idle"
		frames.set_animation_loop(animation, loop)
		for col in range(first, mini(first + used, columns)):
			var frame := AtlasTexture.new()
			frame.atlas = texture
			frame.region = Rect2(col * cell.x, 0, cell.x, cell.y)
			frame.filter_clip = true
			frames.add_frame(animation, frame)
	# Feet sit 8 px above the frame bottom in every Vol.3 enemy strip; the view
	# uses this to keep the actor's feet on its node origin.
	frames.set_meta("anchor_margin", 8)
	frames.set_meta("source", "vol3_combat_p0")
	var saved := _save(frames, OUT_PATH)
	if saved:
		print("SAVED %s (%d animasi)" % [OUT_PATH, frames.get_animation_names().size()])
	return saved


## One animation per effect strip, named `vfx_<id>` so the effect id in code is
## the same string as the asset id. Frames are full 64x64 cells; the anchor is
## the frame centre (32,32), so a node at the target point is already aligned.
func _build_vfx_frames() -> bool:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for id in VFX:
		var meta := _load_json("%s/vfx/vfx_%s.json" % [PACK, id])
		if meta.is_empty():
			continue
		var texture := load("%s/vfx_%s.png" % [VFX_DIR, id]) as Texture2D
		if texture == null:
			push_error("Tekstur VFX tidak ditemukan: " + id)
			continue
		var cell := Vector2i(int(meta["frame_w"]), int(meta["frame_h"]))
		var columns := int(meta["columns"])
		var animation: String = "vfx_" + str(id)
		frames.add_animation(animation)
		frames.set_animation_speed(animation, float(meta.get("fps", 12)))
		frames.set_animation_loop(animation, false)
		for col in columns:
			var frame := AtlasTexture.new()
			frame.atlas = texture
			frame.region = Rect2(col * cell.x, 0, cell.x, cell.y)
			frame.filter_clip = true
			frames.add_frame(animation, frame)
	frames.set_meta("anchor", Vector2i(32, 32))
	frames.set_meta("source", "vol3_combat_p0")
	var saved := _save(frames, VFX_OUT)
	if saved:
		print("SAVED %s (%d animasi)" % [VFX_OUT, frames.get_animation_names().size()])
	return saved


func _save(resource: Resource, path: String) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var err := ResourceSaver.save(resource, path)
	if err != OK:
		push_error("Gagal menyimpan %s (err %d)" % [path, err])
		return false
	return true


func _load_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("JSON tidak bisa dibaca: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}

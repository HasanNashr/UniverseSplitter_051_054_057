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
##
## Port ke Rust (gdext): pemotongan strip (kolom, region, kebijakan loop)
## dihitung VvBuildVol3CombatResources bila ekstensi dimuat; jika tidak,
## metode jatuh ke implementasi GDScript asli (_gd_). Load/save resource
## tetap di sini.

const RustBridge = preload("res://core/rust_bridge.gd")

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
		var parts := _spec_parts(spec)
		var base: String = parts["base"]
		var count: int = parts["count"]
		var first: int = parts["first"]
		var meta := _load_json("%s/enemies/%s.json" % [PACK, base])
		if meta.is_empty():
			continue
		var texture := load("%s/%s.png" % [RUNTIME, base]) as Texture2D
		if texture == null:
			push_error("Tekstur tidak ditemukan: " + base)
			continue
		var cell := Vector2i(int(meta["frame_w"]), int(meta["frame_h"]))
		var columns := int(meta["columns"])
		var used := _used_columns(columns, count)
		frames.add_animation(animation)
		frames.set_animation_speed(animation, float(meta.get("fps", 6)))
		# Partial strips are poses, not loops: only the 1-frame battle idle loops.
		frames.set_animation_loop(animation, _animation_loop(count, bool(meta.get("loop", true)), animation))
		for col in _column_range(first, used, columns):
			var frame := AtlasTexture.new()
			frame.atlas = texture
			frame.region = _frame_region(col, cell)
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
		var animation: String = _vfx_animation_name(id)
		frames.add_animation(animation)
		frames.set_animation_speed(animation, float(meta.get("fps", 12)))
		frames.set_animation_loop(animation, false)
		for col in _column_indices(columns):
			var frame := AtlasTexture.new()
			frame.atlas = texture
			frame.region = _frame_region(col, cell)
			frame.filter_clip = true
			frames.add_frame(animation, frame)
	frames.set_meta("anchor", Vector2i(32, 32))
	frames.set_meta("source", "vol3_combat_p0")
	var saved := _save(frames, VFX_OUT)
	if saved:
		print("SAVED %s (%d animasi)" % [VFX_OUT, frames.get_animation_names().size()])
	return saved


## --- Helper murni: Rust bila tersedia, fallback GDScript ---


func _spec_parts(spec: Array) -> Dictionary:
	if ClassDB.class_exists("VvBuildVol3CombatResources"):
		return ClassDB.class_call_static("VvBuildVol3CombatResources", "spec_parts", RustBridge.plain(spec))
	return _gd_spec_parts(spec)


func _used_columns(columns: int, count: int) -> int:
	if ClassDB.class_exists("VvBuildVol3CombatResources"):
		return ClassDB.class_call_static("VvBuildVol3CombatResources", "used_columns", columns, count)
	return _gd_used_columns(columns, count)


func _column_range(first: int, used: int, columns: int) -> Array:
	if ClassDB.class_exists("VvBuildVol3CombatResources"):
		return ClassDB.class_call_static("VvBuildVol3CombatResources", "column_range", first, used, columns)
	return _gd_column_range(first, used, columns)


func _column_indices(columns: int) -> Array:
	if ClassDB.class_exists("VvBuildVol3CombatResources"):
		return ClassDB.class_call_static("VvBuildVol3CombatResources", "column_indices", columns)
	return _gd_column_indices(columns)


func _animation_loop(count: int, meta_loop: bool, animation: String) -> bool:
	if ClassDB.class_exists("VvBuildVol3CombatResources"):
		return ClassDB.class_call_static("VvBuildVol3CombatResources", "animation_loop", count, meta_loop, animation)
	return _gd_animation_loop(count, meta_loop, animation)


func _frame_region(col: int, cell: Vector2i) -> Rect2:
	if ClassDB.class_exists("VvBuildVol3CombatResources"):
		return ClassDB.class_call_static("VvBuildVol3CombatResources", "frame_region", col, cell)
	return _gd_frame_region(col, cell)


func _vfx_animation_name(id: String) -> String:
	if ClassDB.class_exists("VvBuildVol3CombatResources"):
		return ClassDB.class_call_static("VvBuildVol3CombatResources", "vfx_animation_name", id)
	return _gd_vfx_animation_name(id)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_spec_parts(spec: Array) -> Dictionary:
	return {
		"base": spec[0],
		"count": int(spec[1]),
		"first": int(spec[2]) if spec.size() > 2 else 0,
	}


func _gd_used_columns(columns: int, count: int) -> int:
	return columns if count < 0 else count


func _gd_column_range(first: int, used: int, columns: int) -> Array:
	var out: Array = []
	for col in range(first, mini(first + used, columns)):
		out.append(col)
	return out


func _gd_column_indices(columns: int) -> Array:
	var out: Array = []
	for col in columns:
		out.append(col)
	return out


func _gd_animation_loop(count: int, meta_loop: bool, animation: String) -> bool:
	return meta_loop if count < 0 else animation == "slime_battle_idle"


func _gd_frame_region(col: int, cell: Vector2i) -> Rect2:
	return Rect2(col * cell.x, 0, cell.x, cell.y)


func _gd_vfx_animation_name(id: String) -> String:
	return "vfx_" + str(id)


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

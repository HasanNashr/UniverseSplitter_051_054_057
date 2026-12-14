extends SceneTree
## Build reusable PackedScenes for the accepted Vol.7A forest props.
##
##   godot --headless --path . -s tools/build_vol7a_forest_props.gd
##   godot --headless --path . -s tools/build_vol7a_forest_props.gd -- --force
##
## Output: assets/world/props/forest/<name>.png (runtime copy) and
## scenes/world/props/forest/<name>.tscn - Node2D + Sprite2D + ContactShadow +
## prop_visual.gd (collision disabled by default, no Body). Anchor, size and
## scale come from the pack metadata. Existing scenes are skipped without
## --force (the saved scene stays authoritative).
##
## Port ke Rust (gdext): nama pendek/scene, prop id, offset sprite, radius
## shadow dan skala dihitung VvBuildVol7aForestProps bila ekstensi dimuat;
## jika tidak, metode jatuh ke implementasi GDScript asli (_gd_). Copy aset
## dan penyimpanan scene tetap di sini.

const PACK := "res://assets/source/vector_valley_pack_vol7a_forest_props"
const RUNTIME := "res://assets/world/props/forest"
const SCENE_DIR := "res://scenes/world/props/forest"
const SHADOW_SCENE := "res://scenes/vfx/ContactShadow.tscn"
const PROP_SCRIPT := "res://scripts/world/prop_visual.gd"

## Accepted after review at gameplay scale. Rejected: wildflower_cluster and
## mushroom_cluster - both collapse into a few pixels at 0.5 scale.
const ACCEPTED := [
	"prop_forest_tree_ancient_oak", "prop_forest_tree_pine",
	"prop_forest_tree_moss_oak", "prop_forest_tree_gold_birch",
	"prop_forest_fern_large", "prop_forest_bush_flowering",
	"prop_forest_rock_moss_large", "prop_forest_rock_moss_cluster",
	"prop_forest_log_hollow", "prop_forest_stump_moss",
	"prop_forest_ruin_pillar", "prop_forest_ruin_arch",
	"prop_forest_crystal_shrine", "prop_forest_crystal_cluster",
]

var force := false


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--force":
			force = true
	for id in ACCEPTED:
		_build(id)
	quit(0)


func _build(id: String) -> void:
	var meta := _json("%s/metadata/%s.json" % [PACK, id])
	if meta.is_empty():
		return
	var short := _short_name(id)
	var scene_path := "%s/%s.tscn" % [SCENE_DIR, short]
	var png_path := "%s/%s.png" % [RUNTIME, short]
	if not force and ResourceLoader.exists(scene_path):
		print("SKIP %s (sudah ada, pakai --force)" % scene_path)
		return
	DirAccess.make_dir_recursive_absolute(RUNTIME)
	DirAccess.make_dir_recursive_absolute(SCENE_DIR)
	var bytes := FileAccess.get_file_as_bytes("%s/%s" % [PACK, str(meta["filename"])])
	var file := FileAccess.open(png_path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()

	var size := _meta_size(meta)
	var anchor := _meta_anchor(meta)
	var scale_value := _scale_suggestion(meta)

	var root := Node2D.new()
	root.name = _scene_name(short)
	root.scale = Vector2.ONE * scale_value
	root.y_sort_enabled = true
	root.set_script(load(PROP_SCRIPT))
	root.set("prop_id", StringName(_prop_id(short)))
	root.set("collision_enabled", false)

	var shadow := (load(SHADOW_SCENE) as PackedScene).instantiate()
	shadow.name = "Shadow"
	shadow.set("radius", _shadow_radius(size))
	root.add_child(shadow)
	shadow.owner = root

	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.texture = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(png_path)))
	# Feet on the node origin: the estimated anchor is bottom-center.
	sprite.offset = _sprite_offset(size, anchor)
	root.add_child(sprite)
	sprite.owner = root

	var packed := PackedScene.new()
	if packed.pack(root) != OK:
		push_error("Gagal pack " + scene_path)
		root.free()
		return
	var err := ResourceSaver.save(packed, scene_path)
	root.free()
	if err != OK:
		push_error("Gagal menyimpan %s (err %d)" % [scene_path, err])
		return
	print("SAVED %s" % scene_path)


## --- Helper murni: Rust bila tersedia, fallback GDScript ---


func _short_name(id: String) -> String:
	if ClassDB.class_exists("VvBuildVol7aForestProps"):
		return ClassDB.class_call_static("VvBuildVol7aForestProps", "short_name", id)
	return _gd_short_name(id)


func _scene_name(short: String) -> String:
	if ClassDB.class_exists("VvBuildVol7aForestProps"):
		return ClassDB.class_call_static("VvBuildVol7aForestProps", "scene_name", short)
	return _gd_scene_name(short)


func _prop_id(short: String) -> String:
	if ClassDB.class_exists("VvBuildVol7aForestProps"):
		return ClassDB.class_call_static("VvBuildVol7aForestProps", "prop_id", short)
	return _gd_prop_id(short)


func _meta_size(meta: Dictionary) -> Vector2:
	if ClassDB.class_exists("VvBuildVol7aForestProps"):
		return ClassDB.class_call_static("VvBuildVol7aForestProps", "meta_size", meta)
	return _gd_meta_size(meta)


func _meta_anchor(meta: Dictionary) -> Vector2:
	if ClassDB.class_exists("VvBuildVol7aForestProps"):
		return ClassDB.class_call_static("VvBuildVol7aForestProps", "meta_anchor", meta)
	return _gd_meta_anchor(meta)


func _scale_suggestion(meta: Dictionary) -> float:
	if ClassDB.class_exists("VvBuildVol7aForestProps"):
		return ClassDB.class_call_static("VvBuildVol7aForestProps", "scale_suggestion", meta)
	return _gd_scale_suggestion(meta)


func _shadow_radius(size: Vector2) -> float:
	if ClassDB.class_exists("VvBuildVol7aForestProps"):
		return ClassDB.class_call_static("VvBuildVol7aForestProps", "shadow_radius", size)
	return _gd_shadow_radius(size)


func _sprite_offset(size: Vector2, anchor: Vector2) -> Vector2:
	if ClassDB.class_exists("VvBuildVol7aForestProps"):
		return ClassDB.class_call_static("VvBuildVol7aForestProps", "sprite_offset", size, anchor)
	return _gd_sprite_offset(size, anchor)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_short_name(id: String) -> String:
	return id.trim_prefix("prop_forest_")


func _gd_scene_name(short: String) -> String:
	return short.to_pascal_case()


func _gd_prop_id(short: String) -> String:
	return "prop:forest:" + short


func _gd_meta_size(meta: Dictionary) -> Vector2:
	return Vector2(float(meta["size"][0]), float(meta["size"][1]))


func _gd_meta_anchor(meta: Dictionary) -> Vector2:
	return Vector2(float(meta["anchor"][0]), float(meta["anchor"][1]))


func _gd_scale_suggestion(meta: Dictionary) -> float:
	return float(meta.get("scale_suggestion", 0.5))


func _gd_shadow_radius(size: Vector2) -> float:
	return maxf(3.0, size.x * 0.16)


func _gd_sprite_offset(size: Vector2, anchor: Vector2) -> Vector2:
	return Vector2(size.x * 0.5 - anchor.x, size.y * 0.5 - anchor.y)


func _json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("JSON tidak bisa dibaca: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}

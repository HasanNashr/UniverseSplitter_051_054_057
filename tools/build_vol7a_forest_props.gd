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
	var short := id.trim_prefix("prop_forest_")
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

	var size := Vector2(float(meta["size"][0]), float(meta["size"][1]))
	var anchor := Vector2(float(meta["anchor"][0]), float(meta["anchor"][1]))
	var scale_value := float(meta.get("scale_suggestion", 0.5))

	var root := Node2D.new()
	root.name = short.to_pascal_case()
	root.scale = Vector2.ONE * scale_value
	root.y_sort_enabled = true
	root.set_script(load(PROP_SCRIPT))
	root.set("prop_id", StringName("prop:forest:" + short))
	root.set("collision_enabled", false)

	var shadow := (load(SHADOW_SCENE) as PackedScene).instantiate()
	shadow.name = "Shadow"
	shadow.set("radius", maxf(3.0, size.x * 0.16))
	root.add_child(shadow)
	shadow.owner = root

	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.texture = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(png_path)))
	# Feet on the node origin: the estimated anchor is bottom-center.
	sprite.offset = Vector2(size.x * 0.5 - anchor.x, size.y * 0.5 - anchor.y)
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


func _json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("JSON tidak bisa dibaca: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}

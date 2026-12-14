extends SceneTree
## Build the editable Godot resources for the Vector Valley asset pack.
##
##   godot --headless --path . -s tools/build_pack_resources.gd
##   godot --headless --path . -s tools/build_pack_resources.gd -- --force
##
## Outputs:
##   resources/characters/pack_<name>_frames.tres   SpriteFrames per character
##   assets/world/terrain/kampung_pack_tileset.tres  TileSet over the 10x10 atlas
##   scenes/world/props/kampung/<prop>.tscn          reusable prop PackedScenes
##   scenes/world/entities/PackActor.tscn            reusable 4-direction actor
##
## Existing files are skipped unless --force is given, so hand edits made in
## the Godot editor are never overwritten implicitly.
##
## Port ke Rust (gdext): geometri (region frame, collision tile, ukuran
## collider prop) dan aturan timpa dihitung VvBuildPackResources bila ekstensi
## dimuat; jika tidak, jatuh ke implementasi GDScript asli (_gd_).

const ATLAS_DIR := "res://assets/world/actors/pack"
const CHARACTERS := ["vektor", "lina", "bram", "sari"]
const ROWS := ["down", "left", "right", "up"]
const CELL := 96
## Feet sit at y=88 inside every 96px cell; frame regions are 96x88 so the
## sprite bottom is the ground line for every direction and frame.
const FEET := 88
const WALK_FPS := 7.0

const TERRAIN_TEXTURE := "res://assets/world/terrain/pack/village_32px_atlas_clean.png"
const TILESET_PATH := "res://assets/world/terrain/kampung_pack_tileset.tres"
const ATLAS_GRID := Vector2i(10, 10)
const TILE_SIZE := Vector2i(32, 32)

const PROP_TEXTURE_DIR := "res://assets/world/props/kampung"
const PROP_SCENE_DIR := "res://scenes/world/props/kampung"
const PROP_SCRIPT := "res://scripts/world/prop_visual.gd"
const SHADOW_SCENE := "res://scenes/vfx/ContactShadow.tscn"
const ACTOR_SCRIPT := "res://scripts/world/pack_actor.gd"
const PACK_ACTOR_PATH := "res://scenes/world/entities/PackActor.tscn"

## footprint = collider size as a fraction of the sprite size (0 = no body).
const PROP_SPECS := {
	"house_red": {"node": "HouseRed", "footprint": Vector2(0.62, 0.14), "shadow": 40.0},
	"house_thatch": {"node": "HouseThatch", "footprint": Vector2(0.62, 0.15), "shadow": 36.0},
	"tree_pink": {"node": "TreePink", "footprint": Vector2(0.13, 0.06), "shadow": 16.0},
	"tree_green": {"node": "TreeGreen", "footprint": Vector2(0.13, 0.06), "shadow": 16.0},
	"well": {"node": "Well", "footprint": Vector2(0.55, 0.10), "shadow": 24.0},
	"market_stall": {"node": "MarketStall", "footprint": Vector2(0.78, 0.12), "shadow": 30.0},
	"fence": {"node": "Fence", "footprint": Vector2(0.94, 0.07), "shadow": 0.0},
	"bridge_wood": {"node": "BridgeWood", "footprint": Vector2.ZERO, "shadow": 0.0},
	"lamp_post": {"node": "LampPost", "footprint": Vector2(0.12, 0.035), "shadow": 5.0},
	"signpost": {"node": "Signpost", "footprint": Vector2(0.16, 0.05), "shadow": 6.0},
	"chest_red": {"node": "ChestRed", "footprint": Vector2(0.70, 0.14), "shadow": 16.0},
	"crate": {"node": "Crate", "footprint": Vector2(0.80, 0.14), "shadow": 14.0},
	"barrel": {"node": "Barrel", "footprint": Vector2(0.70, 0.12), "shadow": 12.0},
	"flower_bush": {"node": "FlowerBush", "footprint": Vector2.ZERO, "shadow": 14.0},
}

var force := false


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--force":
			force = true
	_build_all()
	quit(0)


func _build_all() -> void:
	for character in CHARACTERS:
		_build_frames(character)
	_build_tileset()
	for prop_name in PROP_SPECS:
		_build_prop(prop_name)
	_build_pack_actor()


func _save(resource: Resource, path: String) -> bool:
	if not _should_save(ResourceLoader.exists(path), force):
		print("SKIP %s (sudah ada, pakai --force untuk menimpa)" % path)
		return false
	var dir := path.get_base_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	var err := ResourceSaver.save(resource, path)
	if err != OK:
		push_error("Gagal menyimpan %s (err %d)" % [path, err])
		return false
	print("SAVED %s" % path)
	return true


func _should_save(exists: bool, force_flag: bool) -> bool:
	if ClassDB.class_exists("VvBuildPackResources"):
		return ClassDB.class_call_static("VvBuildPackResources", "should_save", exists, force_flag)
	return _gd_should_save(exists, force_flag)


func _cell_region(col: int, row: int) -> Rect2:
	if ClassDB.class_exists("VvBuildPackResources"):
		return ClassDB.class_call_static("VvBuildPackResources", "cell_region", col, row, CELL, FEET)
	return _gd_cell_region(col, row)


func _collision_square() -> PackedVector2Array:
	if ClassDB.class_exists("VvBuildPackResources"):
		return ClassDB.class_call_static("VvBuildPackResources", "collision_square", TILE_SIZE)
	return _gd_collision_square()


func _prop_geometry(texture_size: Vector2, footprint: Vector2) -> Dictionary:
	if ClassDB.class_exists("VvBuildPackResources"):
		return ClassDB.class_call_static("VvBuildPackResources", "prop_geometry", texture_size, footprint)
	return _gd_prop_geometry(texture_size, footprint)


# --- Character SpriteFrames -------------------------------------------------

## Vol.2 breathing idle atlas (external artwork). When present, idle_<dir>
## uses its two frames at 4 fps; otherwise the static Vol.1 pose is kept.
const IDLE_BREATH_DIR := "res://assets/source/vector_valley_pack_vol2/characters"
const IDLE_BREATH_FPS := 4.0


func _build_frames(character: String) -> void:
	var path := "res://resources/characters/pack_%s_frames.tres" % character
	if not force and ResourceLoader.exists(path):
		print("SKIP %s (sudah ada, pakai --force untuk menimpa)" % path)
		return
	var texture := load("%s/%s.png" % [ATLAS_DIR, character]) as Texture2D
	if texture == null:
		push_error("Atlas karakter tidak ditemukan: " + character)
		return
	var idle_path := "%s/chr_%s_idle_breath.png" % [IDLE_BREATH_DIR, character]
	var idle_atlas: Texture2D = load(idle_path) as Texture2D if ResourceLoader.exists(idle_path) else null
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for row in ROWS.size():
		var direction: String = ROWS[row]
		var idle := "idle_" + direction
		frames.add_animation(idle)
		frames.set_animation_speed(idle, IDLE_BREATH_FPS if idle_atlas != null else 1.0)
		frames.set_animation_loop(idle, true)
		if idle_atlas != null:
			for col in 2:
				frames.add_frame(idle, _cell_texture(idle_atlas, col, row))
		else:
			frames.add_frame(idle, _cell_texture(texture, 0, row))
		var walk := "walk_" + direction
		frames.add_animation(walk)
		frames.set_animation_speed(walk, WALK_FPS)
		frames.set_animation_loop(walk, true)
		for col in 4:
			frames.add_frame(walk, _cell_texture(texture, col, row))
	frames.set_meta("atlas", "%s/%s.png" % [ATLAS_DIR, character])
	if idle_atlas != null:
		frames.set_meta("idle_source", "vol2_chr_idle_breath")
	frames.set_meta("cell", Vector2i(CELL, FEET))
	frames.set_meta("feet_y", FEET)
	frames.set_meta("row_order", ROWS)
	# Consumed by scripts/world/world_view.gd: a resource with this marker is
	# played as a 4-direction idle/walk set and scaled to target_height.
	frames.set_meta("pack_actor", true)
	frames.set_meta("target_height", 32.0)
	_save(frames, path)


func _cell_texture(atlas: Texture2D, col: int, row: int) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = atlas
	texture.region = _cell_region(col, row)
	texture.filter_clip = true
	return texture


# --- TileSet ---------------------------------------------------------------

func _build_tileset() -> void:
	if not force and ResourceLoader.exists(TILESET_PATH):
		print("SKIP %s (sudah ada, pakai --force untuk menimpa)" % TILESET_PATH)
		return
	var texture := load(TERRAIN_TEXTURE) as Texture2D
	if texture == null:
		push_error("Atlas terrain tidak ditemukan")
		return
	var tileset := TileSet.new()
	tileset.tile_size = TILE_SIZE
	var source := TileSetAtlasSource.new()
	source.texture = texture
	source.texture_region_size = TILE_SIZE
	for row in ATLAS_GRID.y:
		for col in ATLAS_GRID.x:
			source.create_tile(Vector2i(col, row))
	tileset.add_source(source, 0)
	tileset.add_physics_layer()
	tileset.set_physics_layer_collision_layer(0, 1)
	# Solid water: pure water cells only. Shore tiles stay walkable (shallow
	# edge); painting one of these anywhere makes that cell block movement.
	var square := _collision_square()
	for coords in [Vector2i(3, 7), Vector2i(6, 7), Vector2i(7, 7), Vector2i(0, 8)]:
		var data := source.get_tile_data(coords, 0)
		data.add_collision_polygon(0)
		data.set_collision_polygon_points(0, 0, square)
	# Edge pieces get flipped/rotated alternatives so a four-way transition can
	# be painted from one authored edge without new art:
	# 1 flip_h, 2 flip_v, 3 rotate 90, 4 rotate 270, 5 rotate 180.
	var variants := [
		{"flip_h": true},
		{"flip_v": true},
		{"transpose": true, "flip_h": true},
		{"transpose": true, "flip_v": true},
		{"flip_h": true, "flip_v": true},
	]
	for coords in [Vector2i(0, 1), Vector2i(0, 6), Vector2i(6, 4)]:
		for variant in variants:
			var alternative := source.create_alternative_tile(coords)
			var data := source.get_tile_data(coords, alternative)
			data.flip_h = bool(variant.get("flip_h", false))
			data.flip_v = bool(variant.get("flip_v", false))
			data.transpose = bool(variant.get("transpose", false))
	_save(tileset, TILESET_PATH)


# --- Props -----------------------------------------------------------------

func _build_prop(prop_name: String) -> void:
	var spec: Dictionary = PROP_SPECS[prop_name]
	var path := "%s/%s.tscn" % [PROP_SCENE_DIR, prop_name]
	if not force and ResourceLoader.exists(path):
		print("SKIP %s (sudah ada, pakai --force untuk menimpa)" % path)
		return
	var texture := load("%s/%s.png" % [PROP_TEXTURE_DIR, prop_name]) as Texture2D
	if texture == null:
		push_error("Tekstur prop tidak ditemukan: " + prop_name)
		return
	var root := Node2D.new()
	root.name = str(spec["node"])
	root.y_sort_enabled = true
	root.set_script(load(PROP_SCRIPT))
	root.set("prop_id", StringName("prop:kampung:" + prop_name))
	root.position = Vector2.ZERO

	# Shadow first: children draw in order, so the sprite covers the blob.
	# (A negative z_index would put it behind the ground layer entirely.)
	var shadow_radius: float = float(spec["shadow"])
	if shadow_radius > 0.0:
		var shadow := (load(SHADOW_SCENE) as PackedScene).instantiate()
		shadow.name = "Shadow"
		shadow.set("radius", shadow_radius)
		root.add_child(shadow)
		shadow.owner = root

	var footprint: Vector2 = spec["footprint"]
	var geometry := _prop_geometry(texture.get_size(), footprint)
	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = true
	var sprite_offset: Vector2 = geometry["sprite_offset"]
	sprite.offset = sprite_offset
	root.add_child(sprite)
	sprite.owner = root

	if bool(geometry["has_body"]):
		var size: Vector2 = geometry["size"]
		var body := StaticBody2D.new()
		body.name = "Body"
		var shape := CollisionShape2D.new()
		shape.name = "Collision"
		var rect := RectangleShape2D.new()
		rect.size = size
		shape.shape = rect
		var shape_position: Vector2 = geometry["shape_position"]
		shape.position = shape_position
		body.add_child(shape)
		shape.owner = body
		root.add_child(body)
		body.owner = root

	var packed := PackedScene.new()
	if packed.pack(root) != OK:
		push_error("Gagal pack prop: " + prop_name)
		root.free()
		return
	_save(packed, path)
	root.free()


# --- Reusable 4-direction actor ---------------------------------------------

func _build_pack_actor() -> void:
	if not force and ResourceLoader.exists(PACK_ACTOR_PATH):
		print("SKIP %s (sudah ada, pakai --force untuk menimpa)" % PACK_ACTOR_PATH)
		return
	var root := Node2D.new()
	root.name = "PackActor"
	root.y_sort_enabled = true
	root.set_script(load(ACTOR_SCRIPT))
	root.set("sprite_frames", load("res://resources/characters/pack_vektor_frames.tres"))

	var shadow := (load(SHADOW_SCENE) as PackedScene).instantiate()
	shadow.name = "Shadow"
	shadow.set("radius", 10.0)
	root.add_child(shadow)
	shadow.owner = root

	var anim := AnimatedSprite2D.new()
	anim.name = "Anim"
	anim.sprite_frames = load("res://resources/characters/pack_vektor_frames.tres")
	anim.animation = &"idle_down"
	anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# 96x88 frame regions -> feet on the origin at this scale; 0.55 keeps the
	# party characters around 38-43 px tall against the 16 px tile grid.
	anim.scale = Vector2(0.55, 0.55)
	anim.offset = Vector2(0, -FEET * 0.5)
	root.add_child(anim)
	anim.owner = root

	var packed := PackedScene.new()
	if packed.pack(root) != OK:
		push_error("Gagal pack PackActor")
		root.free()
		return
	_save(packed, PACK_ACTOR_PATH)
	root.free()


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_should_save(exists: bool, force_flag: bool) -> bool:
	return force_flag or not exists


func _gd_cell_region(col: int, row: int) -> Rect2:
	return Rect2(col * CELL, row * CELL, CELL, FEET)


func _gd_collision_square() -> PackedVector2Array:
	var half := float(TILE_SIZE.x) * 0.5
	return PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half),
		Vector2(half, half), Vector2(-half, half),
	])


func _gd_prop_geometry(texture_size: Vector2, footprint: Vector2) -> Dictionary:
	var size := Vector2(texture_size.x * footprint.x, texture_size.y * footprint.y)
	return {
		"has_body": footprint != Vector2.ZERO,
		"size": size.round(),
		"shape_position": Vector2(0, -size.y * 0.5),
		"sprite_offset": Vector2(0, -texture_size.y * 0.5),
	}

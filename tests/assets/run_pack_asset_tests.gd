extends SceneTree
## Structural guard for the Vector Valley asset-pack integration.
##
## Run:
##   godot --headless --path . -s res://tests/assets/run_pack_asset_tests.gd
##
## Checks the editable resources stay usable after any edit: character
## SpriteFrames shape and feet baseline, prop scenes, the terrain TileSet,
## the benchmark scene, and the player's pack resource. It does not judge
## visual quality - that needs a real screenshot and vision review.

const FRAMES_DIR := "res://resources/characters"
const CHARACTERS := ["vektor", "lina", "bram", "sari"]
const DIRECTIONS := ["down", "left", "right", "up"]
const CELL := Vector2i(96, 88)
const PROP_DIR := "res://scenes/world/props/kampung"
const PROPS := [
	"house_red", "house_thatch", "tree_pink", "tree_green", "well",
	"market_stall", "fence", "bridge_wood", "lamp_post", "signpost",
	"chest_red", "crate", "barrel", "flower_bush",
]
const TILESET_PATH := "res://assets/world/terrain/kampung_pack_tileset.tres"
const BENCHMARK_PATH := "res://scenes/world/benchmark/KampungBenchmark.tscn"
const PLAYER_ACTOR := "res://scenes/world/entities/PlayerActor.tscn"
const PACK_ACTOR := "res://scenes/world/entities/PackActor.tscn"

var passed := 0
var failed := 0
var _current := ""


func _init() -> void:
	_test_character_frames()
	_test_props()
	_test_tileset()
	_test_benchmark()
	_test_actors()
	print("")
	print("PACK ASSET TESTS: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _begin(name: String) -> void:
	_current = name


func _check(cond: bool, what: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("FAIL [%s] %s" % [_current, what])


func _feet_baseline(texture: Texture2D) -> int:
	if ClassDB.class_exists("VvPackAssetRunTests"):
		return ClassDB.class_call_static("VvPackAssetRunTests", "feet_baseline", texture)
	return _gd_feet_baseline(texture)


func _gd_feet_baseline(texture: Texture2D) -> int:
	var image := texture.get_image()
	if image == null:
		return -1
	var used := image.get_used_rect()
	if used.size == Vector2i.ZERO:
		return -1
	return used.position.y + used.size.y


# --- Character SpriteFrames ------------------------------------------------

func _test_character_frames() -> void:
	for character in CHARACTERS:
		_begin("frames %s" % character)
		var path := "%s/pack_%s_frames.tres" % [FRAMES_DIR, character]
		var frames := load(path) as SpriteFrames
		_check(frames != null, "loads as SpriteFrames")
		if frames == null:
			continue
		_check(bool(frames.get_meta("pack_actor", false)), "has pack_actor metadata")
		_check(float(frames.get_meta("target_height", 0.0)) > 0.0, "has target_height")
		for direction in DIRECTIONS:
			var idle: String = "idle_" + str(direction)
			var walk: String = "walk_" + str(direction)
			_check(frames.has_animation(idle), "%s exists" % idle)
			_check(frames.has_animation(walk), "%s exists" % walk)
			if frames.has_animation(walk):
				_check(frames.get_frame_count(walk) == 4, "%s has 4 frames" % walk)
			for animation in [idle, walk]:
				if not frames.has_animation(animation):
					continue
				for i in frames.get_frame_count(animation):
					var texture := frames.get_frame_texture(animation, i)
					_check(texture != null, "%s frame %d has a texture" % [animation, i])
					if texture == null:
						continue
					_check(texture.get_size() == Vector2(CELL), "%s frame %d is 96x88" % [animation, i])
					_check(_feet_baseline(texture) == CELL.y, "%s frame %d feet on the bottom" % [animation, i])


# --- Props -----------------------------------------------------------------

func _test_props() -> void:
	for prop in PROPS:
		_begin("prop %s" % prop)
		var path := "%s/%s.tscn" % [PROP_DIR, prop]
		var packed := load(path) as PackedScene
		_check(packed != null, "loads as PackedScene")
		if packed == null:
			continue
		var root := packed.instantiate() as Node2D
		_check(root != null, "instantiates to Node2D")
		if root == null:
			continue
		_check(root.get_script() != null, "root has the prop script")
		_check(str(root.get("prop_id")).begins_with("prop:kampung:"), "has a stable prop_id")
		var sprite := root.get_node_or_null("Sprite") as Sprite2D
		_check(sprite != null and sprite.texture != null, "has a Sprite with a texture")
		# Flat props (fence, bridge deck) carry no contact shadow by design.
		if prop not in ["fence", "bridge_wood"]:
			_check(root.get_node_or_null("Shadow") != null, "has a contact Shadow")
		if sprite != null and sprite.texture != null:
			_check(sprite.texture.get_height() > 0 and sprite.texture.get_width() > 0, "texture has a size")
		root.free()


# --- TileSet ---------------------------------------------------------------

func _test_tileset() -> void:
	_begin("tileset")
	var tileset := load(TILESET_PATH) as TileSet
	_check(tileset != null, "loads as TileSet")
	if tileset == null:
		return
	_check(tileset.tile_size == Vector2i(32, 32), "tile size is 32x32")
	var source := tileset.get_source(0) as TileSetAtlasSource
	_check(source != null, "atlas source 0 exists")
	if source == null:
		return
	_check(source.get_tiles_count() == 100, "100 tiles created")
	for coords in [Vector2i(3, 7), Vector2i(6, 7), Vector2i(7, 7), Vector2i(0, 8)]:
		var data := source.get_tile_data(coords, 0)
		_check(data != null and data.get_collision_polygons_count(0) > 0, "water tile %s is solid" % str(coords))
	for coords in [Vector2i(0, 1), Vector2i(0, 6), Vector2i(6, 4)]:
		_check(source.get_alternative_tiles_count(coords) >= 5, "edge tile %s has transform alternatives" % str(coords))


# --- Benchmark scene -------------------------------------------------------

func _test_benchmark() -> void:
	_begin("benchmark")
	var packed := load(BENCHMARK_PATH) as PackedScene
	_check(packed != null, "benchmark loads")
	if packed == null:
		return
	var root := packed.instantiate()
	for node_name in ["Ground", "Decals", "Props", "Actors", "Lights", "Ambient", "Atmosphere", "Camera2D"]:
		_check(root.get_node_or_null(node_name) != null, "%s node present" % node_name)
	var ground := root.get_node_or_null("Ground") as TileMapLayer
	_check(ground != null and ground.get_used_cells().size() > 1000, "ground is painted")
	var props := root.get_node_or_null("Props")
	_check(props != null and props.get_child_count() >= 30, "benchmark has a populated prop set")
	var actors := root.get_node_or_null("Actors")
	_check(actors != null and actors.get_child_count() == 4, "benchmark has the four party actors")
	root.free()


# --- Actors ----------------------------------------------------------------

func _test_actors() -> void:
	_begin("actors")
	for path in [PACK_ACTOR, PLAYER_ACTOR]:
		var packed := load(path) as PackedScene
		_check(packed != null, "%s loads" % path.get_file())
		if packed == null:
			continue
		var root := packed.instantiate()
		var anim := root.get_node_or_null("Anim") as AnimatedSprite2D
		_check(anim != null, "%s has Anim" % path.get_file())
		if anim != null:
			_check(anim.sprite_frames != null, "%s has SpriteFrames" % path.get_file())
			_check(anim.sprite_frames.has_animation(anim.animation), "%s default animation exists" % path.get_file())
		root.free()

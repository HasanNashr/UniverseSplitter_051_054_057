extends SceneTree
## Compose the Kampung Vektor visual benchmark as a native editable scene.
##
##   godot --headless --path . -s tools/build_kampung_benchmark.gd
##   godot --headless --path . -s tools/build_kampung_benchmark.gd -- --force
##
## The output (scenes/world/benchmark/KampungBenchmark.tscn) is a normal Godot
## scene: every tile, prop, actor, light and camera is a real node that can be
## painted, moved and saved in the editor. This generator only seeds the
## composition; without --force it refuses to overwrite authored edits.
##
## Ground rules encoded here:
## - 32 px pack tiles are painted at 0.5 scale, matching the game's 16 px grid;
## - the atlas is a sampler, so transitions use only tiles whose authored
##   orientation is correct (no blind rotation of an edge piece);
## - terrain masks are organic (ellipse + noise), never bare rectangles;
## - props keep their footprint on the ground line for y-sorting.
##
## Port ke Rust (gdext): mask terrain, hash rumput dan klasifikasi tile ground
## dihitung VvBuildKampungBenchmark bila ekstensi dimuat; pilihan RNG (dirt
## fill, decal) tetap di sini agar urutan acak kedua jalur identik. Jika
## ekstensi tidak dimuat, semua jatuh ke implementasi GDScript asli (_gd_).

const TILESET_PATH := "res://assets/world/terrain/kampung_pack_tileset.tres"
const OUT_PATH := "res://scenes/world/benchmark/KampungBenchmark.tscn"
const PROP_SCENE_DIR := "res://scenes/world/props/kampung"
const ACTOR_SCENE := "res://scenes/world/entities/PackActor.tscn"
const ATMOSPHERE_SCENE := "res://scenes/vfx/Atmosphere.tscn"
const AMBIENT_SCENE := "res://scenes/vfx/AmbientParticles.tscn"
const FRAMES_DIR := "res://resources/characters"

const MAP_W := 48
const MAP_H := 36
const TILE := 16

# Atlas coordinates (column, row) in the cleaned village atlas.
const GRASS_FILL := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 0), Vector2i(0, 0)]
const GRASS_FLOWER := [Vector2i(5, 0), Vector2i(6, 0), Vector2i(3, 0)]
const DIRT_FILLS := [
	Vector2i(0, 4), Vector2i(4, 5), Vector2i(7, 4), Vector2i(0, 5),
]
# Authored transition pieces, each used only in its intended orientation.
const PATH_N := Vector2i(0, 1)  # grass above, dirt below
const PATH_S := Vector2i(3, 2)  # dirt above, grass below
const PATH_E := Vector2i(6, 4)  # dirt left, grass right
const PATH_W := Vector2i(6, 4)  # same art, flipped horizontally
const ALT_FLIP_H := 1
const WATER_FILL := Vector2i(0, 8)
const SHORE_N := Vector2i(0, 6)  # land above, water below
const SHORE_S := Vector2i(4, 7)  # water above, land below
const SHORE_E := Vector2i(8, 7)  # water left, land right
const SHORE_W := Vector2i(9, 7)  # land left, water right

var force := false
var rng := RandomNumberGenerator.new()
var path_cells := {}
var water_cells := {}


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--force":
			force = true
	if not force and ResourceLoader.exists(OUT_PATH):
		print("SKIP %s (sudah ada, pakai --force untuk menimpa)" % OUT_PATH)
		quit(0)
		return
	rng.seed = 20261211
	_layout()
	var root := _build_scene()
	var packed := PackedScene.new()
	if packed.pack(root) != OK:
		push_error("Gagal pack benchmark")
		root.free()
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(OUT_PATH.get_base_dir())
	var err := ResourceSaver.save(packed, OUT_PATH)
	root.free()
	if err != OK:
		push_error("Gagal menyimpan %s (err %d)" % [OUT_PATH, err])
		quit(1)
		return
	print("SAVED %s" % OUT_PATH)
	quit(0)


# --- Organic terrain masks ------------------------------------------------

func _layout() -> void:
	if ClassDB.class_exists("VvBuildKampungBenchmark"):
		var plan: Dictionary = ClassDB.class_call_static("VvBuildKampungBenchmark", "layout", MAP_W, MAP_H)
		path_cells = plan["path"]
		water_cells = plan["water"]
		return
	_gd_layout()


func _blob(center: Vector2, radii: Vector2, wobble: float, phase: float, into: Dictionary) -> void:
	for y in range(int(center.y - radii.y - 2.0), int(center.y + radii.y + 3.0)):
		for x in range(int(center.x - radii.x - 2.0), int(center.x + radii.x + 3.0)):
			if x < 0 or y < 0 or x >= MAP_W or y >= MAP_H:
				continue
			var dx := (float(x) + 0.5 - center.x) / radii.x
			var dy := (float(y) + 0.5 - center.y) / radii.y
			var angle := atan2(dy, dx)
			var limit := 1.0 + wobble * sin(angle * 3.0 + phase) + 0.06 * sin(angle * 7.0 - phase)
			if Vector2(dx, dy).length() <= limit:
				into[Vector2i(x, y)] = true


func _lane(from: Vector2, to: Vector2, width: float, into: Dictionary) -> void:
	var steps := int(from.distance_to(to) * 3.0) + 1
	for i in steps + 1:
		var point := from.lerp(to, float(i) / float(steps))
		for y in range(int(point.y - width), int(point.y + width) + 1):
			for x in range(int(point.x - width), int(point.x + width) + 1):
				if x < 0 or y < 0 or x >= MAP_W or y >= MAP_H:
					continue
				if Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(point) <= width:
					into[Vector2i(x, y)] = true


func _is_path(x: int, y: int) -> bool:
	return path_cells.has(Vector2i(x, y))


func _is_water(x: int, y: int) -> bool:
	return water_cells.has(Vector2i(x, y))


func _build_scene() -> Node2D:
	var root := Node2D.new()
	root.name = "KampungBenchmark"

	var ground := TileMapLayer.new()
	ground.name = "Ground"
	ground.tile_set = load(TILESET_PATH) as TileSet
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ground.scale = Vector2(0.5, 0.5)
	root.add_child(ground)
	ground.owner = root
	_paint_ground(ground)

	var decals := TileMapLayer.new()
	decals.name = "Decals"
	decals.tile_set = load(TILESET_PATH) as TileSet
	decals.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	decals.scale = Vector2(0.5, 0.5)
	root.add_child(decals)
	decals.owner = root
	_paint_decals(decals)

	var props := Node2D.new()
	props.name = "Props"
	props.y_sort_enabled = true
	root.add_child(props)
	props.owner = root
	_place_props(props, root)

	var actors := Node2D.new()
	actors.name = "Actors"
	actors.y_sort_enabled = true
	root.add_child(actors)
	actors.owner = root
	_place_actors(actors, root)

	var lights := Node2D.new()
	lights.name = "Lights"
	root.add_child(lights)
	lights.owner = root
	_place_lights(lights, root)

	var ambient := (load(AMBIENT_SCENE) as PackedScene).instantiate()
	ambient.name = "Ambient"
	ambient.set("preset", "mixed")
	ambient.set("area", Rect2(0, 0, MAP_W * TILE, MAP_H * TILE))
	ambient.set("tier", 1)
	root.add_child(ambient)
	ambient.owner = root

	var atmosphere := (load(ATMOSPHERE_SCENE) as PackedScene).instantiate()
	atmosphere.name = "Atmosphere"
	atmosphere.set("region", "village")
	root.add_child(atmosphere)
	atmosphere.owner = root

	var camera := Camera2D.new()
	camera.name = "Camera2D"
	camera.position = Vector2(384, 304)
	camera.zoom = Vector2(2, 2)
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = MAP_W * TILE
	camera.limit_bottom = MAP_H * TILE
	camera.position_smoothing_enabled = false
	root.add_child(camera)
	camera.owner = root
	return root


# --- Ground ---------------------------------------------------------------

## Grass comes in soft 4x4-tile patches so the field reads as one meadow
## instead of a checkerboard; flower variants are rare accents.
func _grass_at(x: int, y: int) -> Vector2i:
	if ClassDB.class_exists("VvBuildKampungBenchmark"):
		return ClassDB.class_call_static("VvBuildKampungBenchmark", "grass_at", x, y)
	return _gd_grass_at(x, y)


func _paint_ground(layer: TileMapLayer) -> void:
	if ClassDB.class_exists("VvBuildKampungBenchmark"):
		var plan: Array = ClassDB.class_call_static("VvBuildKampungBenchmark", "ground_plan", MAP_W, MAP_H, path_cells, water_cells)
		for entry: Dictionary in plan:
			var cell: Vector2i = entry["cell"]
			if bool(entry["dirt"]):
				layer.set_cell(cell, 0, DIRT_FILLS[rng.randi_range(0, DIRT_FILLS.size() - 1)])
			else:
				var atlas: Vector2i = entry["atlas"]
				layer.set_cell(cell, 0, atlas, int(entry["alt"]))
		return
	_gd_paint_ground(layer)


## Ground decoration from the sampler's prop tiles: tufts, ferns, flowers and
## rocks scattered over open grass to break the fill repetition.
const DECALS := [
	Vector2i(4, 2), Vector2i(4, 2), Vector2i(4, 2),
	Vector2i(5, 2),
	Vector2i(6, 2), Vector2i(6, 2),
	Vector2i(7, 2), Vector2i(7, 2),
	Vector2i(8, 2),
	Vector2i(7, 9), Vector2i(8, 9), Vector2i(9, 9),
]


func _paint_decals(layer: TileMapLayer) -> void:
	for y in MAP_H:
		for x in MAP_W:
			if _is_path(x, y) or _is_water(x, y):
				continue
			if rng.randf() > 0.05:
				continue
			layer.set_cell(Vector2i(x, y), 0, DECALS[rng.randi_range(0, DECALS.size() - 1)])


# --- Props ----------------------------------------------------------------

## name, position, scale, rotation in degrees.
const PROPS := [
	["house_red", Vector2(150, 220), 1.0, 0.0],
	["house_thatch", Vector2(610, 214), 1.0, 0.0],
	["market_stall", Vector2(320, 286), 0.5, 0.0],
	["market_stall", Vector2(492, 322), 0.5, 0.0],
	["well", Vector2(410, 300), 0.5, 0.0],
	["lamp_post", Vector2(268, 342), 0.5, 0.0],
	["lamp_post", Vector2(540, 336), 0.5, 0.0],
	["lamp_post", Vector2(408, 236), 0.5, 0.0],
	["signpost", Vector2(338, 268), 0.5, 0.0],
	["fence", Vector2(78, 272), 0.5, 0.0],
	["fence", Vector2(144, 272), 0.5, 0.0],
	["chest_red", Vector2(660, 352), 0.5, 0.0],
	["crate", Vector2(292, 356), 0.5, 0.0],
	["barrel", Vector2(522, 352), 0.5, 0.0],
	["barrel", Vector2(282, 330), 0.5, 0.0],
	["flower_bush", Vector2(190, 262), 0.5, 0.0],
	["flower_bush", Vector2(556, 262), 0.5, 0.0],
	["flower_bush", Vector2(238, 512), 0.5, 0.0],
	["flower_bush", Vector2(52, 404), 0.5, 0.0],
	["tree_pink", Vector2(250, 178), 1.0, 0.0],
	["tree_pink", Vector2(524, 184), 1.0, 0.0],
	["tree_green", Vector2(42, 120), 1.0, 0.0],
	["tree_green", Vector2(96, 84), 1.0, 0.0],
	["tree_green", Vector2(260, 64), 1.0, 0.0],
	["tree_green", Vector2(700, 84), 1.0, 0.0],
	["tree_green", Vector2(742, 224), 1.0, 0.0],
	["tree_green", Vector2(736, 452), 1.0, 0.0],
	["tree_green", Vector2(664, 526), 1.0, 0.0],
	["tree_green", Vector2(524, 512), 1.0, 0.0],
	["tree_green", Vector2(44, 368), 1.0, 0.0],
	["tree_green", Vector2(34, 512), 1.0, 0.0],
	["tree_green", Vector2(246, 532), 1.0, 0.0],
	["tree_green", Vector2(262, 470), 1.0, 0.0],
	["tree_green", Vector2(704, 372), 1.0, 0.0],
	["tree_pink", Vector2(458, 104), 1.0, 0.0],
	["tree_green", Vector2(360, 120), 1.0, 0.0],
	["tree_green", Vector2(560, 96), 1.0, 0.0],
	["tree_green", Vector2(620, 420), 1.0, 0.0],
	["tree_green", Vector2(440, 470), 1.0, 0.0],
	["flower_bush", Vector2(330, 420), 0.5, 0.0],
	["flower_bush", Vector2(470, 430), 0.5, 0.0],
	["bridge_wood", Vector2(150, 532), 0.5, 0.0],
]


func _place_props(parent: Node2D, owner: Node) -> void:
	for entry in PROPS:
		var prop_name: String = entry[0]
		var packed := load("%s/%s.tscn" % [PROP_SCENE_DIR, prop_name]) as PackedScene
		if packed == null:
			push_error("Prop tidak ditemukan: " + prop_name)
			continue
		var node := packed.instantiate() as Node2D
		node.name = "%s_%d" % [prop_name, parent.get_child_count()]
		node.position = entry[1]
		node.scale = Vector2.ONE * float(entry[2])
		node.rotation_degrees = float(entry[3])
		parent.add_child(node)
		node.owner = owner


# --- Actors ---------------------------------------------------------------

## character, position, facing, moving.
const ACTORS := [
	["vektor", Vector2(384, 344), "down", false],
	["lina", Vector2(448, 356), "left", true],
	["bram", Vector2(352, 368), "right", false],
	["sari", Vector2(176, 246), "up", false],
]


func _place_actors(parent: Node2D, owner: Node) -> void:
	var packed := load(ACTOR_SCENE) as PackedScene
	for entry in ACTORS:
		var character: String = entry[0]
		var node := packed.instantiate()
		node.name = "Actor_%s" % character
		node.set("sprite_frames", load("%s/pack_%s_frames.tres" % [FRAMES_DIR, character]))
		node.set("facing", entry[2])
		node.set("moving", entry[3])
		(node as Node2D).position = entry[1]
		parent.add_child(node)
		node.owner = owner


# --- Lights ---------------------------------------------------------------

func _light_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


func _place_lights(parent: Node2D, owner: Node) -> void:
	var specs := [
		[Vector2(402, 292), Color(0.45, 0.95, 0.85), 0.55, 1.6],
		[Vector2(272, 320), Color(1.0, 0.82, 0.45), 0.35, 1.1],
		[Vector2(520, 320), Color(1.0, 0.82, 0.45), 0.35, 1.1],
		[Vector2(398, 222), Color(1.0, 0.82, 0.45), 0.30, 1.0],
	]
	for spec in specs:
		var light := PointLight2D.new()
		light.name = "Light_%d" % parent.get_child_count()
		light.position = spec[0]
		light.color = spec[1]
		light.energy = spec[2]
		light.texture_scale = spec[3]
		light.texture = _light_texture()
		light.shadow_enabled = false
		parent.add_child(light)
		light.owner = owner


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_layout() -> void:
	# Meandering east-west road.
	for x in MAP_W:
		var center := 19.0 + sin(float(x) * 0.22) * 1.1
		var half := 1.4 + sin(float(x) * 0.13 + 1.0) * 0.5
		for y in range(int(round(center - half)), int(round(center + half)) + 1):
			path_cells[Vector2i(x, y)] = true
	# Rounded plaza around the well.
	_blob(Vector2(25.5, 19.0), Vector2(7.5, 6.3), 0.10, 0.7, path_cells)
	# Lane from the plaza down to the pond bank.
	_lane(Vector2(23.0, 24.0), Vector2(16.0, 29.5), 1.6, path_cells)
	# Door stubs so both houses connect to the road.
	_lane(Vector2(9.5, 14.0), Vector2(9.5, 18.5), 1.2, path_cells)
	_lane(Vector2(38.0, 13.5), Vector2(38.0, 18.5), 1.2, path_cells)
	# Pond.
	_blob(Vector2(9.0, 29.5), Vector2(5.4, 4.2), 0.12, 2.1, water_cells)


func _gd_grass_at(x: int, y: int) -> Vector2i:
	var block := Vector2i(x >> 2, y >> 2)
	var h := absi((block.x * 73856093) ^ (block.y * 19349663) ^ 0x5bd1e995) % 100
	if h < 8:
		return GRASS_FLOWER[absi((block.x ^ block.y) % GRASS_FLOWER.size())]
	return GRASS_FILL[absi((block.x * 31 + block.y * 17) % GRASS_FILL.size())]


func _gd_paint_ground(layer: TileMapLayer) -> void:
	for y in MAP_H:
		for x in MAP_W:
			var cell := Vector2i(x, y)
			if _is_water(x, y):
				_gd_paint_water(layer, cell, x, y)
			elif _is_path(x, y):
				_gd_paint_path(layer, cell, x, y)
			else:
				layer.set_cell(cell, 0, _gd_grass_at(x, y))


func _gd_paint_water(layer: TileMapLayer, cell: Vector2i, x: int, y: int) -> void:
	if not _is_water(x, y - 1):
		layer.set_cell(cell, 0, SHORE_N)
	elif not _is_water(x, y + 1):
		layer.set_cell(cell, 0, SHORE_S)
	elif not _is_water(x - 1, y):
		layer.set_cell(cell, 0, SHORE_W)
	elif not _is_water(x + 1, y):
		layer.set_cell(cell, 0, SHORE_E)
	else:
		layer.set_cell(cell, 0, WATER_FILL)


func _gd_paint_path(layer: TileMapLayer, cell: Vector2i, x: int, y: int) -> void:
	if not _is_path(x, y - 1):
		layer.set_cell(cell, 0, PATH_N)
	elif not _is_path(x, y + 1):
		layer.set_cell(cell, 0, PATH_S)
	elif not _is_path(x - 1, y):
		layer.set_cell(cell, 0, PATH_W, ALT_FLIP_H)
	elif not _is_path(x + 1, y):
		layer.set_cell(cell, 0, PATH_E)
	else:
		layer.set_cell(cell, 0, DIRT_FILLS[rng.randi_range(0, DIRT_FILLS.size() - 1)])

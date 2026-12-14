extends SceneTree
## Compose Vol.2 terrain test scenes with explicit mask lookup.
##
##   godot --headless --path . -s tools/build_vol2_test_scenes.gd
##   godot --headless --path . -s tools/build_vol2_test_scenes.gd -- --force
##
## Outputs:
##   scenes/world/benchmark/TerrainMaskTest.tscn
##       3 panels (grass/dirt, water/sand, stone/grass) painted from the 47
##       blob masks, exercising edges, corners, holes, islands, thin routes
##       and diagonal touches. Saved as persistent editable TileMapLayer cells.
##   scenes/world/benchmark/KampungBenchmarkV2.tscn
##       a copy of the validated KampungBenchmark with its Ground layer
##       repainted from the Vol.2 atlases: same layout masks, same props,
##       actors, lights, camera and decor - so screenshots stay comparable.
##
## The scene is authoritative after baking; this generator is a dev tool.
##
## Port ke Rust (gdext): lookup metadata, mask blob, geometri blob/lane dan
## layout benchmark dihitung VvBuildVol2TestScenes bila ekstensi dimuat;
## jika tidak, metode jatuh ke implementasi GDScript asli (_gd_). Komposisi
## dan penyimpanan scene tetap di sini.

const RustBridge = preload("res://core/rust_bridge.gd")

const PACK := "res://assets/source/vector_valley_pack_vol2"
const TILESET_PATH := "res://assets/world/terrain/kampung_vol2_tileset.tres"
const MASK_TEST_PATH := "res://scenes/world/benchmark/TerrainMaskTest.tscn"
const BENCHMARK_PATH := "res://scenes/world/benchmark/KampungBenchmarkV2.tscn"
const BASE_BENCHMARK := "res://scenes/world/benchmark/KampungBenchmark.tscn"
const IDLE_TEST_PATH := "res://scenes/world/benchmark/IdleMotionTest.tscn"
const ACTOR_SCENE := "res://scenes/world/entities/PackActor.tscn"
const FRAMES_DIR := "res://resources/characters"
const CHARACTERS := ["vektor", "lina", "bram", "sari"]

const MAP_W := 48
const MAP_H := 36

## family -> source id in the TileSet (see tools/build_vol2_resources.gd).
const SOURCE_GRASS := 0
const SOURCE_WATER := 1
const SOURCE_STONE := 2
const SOURCE_DIRT := 3
const SOURCE_FILLS := 4
const FAMILY_SOURCES := {
	"ter_kampung_grass_blob": SOURCE_GRASS,
	"ter_kampung_water_shore": SOURCE_WATER,
	"ter_kampung_stone_path": SOURCE_STONE,
}

var force := false
var lookups := {}
var dirt_tiles: Array = []


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--force":
			force = true
	_load_metadata()
	_build_mask_test()
	_build_benchmark_v2()
	_build_idle_test()
	quit(0)


func _load_metadata() -> void:
	for family in FAMILY_SOURCES:
		var meta := _json("%s/terrain/%s.json" % [PACK, family])
		lookups[family] = _mask_lookup(meta)
	var dirt := _json("%s/terrain/ter_kampung_dirt.json" % PACK)
	dirt_tiles = _atlas_cells(dirt)


func _json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("JSON tidak bisa dibaca: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}


func _pick(family: String, mask: int, cell: Vector2i) -> Vector2i:
	var variants: Array = lookups[family].get(mask, [])
	if variants.is_empty():
		push_error("Mask %d tidak ada di %s" % [mask, family])
		return Vector2i.ZERO
	return variants[_variant_index(cell, variants.size())]


# --- Mask test scene -------------------------------------------------------

## 0 = background, 1 = foreground. Ring with a hole, island, thin route,
## diagonal touch and a solid block.
const TEST_PATTERN := [
	"000000000000",
	"001111000000",
	"001100110000",
	"001000011000",
	"001011010100",
	"001010010100",
	"001010010100",
	"001011010100",
	"001000011000",
	"001100110000",
	"001111000000",
	"000000000000",
]


func _build_mask_test() -> void:
	if not force and ResourceLoader.exists(MASK_TEST_PATH):
		print("SKIP %s (sudah ada, pakai --force untuk menimpa)" % MASK_TEST_PATH)
		return
	var root := Node2D.new()
	root.name = "TerrainMaskTest"
	var index := 0
	for family in FAMILY_SOURCES:
		var offset := index * 14
		var fg := _pattern_foreground(TEST_PATTERN)
		var layer := TileMapLayer.new()
		layer.name = "Panel_%s" % family.trim_prefix("ter_kampung_")
		layer.tile_set = load(TILESET_PATH) as TileSet
		layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		layer.scale = Vector2(0.5, 0.5)
		layer.position = Vector2(offset * 32, 0)
		# Paint every cell: foreground cells get their blob mask, background
		# cells get a fill so the panel is not transparent.
		for y in TEST_PATTERN.size():
			for x in TEST_PATTERN[0].length():
				var cell := Vector2i(x, y)
				if fg.has(cell):
					layer.set_cell(cell, int(FAMILY_SOURCES[family]), _pick(family, _mask(x, y, fg), cell))
				else:
					var variants: Array = lookups[family].get(0, [])
					if not variants.is_empty():
						layer.set_cell(cell, int(FAMILY_SOURCES[family]), variants[_variant_index(cell, variants.size())])
		root.add_child(layer)
		layer.owner = root
		index += 1
	var camera := Camera2D.new()
	camera.name = "Camera2D"
	camera.position = Vector2(20 * 16, 6 * 16)
	camera.zoom = Vector2(2, 2)
	root.add_child(camera)
	camera.owner = root
	_save(_pack(root), MASK_TEST_PATH)
	root.free()


# --- Benchmark V2 ----------------------------------------------------------

var path_cells := {}
var water_cells := {}
var plaza_cells := {}


func _layout() -> void:
	if ClassDB.class_exists("VvBuildVol2TestScenes"):
		var result: Dictionary = ClassDB.class_call_static("VvBuildVol2TestScenes", "layout", MAP_W, MAP_H)
		path_cells = result["path"]
		plaza_cells = result["plaza"]
		water_cells = result["water"]
		return
	_gd_layout()


func _build_benchmark_v2() -> void:
	if not force and ResourceLoader.exists(BENCHMARK_PATH):
		print("SKIP %s (sudah ada, pakai --force untuk menimpa)" % BENCHMARK_PATH)
		return
	var packed := load(BASE_BENCHMARK) as PackedScene
	if packed == null:
		push_error("Benchmark dasar tidak bisa dibaca")
		return
	var root := packed.instantiate() as Node2D
	var old_ground := root.get_node_or_null("Ground")
	if old_ground != null:
		root.remove_child(old_ground)
		old_ground.free()
	_layout()
	var grass := {}
	for y in MAP_H:
		for x in MAP_W:
			var cell := Vector2i(x, y)
			if not path_cells.has(cell) and not water_cells.has(cell):
				grass[cell] = true

	var ground := TileMapLayer.new()
	ground.name = "Ground"
	ground.tile_set = load(TILESET_PATH) as TileSet
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ground.scale = Vector2(0.5, 0.5)
	for y in MAP_H:
		for x in MAP_W:
			var cell := Vector2i(x, y)
			if water_cells.has(cell):
				ground.set_cell(cell, SOURCE_WATER, _pick("ter_kampung_water_shore", _mask(x, y, water_cells), cell))
			elif plaza_cells.has(cell):
				ground.set_cell(cell, SOURCE_STONE, _pick("ter_kampung_stone_path", _mask(x, y, plaza_cells), cell))
			elif path_cells.has(cell):
				ground.set_cell(cell, SOURCE_DIRT, dirt_tiles[_variant_index(cell, dirt_tiles.size())])
			else:
				ground.set_cell(cell, SOURCE_GRASS, _pick("ter_kampung_grass_blob", _mask(x, y, grass), cell))
	root.add_child(ground)
	ground.owner = root
	root.move_child(ground, 0)
	_save(_pack(root), BENCHMARK_PATH)
	root.free()


# --- Idle motion test ------------------------------------------------------

## Four party actors on a realistic grass backdrop, playing the new breathing
## idle at gameplay scale (0.55). The capture harness takes a burst of shots
## so both frames of the 4 fps loop can be compared in motion.
func _build_idle_test() -> void:
	if not force and ResourceLoader.exists(IDLE_TEST_PATH):
		print("SKIP %s (sudah ada, pakai --force untuk menimpa)" % IDLE_TEST_PATH)
		return
	var root := Node2D.new()
	root.name = "IdleMotionTest"
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color("4b7049")
	backdrop.position = Vector2(0, 0)
	backdrop.size = Vector2(640, 360)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(backdrop)
	backdrop.owner = root
	var actors := Node2D.new()
	actors.name = "Actors"
	actors.y_sort_enabled = true
	root.add_child(actors)
	actors.owner = root
	var packed := load(ACTOR_SCENE) as PackedScene
	for i in CHARACTERS.size():
		var character: String = CHARACTERS[i]
		var node := packed.instantiate()
		node.name = "Idle_%s" % character
		node.set("sprite_frames", load("%s/test_%s_frames.tres" % [FRAMES_DIR, character]))
		node.set("facing", "down")
		node.set("moving", false)
		(node as Node2D).position = Vector2(120 + i * 120, 200)
		actors.add_child(node)
		node.owner = root
	var camera := Camera2D.new()
	camera.name = "Camera2D"
	camera.position = Vector2(300, 160)
	camera.zoom = Vector2(3, 3)
	camera.position_smoothing_enabled = false
	root.add_child(camera)
	camera.owner = root
	_save(_pack(root), IDLE_TEST_PATH)
	root.free()


## --- Helper murni: Rust bila tersedia, fallback GDScript ---


func _mask_lookup(meta: Dictionary) -> Dictionary:
	if ClassDB.class_exists("VvBuildVol2TestScenes"):
		return ClassDB.class_call_static("VvBuildVol2TestScenes", "mask_lookup", meta)
	return _gd_mask_lookup(meta)


func _atlas_cells(meta: Dictionary) -> Array:
	if ClassDB.class_exists("VvBuildVol2TestScenes"):
		return ClassDB.class_call_static("VvBuildVol2TestScenes", "atlas_cells", meta)
	return _gd_atlas_cells(meta)


func _pattern_foreground(pattern: Array) -> Dictionary:
	if ClassDB.class_exists("VvBuildVol2TestScenes"):
		return ClassDB.class_call_static("VvBuildVol2TestScenes", "pattern_foreground", RustBridge.plain(pattern))
	return _gd_pattern_foreground(pattern)


func _mask(x: int, y: int, foreground: Dictionary) -> int:
	if ClassDB.class_exists("VvBuildVol2TestScenes"):
		return ClassDB.class_call_static("VvBuildVol2TestScenes", "mask", x, y, foreground)
	return _gd_mask(x, y, foreground)


func _variant_index(cell: Vector2i, variant_count: int) -> int:
	if ClassDB.class_exists("VvBuildVol2TestScenes"):
		return ClassDB.class_call_static("VvBuildVol2TestScenes", "variant_index", cell, variant_count)
	return _gd_variant_index(cell, variant_count)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_mask_lookup(meta: Dictionary) -> Dictionary:
	var by_mask := {}
	for entry in meta.get("tiles", []):
		var mask := int(entry["mask"])
		var atlas: Array = entry["atlas"]
		var list: Array = by_mask.get(mask, [])
		list.append(Vector2i(int(atlas[0]), int(atlas[1])))
		by_mask[mask] = list
	return by_mask


func _gd_atlas_cells(meta: Dictionary) -> Array:
	var cells: Array = []
	for entry in meta.get("tiles", []):
		var atlas: Array = entry["atlas"]
		cells.append(Vector2i(int(atlas[0]), int(atlas[1])))
	return cells


func _gd_pattern_foreground(pattern: Array) -> Dictionary:
	var fg := {}
	for y in pattern.size():
		var row: String = pattern[y]
		for x in row.length():
			if row[x] == "1":
				fg[Vector2i(x, y)] = true
	return fg


func _gd_mask(x: int, y: int, foreground: Dictionary) -> int:
	var n := foreground.has(Vector2i(x, y - 1))
	var e := foreground.has(Vector2i(x + 1, y))
	var s := foreground.has(Vector2i(x, y + 1))
	var w := foreground.has(Vector2i(x - 1, y))
	var ne := n and e and foreground.has(Vector2i(x + 1, y - 1))
	var se := e and s and foreground.has(Vector2i(x + 1, y + 1))
	var sw := s and w and foreground.has(Vector2i(x - 1, y + 1))
	var nw := w and n and foreground.has(Vector2i(x - 1, y - 1))
	var m := 0
	if n: m |= 1
	if ne: m |= 2
	if e: m |= 4
	if se: m |= 8
	if s: m |= 16
	if sw: m |= 32
	if w: m |= 64
	if nw: m |= 128
	return m


func _gd_variant_index(cell: Vector2i, variant_count: int) -> int:
	if variant_count <= 0:
		return 0
	return absi(hash(cell)) % variant_count


func _gd_blob(center: Vector2, radii: Vector2, wobble: float, phase: float, into: Dictionary) -> void:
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


func _gd_lane(from: Vector2, to: Vector2, width: float, into: Dictionary) -> void:
	var steps := int(from.distance_to(to) * 3.0) + 1
	for i in steps + 1:
		var point := from.lerp(to, float(i) / float(steps))
		for y in range(int(point.y - width), int(point.y + width) + 1):
			for x in range(int(point.x - width), int(point.x + width) + 1):
				if x < 0 or y < 0 or x >= MAP_W or y >= MAP_H:
					continue
				if Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(point) <= width:
					into[Vector2i(x, y)] = true


## Same layout masks as tools/build_kampung_benchmark.gd, so the two scenes
## are directly comparable at the same camera position.
func _gd_layout() -> void:
	for x in MAP_W:
		var center := 19.0 + sin(float(x) * 0.22) * 1.1
		var half := 1.4 + sin(float(x) * 0.13 + 1.0) * 0.5
		for y in range(int(round(center - half)), int(round(center + half)) + 1):
			path_cells[Vector2i(x, y)] = true
	_gd_blob(Vector2(25.5, 19.0), Vector2(7.5, 6.3), 0.10, 0.7, plaza_cells)
	for cell in plaza_cells:
		path_cells[cell] = true
	_gd_lane(Vector2(23.0, 24.0), Vector2(16.0, 29.5), 1.6, path_cells)
	_gd_lane(Vector2(9.5, 14.0), Vector2(9.5, 18.5), 1.2, path_cells)
	_gd_lane(Vector2(38.0, 13.5), Vector2(38.0, 18.5), 1.2, path_cells)
	_gd_blob(Vector2(9.0, 29.5), Vector2(5.4, 4.2), 0.12, 2.1, water_cells)


# --- Helpers ---------------------------------------------------------------

func _pack(root: Node) -> PackedScene:
	var packed := PackedScene.new()
	if packed.pack(root) != OK:
		push_error("Gagal pack scene")
	return packed


func _save(packed: PackedScene, path: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var err := ResourceSaver.save(packed, path)
	if err != OK:
		push_error("Gagal menyimpan %s (err %d)" % [path, err])
	else:
		print("SAVED %s" % path)

extends SceneTree
## Build isolated, editable terrain benchmarks for the Vol.3 regional atlases.
##
##   godot --headless --path . -s tools/build_vol3_terrain_benchmark.gd
##   godot --headless --path . -s tools/build_vol3_terrain_benchmark.gd -- --force
##
## Outputs:
##   assets/world/terrain/vol3_<family>_tileset.tres
##       TileSet with the pack's 47 mask cells and real terrain peering bits.
##   scenes/world/benchmark/Vol3Terrain<Family>.tscn
##       TileMapLayer painted through Godot's terrain matcher (blob with a
##       hole, a 1-tile path, diagonal contact) plus a mask gallery row.
##       Collision is intentionally absent: these are ground materials and
##       the game's collision stays authoritative.
##
## Mask mapping from the pack metadata: N=1 NE=2 E=4 SE=8 S=16 SW=32 W=64 NW=128.
## Existing output is skipped unless --force is passed. No mirror padding.
##
## Port ke Rust (gdext): pemetaan mask ke sel atlas, uji bit peering dan
## daftar sel shape dihitung VvBuildVol3TerrainBenchmark bila ekstensi
## dimuat; jika tidak, metode jatuh ke implementasi GDScript asli (_gd_).

const PACK := "res://assets/source/vector_valley_pack_vol3_combat_p0/terrain"
const TILESET_DIR := "res://assets/world/terrain"
const SCENE_DIR := "res://scenes/world/benchmark"
const TILE := 32
const FAMILIES := {
	"ForestGrass": "ter_forest_grass_blob",
	"ForestWater": "ter_forest_water_shore",
	"DungeonWall": "ter_dungeon_wall_blob",
	"InteriorWood": "ter_interior_wood_blob",
}
## Godot peering bit -> the mask bits (cardinal, corner) that enable it.
const MASK_N := 1
const MASK_NE := 2
const MASK_E := 4
const MASK_SE := 8
const MASK_S := 16
const MASK_SW := 32
const MASK_W := 64
const MASK_NW := 128

var force := false


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--force":
			force = true
	for family in FAMILIES:
		_build(family)
	quit(0)


func _build(family: String) -> void:
	var base: String = FAMILIES[family]
	var tileset_path := "%s/vol3_%s_tileset.tres" % [TILESET_DIR, base.trim_prefix("ter_")]
	var scene_path := "%s/Vol3Terrain%s.tscn" % [SCENE_DIR, family]
	if not force and ResourceLoader.exists(tileset_path) and ResourceLoader.exists(scene_path):
		print("SKIP %s (sudah ada, pakai --force)" % family)
		return
	var meta := _load_json("%s/%s.json" % [PACK, base])
	if meta.is_empty():
		return
	var texture := load("%s/%s.png" % [PACK, base]) as Texture2D
	if texture == null:
		push_error("Atlas terrain tidak ditemukan: " + base)
		return
	var cells: Dictionary = _mask_cells(meta["mask_to_cell"])

	var tileset := TileSet.new()
	tileset.tile_size = Vector2i(TILE, TILE)
	tileset.add_terrain_set()
	tileset.set_terrain_set_mode(0, TileSet.TERRAIN_MODE_MATCH_CORNERS_AND_SIDES)
	var source := TileSetAtlasSource.new()
	source.texture = texture
	source.texture_region_size = Vector2i(TILE, TILE)
	for mask in cells:
		var cell: Vector2i = cells[mask]
		source.create_tile(cell)
		var data := source.get_tile_data(cell, 0)
		data.terrain_set = 0
		data.terrain = 0
		_peering(data, mask, TileSet.CELL_NEIGHBOR_TOP_SIDE, MASK_N)
		_peering(data, mask, TileSet.CELL_NEIGHBOR_RIGHT_SIDE, MASK_E)
		_peering(data, mask, TileSet.CELL_NEIGHBOR_BOTTOM_SIDE, MASK_S)
		_peering(data, mask, TileSet.CELL_NEIGHBOR_LEFT_SIDE, MASK_W)
		_peering(data, mask, TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER, MASK_NE)
		_peering(data, mask, TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER, MASK_SE)
		_peering(data, mask, TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER, MASK_SW)
		_peering(data, mask, TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER, MASK_NW)
	tileset.add_source(source, 0)
	_save(tileset, tileset_path)

	var root := Node2D.new()
	root.name = "Vol3Terrain" + family
	var layer := TileMapLayer.new()
	layer.name = "Ground"
	layer.tile_set = tileset
	layer.scale = Vector2(0.5, 0.5)
	root.add_child(layer)
	layer.owner = root
	# Terrain-painted shapes: a blob with a hole, a 1-tile path and a diagonal
	# contact. Godot picks the tile for every cell from its neighbours.
	var shape: Array[Vector2i] = []
	shape.assign(_shape_cells())
	layer.set_cells_terrain_connect(shape, 0, 0, false)

	# Mask gallery: every supplied mask cell in a row, for seam inspection.
	var gallery := TileMapLayer.new()
	gallery.name = "MaskGallery"
	gallery.tile_set = tileset
	gallery.scale = Vector2(0.5, 0.5)
	gallery.position = Vector2(0, 12 * TILE)
	root.add_child(gallery)
	gallery.owner = root
	var index := 0
	for mask in cells:
		gallery.set_cell(Vector2i(index, 0), 0, cells[mask])
		index += 1

	var camera := Camera2D.new()
	camera.name = "Camera2D"
	camera.position = _camera_position(TILE)
	camera.zoom = Vector2(3, 3)
	root.add_child(camera)
	camera.owner = root
	_save_scene(root, scene_path)


## --- Helper murni: Rust bila tersedia, fallback GDScript ---


func _peering(data: TileData, mask: int, bit: int, flag: int) -> void:
	if _mask_has(mask, flag):
		data.set_terrain_peering_bit(bit, 0)


func _mask_cells(mask_to_cell: Dictionary) -> Dictionary:
	if ClassDB.class_exists("VvBuildVol3TerrainBenchmark"):
		return ClassDB.class_call_static("VvBuildVol3TerrainBenchmark", "mask_cells", mask_to_cell)
	return _gd_mask_cells(mask_to_cell)


func _mask_has(mask: int, flag: int) -> bool:
	if ClassDB.class_exists("VvBuildVol3TerrainBenchmark"):
		return ClassDB.class_call_static("VvBuildVol3TerrainBenchmark", "mask_has", mask, flag)
	return _gd_mask_has(mask, flag)


func _shape_cells() -> Array:
	if ClassDB.class_exists("VvBuildVol3TerrainBenchmark"):
		return ClassDB.class_call_static("VvBuildVol3TerrainBenchmark", "shape_cells")
	return _gd_shape_cells()


func _camera_position(tile: int) -> Vector2:
	if ClassDB.class_exists("VvBuildVol3TerrainBenchmark"):
		return ClassDB.class_call_static("VvBuildVol3TerrainBenchmark", "camera_position", tile)
	return _gd_camera_position(tile)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_mask_cells(mask_to_cell: Dictionary) -> Dictionary:
	var cells := {}
	for key in mask_to_cell:
		cells[int(key)] = Vector2i(int(mask_to_cell[key][0]), int(mask_to_cell[key][1]))
	return cells


func _gd_mask_has(mask: int, flag: int) -> bool:
	return mask & flag != 0


func _gd_shape_cells() -> Array:
	var shape: Array = []
	for y in range(2, 9):
		for x in range(2, 12):
			if x >= 5 and x <= 8 and y >= 4 and y <= 6:
				continue  # hole
			shape.append(Vector2i(x, y))
	for x in range(12, 18):
		shape.append(Vector2i(x, 5))  # narrow path
	shape.append(Vector2i(14, 6))
	shape.append(Vector2i(15, 7))  # diagonal contact
	return shape


func _gd_camera_position(tile: int) -> Vector2:
	return Vector2(9 * tile, 9 * tile) * 0.5


func _save(resource: Resource, path: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var err := ResourceSaver.save(resource, path)
	if err != OK:
		push_error("Gagal menyimpan %s (err %d)" % [path, err])
	else:
		print("SAVED %s" % path)


func _save_scene(root: Node, path: String) -> void:
	var packed := PackedScene.new()
	if packed.pack(root) != OK:
		push_error("Gagal pack scene: " + path)
		root.free()
		return
	_save(packed, path)
	root.free()


func _load_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("JSON tidak bisa dibaca: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}

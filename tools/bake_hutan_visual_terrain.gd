extends SceneTree
## Bake the Vol.3 forest visual terrain into the playable Hutan Titik region.
##
##   godot --headless --path . -s tools/bake_hutan_visual_terrain.gd
##   godot --headless --path . -s tools/bake_hutan_visual_terrain.gd -- --force
##
## Adds a `VisualTerrain` TileMapLayer painted from the legacy map contract
## with the Vol.3 forest 47-mask atlases (forest grass + forest water shore).
## The legacy `Terrain` and `Water` layers stay untouched as the collision
## source, so portals, NPCs, encounters, quests, puzzles and saves keep
## working; the runtime only draws the new layer above them.
##
## Road cells are left empty so the legacy path stays visible. Without --force
## an existing VisualTerrain is skipped: the saved scene is authoritative.
##
## Port ke Rust (gdext): VvBakeHutanVisualTerrain memegang logika murni (mask
## blob 8-tetangga dan pemilihan varian atlas; hash(cell) Godot tetap di sini
## agar kedua jalur memilih varian yang sama). Skrip ini tetap memegang
## TileSet/TileMapLayer dan pembacaan metadata JSON; tanpa ekstensi fungsi
## jatuh ke implementasi GDScript asli (_gd_).

const REGION_PATH := "res://scenes/world/regions/Hutan.tscn"
const TILESET_PATH := "res://assets/world/terrain/vol3_hutan_tileset.tres"
const GRASS_TILESET := "res://assets/world/terrain/vol3_forest_grass_blob_tileset.tres"
const WATER_TILESET := "res://assets/world/terrain/vol3_forest_water_shore_tileset.tres"
const FILLS_ATLAS := "res://assets/source/vector_valley_pack_vol3_combat_p0/terrain/ter_regional_fills.png"
## Vol.7B dirt-over-grass path transitions (47 masks x 3 variants).
const PATH_PACK := "res://assets/source/vector_valley_pack_vol7b_forest_path"
const PATH_ATLAS := "res://assets/world/terrain/pack/ter_forest_dirt_path_blob.png"
const PACK := "res://assets/source/vector_valley_pack_vol3_combat_p0/terrain"
const MAP_INDEX := 1

const SOURCE_GRASS := 0
const SOURCE_WATER := 1
const SOURCE_FILL := 2
const SOURCE_PATH := 3
## ter_regional_fills material used for forest paths (verified visually: the
## brown soil tile; the others are grass, water and masonry/wood).
const FOREST_DIRT := Vector2i(1, 0)

const WATER_TILE := 6
const ROAD_TILE := 5

const WorldDefs = preload("res://scripts/world/world_defs.gd")

var lookups := {}
var path_variants := {}
var map_w := 0
var map_h := 0


func _init() -> void:
	var force := false
	for arg in OS.get_cmdline_user_args():
		if arg == "--force":
			force = true
	var packed := load(REGION_PATH) as PackedScene
	if packed == null:
		push_error("Region scene tidak bisa dibaca: " + REGION_PATH)
		quit(1)
		return
	var root := packed.instantiate() as Node2D
	if root.get_node_or_null("VisualTerrain") != null:
		if not force:
			print("SKIP %s: sudah punya VisualTerrain (pakai --force untuk menimpa)" % REGION_PATH)
			root.free()
			quit(0)
			return
		var old := root.get_node("VisualTerrain")
		root.remove_child(old)
		old.free()

	_load_lookups()
	var tileset := _build_tileset()
	var defs := WorldDefs.new()
	var map: Dictionary = defs.map_def(MAP_INDEX)
	var w := int(map.get("w", 0))
	var h := int(map.get("h", 0))
	map_w = w
	map_h = h
	var tiles: Array = map.get("tiles", [])
	if w <= 0 or h <= 0 or tiles.size() != w * h:
		push_error("Kontrak map %d tidak lengkap" % MAP_INDEX)
		root.free()
		quit(1)
		return

	var water := {}
	var road := {}
	var grass := {}
	for y in h:
		for x in w:
			var cell := Vector2i(x, y)
			var id := int(tiles[y * w + x])
			if id == WATER_TILE:
				water[cell] = true
			elif id == ROAD_TILE:
				road[cell] = true
			else:
				grass[cell] = true

	var layer := TileMapLayer.new()
	layer.name = "VisualTerrain"
	layer.tile_set = tileset
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.scale = Vector2(0.5, 0.5)
	for y in h:
		for x in w:
			var cell := Vector2i(x, y)
			if water.has(cell):
				layer.set_cell(cell, SOURCE_WATER, _pick("ter_forest_water_shore", _mask(x, y, water), cell))
			elif road.has(cell):
				layer.set_cell(cell, SOURCE_PATH, _pick_path(_mask(x, y, road), cell))
			else:
				layer.set_cell(cell, SOURCE_GRASS, _pick("ter_forest_grass_blob", _mask(x, y, grass), cell))

	root.add_child(layer)
	layer.owner = root
	var water_layer := root.get_node_or_null("Water")
	var insert_at := water_layer.get_index() + 1 if water_layer != null else 1
	root.move_child(layer, insert_at)

	var out := PackedScene.new()
	if out.pack(root) != OK:
		push_error("Gagal pack region")
		root.free()
		quit(1)
		return
	var err := ResourceSaver.save(out, REGION_PATH)
	root.free()
	if err != OK:
		push_error("Gagal menyimpan %s (err %d)" % [REGION_PATH, err])
		quit(1)
		return
	print("BAKED %s: VisualTerrain %dx%d" % [REGION_PATH, w, h])
	quit(0)


## One TileSet with the grass atlas (source 0) and the water shore atlas
## (source 1), saved so the region scene references a real editable resource.
func _build_tileset() -> TileSet:
	var grass_set := load(GRASS_TILESET) as TileSet
	var water_set := load(WATER_TILESET) as TileSet
	var tileset := TileSet.new()
	tileset.tile_size = Vector2i(32, 32)
	# The sources carry terrain peering bits from their benchmark TileSets; the
	# combined set must declare the same terrain set or TileData is invalid.
	tileset.add_terrain_set()
	tileset.add_terrain(0)
	tileset.set_terrain_set_mode(0, TileSet.TERRAIN_MODE_MATCH_CORNERS_AND_SIDES)
	var grass_source := grass_set.get_source(0) as TileSetAtlasSource
	var water_source := water_set.get_source(0) as TileSetAtlasSource
	tileset.add_source(grass_source.duplicate(), SOURCE_GRASS)
	tileset.add_source(water_source.duplicate(), SOURCE_WATER)
	var fills := TileSetAtlasSource.new()
	fills.texture = load(FILLS_ATLAS) as Texture2D
	fills.texture_region_size = Vector2i(32, 32)
	for i in 7:
		fills.create_tile(Vector2i(i, 0))
	tileset.add_source(fills, SOURCE_FILL)
	var path_source := TileSetAtlasSource.new()
	path_source.texture = load(PATH_ATLAS) as Texture2D
	path_source.texture_region_size = Vector2i(32, 32)
	for mask in path_variants:
		for cell in path_variants[mask]:
			if path_source.has_tile(cell):
				continue
			path_source.create_tile(cell)
	tileset.add_source(path_source, SOURCE_PATH)
	var err := ResourceSaver.save(tileset, TILESET_PATH)
	if err != OK:
		push_error("Gagal menyimpan tileset Hutan (err %d)" % err)
	return tileset


func _load_lookups() -> void:
	for family in ["ter_forest_grass_blob", "ter_forest_water_shore"]:
		var meta := _json("%s/%s.json" % [PACK, family])
		var by_mask := {}
		for mask in meta.get("mask_to_cell", {}):
			var atlas: Array = meta["mask_to_cell"][mask]
			by_mask[int(mask)] = [Vector2i(int(atlas[0]), int(atlas[1]))]
		lookups[family] = by_mask
	var path_meta := _json("%s/terrain/ter_forest_dirt_path_blob.json" % PATH_PACK)
	for mask in path_meta.get("mask_to_variants", {}):
		var cells: Array = []
		for atlas in path_meta["mask_to_variants"][mask]:
			cells.append(Vector2i(int(atlas[0]), int(atlas[1])))
		path_variants[int(mask)] = cells


func _json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("JSON tidak bisa dibaca: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}


## --- Delegasi Rust + implementasi GDScript asli (fallback) ---


func _pick_path(mask: int, cell: Vector2i) -> Vector2i:
	if ClassDB.class_exists("VvBakeHutanVisualTerrain"):
		var picked: Vector2i = ClassDB.class_call_static("VvBakeHutanVisualTerrain", "pick", path_variants, mask, absi(hash(cell)))
		if picked == Vector2i(-1, -1):
			push_error("Mask %d tidak ada di path atlas" % mask)
			return Vector2i.ZERO
		return picked
	return _gd_pick_path(mask, cell)


func _pick(family: String, mask: int, _cell: Vector2i) -> Vector2i:
	if ClassDB.class_exists("VvBakeHutanVisualTerrain"):
		var picked: Vector2i = ClassDB.class_call_static("VvBakeHutanVisualTerrain", "pick_first", lookups[family], mask)
		if picked == Vector2i(-1, -1):
			push_error("Mask %d tidak ada di %s" % [mask, family])
			return Vector2i.ZERO
		return picked
	return _gd_pick(family, mask, _cell)


## 8-neighbor blob mask; diagonals only count when both adjacent cardinals do.
## Cells outside the map count as background so region edges get a border.
func _mask(x: int, y: int, foreground: Dictionary) -> int:
	if ClassDB.class_exists("VvBakeHutanVisualTerrain"):
		return ClassDB.class_call_static("VvBakeHutanVisualTerrain", "mask", x, y, foreground)
	return _gd_mask(x, y, foreground)


func _gd_pick_path(mask: int, cell: Vector2i) -> Vector2i:
	var variants: Array = path_variants.get(mask, [])
	if variants.is_empty():
		push_error("Mask %d tidak ada di path atlas" % mask)
		return Vector2i.ZERO
	return variants[absi(hash(cell)) % variants.size()]


func _gd_pick(family: String, mask: int, _cell: Vector2i) -> Vector2i:
	var variants: Array = lookups[family].get(mask, [])
	if variants.is_empty():
		push_error("Mask %d tidak ada di %s" % [mask, family])
		return Vector2i.ZERO
	return variants[0]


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

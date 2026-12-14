extends SceneTree
## Drift guard for the terrain rendering chain: the saved editor TileSet, the
## WorldArt atlas constants and maps.json must agree, or tiles silently stop
## drawing (or the water animation overwrites base terrain).
##
## Run: godot --headless --path . -s tests/world/run_terrain_tileset_tests.gd

const WorldDefs = preload("res://scripts/world/world_defs.gd")
const WorldArt = preload("res://scripts/world/world_art.gd")
const Visuals = preload("res://scripts/world/world_visuals.gd")
const RustBridge = preload("res://core/rust_bridge.gd")

const TILESET_PATH := "res://assets/world/terrain/terrain_tileset.tres"

var passed := 0
var failed := 0


func _init() -> void:
	_check(ResourceLoader.exists(TILESET_PATH), "saved terrain tileset exists")
	if ResourceLoader.exists(TILESET_PATH):
		_test_saved_tileset()
	_test_map_ids_fit_atlas()
	print("")
	print("TERRAIN TILESET TESTS: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _check(cond: bool, what: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("FAIL [terrain-tileset] " + what)


func _test_saved_tileset() -> void:
	var ts := load(TILESET_PATH) as TileSet
	_check(ts != null, "saved terrain tileset loads")
	if ts == null:
		return
	_check(ts.tile_size == Vector2i(32, 32), "tile size is 32")
	_check(ts.get_source_count() == 1, "exactly one atlas source")
	var src := ts.get_source(0) as TileSetAtlasSource
	_check(src != null, "source is a TileSetAtlasSource")
	if src == null:
		return
	_check(src.texture != null and src.texture.resource_path == Visuals.TERRAIN, "atlas uses terrain-v2.png")
	_check(src.texture_region_size == Vector2i(32, 32), "atlas region is 32x32")
	_check(src.get_atlas_grid_size() == Vector2i(WorldArt.TERRAIN_V2_COLS, WorldArt.TERRAIN_V2_ROWS),
		"atlas grid matches WorldArt constants (%dx%d)" % [WorldArt.TERRAIN_V2_COLS, WorldArt.TERRAIN_V2_ROWS])
	# Water owns its animation in the TileSet now (the runtime no longer rewrites
	# cells), so every shade row must animate all frames.
	for y in WorldArt.TERRAIN_V2_ROWS:
		var base := _water_base_tile(y)
		_check(src.has_tile(base), "water row %d has the animated base tile" % y)
		_check(src.get_tile_animation_frames_count(base) == WorldArt.WATER_FRAMES,
			"water row %d animates %d frames" % [y, WorldArt.WATER_FRAMES])
		for frame in WorldArt.WATER_FRAMES:
			_check(src.get_tile_animation_frame_duration(base, frame) > 0.0,
				"water row %d frame %d has a duration" % [y, frame])


## Every tile id a map asks for must stay in the base columns (water frames own
## the last columns), and the per-map shade row must fit the atlas rows.
func _test_map_ids_fit_atlas() -> void:
	var defs := WorldDefs.new()
	var base_columns := _base_columns()
	var max_id := 0
	var max_row := 0
	for map_index in defs.map_count():
		var d: Dictionary = defs.map_def(map_index)
		max_id = maxi(max_id, _max_tile_id(d.get("tiles", [])))
		max_row = maxi(max_row, _shade_max_row(map_index))
	_check(max_id < base_columns, "map tile ids stay in base columns (max %d < %d)" % [max_id, base_columns])
	_check(max_row < WorldArt.TERRAIN_V2_ROWS, "per-map shade rows fit the atlas (max %d < %d)" % [max_row, WorldArt.TERRAIN_V2_ROWS])


## --- Shim Rust (VvRunTerrainTilesetTests) + fallback GDScript asli ---
##
## Semua _check dan nilai golden tetap di file ini. WorldArt tetap pemilik
## konstanta; helper hanya memindahkan aritmetika murni ke Rust.


func _base_columns() -> int:
	if ClassDB.class_exists("VvRunTerrainTilesetTests"):
		return ClassDB.class_call_static("VvRunTerrainTilesetTests", "base_columns", WorldArt.TERRAIN_V2_COLS, WorldArt.WATER_FRAMES)
	return _gd_base_columns()


func _gd_base_columns() -> int:
	return WorldArt.TERRAIN_V2_COLS - WorldArt.WATER_FRAMES


func _max_tile_id(values: Array) -> int:
	if ClassDB.class_exists("VvRunTerrainTilesetTests"):
		return ClassDB.class_call_static("VvRunTerrainTilesetTests", "max_tile_id", RustBridge.plain(values))
	return _gd_max_tile_id(values)


func _gd_max_tile_id(values: Array) -> int:
	var max_id := 0
	for value in values:
		max_id = maxi(max_id, int(value))
	return max_id


func _shade_max_row(map_index: int) -> int:
	if ClassDB.class_exists("VvRunTerrainTilesetTests"):
		return ClassDB.class_call_static("VvRunTerrainTilesetTests", "shade_max_row", map_index)
	return _gd_shade_max_row(map_index)


func _gd_shade_max_row(map_index: int) -> int:
	return map_index * 8 + 7


func _water_base_tile(row: int) -> Vector2i:
	if ClassDB.class_exists("VvRunTerrainTilesetTests"):
		return ClassDB.class_call_static("VvRunTerrainTilesetTests", "water_base_tile", row, WorldArt.water_column(0))
	return _gd_water_base_tile(row)


func _gd_water_base_tile(row: int) -> Vector2i:
	return Vector2i(WorldArt.water_column(0), row)

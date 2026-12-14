extends SceneTree
## Structural guard for editor-authored region terrain.
##
## After the editor-first refactor each region scene owns its map as painted
## TileMapLayer cells (Terrain + Water). This runner checks they stay usable
## no matter how the developer paints:
##   - every region scene has both layers with the shared saved TileSet;
##   - cells are unique, inside the authored map bounds and covered completely;
##   - every atlas coordinate exists in the TileSet;
##   - Terrain only uses base columns and Water only the animated water columns.
##
## It deliberately does NOT compare against maps.json: editing the scene is the
## point, and the legacy contract stays covered by the world suite.
##
## Run: godot --headless --path . -s tests/world/run_region_terrain_tests.gd

const RegionLayout = preload("res://scripts/world/region_layout.gd")
const WorldDefs = preload("res://scripts/world/world_defs.gd")
const WorldArt = preload("res://scripts/world/world_art.gd")
const RustBridge = preload("res://core/rust_bridge.gd")

const TILESET_PATH := "res://assets/world/terrain/terrain_tileset.tres"

var passed := 0
var failed := 0


func _init() -> void:
	var tileset := load(TILESET_PATH) as TileSet
	_check(tileset != null, "saved TileSet loads")
	if tileset == null:
		_finish()
		return
	var src := tileset.get_source(0) as TileSetAtlasSource
	_check(src != null, "TileSet has an atlas source")
	if src == null:
		_finish()
		return
	var grid := src.get_atlas_grid_size()
	var defs := WorldDefs.new()
	var base_columns := WorldArt.TERRAIN_V2_COLS - WorldArt.WATER_FRAMES
	for map_index in RegionLayout.REGION_SCENES:
		var path := str(RegionLayout.REGION_SCENES[map_index])
		var packed := load(path) as PackedScene
		_check(packed != null, "region %d scene loads" % map_index)
		if packed == null:
			continue
		var root := packed.instantiate()
		var terrain := root.get_node_or_null("Terrain") as TileMapLayer
		var water := root.get_node_or_null("Water") as TileMapLayer
		_check(terrain != null, "region %d has Terrain TileMapLayer" % map_index)
		_check(water != null, "region %d has Water TileMapLayer" % map_index)
		var d: Dictionary = defs.map_def(map_index)
		var w := int(d.get("w", 0))
		var h := int(d.get("h", 0))
		var seen := {}
		for layer in [terrain, water]:
			if layer == null:
				continue
			var typed := layer as TileMapLayer
			_check(typed.tile_set == tileset, "region %d layer uses the saved TileSet" % map_index)
			var is_water: bool = typed == water
			var cells: Array = typed.get_used_cells()
			var atlases: Array = []
			for cell in cells:
				atlases.append(typed.get_cell_atlas_coords(cell))
			var scan: Dictionary = _scan_layer(RustBridge.plain(cells), atlases, seen, w, h, grid, base_columns, is_water)
			seen = scan["seen"]
			for entry in scan["results"]:
				var cell: Vector2i = entry["cell"]
				_check(bool(entry["unique"]), "region %d cell %s is unique" % [map_index, str(cell)])
				_check(bool(entry["inside"]), "region %d cell %s is inside the map" % [map_index, str(cell)])
				_check(bool(entry["in_grid"]), "region %d cell %s atlas %s exists" % [map_index, str(cell), str(entry["atlas"])])
				if is_water:
					_check(bool(entry["column_ok"]), "region %d water cell uses the animated water tile" % map_index)
				else:
					_check(bool(entry["column_ok"]), "region %d terrain cell uses a base column" % map_index)
		_check(seen.size() == w * h, "region %d covers all %d cells" % [map_index, w * h])
		root.free()
	_finish()


## Cell scan per layer: uniqueness across both layers, map/atlas bounds and the
## base/water column rule. The per-cell booleans feed the checks above; the
## actual scan runs in Rust when the extension is loaded.
func _scan_layer(cells: Array, atlases: Array, seen: Dictionary, w: int, h: int, grid: Vector2i, base_columns: int, is_water: bool) -> Dictionary:
	if ClassDB.class_exists("VvRunRegionTerrainTests"):
		return ClassDB.class_call_static("VvRunRegionTerrainTests", "scan_layer", cells, atlases, seen, w, h, grid, base_columns, is_water)
	return _gd_scan_layer(cells, atlases, seen, w, h, grid, base_columns, is_water)


func _gd_scan_layer(cells: Array, atlases: Array, seen: Dictionary, w: int, h: int, grid: Vector2i, base_columns: int, is_water: bool) -> Dictionary:
	var results: Array = []
	for i in cells.size():
		var cell: Vector2i = cells[i]
		var atlas: Vector2i = atlases[i]
		var unique: bool = not seen.has(cell)
		seen[cell] = true
		var inside: bool = cell.x >= 0 and cell.y >= 0 and cell.x < w and cell.y < h
		var in_grid: bool = atlas.x >= 0 and atlas.y >= 0 and atlas.x < grid.x and atlas.y < grid.y
		var column_ok: bool = (atlas.x == base_columns) if is_water else (atlas.x < base_columns)
		results.append({"cell": cell, "atlas": atlas, "unique": unique, "inside": inside, "in_grid": in_grid, "column_ok": column_ok})
	return {"results": results, "seen": seen}


func _finish() -> void:
	print("")
	print("REGION TERRAIN TESTS: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _check(cond: bool, what: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("FAIL [region-terrain] " + what)

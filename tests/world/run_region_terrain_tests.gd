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
			for cell in typed.get_used_cells():
				_check(not seen.has(cell), "region %d cell %s is unique" % [map_index, str(cell)])
				seen[cell] = true
				_check(cell.x >= 0 and cell.y >= 0 and cell.x < w and cell.y < h,
					"region %d cell %s is inside the map" % [map_index, str(cell)])
				var atlas: Vector2i = typed.get_cell_atlas_coords(cell)
				_check(atlas.x >= 0 and atlas.y >= 0 and atlas.x < grid.x and atlas.y < grid.y,
					"region %d cell %s atlas %s exists" % [map_index, str(cell), str(atlas)])
				if is_water:
					_check(atlas.x == base_columns, "region %d water cell uses the animated water tile" % map_index)
				else:
					_check(atlas.x < base_columns, "region %d terrain cell uses a base column" % map_index)
		_check(seen.size() == w * h, "region %d covers all %d cells" % [map_index, w * h])
		root.free()
	_finish()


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

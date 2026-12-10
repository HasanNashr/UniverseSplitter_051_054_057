extends SceneTree
## Regenerate the terrain TileSet resource used by the world view and editor.
## Run from the repo root:
##   godot --headless --path . -s tools/build_terrain_tileset.gd
##
## Keep this in sync with scripts/world/world_view.gd (_make_tileset): the
## runtime loads the saved resource first and only rebuilds in code when it is
## missing or no longer matches the atlas/WorldArt constants. The world test
## suite guards that drift (tests/world/run_tests.gd, "terrain-tileset").

const Visuals = preload("res://scripts/world/world_visuals.gd")
const WorldArt = preload("res://scripts/world/world_art.gd")
const OUT_PATH := "res://assets/world/terrain/terrain_tileset.tres"


func _init() -> void:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(32, 32)
	var src := TileSetAtlasSource.new()
	src.texture = load(Visuals.TERRAIN)
	src.texture_region_size = Vector2i(32, 32)
	for y in WorldArt.TERRAIN_V2_ROWS:
		for x in WorldArt.TERRAIN_V2_COLS:
			src.create_tile(Vector2i(x, y))
	ts.add_source(src, 0)
	var err := ResourceSaver.save(ts, OUT_PATH)
	print("TERRAIN TILESET: saved %s (error=%d, tiles=%d)" % [OUT_PATH, err, WorldArt.TERRAIN_V2_COLS * WorldArt.TERRAIN_V2_ROWS])
	quit(0 if err == OK else 1)

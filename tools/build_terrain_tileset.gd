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
## Water frame timing used by the legacy runtime (3 fps).
const WATER_FRAME_SECONDS := 1.0 / 3.0


func _init() -> void:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(32, 32)
	var src := TileSetAtlasSource.new()
	src.texture = load(Visuals.TERRAIN)
	src.texture_region_size = Vector2i(32, 32)
	var base_columns := WorldArt.TERRAIN_V2_COLS - WorldArt.WATER_FRAMES
	for y in WorldArt.TERRAIN_V2_ROWS:
		for x in base_columns:
			src.create_tile(Vector2i(x, y))
		src.create_tile(Vector2i(WorldArt.water_column(0), y))
	# Water is one animated tile per shade row: the base column holds frame 0
	# and the frames live in the columns to its right, so the atlas layout is
	# unchanged while the animation is owned by the TileSet (editable in the
	# editor) instead of being rewritten by the runtime.
	for y in WorldArt.TERRAIN_V2_ROWS:
		var base := Vector2i(WorldArt.water_column(0), y)
		src.set_tile_animation_frames_count(base, WorldArt.WATER_FRAMES)
		for frame in WorldArt.WATER_FRAMES:
			src.set_tile_animation_frame_duration(base, frame, WATER_FRAME_SECONDS)
	ts.add_source(src, 0)
	var err := ResourceSaver.save(ts, OUT_PATH)
	print("TERRAIN TILESET: saved %s (error=%d, tiles=%d, water_frames=%d)" % [OUT_PATH, err, base_columns * WorldArt.TERRAIN_V2_ROWS, WorldArt.WATER_FRAMES])
	quit(0 if err == OK else 1)

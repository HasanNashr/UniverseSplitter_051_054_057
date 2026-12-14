extends SceneTree
## Bake the legacy map contract into editable region scenes.
##
## Adds (or replaces, only with --force) two TileMapLayer children to every
## region scene:
##   Terrain  every non-water cell, atlas (tile id, shade row)
##   Water    every water cell (id 6), atlas (animated frame 0, shade row)
## The shade row is the same hash world_view.gd used at runtime, so a fresh
## bake reproduces the previous visuals exactly. After baking, the scene is the
## authoring surface: WorldDefs reads its cells for collision and WorldView
## renders them, so edits made in the Godot editor are what the game runs.
##
## Run from the repo root:
##   godot --headless --path . -s tools/bake_region_terrain.gd
##   godot --headless --path . -s tools/bake_region_terrain.gd -- --region=Kampung
##   godot --headless --path . -s tools/bake_region_terrain.gd -- --force
##
## Without --force a region that already has Terrain/Water layers is skipped:
## generation never overwrites human-authored changes implicitly.
##
## Port ke Rust (gdext): perhitungan sel (atlas tile + shade row) dihitung
## VvBakeRegionTerrain bila ekstensi dimuat; jika tidak, jatuh ke
## implementasi GDScript asli (_gd_).

const WorldDefs = preload("res://scripts/world/world_defs.gd")
const WorldArt = preload("res://scripts/world/world_art.gd")
const RegionLayout = preload("res://scripts/world/region_layout.gd")
const RustBridge = preload("res://core/rust_bridge.gd")

const TILESET_PATH := "res://assets/world/terrain/terrain_tileset.tres"
const ART_SCALE := 2.0


func _init() -> void:
	var only := ""
	var force := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--region="):
			only = arg.substr("--region=".length())
		elif arg == "--force":
			force = true
	var tileset := load(TILESET_PATH) as TileSet
	if tileset == null:
		push_error("TileSet tidak bisa dibaca: " + TILESET_PATH)
		quit(1)
		return
	var defs := WorldDefs.new()
	var baked := 0
	for map_index in RegionLayout.REGION_SCENES:
		var path := str(RegionLayout.REGION_SCENES[map_index])
		if only != "" and path.get_file().get_basename() != only:
			continue
		if _bake(defs, int(map_index), path, tileset, force):
			baked += 1
	print("REGION TERRAIN BAKE: %d scene dibaked" % baked)
	quit(0)


func _bake(defs: RefCounted, map_index: int, path: String, tileset: TileSet, force: bool) -> bool:
	var packed := load(path) as PackedScene
	if packed == null:
		push_error("Region scene tidak bisa dibaca: " + path)
		return false
	var root := packed.instantiate()
	for child in root.get_children():
		if child is TileMapLayer and str(child.name) in ["Terrain", "Water"]:
			if not force:
				print("SKIP %s: sudah punya layer %s (pakai --force untuk menimpa)" % [path, str(child.name)])
				root.free()
				return false
	if force:
		for child in root.get_children():
			if child is TileMapLayer and str(child.name) in ["Terrain", "Water"]:
				root.remove_child(child)
				child.free()

	var d: Dictionary = defs.map_def(map_index)
	var w := int(d.get("w", 0))
	var h := int(d.get("h", 0))
	var tiles: Array = d.get("tiles", [])
	if w <= 0 or h <= 0 or tiles.size() != w * h:
		push_error("Kontrak map %d tidak lengkap" % map_index)
		root.free()
		return false

	var terrain := TileMapLayer.new()
	terrain.name = "Terrain"
	terrain.tile_set = tileset
	terrain.scale = Vector2.ONE / ART_SCALE
	terrain.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var water := TileMapLayer.new()
	water.name = "Water"
	water.tile_set = tileset
	water.scale = Vector2.ONE / ART_SCALE
	water.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	water.z_index = 1

	var water_cells := _paint_cells(terrain, water, tiles, w, h, map_index)

	root.add_child(terrain)
	terrain.owner = root
	root.add_child(water)
	water.owner = root
	root.move_child(terrain, 0)
	root.move_child(water, 1)

	var out := PackedScene.new()
	if out.pack(root) != OK:
		push_error("Gagal pack scene: " + path)
		root.free()
		return false
	var err := ResourceSaver.save(out, path)
	root.free()
	if err != OK:
		push_error("Gagal menyimpan %s (error %d)" % [path, err])
		return false
	print("BAKED %s: %d terrain + %d water cells" % [path, w * h - water_cells, water_cells])
	return true


func _paint_cells(terrain: TileMapLayer, water: TileMapLayer, tiles: Array, w: int, h: int, map_index: int) -> int:
	if ClassDB.class_exists("VvBakeRegionTerrain"):
		var plan: Dictionary = ClassDB.class_call_static("VvBakeRegionTerrain", "plan",
			RustBridge.plain(tiles), w, h, map_index, WorldArt.water_column(0))
		var planned_terrain: Dictionary = plan["terrain"]
		for cell in planned_terrain:
			terrain.set_cell(cell, 0, planned_terrain[cell])
		var planned_water: Dictionary = plan["water"]
		for cell in planned_water:
			water.set_cell(cell, 0, planned_water[cell])
		return int(plan["water_cells"])
	return _gd_paint_cells(terrain, water, tiles, w, h, map_index)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_paint_cells(terrain: TileMapLayer, water: TileMapLayer, tiles: Array, w: int, h: int, map_index: int) -> int:
	var water_cells := 0
	for ty in h:
		for tx in w:
			var cell := Vector2i(tx, ty)
			var id := int(tiles[ty * w + tx])
			var row := map_index * 8 + posmod(hash(cell), 8)
			if id == 6:
				water.set_cell(cell, 0, Vector2i(WorldArt.water_column(0), row))
				water_cells += 1
			else:
				terrain.set_cell(cell, 0, Vector2i(id, row))
	return water_cells

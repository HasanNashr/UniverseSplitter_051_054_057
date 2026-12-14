extends SceneTree
## Paint a sand shore ring around water in every region scene.
##
## Water used to end in a hard tile edge. For each water cell, the four
## orthogonal neighbours that are inside the map, not water and not solid
## (tree/water ids) get the sand tile from the same shade row. Collision does
## not change: every repainted cell was already walkable.
##
## Run from the repo root:
##   godot --headless --path . -s tools/bake_water_shores.gd
##   godot --headless --path . -s tools/bake_water_shores.gd -- --force
##
## Without --force a region whose root carries `water_shores_baked` is skipped:
## generation never overwrites human edits implicitly.
##
## Port ke Rust (gdext): pemilihan sel shore dihitung VvBakeWaterShores bila
## ekstensi dimuat; jika tidak, jatuh ke implementasi GDScript asli (_gd_).

const RegionLayout = preload("res://scripts/world/region_layout.gd")
const RustBridge = preload("res://core/rust_bridge.gd")

const SAND := 11
const SOLID_IDS := [1, 6]


func _init() -> void:
	var force := OS.get_cmdline_user_args().has("--force")
	var scenes := 0
	var cells := 0
	for map_index in RegionLayout.REGION_SCENES:
		var path := str(RegionLayout.REGION_SCENES[map_index])
		var painted := _bake(int(map_index), path, force)
		if painted > 0:
			scenes += 1
			cells += painted
	print("WATER SHORES BAKE: %d scene(s), %d cell(s)" % [scenes, cells])
	quit(0)


func _bake(map_index: int, path: String, force: bool) -> int:
	var packed := load(path) as PackedScene
	if packed == null:
		push_error("Region scene tidak bisa dibaca: " + path)
		return 0
	var root := packed.instantiate()
	if bool(root.get_meta("water_shores_baked", false)) and not force:
		print("SKIP %s: shore sudah dibaked (pakai --force untuk menimpa)" % path)
		root.free()
		return 0
	var terrain := root.get_node_or_null("Terrain") as TileMapLayer
	var water := root.get_node_or_null("Water") as TileMapLayer
	if terrain == null or water == null:
		push_error("Region %d tidak punya Terrain/Water" % map_index)
		root.free()
		return 0
	var targets := _shore_targets(terrain, water)
	for cell in targets:
		terrain.set_cell(cell, 0, Vector2i(SAND, int(targets[cell])))
	root.set_meta("water_shores_baked", true)
	var out := PackedScene.new()
	var err := out.pack(root)
	root.free()
	if err != OK:
		push_error("Gagal pack %s (error %d)" % [path, err])
		return 0
	err = ResourceSaver.save(out, path)
	if err != OK:
		push_error("Gagal simpan %s (error %d)" % [path, err])
		return 0
	print("BAKED %s: %d shore cell(s)" % [path, targets.size()])
	return targets.size()


func _shore_targets(terrain: TileMapLayer, water: TileMapLayer) -> Dictionary:
	if ClassDB.class_exists("VvBakeWaterShores"):
		var terrain_cells := {}
		for cell in terrain.get_used_cells():
			terrain_cells[cell] = terrain.get_cell_atlas_coords(cell)
		return ClassDB.class_call_static("VvBakeWaterShores", "shore_targets",
			RustBridge.plain(water.get_used_cells()), terrain_cells,
			RustBridge.plain(SOLID_IDS), [0, 4])
	return _gd_shore_targets(terrain, water)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_shore_targets(terrain: TileMapLayer, water: TileMapLayer) -> Dictionary:
	var water_cells := {}
	for cell in water.get_used_cells():
		water_cells[cell] = true
	var targets := {}
	for cell in water_cells:
		for offset in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var neighbour: Vector2i = cell + offset
			if water_cells.has(neighbour) or targets.has(neighbour):
				continue
			if terrain.get_cell_source_id(neighbour) == -1:
				continue
			var atlas := terrain.get_cell_atlas_coords(neighbour)
			if atlas.x in SOLID_IDS:
				continue
			# Only grassy ground becomes shore; paths, ice, cave floor and
			# existing sand keep their identity.
			if not (atlas.x in [0, 4]):
				continue
			targets[neighbour] = atlas.y
	return targets

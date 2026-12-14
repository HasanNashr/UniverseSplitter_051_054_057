extends SceneTree
## Bake the Vol.2 visual terrain into the playable Kampung region scene.
##
##   godot --headless --path . -s tools/bake_kampung_visual_terrain.gd
##   godot --headless --path . -s tools/bake_kampung_visual_terrain.gd -- --force
##
## Adds a `VisualTerrain` TileMapLayer painted from the legacy map contract
## with the Vol.2 47-mask terrain families. The legacy `Terrain` and `Water`
## layers stay untouched as the collision source, so portals, NPCs, quests,
## saves and educational mechanics keep working; the runtime only draws the
## new layer above them. Without --force an existing VisualTerrain is skipped:
## the saved scene is authoritative after baking.
##
## Port ke Rust (gdext): VvBakeKampungVisualTerrain memegang logika murni (mask
## blob 8-tetangga dan pemilihan varian atlas; hash(cell) Godot tetap di sini
## agar kedua jalur memilih varian yang sama). Skrip ini tetap memegang
## TileMapLayer dan pembacaan metadata JSON; tanpa ekstensi fungsi jatuh ke
## implementasi GDScript asli (_gd_).

const REGION_PATH := "res://scenes/world/regions/Kampung.tscn"
const TILESET_PATH := "res://assets/world/terrain/kampung_vol2_tileset.tres"
const PACK := "res://assets/source/vector_valley_pack_vol2"
const MAP_INDEX := 0

const SOURCE_GRASS := 0
const SOURCE_WATER := 1
const SOURCE_DIRT := 3

const WATER_TILE := 6
const ROAD_TILE := 5

const WorldDefs = preload("res://scripts/world/world_defs.gd")

var lookups := {}
var dirt_tiles: Array = []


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

	_load_metadata()
	var defs := WorldDefs.new()
	var map: Dictionary = defs.map_def(MAP_INDEX)
	var w := int(map.get("w", 0))
	var h := int(map.get("h", 0))
	var tiles: Array = map.get("tiles", [])
	if w <= 0 or h <= 0 or tiles.size() != w * h:
		push_error("Kontrak map %d tidak lengkap" % MAP_INDEX)
		root.free()
		quit(1)
		return

	var water := {}
	var solid_ground := {}
	for y in h:
		for x in w:
			var cell := Vector2i(x, y)
			if int(tiles[y * w + x]) == WATER_TILE:
				water[cell] = true
			else:
				solid_ground[cell] = true
	var road := {}
	for y in h:
		for x in w:
			if int(tiles[y * w + x]) == ROAD_TILE:
				road[Vector2i(x, y)] = true
	# Grass foreground: everything that is neither water nor the dirt road.
	var grass := {}
	for cell in solid_ground:
		if not road.has(cell):
			grass[cell] = true

	var layer := TileMapLayer.new()
	layer.name = "VisualTerrain"
	layer.tile_set = load(TILESET_PATH) as TileSet
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.scale = Vector2(0.5, 0.5)
	for y in h:
		for x in w:
			var cell := Vector2i(x, y)
			if water.has(cell):
				layer.set_cell(cell, SOURCE_WATER, _pick("ter_kampung_water_shore", _mask(x, y, water), cell))
			elif road.has(cell):
				layer.set_cell(cell, SOURCE_DIRT, _pick_dirt(cell))
			else:
				layer.set_cell(cell, SOURCE_GRASS, _pick("ter_kampung_grass_blob", _mask(x, y, grass), cell))

	root.add_child(layer)
	layer.owner = root
	# Draw after the legacy terrain/water layers but keep the collision layers
	# in front in the tree so a developer sees the source of truth first.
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


func _load_metadata() -> void:
	for family in ["ter_kampung_grass_blob", "ter_kampung_water_shore"]:
		var meta := _json("%s/terrain/%s.json" % [PACK, family])
		var by_mask := {}
		for entry in meta.get("tiles", []):
			var mask := int(entry["mask"])
			var atlas: Array = entry["atlas"]
			var list: Array = by_mask.get(mask, [])
			list.append(Vector2i(int(atlas[0]), int(atlas[1])))
			by_mask[mask] = list
		lookups[family] = by_mask
	var dirt := _json("%s/terrain/ter_kampung_dirt.json" % PACK)
	for entry in dirt.get("tiles", []):
		var atlas: Array = entry["atlas"]
		dirt_tiles.append(Vector2i(int(atlas[0]), int(atlas[1])))


func _json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("JSON tidak bisa dibaca: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}


## --- Delegasi Rust + implementasi GDScript asli (fallback) ---


func _pick_dirt(cell: Vector2i) -> Vector2i:
	if ClassDB.class_exists("VvBakeKampungVisualTerrain"):
		return ClassDB.class_call_static("VvBakeKampungVisualTerrain", "pick_list", dirt_tiles, absi(hash(cell)))
	return dirt_tiles[absi(hash(cell)) % dirt_tiles.size()]


func _pick(family: String, mask: int, cell: Vector2i) -> Vector2i:
	if ClassDB.class_exists("VvBakeKampungVisualTerrain"):
		var picked: Vector2i = ClassDB.class_call_static("VvBakeKampungVisualTerrain", "pick", lookups[family], mask, absi(hash(cell)))
		if picked == Vector2i(-1, -1):
			push_error("Mask %d tidak ada di %s" % [mask, family])
			return Vector2i.ZERO
		return picked
	return _gd_pick(family, mask, cell)


## 8-neighbor blob mask; diagonals only count when both adjacent cardinals do.
func _mask(x: int, y: int, foreground: Dictionary) -> int:
	if ClassDB.class_exists("VvBakeKampungVisualTerrain"):
		return ClassDB.class_call_static("VvBakeKampungVisualTerrain", "mask", x, y, foreground)
	return _gd_mask(x, y, foreground)


func _gd_pick(family: String, mask: int, cell: Vector2i) -> Vector2i:
	var variants: Array = lookups[family].get(mask, [])
	if variants.is_empty():
		push_error("Mask %d tidak ada di %s" % [mask, family])
		return Vector2i.ZERO
	return variants[absi(hash(cell)) % variants.size()]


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

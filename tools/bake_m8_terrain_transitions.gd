extends SceneTree
## Bake the M8-A regional transition overlays into a region's `VisualTerrain`
## layer (a sparse overlay TileMapLayer above the legacy terrain).
##
##   godot --headless --path . -s tools/bake_m8_terrain_transitions.gd
##   godot --headless --path . -s tools/bake_m8_terrain_transitions.gd -- --region=2 --force
##
## The legacy `Terrain`/`Water` layers stay the collision source: no tile id,
## collision, water/ice rule, portal, puzzle or progression data changes. The
## overlay is purely visual and is gated at runtime by DevelopmentPreview.
##
## The supplied atlases use a CUSTOM cardinal mask convention (N=1 E=2 S=4
## W=8), not Godot terrain peering bits. Each bank is a (host, neighbor)
## material pair; the fringe is painted on the HOST cell on the side where the
## NEIGHBOR sits. A diagonal patch is only used when the diagonal matches and
## neither adjacent cardinal side does. Material ids are resolved from the
## legacy tile legend (data/legacy/v1/maps.json) plus per-bank fill colour and
## adjacency analysis - see M8_BANKS below.
##
## Without --force an existing VisualTerrain is skipped: the saved scene is
## authoritative after a bake.
##
## Port ke Rust (gdext): VvBakeM8TerrainTransitions memegang logika murni
## (parse argumen, pemilihan tile mask kardinal/diagonal, sampling warna dan
## adaptasi palet). Skrip ini tetap memegang scene region, TileSet, metadata
## JSON dan IO gambar; tanpa ekstensi fungsi jatuh ke implementasi GDScript
## asli (_gd_).

const M8_DIR := "res://assets/world/terrain/m8"

## region map index -> authored scene, atlas, metadata and the resolved banks.
## banks: bank index -> [host tile id, neighbor tile id].
const M8_BANKS := {
	2: {
		"scene": "res://scenes/world/regions/Danau.tscn",
		"atlas": M8_DIR + "/danau_frozen_shore.png",
		"metadata": M8_DIR + "/danau_frozen_shore.json",
		"tileset": M8_DIR + "/danau_frozen_shore_tileset.tres",
		# bank0 water<-bank, bank1 water<-ice, bank2 ice<-bank, bank3 bank<-dry_bank
		"banks": {0: [6, 0], 1: [6, 2], 2: [2, 0]},
		"ambient": Color(0.894, 0.96, 1.0),
	},
	3: {
		"scene": "res://scenes/world/regions/GuaProyeksi.tscn",
		"atlas": M8_DIR + "/gua_rock_boundary.png",
		"metadata": M8_DIR + "/gua_rock_boundary.json",
		"tileset": M8_DIR + "/gua_rock_boundary_tileset.tres",
		# bank0 wall<-floor, bank1 wall<-damp_floor, bank2 floor<-damp_floor, bank3 rubble<-floor
		"banks": {0: [1, 2], 1: [1, 8], 2: [2, 8], 3: [8, 2]},
		"ambient": Color(0.863, 0.831, 0.949),
	},
	4: {
		"scene": "res://scenes/world/regions/Reruntuhan.tscn",
		"atlas": M8_DIR + "/reruntuhan_moss_stone.png",
		"metadata": M8_DIR + "/reruntuhan_moss_stone.json",
		"tileset": M8_DIR + "/reruntuhan_moss_stone_tileset.tres",
		# bank0 moss_floor<-aged_stone, bank1 dark_border<-moss_floor,
		# bank2 water<-aged_stone, bank3 water<-moss_floor
		"banks": {0: [8, 5], 1: [1, 8], 2: [6, 5], 3: [6, 8]},
		"ambient": Color(0.949, 0.91, 0.855),
	},
	5: {
		"scene": "res://scenes/world/regions/MenaraPrisma.tscn",
		"atlas": M8_DIR + "/menara_prism_floor.png",
		"metadata": M8_DIR + "/menara_prism_floor.json",
		"tileset": M8_DIR + "/menara_prism_floor_tileset.tres",
		# bank0 blue_floor<-grey_masonry, bank1 blue_floor<-sandstone,
		# bank2 dark_border<-blue_floor, bank3 grey_masonry<-sandstone
		"banks": {2: [1, 8]},
		"ambient": Color(0.914, 0.925, 1.0),
	},
	6: {
		"scene": "res://scenes/world/regions/Pasar.tscn",
		"atlas": M8_DIR + "/pasar_plaza_trim.png",
		"metadata": M8_DIR + "/pasar_plaza_trim.json",
		"tileset": M8_DIR + "/pasar_plaza_trim_tileset.tres",
		# bank0 grass<-path, bank1 grass<-stall_wood, bank2 water<-path,
		# bank3 path<-stall_wood
		"banks": {0: [0, 5], 1: [0, 9], 2: [6, 5], 3: [5, 9]},
		"ambient": Color(1.0, 0.941, 0.847),
	},
	7: {
		"scene": "res://scenes/world/regions/Pelabuhan.tscn",
		"atlas": M8_DIR + "/pelabuhan_quay_join.png",
		"metadata": M8_DIR + "/pelabuhan_quay_join.json",
		"tileset": M8_DIR + "/pelabuhan_quay_join_tileset.tres",
		# bank0 water<-sand, bank1 water<-boardwalk, bank2 water<-stone_quay,
		# bank3 sand<-boardwalk
		"banks": {0: [6, 11], 1: [6, 10], 2: [6, 5], 3: [11, 10]},
		"ambient": Color(0.91, 0.957, 1.0),
	},
}

const SOURCE_ID := 0
const LAYER_NAME := "VisualTerrain"
## Legacy terrain atlas the overlay is colour-matched against.
const TERRAIN_ATLAS := "res://assets/world/terrain/terrain-v2.png"

const WorldDefs = preload("res://scripts/world/world_defs.gd")
const RustBridge = preload("res://core/rust_bridge.gd")

var _force := false
var _only := -1
var _masks: Dictionary = {}
var _corners: Dictionary = {}


func _init() -> void:
	var parsed := _parse_args(OS.get_cmdline_user_args())
	_force = bool(parsed["force"])
	_only = int(parsed["only"])
	var baked := 0
	for region in M8_BANKS:
		if _only >= 0 and int(region) != _only:
			continue
		if _bake(int(region)):
			baked += 1
	print("M8 TERRAIN BAKE DONE: %d region(s)" % baked)
	quit(0)


func _bake(region: int) -> bool:
	var spec: Dictionary = M8_BANKS[region]
	var scene_path := str(spec["scene"])
	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_error("Region scene tidak bisa dibaca: " + scene_path)
		return false
	var root := packed.instantiate() as Node2D
	var existing := root.get_node_or_null(LAYER_NAME)
	if existing != null:
		if not _force:
			print("SKIP %s: sudah punya %s (pakai --force untuk menimpa)" % [scene_path, LAYER_NAME])
			root.free()
			return false
		root.remove_child(existing)
		existing.free()
	_load_contract(str(spec["metadata"]))
	var adapted := _adapt_atlas(region, spec)
	var tileset := _build_tileset(adapted, str(spec["tileset"]))
	if tileset == null:
		root.free()
		return false
	var defs := WorldDefs.new()
	var map: Dictionary = defs.map_def(region)
	var w := int(map.get("w", 0))
	var h := int(map.get("h", 0))
	var tiles: Array = map.get("tiles", [])
	if w <= 0 or h <= 0 or tiles.size() != w * h:
		push_error("Kontrak map %d tidak lengkap" % region)
		root.free()
		return false
	var banks: Dictionary = spec["banks"]
	var layer := TileMapLayer.new()
	layer.name = LAYER_NAME
	layer.tile_set = tileset
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# The atlas is a 16 px grid, the same on-screen size as the legacy 32 px
	# tiles drawn at scale 0.5.
	layer.scale = Vector2.ONE
	# Runtime gate: editor F5 / qa_bridge show the candidate, production and
	# headless runs keep the legacy look (DevelopmentPreview).
	layer.set_meta("development_preview", true)
	var counts := {}
	var painted := 0
	for y in h:
		for x in w:
			var cell := Vector2i(x, y)
			var host := int(tiles[y * w + x])
			var picked := _pick_tile(tiles, w, h, x, y, host, banks)
			if picked == Vector2i(-1, -1):
				continue
			layer.set_cell(cell, SOURCE_ID, picked)
			painted += 1
			var bank := _bank_of(picked)
			counts[bank] = int(counts.get(bank, 0)) + 1
	root.add_child(layer)
	layer.owner = root
	var water := root.get_node_or_null("Water")
	var insert_at := water.get_index() + 1 if water != null else 1
	root.move_child(layer, insert_at)
	var out := PackedScene.new()
	if out.pack(root) != OK:
		push_error("Gagal pack region " + scene_path)
		root.free()
		return false
	var err := ResourceSaver.save(out, scene_path)
	root.free()
	if err != OK:
		push_error("Gagal menyimpan %s (err %d)" % [scene_path, err])
		return false
	print("BAKED %s: %d overlay cells %s" % [scene_path, painted, str(counts)])
	return true


## Highest-coverage bank wins; ties keep the lower bank index. A cardinal
## overlay always beats an isolated diagonal patch because only one tile can
## live on a cell.
func _pick_tile(tiles: Array, w: int, h: int, x: int, y: int, host: int, banks: Dictionary) -> Vector2i:
	if ClassDB.class_exists("VvBakeM8TerrainTransitions"):
		return ClassDB.class_call_static("VvBakeM8TerrainTransitions", "pick_tile",
			RustBridge.plain(tiles), w, h, x, y, host, banks, _masks, _corners)
	return _gd_pick_tile(tiles, w, h, x, y, host, banks)


func _matches(tiles: Array, w: int, h: int, x: int, y: int, id: int) -> bool:
	if x < 0 or y < 0 or x >= w or y >= h:
		return false
	return int(tiles[y * w + x]) == id


func _popcount(mask: int) -> int:
	if ClassDB.class_exists("VvBakeM8TerrainTransitions"):
		return ClassDB.class_call_static("VvBakeM8TerrainTransitions", "popcount", mask)
	return _gd_popcount(mask)


## Bank index of a chosen atlas coordinate (rows are two per bank).
func _bank_of(atlas: Vector2i) -> int:
	if ClassDB.class_exists("VvBakeM8TerrainTransitions"):
		return ClassDB.class_call_static("VvBakeM8TerrainTransitions", "bank_of", atlas)
	return _gd_bank_of(atlas)


func _load_contract(path: String) -> void:
	_masks.clear()
	_corners.clear()
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Metadata tidak bisa dibaca: " + path)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	var data: Dictionary = parsed if parsed is Dictionary else {}
	for tile in data.get("tiles", []):
		var bank := int(tile.get("bank", 0))
		var xy: Array = tile.get("atlas_xy", [0, 0])
		var coord := Vector2i(int(xy[0]), int(xy[1]))
		match str(tile.get("type", "")):
			"cardinal_overlay":
				var per_bank: Dictionary = _masks.get(bank, {})
				per_bank[int(tile.get("neighbor_mask", 0))] = coord
				_masks[bank] = per_bank
			"diagonal_patch":
				var corner_bank: Dictionary = _corners.get(bank, {})
				corner_bank[str(tile.get("corner", ""))] = coord
				_corners[bank] = corner_bank


## Palette adaptation, keeping alpha and mask geometry untouched: each bank's
## opaque fringe is scaled per channel so its mean matches the ACTUAL neighbour
## terrain tile (terrain-v2, this region's row, under the region ambient
## CanvasModulate). The delivery sampled colours from rendered references that
## do not share this project's terrain atlas, so without this the fringes read
## as pasted wrong-colour borders. Returns the saved adapted atlas path.
func _adapt_atlas(region: int, spec: Dictionary) -> String:
	var source_path := str(spec["atlas"])
	var image := Image.load_from_file(ProjectSettings.globalize_path(source_path))
	if image == null or image.is_empty():
		push_error("Atlas tidak bisa dibaca: " + source_path)
		return source_path
	image.convert(Image.FORMAT_RGBA8)
	var terrain := Image.load_from_file(ProjectSettings.globalize_path(TERRAIN_ATLAS))
	if terrain == null:
		push_error("Terrain atlas tidak bisa dibaca: " + TERRAIN_ATLAS)
		return source_path
	var row := region * 8
	var ambient: Color = spec.get("ambient", Color.WHITE)
	var banks: Dictionary = spec["banks"]
	for bank in banks:
		var pair: Array = banks[bank]
		var target := _tile_mean(terrain, int(pair[1]), row) * ambient
		var source := _overlay_mean(image, int(bank))
		var factor := _adapt_factor(target, source)
		print("  ADAPT region=%d bank=%d %d<-%d factor=(%.2f, %.2f, %.2f)" % [
			region, bank, int(pair[0]), int(pair[1]), factor.x, factor.y, factor.z])
		_apply_adapt(image, int(bank), factor)
	var out_path := source_path.get_basename() + "_adapted.png"
	var err := image.save_png(ProjectSettings.globalize_path(out_path))
	if err != OK:
		push_error("Gagal menyimpan atlas adaptasi %s (err %d)" % [out_path, err])
		return source_path
	return out_path


func _tile_mean(image: Image, id: int, row: int) -> Color:
	if ClassDB.class_exists("VvBakeM8TerrainTransitions"):
		return ClassDB.class_call_static("VvBakeM8TerrainTransitions", "tile_mean", image, id, row)
	return _gd_tile_mean(image, id, row)


## Mean of one bank's mask-15 overlay (the full fringe), opaque pixels only.
func _overlay_mean(image: Image, bank: int) -> Color:
	if ClassDB.class_exists("VvBakeM8TerrainTransitions"):
		return ClassDB.class_call_static("VvBakeM8TerrainTransitions", "overlay_mean", image, bank)
	return _gd_overlay_mean(image, bank)


func _build_tileset(atlas_path: String, tileset_path: String) -> TileSet:
	var texture := load(atlas_path) as Texture2D
	if texture == null:
		push_error("Atlas belum ter-import: %s (jalankan --import lalu bake ulang)" % atlas_path)
		return null
	var tileset := TileSet.new()
	tileset.tile_size = Vector2i(16, 16)
	var source := TileSetAtlasSource.new()
	source.texture = texture
	source.texture_region_size = Vector2i(16, 16)
	for y in 8:
		for x in 16:
			source.create_tile(Vector2i(x, y))
	tileset.add_source(source, SOURCE_ID)
	var err := ResourceSaver.save(tileset, tileset_path)
	if err != OK:
		push_error("Gagal menyimpan tileset %s (err %d)" % [tileset_path, err])
		return null
	# Reload so the resource carries its path: PackedScene.pack then stores it as
	# an ext_resource instead of embedding a copy in the region scene.
	return load(tileset_path) as TileSet


## --- Delegasi Rust + implementasi GDScript asli (fallback) ---


func _parse_args(args: PackedStringArray) -> Dictionary:
	if ClassDB.class_exists("VvBakeM8TerrainTransitions"):
		return ClassDB.class_call_static("VvBakeM8TerrainTransitions", "parse_args", args)
	return _gd_parse_args(args)


func _adapt_factor(target: Color, source: Color) -> Vector3:
	if ClassDB.class_exists("VvBakeM8TerrainTransitions"):
		return ClassDB.class_call_static("VvBakeM8TerrainTransitions", "adapt_factor", target, source)
	return _gd_adapt_factor(target, source)


func _apply_adapt(image: Image, bank: int, factor: Vector3) -> void:
	if ClassDB.class_exists("VvBakeM8TerrainTransitions"):
		ClassDB.class_call_static("VvBakeM8TerrainTransitions", "adapt_pixels", image, bank, factor)
		return
	_gd_apply_adapt(image, bank, factor)


func _gd_parse_args(args: PackedStringArray) -> Dictionary:
	var force := false
	var only := -1
	for arg in args:
		if arg == "--force":
			force = true
		elif arg.begins_with("--region="):
			only = int(arg.trim_prefix("--region="))
	return {"force": force, "only": only}


func _gd_pick_tile(tiles: Array, w: int, h: int, x: int, y: int, host: int, banks: Dictionary) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_score := 0
	var best_bank := 999
	for bank in banks:
		var pair: Array = banks[bank]
		if host != int(pair[0]):
			continue
		var neighbor := int(pair[1])
		var mask := 0
		if _matches(tiles, w, h, x, y - 1, neighbor): mask |= 1
		if _matches(tiles, w, h, x + 1, y, neighbor): mask |= 2
		if _matches(tiles, w, h, x, y + 1, neighbor): mask |= 4
		if _matches(tiles, w, h, x - 1, y, neighbor): mask |= 8
		if mask == 0:
			continue
		var score := _gd_popcount(mask)
		if score > best_score or (score == best_score and int(bank) < best_bank):
			best = (_masks[bank] as Dictionary).get(mask, Vector2i(-1, -1))
			best_score = score
			best_bank = int(bank)
	if best != Vector2i(-1, -1):
		return best
	# Isolated diagonal patches: diagonal is the neighbor and neither adjacent
	# cardinal side is.
	for bank in banks:
		var pair: Array = banks[bank]
		if host != int(pair[0]):
			continue
		var neighbor := int(pair[1])
		for corner in ["NW", "NE", "SE", "SW"]:
			var dx := -1 if "W" in corner else 1
			var dy := -1 if "N" in corner else 1
			var side_a := Vector2i(x + dx, y)
			var side_b := Vector2i(x, y + dy)
			if not _matches(tiles, w, h, x + dx, y + dy, neighbor):
				continue
			if _matches(tiles, w, h, side_a.x, side_a.y, neighbor) or _matches(tiles, w, h, side_b.x, side_b.y, neighbor):
				continue
			return (_corners[bank] as Dictionary).get(corner, Vector2i(-1, -1))
	return Vector2i(-1, -1)


func _gd_popcount(mask: int) -> int:
	var n := 0
	for bit in 4:
		if mask & (1 << bit):
			n += 1
	return n


func _gd_bank_of(atlas: Vector2i) -> int:
	return atlas.y / 2


func _gd_tile_mean(image: Image, id: int, row: int) -> Color:
	var sum := Vector3.ZERO
	var count := 0
	for y in range(row * 32, row * 32 + 32):
		for x in range(id * 32, id * 32 + 32):
			if x >= image.get_width() or y >= image.get_height():
				continue
			var c := image.get_pixel(x, y)
			sum += Vector3(c.r, c.g, c.b)
			count += 1
	return Color(sum.x / maxf(count, 1), sum.y / maxf(count, 1), sum.z / maxf(count, 1))


func _gd_overlay_mean(image: Image, bank: int) -> Color:
	var sum := Vector3.ZERO
	var count := 0
	for y in range(bank * 32, bank * 32 + 16):
		for x in range(15 * 16, 16 * 16):
			var c := image.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			sum += Vector3(c.r, c.g, c.b)
			count += 1
	return Color(sum.x / maxf(count, 1), sum.y / maxf(count, 1), sum.z / maxf(count, 1))


func _gd_adapt_factor(target: Color, source: Color) -> Vector3:
	return Vector3(
		clampf(target.r / maxf(source.r, 0.001), 0.55, 1.8),
		clampf(target.g / maxf(source.g, 0.001), 0.55, 1.8),
		clampf(target.b / maxf(source.b, 0.001), 0.55, 1.8))


func _gd_apply_adapt(image: Image, bank: int, factor: Vector3) -> void:
	for py in range(int(bank) * 32, int(bank) * 32 + 32):
		for px in 256:
			var c := image.get_pixel(px, py)
			if c.a <= 0.0:
				continue
			image.set_pixel(px, py, Color(
				clampf(c.r * factor.x, 0.0, 1.0),
				clampf(c.g * factor.y, 0.0, 1.0),
				clampf(c.b * factor.z, 0.0, 1.0), c.a))

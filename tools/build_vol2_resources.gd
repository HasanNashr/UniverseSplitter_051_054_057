extends SceneTree
## Build the editable Godot resources for Asset Pack Vol. 2 / P0 Batch A.
##
##   godot --headless --path . -s tools/build_vol2_resources.gd
##   godot --headless --path . -s tools/build_vol2_resources.gd -- --force
##
## Outputs:
##   resources/characters/test_<name>_frames.tres
##       copy of the production SpriteFrames with the new 2-frame breathing
##       idle (4 fps) for motion testing. Production files are not touched
##       until the breathing passes the in-engine review.
##   assets/world/terrain/kampung_vol2_tileset.tres
##       TileSet with one atlas source per Vol.2 terrain family plus the dirt
##       and fill variants. Only cells listed in the pack metadata exist.
##
## The Vol.2 atlases were raster-validated by the supplier, so no mirror-pad
## cleanup is applied here (unlike the Vol.1 atlas).
##
## Existing output is skipped unless --force is passed.
##
## Port ke Rust (gdext): pembacaan metadata atlas, region frame dan nama
## animasi idle dipegang VvBuildVol2Resources bila ekstensi dimuat; jika
## tidak, metode jatuh ke implementasi GDScript asli (_gd_). Load/save
## resource tetap di sini.

const RustBridge = preload("res://core/rust_bridge.gd")

const PACK := "res://assets/source/vector_valley_pack_vol2"
const CHARACTERS := ["vektor", "lina", "bram", "sari"]
const ROWS := ["down", "left", "right", "up"]
const CELL := 96
const FEET := 88
const IDLE_FPS := 4.0

const TILESET_PATH := "res://assets/world/terrain/kampung_vol2_tileset.tres"
const FRAMES_DIR := "res://resources/characters"

## family resource name -> [png, json, columns, rows]
const TERRAIN := {
	"grass_blob": ["terrain/ter_kampung_grass_blob.png", "terrain/ter_kampung_grass_blob.json", 12, 12],
	"water_shore": ["terrain/ter_kampung_water_shore.png", "terrain/ter_kampung_water_shore.json", 12, 12],
	"stone_path": ["terrain/ter_kampung_stone_path.png", "terrain/ter_kampung_stone_path.json", 12, 12],
	"dirt": ["terrain/ter_kampung_dirt.png", "terrain/ter_kampung_dirt.json", 4, 1],
	"fills": ["terrain/ter_kampung_fills.png", "terrain/ter_kampung_fills.json", 5, 3],
}
## Source ids stay stable so scenes can rely on them.
const SOURCE_IDS := {
	"grass_blob": 0, "water_shore": 1, "stone_path": 2, "dirt": 3, "fills": 4,
}

var force := false


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--force":
			force = true
	_build_tileset()
	_build_idle_test_frames()
	quit(0)


func _load_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("JSON tidak bisa dibaca: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}


func _save(resource: Resource, path: String) -> bool:
	if not force and ResourceLoader.exists(path):
		print("SKIP %s (sudah ada, pakai --force untuk menimpa)" % path)
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var err := ResourceSaver.save(resource, path)
	if err != OK:
		push_error("Gagal menyimpan %s (err %d)" % [path, err])
		return false
	print("SAVED %s" % path)
	return true


# --- Terrain TileSet -------------------------------------------------------

func _build_tileset() -> void:
	if not force and ResourceLoader.exists(TILESET_PATH):
		print("SKIP %s (sudah ada, pakai --force untuk menimpa)" % TILESET_PATH)
		return
	var tileset := TileSet.new()
	tileset.tile_size = Vector2i(32, 32)
	tileset.add_physics_layer()
	tileset.set_physics_layer_collision_layer(0, 1)
	var half := 16.0
	var square := PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half),
		Vector2(half, half), Vector2(-half, half),
	])
	for family in TERRAIN:
		var spec: Array = TERRAIN[family]
		var texture := load("%s/%s" % [PACK, spec[0]]) as Texture2D
		var meta := _load_json("%s/%s" % [PACK, spec[1]])
		if texture == null:
			push_error("Atlas terrain tidak ditemukan: " + str(spec[0]))
			continue
		var source := TileSetAtlasSource.new()
		source.texture = texture
		source.texture_region_size = Vector2i(32, 32)
		for cell in _populated_cells(meta, int(spec[2]), int(spec[3])):
			source.create_tile(cell)
		tileset.add_source(source, int(SOURCE_IDS[family]))
		if family == "water_shore":
			# Every water-family tile keeps water in the centre; the shore is
			# shallow edge art, so the whole cell blocks movement. Collision is
			# configured after add_source: TileData only knows the TileSet's
			# physics layers once the source is attached.
			for cell in _populated_cells(meta, int(spec[2]), int(spec[3])):
				var data := source.get_tile_data(cell, 0)
				data.add_collision_polygon(0)
				data.set_collision_polygon_points(0, 0, square)
	_save(tileset, TILESET_PATH)


# --- Breathing idle test frames -------------------------------------------

func _build_idle_test_frames() -> void:
	var idle_names := _idle_animation_names(ROWS)
	for character in CHARACTERS:
		var production_path := "%s/pack_%s_frames.tres" % [FRAMES_DIR, character]
		var out_path := "%s/test_%s_frames.tres" % [FRAMES_DIR, character]
		if not force and ResourceLoader.exists(out_path):
			print("SKIP %s (sudah ada, pakai --force untuk menimpa)" % out_path)
			continue
		var production := load(production_path) as SpriteFrames
		if production == null:
			push_error("SpriteFrames produksi tidak ditemukan: " + production_path)
			continue
		var atlas := load("%s/characters/chr_%s_idle_breath.png" % [PACK, character]) as Texture2D
		if atlas == null:
			push_error("Atlas idle tidak ditemukan: " + character)
			continue
		var frames := production.duplicate() as SpriteFrames
		for row in ROWS.size():
			var animation: String = idle_names[row]
			if not frames.has_animation(animation):
				frames.add_animation(animation)
			frames.clear(animation)
			frames.set_animation_speed(animation, IDLE_FPS)
			frames.set_animation_loop(animation, true)
			for col in 2:
				frames.add_frame(animation, _cell(atlas, col, row))
		# Same contract as production; only the idle frames differ.
		frames.set_meta("idle_source", "vol2_chr_idle_breath")
		_save(frames, out_path)


func _cell(atlas: Texture2D, col: int, row: int) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = atlas
	texture.region = _cell_region(col, row, Vector2i(CELL, CELL), FEET)
	texture.filter_clip = true
	return texture


## --- Helper murni: Rust bila tersedia, fallback GDScript ---


## Atlas cells that carry art, read from the pack metadata (never assumed).
func _populated_cells(meta: Dictionary, columns: int, rows: int) -> Array[Vector2i]:
	if ClassDB.class_exists("VvBuildVol2Resources"):
		var cells: Array[Vector2i] = []
		cells.assign(ClassDB.class_call_static("VvBuildVol2Resources", "populated_cells", meta, columns, rows))
		return cells
	return _gd_populated_cells(meta, columns, rows)


func _cell_region(col: int, row: int, cell: Vector2i, feet: int) -> Rect2:
	if ClassDB.class_exists("VvBuildVol2Resources"):
		return ClassDB.class_call_static("VvBuildVol2Resources", "cell_region", col, row, cell, feet)
	return _gd_cell_region(col, row, cell, feet)


func _idle_animation_names(rows: Array) -> Array:
	if ClassDB.class_exists("VvBuildVol2Resources"):
		return ClassDB.class_call_static("VvBuildVol2Resources", "idle_animation_names", RustBridge.plain(rows))
	return _gd_idle_animation_names(rows)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_populated_cells(meta: Dictionary, columns: int, rows: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var seen := {}
	if meta.has("tiles"):
		for entry in meta["tiles"]:
			var atlas: Array = entry.get("atlas", [])
			if atlas.size() == 2:
				var cell := Vector2i(int(atlas[0]), int(atlas[1]))
				if not seen.has(cell):
					seen[cell] = true
					cells.append(cell)
	else:
		for row in rows:
			for col in columns:
				cells.append(Vector2i(col, row))
	return cells


func _gd_cell_region(col: int, row: int, cell: Vector2i, feet: int) -> Rect2:
	return Rect2(col * cell.x, row * cell.y, cell.x, feet)


func _gd_idle_animation_names(rows: Array) -> Array:
	var names: Array = []
	for row in rows:
		names.append("idle_" + str(row))
	return names

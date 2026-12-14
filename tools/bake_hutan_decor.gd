extends SceneTree
## Compose the Vol.7A forest props into the playable Hutan Titik region.
##
##   godot --headless --path . -s tools/bake_hutan_decor.gd
##   godot --headless --path . -s tools/bake_hutan_decor.gd -- --force
##
## Adds a `Decor` Node2D (y-sorted) with instances of the accepted prop
## PackedScenes: landmark clusters (ruins + crystal shrine), varied tree
## groups near forest edges and understory props around them. Deterministic
## seed; placement avoids roads, water, solid tiles and every entity marker,
## and reserves each prop's canopy footprint. Collision stays authoritative in
## the legacy layers, all props have collision disabled, and the saved scene is
## skipped without --force.
##
## Port ke Rust (gdext): VvBakeHutanDecor memegang grid okupansi murni (claim,
## uji ruang kosong, kedekatan tile solid). Skrip ini tetap memegang scene, RNG
## dan instancing prop; tanpa ekstensi fungsi jatuh ke implementasi GDScript
## asli (_gd_).

const REGION_PATH := "res://scenes/world/regions/Hutan.tscn"
const PROP_DIR := "res://scenes/world/props/forest"
const MAP_INDEX := 1
const TILE := 16
const SEED := 7701

const WorldDefs = preload("res://scripts/world/world_defs.gd")
const RustBridge = preload("res://core/rust_bridge.gd")

const GRASS := 0
const ROAD := 5
const WATER := 6

## scene name -> [count, claim half width, claim height upward]
const PLAN := {
	"tree_ancient_oak": [4, 4, 6],
	"tree_moss_oak": [4, 4, 6],
	"tree_pine": [3, 3, 5],
	"tree_gold_birch": [3, 3, 5],
	"ruin_arch": [2, 5, 5],
	"ruin_pillar": [3, 2, 4],
	"crystal_shrine": [2, 3, 3],
	"crystal_cluster": [3, 1, 1],
	"rock_moss_large": [3, 2, 2],
	"rock_moss_cluster": [5, 1, 1],
	"log_hollow": [3, 2, 1],
	"stump_moss": [3, 1, 1],
	"bush_flowering": [6, 1, 1],
	"fern_large": [8, 1, 1],
}
## Order matters for composition: landmarks and trees reserve space first.
const ORDER := [
	"ruin_arch", "crystal_shrine", "tree_ancient_oak", "tree_moss_oak",
	"tree_pine", "tree_gold_birch", "ruin_pillar", "crystal_cluster",
	"rock_moss_large", "log_hollow", "stump_moss", "rock_moss_cluster",
	"bush_flowering", "fern_large",
]

var force := false
var rng := RandomNumberGenerator.new()
var occupied := {}
var map_w := 0
var map_h := 0
var tiles: Array = []
var _rust: Object = null


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--force":
			force = true
	var packed := load(REGION_PATH) as PackedScene
	if packed == null:
		push_error("Region tidak bisa dibaca: " + REGION_PATH)
		quit(1)
		return
	var root := packed.instantiate() as Node2D
	var decor := root.get_node_or_null("Decor")
	if decor != null:
		if not force:
			print("SKIP %s: sudah punya Decor (pakai --force untuk menimpa)" % REGION_PATH)
			root.free()
			quit(0)
			return
		root.remove_child(decor)
		decor.free()

	var defs := WorldDefs.new()
	var map: Dictionary = defs.map_def(MAP_INDEX)
	map_w = int(map.get("w", 0))
	map_h = int(map.get("h", 0))
	tiles = map.get("tiles", [])
	if map_w <= 0 or map_h <= 0 or tiles.size() != map_w * map_h:
		push_error("Kontrak map %d tidak lengkap" % MAP_INDEX)
		root.free()
		quit(1)
		return
	_ensure_rust()

	# Roads, water and every entity marker are off-limits (plus a ring).
	for y in map_h:
		for x in map_w:
			var id := int(tiles[y * map_w + x])
			if id == ROAD or id == WATER:
				_claim(Vector2i(x, y), 2, 2)
	for marker in root.find_children("*", "Marker2D", true, false):
		var cell := Vector2i(int((marker as Marker2D).position.x) / TILE, int((marker as Marker2D).position.y) / TILE)
		_claim(cell, 3, 3)

	rng.seed = SEED
	var decor_node := Node2D.new()
	decor_node.name = "Decor"
	decor_node.y_sort_enabled = true
	root.add_child(decor_node)
	decor_node.owner = root
	var counts := {}
	for name in ORDER:
		var spec: Array = PLAN[name]
		var made := 0
		var attempts := 0
		while made < int(spec[0]) and attempts < 900:
			attempts += 1
			var cell := Vector2i(rng.randi_range(3, map_w - 4), rng.randi_range(3, map_h - 4))
			if int(tiles[cell.y * map_w + cell.x]) != GRASS:
				continue
			if not _free(cell, int(spec[1]), int(spec[2])):
				continue
			# Trees keep to forest edges so open routes stay clear.
			if name.begins_with("tree_") and not _near_solid(cell, 3):
				continue
			if _add_instance(decor_node, root, name, cell):
				_claim(cell, int(spec[1]), int(spec[2]))
				made += 1
		counts[name] = made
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
	print("BAKED %s: %s" % [REGION_PATH, str(counts)])
	quit(0)


func _add_instance(parent: Node2D, owner: Node, name: String, cell: Vector2i) -> bool:
	var path := "%s/%s.tscn" % [PROP_DIR, name]
	if not ResourceLoader.exists(path):
		return false
	var scene := load(path) as PackedScene
	var node := scene.instantiate() as Node2D
	node.name = "%s_%02d" % [name, parent.get_child_count()]
	var jitter := Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-2.0, 2.0))
	node.position = Vector2(cell.x * TILE + 8, cell.y * TILE + TILE) + jitter
	if rng.randf() < 0.35:
		node.scale *= rng.randf_range(0.92, 1.08)
	parent.add_child(node)
	node.owner = owner
	return true


## --- Delegasi Rust + implementasi GDScript asli (fallback) ---


func _ensure_rust() -> void:
	if _rust != null:
		return
	if ClassDB.class_exists("VvBakeHutanDecor"):
		_rust = ClassDB.class_call_static("VvBakeHutanDecor", "create", map_w, map_h, RustBridge.plain(tiles))


func _near_solid(cell: Vector2i, radius: int) -> bool:
	if _rust != null:
		return _rust.call("near_solid", cell, radius)
	return _gd_near_solid(cell, radius)


func _free(cell: Vector2i, half_w: int, half_h: int) -> bool:
	if _rust != null:
		return _rust.call("is_free", cell, half_w, half_h)
	return _gd_free(cell, half_w, half_h)


func _claim(cell: Vector2i, half_w: int, half_h: int) -> void:
	if _rust != null:
		_rust.call("claim", cell, half_w, half_h)
		return
	_gd_claim(cell, half_w, half_h)


func _gd_near_solid(cell: Vector2i, radius: int) -> bool:
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var x := cell.x + dx
			var y := cell.y + dy
			if x < 0 or y < 0 or x >= map_w or y >= map_h:
				return true
			if int(tiles[y * map_w + x]) == 1:
				return true
	return false


func _gd_free(cell: Vector2i, half_w: int, half_h: int) -> bool:
	if cell.x - half_w < 0 or cell.x + half_w >= map_w:
		return false
	if cell.y - half_h < 0 or cell.y >= map_h:
		return false
	for dy in range(-half_h, 1):
		for dx in range(-half_w, half_w + 1):
			if occupied.has(cell + Vector2i(dx, dy)):
				return false
	return true


func _gd_claim(cell: Vector2i, half_w: int, half_h: int) -> void:
	for dy in range(-half_h, 1):
		for dx in range(-half_w, half_w + 1):
			occupied[cell + Vector2i(dx, dy)] = true

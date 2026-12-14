extends SceneTree
## Bake the validated pack props into the playable Kampung region scene.
##
##   godot --headless --path . -s tools/bake_kampung_decor.gd
##   godot --headless --path . -s tools/bake_kampung_decor.gd -- --force
##
## Adds one `Decor` Node2D (y-sorted) with PackedScene instances from
## scenes/world/props/kampung/. Placement is derived from the legacy map
## contract (road cells for lamps, grass beside the road for bushes), skips
## tiles near any entity marker, and keeps collision disabled so the playable
## map, portals, quests and save data are untouched. Every instance stays a
## normal editor object: move it, delete it, or enable its collider in the
## Inspector.
##
## Without --force a region that already has a Decor node is skipped: this
## tool never overwrites human edits implicitly.
##
## Port ke Rust (gdext): VvBakeKampungDecor memegang logika murni (baca tile,
## footprint clearance marker entitas, anchor prop). Skrip ini tetap memegang
## scene, RNG dan instancing prop; tanpa ekstensi fungsi jatuh ke implementasi
## GDScript asli (_gd_).

const REGION_PATH := "res://scenes/world/regions/Kampung.tscn"
const PROP_DIR := "res://scenes/world/props/kampung"
const MAP_INDEX := 0
const TILE := 16
const ROAD := 5
const GRASS := 0
## Lamp every N road columns, bush on the opposite side between lamps.
const LAMP_STEP := 10
const BUSH_STEP := 7
## Entity markers claim this many tiles around them.
const ENTITY_CLEARANCE := 2

const WorldDefs = preload("res://scripts/world/world_defs.gd")
const RustBridge = preload("res://core/rust_bridge.gd")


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
	if root.get_node_or_null("Decor") != null:
		if not force:
			print("SKIP %s: sudah punya node Decor (pakai --force untuk menimpa)" % REGION_PATH)
			root.free()
			quit(0)
			return
		var old := root.get_node("Decor")
		root.remove_child(old)
		old.free()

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
	var blocked := _entity_tiles(root)
	var decor := Node2D.new()
	decor.name = "Decor"
	decor.y_sort_enabled = true
	# Add to the tree first: a node's owner must be an ancestor, so prop
	# instances can only be owned by the region scene once Decor is inside it.
	root.add_child(decor)
	decor.owner = root

	var placed := 0
	var lamp_tile := Vector2i(-1, -1)
	for x in range(1, w - 1, LAMP_STEP):
		for y in range(1, h - 1):
			if int(tiles[y * w + x]) != ROAD:
				continue
			var above := Vector2i(x, y - 1)
			if _tile_at(tiles, w, above) != GRASS or blocked.has(above) or defs.is_solid_tile(MAP_INDEX, above.x, above.y):
				continue
			# Place the lamp on the first grass cell above a road cell in
			# this column, then stop scanning the column.
			lamp_tile = above
			_add_prop(decor, root, "lamp_post", _anchor(above), placed)
			placed += 1
			break
	for x in range(3, w - 3, BUSH_STEP):
		for y in range(1, h - 1):
			if int(tiles[y * w + x]) != ROAD:
				continue
			var below := Vector2i(x, y + 1)
			if _tile_at(tiles, w, below) != GRASS or blocked.has(below) or defs.is_solid_tile(MAP_INDEX, below.x, below.y):
				continue
			if lamp_tile != Vector2i(-1, -1) and below.distance_to(lamp_tile) < 4:
				continue
			_add_prop(decor, root, "flower_bush", _anchor(below), placed)
			placed += 1
			break

	# Keep Decor after the painted layers but before the entity markers so
	# y-sorting with runtime actors stays natural.
	var first_marker := -1
	for i in root.get_child_count():
		var child := root.get_child(i)
		if child is Marker2D or str(child.name) in ["NPCs", "Signs", "Chests", "Portals", "Gates", "Enemies", "Trainers"]:
			first_marker = i
			break
	if first_marker >= 0:
		root.move_child(decor, first_marker)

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
	print("BAKED %s: %d decor props" % [REGION_PATH, placed])
	quit(0)


## Every entity marker claims a small radius so decor never hides an NPC,
## portal, sign or chest.
func _entity_tiles(root: Node) -> Dictionary:
	var out := {}
	for node in root.find_children("*", "Marker2D", true, false):
		var marker := node as Marker2D
		var center := Vector2i(int(marker.position.x) / TILE, int(marker.position.y) / TILE)
		for cell in _clearance_cells(center, ENTITY_CLEARANCE):
			out[cell] = true
	return out


func _add_prop(parent: Node2D, owner: Node, prop_name: String, position: Vector2, index: int) -> void:
	var packed := load("%s/%s.tscn" % [PROP_DIR, prop_name]) as PackedScene
	if packed == null:
		push_error("Prop tidak ditemukan: " + prop_name)
		return
	var node := packed.instantiate()
	node.name = "decor_%s_%02d" % [prop_name, index]
	node.set("collision_enabled", false)
	(node as Node2D).position = position
	parent.add_child(node)
	node.owner = owner


## --- Delegasi Rust + implementasi GDScript asli (fallback) ---


func _tile_at(tiles: Array, w: int, cell: Vector2i) -> int:
	if ClassDB.class_exists("VvBakeKampungDecor"):
		return ClassDB.class_call_static("VvBakeKampungDecor", "tile_at", RustBridge.plain(tiles), w, cell)
	return _gd_tile_at(tiles, w, cell)


func _clearance_cells(center: Vector2i, radius: int) -> Array:
	if ClassDB.class_exists("VvBakeKampungDecor"):
		return ClassDB.class_call_static("VvBakeKampungDecor", "clearance_cells", center, radius)
	return _gd_clearance_cells(center, radius)


func _anchor(cell: Vector2i) -> Vector2:
	if ClassDB.class_exists("VvBakeKampungDecor"):
		return ClassDB.class_call_static("VvBakeKampungDecor", "anchor", cell, TILE)
	return _gd_anchor(cell)


func _gd_tile_at(tiles: Array, w: int, cell: Vector2i) -> int:
	if cell.x < 0 or cell.y < 0 or cell.x >= w or cell.y * w + cell.x >= tiles.size():
		return -1
	return int(tiles[cell.y * w + cell.x])


func _gd_clearance_cells(center: Vector2i, radius: int) -> Array:
	var out: Array = []
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			out.append(center + Vector2i(dx, dy))
	return out


func _gd_anchor(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * TILE + 8, cell.y * TILE + TILE)

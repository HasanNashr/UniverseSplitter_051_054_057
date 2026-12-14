extends SceneTree
## Bake the Vol.2 Batch C environment props into the playable Kampung scene.
##
##   godot --headless --path . -s tools/bake_kampung_environment.gd
##   godot --headless --path . -s tools/bake_kampung_environment.gd -- --force
##
## Creates one editable PackedScene per Batch C prop under
## scenes/world/props/environment/ and appends instances to the region's
## existing `Decor` node. Placement is derived from the legacy map contract
## (road cells for buildings, open grass for vegetation), keeps clear of
## entity markers, landmararks and canopy spots, and never touches collision
## cells: buildings get their own footprint collider, decorations none.
##
## The scene is authoritative after baking; without --force the tool refuses
## to overwrite or double-place.
##
## Port ke Rust (gdext): VvBakeKampungEnvironment memegang grid okupansi murni
## (mark/has/block/claim/uji footprint). Skrip ini tetap memegang scene, RNG,
## pembangunan prop dan Texture/Resource; tanpa ekstensi fungsi jatuh ke
## implementasi GDScript asli (_gd_).

const PACK := "res://assets/source/vector_valley_pack_vol2_batchc"
const REGION_PATH := "res://scenes/world/regions/Kampung.tscn"
const PROP_SCENE_DIR := "res://scenes/world/props/environment"
const PROP_SCRIPT := "res://scripts/world/prop_visual.gd"
const SHADOW_SCENE := "res://scenes/vfx/ContactShadow.tscn"
const MAP_INDEX := 0
const TILE := 16
const ROAD := 5
const WATER := 6
const GRASS := 0
const WorldDefs = preload("res://scripts/world/world_defs.gd")
const WorldView = preload("res://scripts/world/world_view.gd")

## id -> node name, scale, footprint fraction (0 = no collider), shadow radius
const PROPS := {
	"shop_blue": ["ShopBlue", 0.5, Vector2(0.6, 0.10), 30.0],
	"inn": ["Inn", 0.5, Vector2(0.6, 0.10), 32.0],
	"house_small": ["HouseSmall", 0.5, Vector2(0.6, 0.10), 30.0],
	"tree_oak_large": ["TreeOakLarge", 0.5, Vector2(0.12, 0.05), 10.0],
	"bush_round": ["BushRound", 0.5, Vector2.ZERO, 8.0],
	"rock_small": ["RockSmall", 0.5, Vector2.ZERO, 4.0],
	"flower_white": ["FlowerWhite", 0.5, Vector2.ZERO, 3.0],
	"flower_pink": ["FlowerPink", 0.5, Vector2.ZERO, 3.0],
	"grass_wild": ["GrassWild", 0.5, Vector2.ZERO, 3.0],
	"fern": ["Fern", 0.5, Vector2.ZERO, 3.0],
	"stump": ["Stump", 0.5, Vector2(0.4, 0.08), 6.0],
	"rock_cluster": ["RockCluster", 0.5, Vector2.ZERO, 6.0],
}
const BUILDINGS := ["shop_blue", "inn", "house_small"]
## Scatter budget per decoration id. Kept sparse on purpose: the map already
## streams runtime scenery, so Batch C adds accents instead of a second forest.
const SCATTER := {
	"tree_oak_large": 4, "bush_round": 4, "rock_small": 4, "flower_white": 5,
	"flower_pink": 5, "grass_wild": 5, "fern": 3, "stump": 1, "rock_cluster": 2,
}
## Cells a prop reserves around its anchor when scattered: the sprite grows
## upward from its feet, so a tall tree must keep its whole canopy clear of
## roads, buildings and markers even though only the trunk cell is walked on.
const CLAIM := {
	"tree_oak_large": Vector2i(3, 5),
	"bush_round": Vector2i(2, 2),
	"rock_cluster": Vector2i(2, 1),
	"rock_small": Vector2i(1, 1),
	"stump": Vector2i(1, 1),
	"fern": Vector2i(1, 1),
	"grass_wild": Vector2i(1, 1),
}
const ENTITY_CLEARANCE := 2

var force := false
var rng := RandomNumberGenerator.new()
var occupied := {}
var map_w := 0
var map_h := 0
var _rust: Object = null



func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--force":
			force = true
	rng.seed = 20261212
	var packed := load(REGION_PATH) as PackedScene
	if packed == null:
		push_error("Region scene tidak bisa dibaca")
		quit(1)
		return
	var root := packed.instantiate() as Node2D
	var decor := root.get_node_or_null("Decor") as Node2D
	if decor == null:
		push_error("Decor node tidak ada; jalankan tools/bake_kampung_decor.gd dulu")
		root.free()
		quit(1)
		return
	if decor.get_node_or_null("BatchC") != null:
		if not force:
			print("SKIP %s: BatchC sudah ada (pakai --force untuk menimpa)" % REGION_PATH)
			root.free()
			quit(0)
			return
		var old := decor.get_node("BatchC")
		decor.remove_child(old)
		old.free()

	var defs := WorldDefs.new()
	var map: Dictionary = defs.map_def(MAP_INDEX)
	var w := int(map.get("w", 0))
	var h := int(map.get("h", 0))
	map_w = w
	map_h = h
	var tiles: Array = map.get("tiles", [])
	if w <= 0 or h <= 0 or tiles.size() != w * h:
		push_error("Kontrak map tidak lengkap")
		root.free()
		quit(1)
		return

	_ensure_rust()
	_mark_occupied(root, defs, tiles, w, h)
	var group := Node2D.new()
	group.name = "BatchC"
	group.y_sort_enabled = true
	decor.add_child(group)
	group.owner = root

	var placed := 0
	placed += _place_buildings(group, root, tiles, w, h)
	placed += _place_scatter(group, root, tiles, w, h)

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
	print("BAKED %s: %d Batch C props" % [REGION_PATH, placed])
	quit(0)


## Everything that must stay free: road/water/solid cells, entity markers,
## existing decor, runtime landmarks and canopy spots.
func _mark_occupied(root: Node, defs: RefCounted, tiles: Array, w: int, h: int) -> void:
	for y in h:
		for x in w:
			var id := int(tiles[y * w + x])
			if id != GRASS or defs.is_solid_tile(MAP_INDEX, x, y):
				_mark(Vector2i(x, y))
	for node in root.find_children("*", "Marker2D", true, false):
		var marker := node as Marker2D
		var center := Vector2i(int(marker.position.x) / TILE, int(marker.position.y) / TILE)
		for dy in range(-ENTITY_CLEARANCE, ENTITY_CLEARANCE + 1):
			for dx in range(-ENTITY_CLEARANCE, ENTITY_CLEARANCE + 1):
				_mark(center + Vector2i(dx, dy))
	var decor := root.get_node_or_null("Decor")
	if decor != null:
		for child in decor.find_children("*", "Node2D", true, false):
			if child is Marker2D:
				continue
			var pos := (child as Node2D).position
			var cell := Vector2i(int(pos.x) / TILE, int(pos.y) / TILE)
			_block(cell, 2)
	for landmark in WorldView.LANDMARKS.get(0, []):
		_block(Vector2i(int(landmark[0]), int(landmark[1])), 4)
	for spot in WorldView.CANOPY_SPOTS.get(0, []):
		_block(Vector2i(int(spot.x) / TILE, int(spot.y) / TILE), 2)


func _place_buildings(group: Node2D, owner: Node, tiles: Array, w: int, h: int) -> int:
	var placed := 0
	var used: Array[Vector2i] = []
	var road_cells: Array[Vector2i] = []
	for y in h:
		for x in w:
			if int(tiles[y * w + x]) == ROAD:
				road_cells.append(Vector2i(x, y))
	road_cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y or (a.y == b.y and a.x < b.x))
	for index in range(0, road_cells.size(), 6):
		if placed >= BUILDINGS.size():
			break
		var road := road_cells[index]
		for dy in [-2, 2]:
			var cell := road + Vector2i(0, dy)
			var far := true
			for other in used:
				if cell.distance_to(other) < 14:
					far = false
					break
			if not far or not _free(cell, 3, 5):
				continue
			var id: String = BUILDINGS[placed]
			if _add_instance(group, owner, id, cell):
				_claim(cell, 3, 5)
				used.append(cell)
				placed += 1
			break
	return placed


func _place_scatter(group: Node2D, owner: Node, tiles: Array, w: int, h: int) -> int:
	var placed := 0
	var ids: Array = SCATTER.keys()
	for id in ids:
		var wanted: int = SCATTER[id]
		var claim: Vector2i = CLAIM.get(id, Vector2i.ZERO)
		var made := 0
		var attempts := 0
		while made < wanted and attempts < 400:
			attempts += 1
			var cell := Vector2i(rng.randi_range(2, w - 3), rng.randi_range(2, h - 3))
			if _has(cell):
				continue
			if int(tiles[cell.y * w + cell.x]) != GRASS:
				continue
			if not _free(cell, claim.x, claim.y):
				continue
			if _add_instance(group, owner, id, cell):
				_claim(cell, claim.x, claim.y)
				made += 1
				placed += 1
	return placed


func _add_instance(parent: Node2D, owner: Node, id: String, cell: Vector2i) -> bool:
	var scene := _ensure_scene(id)
	if scene == null:
		return false
	var node := scene.instantiate() as Node2D
	node.name = "%s_%02d" % [id, parent.get_child_count()]
	# Anchor at the cell's bottom edge, then nudge small props so repeated
	# copies do not sit on an exact lattice (buildings stay aligned).
	var jitter := Vector2.ZERO
	if not id in BUILDINGS:
		jitter = Vector2(rng.randf_range(-2.5, 2.5), rng.randf_range(-1.5, 1.5))
		node.scale = node.scale * rng.randf_range(0.92, 1.06)
		var art := node.get_node_or_null("Sprite") as Sprite2D
		if art != null and posmod(rng.randi(), 2) == 0:
			art.flip_h = true
	node.position = Vector2(cell.x * TILE + 8, cell.y * TILE + TILE) + jitter
	parent.add_child(node)
	node.owner = owner
	return true


var _scene_cache := {}


func _ensure_scene(id: String) -> PackedScene:
	if _scene_cache.has(id):
		return _scene_cache[id]
	var path := "%s/%s.tscn" % [PROP_SCENE_DIR, id]
	var scene: PackedScene = null
	if ResourceLoader.exists(path):
		scene = load(path) as PackedScene
	if scene == null:
		scene = _build_prop_scene(id)
	_scene_cache[id] = scene
	return scene


func _build_prop_scene(id: String) -> PackedScene:
	var spec: Array = PROPS[id]
	var texture := load("%s/assets/prop_%s.png" % [PACK, id]) as Texture2D
	if texture == null:
		push_error("Tekstur prop tidak ditemukan: " + id)
		return null
	var root := Node2D.new()
	root.name = str(spec[0])
	root.y_sort_enabled = true
	root.scale = Vector2.ONE * float(spec[1])
	root.set_script(load(PROP_SCRIPT))
	root.set("prop_id", StringName("prop:batchc:" + id))

	var shadow_radius: float = float(spec[3])
	if shadow_radius > 0.0:
		var shadow := (load(SHADOW_SCENE) as PackedScene).instantiate()
		shadow.name = "Shadow"
		shadow.set("radius", shadow_radius)
		root.add_child(shadow)
		shadow.owner = root

	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.offset = Vector2(0, -texture.get_height() * 0.5)
	root.add_child(sprite)
	sprite.owner = root

	var footprint: Vector2 = spec[2]
	if footprint != Vector2.ZERO:
		var body := StaticBody2D.new()
		body.name = "Body"
		var shape := CollisionShape2D.new()
		shape.name = "Collision"
		var rect := RectangleShape2D.new()
		var size := Vector2(texture.get_width() * footprint.x, texture.get_height() * footprint.y)
		rect.size = size.round()
		shape.shape = rect
		shape.position = Vector2(0, -size.y * 0.5)
		body.add_child(shape)
		shape.owner = body
		root.add_child(body)
		body.owner = root

	var packed := PackedScene.new()
	if packed.pack(root) != OK:
		push_error("Gagal pack prop: " + id)
		root.free()
		return null
	DirAccess.make_dir_recursive_absolute(PROP_SCENE_DIR)
	var err := ResourceSaver.save(packed, "%s/%s.tscn" % [PROP_SCENE_DIR, id])
	root.free()
	if err != OK:
		push_error("Gagal menyimpan prop %s (err %d)" % [id, err])
		return null
	print("SAVED %s/%s.tscn" % [PROP_SCENE_DIR, id])
	return packed


## --- Delegasi Rust + implementasi GDScript asli (fallback) ---


func _ensure_rust() -> void:
	if _rust != null:
		return
	if ClassDB.class_exists("VvBakeKampungEnvironment"):
		_rust = ClassDB.class_call_static("VvBakeKampungEnvironment", "create", map_w, map_h)


func _mark(cell: Vector2i) -> void:
	if _rust != null:
		_rust.call("mark", cell)
		return
	occupied[cell] = true


func _has(cell: Vector2i) -> bool:
	if _rust != null:
		return _rust.call("has", cell)
	return occupied.has(cell)


func _block(cell: Vector2i, radius: int) -> void:
	if _rust != null:
		_rust.call("block", cell, radius)
		return
	_gd_block(cell, radius)


func _free(cell: Vector2i, half_w: int, half_h: int) -> bool:
	if _rust != null:
		return _rust.call("is_free", cell, half_w, half_h)
	return _gd_free(cell, half_w, half_h)


func _claim(cell: Vector2i, half_w: int, half_h: int) -> void:
	if _rust != null:
		_rust.call("claim", cell, half_w, half_h)
		return
	_gd_claim(cell, half_w, half_h)


func _gd_block(cell: Vector2i, radius: int) -> void:
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			occupied[cell + Vector2i(dx, dy)] = true


func _gd_free(cell: Vector2i, half_w: int, half_h: int) -> bool:
	# Keep the whole sprite inside the map: it grows upward from the anchor,
	# so a prop near the top or side edge would be clipped or invisible.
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

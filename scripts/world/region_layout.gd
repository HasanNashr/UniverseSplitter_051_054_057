extends RefCounted
## Authored entity placement for the world regions (Phase 15 content pass).
##
## A region scene under scenes/world/regions/ holds one Marker2D per entity,
## grouped by kind. Each marker carries the legacy stable id as metadata:
##   metadata/entity_kind = "npcs" | "signs" | "chests" | "portals" |
##                          "gates" | "enemies" | "trainers" | "plates" |
##                          "puzzles"
##   metadata/entity_id   = stable id from data/legacy/v1/entities.json
##                          (or the authored puzzle id for "puzzles")
## Its position is the entity's logical centre (the point the field
## interactor measures):
##   npcs                 position + (8, 8)
##   signs/chests/plates  tile * 16 + (8, 8)
##   portals              rect centre
##   gates                (rect_px.x + w / 2, rect_px.y + h)
##   enemies              center
##   trainers             patrol.a + (8, 8)
## WorldDefs resolves each record through this layout when a marker exists and
## keeps the legacy contract values otherwise (bind-if-present). A region with
## no scene therefore behaves exactly as before.
##
## Port ke Rust (gdext): lookup murni (path region, flatten tile, anchor,
## hitungan, id, cek terrain) dihitung VvRegionLayout bila ekstensi dimuat;
## ResourceLoader, template Node dan state instance tetap di sini. Tanpa
## ekstensi, metode jatuh ke implementasi GDScript asli (_gd).

## Authored regions. Add one line per region once its scene exists.
const REGION_SCENES := {
	0: "res://scenes/world/regions/Kampung.tscn",
	1: "res://scenes/world/regions/Hutan.tscn",
	2: "res://scenes/world/regions/Danau.tscn",
	3: "res://scenes/world/regions/GuaProyeksi.tscn",
	4: "res://scenes/world/regions/Reruntuhan.tscn",
	5: "res://scenes/world/regions/MenaraPrisma.tscn",
	6: "res://scenes/world/regions/Pasar.tscn",
	7: "res://scenes/world/regions/Pelabuhan.tscn",
}

## map_index -> entity_kind -> stable_id -> Vector2 anchor.
var _anchors: Dictionary = {}
## map_index -> { "terrain": {Vector2i: Vector2i atlas}, "water": {Vector2i: Vector2i atlas} }.
## Painted TileMapLayer cells authored in the editor, so map visuals and
## collision can come from the scene instead of runtime generation.
var _layers: Dictionary = {}
## map_index -> duplicated `Decor` subtree: authored static props the world
## view instances at runtime, so editor placements are what the game shows.
var _decor: Dictionary = {}
## map_index -> duplicated `VisualTerrain` layer: newer terrain art drawn over
## the legacy layers, which stay the collision source.
var _visual: Dictionary = {}


func region_path(map_index: int) -> String:
	if ClassDB.class_exists("VvRegionLayout"):
		return str(ClassDB.class_call_static("VvRegionLayout", "region_path", REGION_SCENES, map_index))
	return _gd_region_path(map_index)


func load_all() -> void:
	_release_templates()
	_anchors.clear()
	_layers.clear()
	for map_index in REGION_SCENES:
		load_map(int(map_index))


func load_map(map_index: int) -> void:
	if _anchors.has(map_index):
		return
	var path := region_path(map_index)
	if path == "" or not ResourceLoader.exists(path):
		return
	var packed := load(path) as PackedScene
	if packed == null:
		push_error("Region scene tidak bisa dibaca: " + path)
		return
	var root := packed.instantiate()
	if int(root.get_meta("region_map", map_index)) != map_index:
		push_error("Region scene %s tidak terdaftar untuk map %d" % [path, map_index])
		root.free()
		return
	absorb_tree(map_index, root)
	root.free()


## The authored Decor subtree for a map (a detached template) or null.
## Callers duplicate it before adding it to the tree.
func decor(map_index: int) -> Node:
	var node: Variant = _decor.get(map_index)
	return node as Node


## The authored VisualTerrain layer for a map (a detached template) or null.
func visual_terrain(map_index: int) -> Node:
	var node: Variant = _visual.get(map_index)
	return node as Node


## Reads an already instanced region tree (editor tooling and tests).
func absorb_tree(map_index: int, root: Node) -> void:
	var anchors: Dictionary = {}
	var layers := {"terrain": {}, "water": {}}
	_collect(root, anchors, layers)
	_anchors[map_index] = anchors
	_layers[map_index] = layers
	var decor := root.get_node_or_null("Decor")
	_store_template(_decor, map_index, decor.duplicate() if decor != null else null)
	var visual := root.get_node_or_null("VisualTerrain")
	_store_template(_visual, map_index, visual.duplicate() if visual != null else null)


## Detached template nodes are plain Nodes (not RefCounted): they must be
## freed explicitly, otherwise the subtree and its TileSet leak when the
## layout is released.
func _store_template(store: Dictionary, map_index: int, node: Variant) -> void:
	var old: Variant = store.get(map_index)
	if old != null and is_instance_valid(old):
		(old as Node).free()
	store[map_index] = node


func _release_templates() -> void:
	for store in [_decor, _visual]:
		for map_index in store:
			var node: Variant = store[map_index]
			if node != null and is_instance_valid(node):
				(node as Node).free()
		store.clear()


func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	# Inline on purpose: during predelete a method call on self can fail, but
	# touching the held nodes directly still works.
	for store in [_decor, _visual]:
		for map_index in store:
			var node: Variant = store[map_index]
			if node != null and is_instance_valid(node):
				(node as Node).free()
		store.clear()


func _collect(node: Node, out: Dictionary, layers: Dictionary) -> void:
	if node is TileMapLayer:
		var layer_name := str(node.name).to_lower()
		if layer_name == "terrain" or layer_name == "water":
			var layer := node as TileMapLayer
			var cells: Dictionary = layers[layer_name]
			for cell in layer.get_used_cells():
				cells[cell] = layer.get_cell_atlas_coords(cell)
	if node is Node2D:
		var kind := str(node.get_meta("entity_kind", ""))
		var id := str(node.get_meta("entity_id", ""))
		if kind != "" and id != "":
			var per_kind: Dictionary = out.get(kind, {})
			per_kind[id] = (node as Node2D).position
			out[kind] = per_kind
	for child in node.get_children():
		_collect(child, out, layers)


func has_map(map_index: int) -> bool:
	return _anchors.has(map_index)


func map_indices() -> Array:
	return _anchors.keys()


## The authored anchor for one entity, or null when its region has no marker
## (the caller then keeps the legacy contract value).
func anchor(map_index: int, kind: String, stable_id: String) -> Variant:
	if not _anchors.has(map_index):
		return null
	if ClassDB.class_exists("VvRegionLayout"):
		return ClassDB.class_call_static("VvRegionLayout", "anchor", _anchors[map_index], kind, stable_id)
	return _gd_anchor(map_index, kind, stable_id)


func count(map_index: int) -> int:
	var anchors: Dictionary = _anchors.get(map_index, {})
	if ClassDB.class_exists("VvRegionLayout"):
		return int(ClassDB.class_call_static("VvRegionLayout", "count", anchors))
	return _gd_count(anchors)


# --- Authored terrain layers ----------------------------------------------

## True when the region scene has a painted Terrain TileMapLayer.
func has_terrain(map_index: int) -> bool:
	var layers: Dictionary = _layers.get(map_index, {})
	if ClassDB.class_exists("VvRegionLayout"):
		return bool(ClassDB.class_call_static("VvRegionLayout", "has_terrain", layers))
	return _gd_has_terrain(layers)


func terrain_atlas(map_index: int, cell: Vector2i) -> Variant:
	var layers: Dictionary = _layers.get(map_index, {})
	var terrain: Dictionary = layers.get("terrain", {})
	return terrain.get(cell)


func water_atlas(map_index: int, cell: Vector2i) -> Variant:
	var layers: Dictionary = _layers.get(map_index, {})
	var water: Dictionary = layers.get("water", {})
	return water.get(cell)


## Flattened tile ids for collision, in maps.json order. Returns null when the
## scene does not cover the whole authored map (w x h).
func tiles(map_index: int, width: int, height: int) -> Variant:
	var layers: Dictionary = _layers.get(map_index, {})
	if ClassDB.class_exists("VvRegionLayout"):
		return ClassDB.class_call_static("VvRegionLayout", "tiles", layers, width, height)
	return _gd_tiles(layers, width, height)


func ids(map_index: int, kind: String) -> Array:
	var anchors: Dictionary = _anchors.get(map_index, {})
	if ClassDB.class_exists("VvRegionLayout"):
		return ClassDB.class_call_static("VvRegionLayout", "ids", anchors, kind)
	return _gd_ids(anchors, kind)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_region_path(map_index: int) -> String:
	return str(REGION_SCENES.get(map_index, ""))


func _gd_anchor(map_index: int, kind: String, stable_id: String) -> Variant:
	var anchors: Dictionary = _anchors[map_index]
	var per_kind: Dictionary = anchors.get(kind, {})
	return per_kind.get(stable_id)


func _gd_count(anchors: Dictionary) -> int:
	var total := 0
	for kind in anchors:
		total += (anchors[kind] as Dictionary).size()
	return total


func _gd_has_terrain(layers: Dictionary) -> bool:
	return not (layers.get("terrain", {}) as Dictionary).is_empty()


func _gd_tiles(layers: Dictionary, width: int, height: int) -> Variant:
	if width <= 0 or height <= 0:
		return null
	var terrain: Dictionary = layers.get("terrain", {})
	var water: Dictionary = layers.get("water", {})
	var out: Array = []
	out.resize(width * height)
	out.fill(0)
	var covered := 0
	for cell in terrain:
		if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
			return null
		out[cell.y * width + cell.x] = int((terrain[cell] as Vector2i).x)
		covered += 1
	for cell in water:
		if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
			return null
		out[cell.y * width + cell.x] = 6
		covered += 1
	if covered != width * height:
		return null
	return out


func _gd_ids(anchors: Dictionary, kind: String) -> Array:
	return (anchors.get(kind, {}) as Dictionary).keys()

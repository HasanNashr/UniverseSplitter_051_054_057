extends RefCounted
## Authored entity placement for the world regions (Phase 15 content pass).
##
## A region scene under scenes/world/regions/ holds one Marker2D per entity,
## grouped by kind. Each marker carries the legacy stable id as metadata:
##   metadata/entity_kind = "npcs" | "signs" | "chests" | "portals" |
##                          "gates" | "enemies" | "trainers" | "plates"
##   metadata/entity_id   = stable id from data/legacy/v1/entities.json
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


func region_path(map_index: int) -> String:
	return str(REGION_SCENES.get(map_index, ""))


func load_all() -> void:
	_anchors.clear()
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


## Reads an already instanced region tree (editor tooling and tests).
func absorb_tree(map_index: int, root: Node) -> void:
	var anchors: Dictionary = {}
	_collect(root, anchors)
	_anchors[map_index] = anchors


func _collect(node: Node, out: Dictionary) -> void:
	if node is Node2D:
		var kind := str(node.get_meta("entity_kind", ""))
		var id := str(node.get_meta("entity_id", ""))
		if kind != "" and id != "":
			var per_kind: Dictionary = out.get(kind, {})
			per_kind[id] = (node as Node2D).position
			out[kind] = per_kind
	for child in node.get_children():
		_collect(child, out)


func has_map(map_index: int) -> bool:
	return _anchors.has(map_index)


func map_indices() -> Array:
	return _anchors.keys()


## The authored anchor for one entity, or null when its region has no marker
## (the caller then keeps the legacy contract value).
func anchor(map_index: int, kind: String, stable_id: String) -> Variant:
	if not _anchors.has(map_index):
		return null
	var anchors: Dictionary = _anchors[map_index]
	var per_kind: Dictionary = anchors.get(kind, {})
	return per_kind.get(stable_id)


func count(map_index: int) -> int:
	var total := 0
	var anchors: Dictionary = _anchors.get(map_index, {})
	for kind in anchors:
		total += (anchors[kind] as Dictionary).size()
	return total


func ids(map_index: int, kind: String) -> Array:
	var anchors: Dictionary = _anchors.get(map_index, {})
	return (anchors.get(kind, {}) as Dictionary).keys()

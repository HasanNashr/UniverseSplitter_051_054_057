extends SceneTree
## Headless checks for the authored region scenes (entity placement).
##
## Run:
##   godot --headless --path . -s res://tests/world/run_region_layout_tests.gd
##
## Proves that every marker in scenes/world/regions/*.tscn maps to a legacy
## entity id and sits on its exact legacy anchor, that applying the layout
## leaves every resolved record equal to the legacy contract (no coordinate,
## collision, portal or trainer drift), that moving a marker moves the record
## coherently, that every kind round-trips on every map, and that the
## controller reads the layout.

const WorldDefs = preload("res://scripts/world/world_defs.gd")
const WorldState = preload("res://scripts/world/world_state.gd")
const WorldController = preload("res://scripts/world/world_controller.gd")
const RegionLayout = preload("res://scripts/world/region_layout.gd")

const TILE := 16
const KAMPUNG_SCENE := "res://scenes/world/regions/Kampung.tscn"
const KAKEK_ID := "npc:00-kampung-vektor:00-kakek-vektor"
const KINDS: Array[String] = [
	"npcs", "signs", "chests", "portals", "gates", "enemies", "trainers", "plates",
]

var passed := 0
var failed := 0
var _current := ""


func _init() -> void:
	_test_kampung_scene()
	_test_all_region_scenes()
	_test_apply_is_identity()
	_test_fallback_without_layout()
	_test_moved_node()
	_test_all_kinds_roundtrip()
	_test_controller_reads_layout()
	print("")
	print("REGION LAYOUT TESTS: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _begin(name: String) -> void:
	_current = name


func _check(cond: bool, what: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("FAIL [%s] %s" % [_current, what])


## Recursive value compare with float tolerance: legacy JSON mixes ints and
## floats for the same field. Pure compare lives in Rust when available.
func _same(a: Variant, b: Variant) -> bool:
	if ClassDB.class_exists("VvRunRegionLayoutTests"):
		return ClassDB.class_call_static("VvRunRegionLayoutTests", "same", a, b)
	return _gd_same(a, b)


func _gd_same(a: Variant, b: Variant) -> bool:
	if a is Dictionary and b is Dictionary:
		var da: Dictionary = a
		var db: Dictionary = b
		if da.size() != db.size():
			return false
		for key in da:
			if not db.has(key) or not _gd_same(da[key], db[key]):
				return false
		return true
	if a is Array and b is Array:
		var aa: Array = a
		var ab: Array = b
		if aa.size() != ab.size():
			return false
		for i in aa.size():
			if not _gd_same(aa[i], ab[i]):
				return false
		return true
	if (a is int or a is float) and (b is int or b is float):
		return absf(float(a) - float(b)) <= 0.0001
	return a == b


## The legacy anchor for a record, written independently of world_defs.gd so a
## wrong anchor formula cannot agree with itself.
func _legacy_anchor(kind: String, rec: Dictionary) -> Vector2:
	if ClassDB.class_exists("VvRunRegionLayoutTests"):
		return ClassDB.class_call_static("VvRunRegionLayoutTests", "legacy_anchor", kind, rec, float(TILE))
	return _gd_legacy_anchor(kind, rec)


func _gd_legacy_anchor(kind: String, rec: Dictionary) -> Vector2:
	match kind:
		"npcs":
			var p: Array = rec["position"]
			return Vector2(float(p[0]) + 8.0, float(p[1]) + 8.0)
		"signs", "chests", "plates":
			var t: Array = rec["tile"]
			return Vector2(float(t[0]) * TILE + 8.0, float(t[1]) * TILE + 8.0)
		"portals":
			var r: Array = rec["rect"]
			return Vector2(float(r[0]) + float(r[2]) * 0.5, float(r[1]) + float(r[3]) * 0.5)
		"gates":
			var g: Array = rec["rect_px"]
			return Vector2(float(g[0]) + float(g[2]) * 0.5, float(g[1]) + float(g[3]))
		"enemies":
			var c: Array = rec["center"]
			return Vector2(float(c[0]), float(c[1]))
		"trainers":
			var a: Array = (rec["patrol"] as Dictionary)["a"]
			return Vector2(float(a[0]) + 8.0, float(a[1]) + 8.0)
	return Vector2.ZERO


func _find_entity_node(root: Node, kind: String, stable_id: String) -> Node:
	if str(root.get_meta("entity_kind", "")) == kind and str(root.get_meta("entity_id", "")) == stable_id:
		return root
	for child in root.get_children():
		var found := _find_entity_node(child, kind, stable_id)
		if found != null:
			return found
	return null


func _pair(rec: Dictionary, key: String) -> Vector2:
	if ClassDB.class_exists("VvRunRegionLayoutTests"):
		return ClassDB.class_call_static("VvRunRegionLayoutTests", "pair", rec, key)
	return _gd_pair(rec, key)


func _gd_pair(rec: Dictionary, key: String) -> Vector2:
	var p: Array = rec.get(key, [0, 0])
	return Vector2(float(p[0]), float(p[1]))


func _tile(rec: Dictionary, key := "tile") -> Vector2i:
	if ClassDB.class_exists("VvRunRegionLayoutTests"):
		return ClassDB.class_call_static("VvRunRegionLayoutTests", "tile", rec, key)
	return _gd_tile(rec, key)


func _gd_tile(rec: Dictionary, key := "tile") -> Vector2i:
	var t: Array = rec.get(key, [0, 0])
	return Vector2i(int(t[0]), int(t[1]))


# --- The authored Kampung scene matches the legacy contract ---------------

func _test_kampung_scene() -> void:
	_begin("kampung-scene")
	var packed := load(KAMPUNG_SCENE) as PackedScene
	_check(packed != null, "Kampung scene is a PackedScene")
	if packed != null:
		var root := packed.instantiate()
		_check(int(root.get_meta("region_map", -1)) == 0, "Kampung scene declares region_map 0")
		root.free()
	var layout := RegionLayout.new()
	layout.load_map(0)
	_check(layout.has_map(0), "Kampung region scene loads")
	var defs := WorldDefs.new()
	var expected := 0
	for kind in KINDS:
		for rec in defs.entities_on(kind, 0):
			expected += 1
			var stable_id := str(rec.get("stable_id", ""))
			var anchor: Variant = layout.anchor(0, kind, stable_id)
			_check(anchor is Vector2, "%s %s has a marker" % [kind, stable_id])
			if anchor is Vector2:
				var want := _legacy_anchor(kind, rec)
				_check((anchor as Vector2).is_equal_approx(want),
					"%s %s anchor %s == legacy %s" % [kind, stable_id, str(anchor), str(want)])
	_check(expected == 14, "Kampung contract has 14 map-0 entities (%d)" % expected)
	_check(layout.count(0) == expected, "one marker per map-0 entity (%d vs %d)" % [layout.count(0), expected])
	for kind in KINDS:
		for stable_id in layout.ids(0, kind):
			_check(not defs.entity_by_stable_id(kind, stable_id).is_empty(),
				"%s %s exists in the contract" % [kind, stable_id])


## Every authored region scene: one marker per legacy entity, on the exact
## legacy anchor, and no marker without a contract record.
func _test_all_region_scenes() -> void:
	_begin("region-scenes")
	var defs := WorldDefs.new()
	var layout := RegionLayout.new()
	layout.load_all()
	var total := 0
	for map_index in range(defs.map_count()):
		var path: String = layout.region_path(map_index)
		_check(path != "", "map %d has a region scene" % map_index)
		var packed := load(path) as PackedScene
		_check(packed != null, "map %d scene is a PackedScene" % map_index)
		if packed == null:
			continue
		var root := packed.instantiate()
		_check(int(root.get_meta("region_map", -1)) == map_index,
			"map %d scene declares region_map %d" % [map_index, map_index])
		root.free()
		var expected := 0
		for kind in KINDS:
			for rec in defs.entities_on(kind, map_index):
				expected += 1
				var stable_id := str(rec.get("stable_id", ""))
				var anchor: Variant = layout.anchor(map_index, kind, stable_id)
				_check(anchor is Vector2, "map %d %s %s has a marker" % [map_index, kind, stable_id])
				if anchor is Vector2:
					var want := _legacy_anchor(kind, rec)
					_check((anchor as Vector2).is_equal_approx(want),
						"map %d %s %s anchor %s == legacy %s" % [map_index, kind, stable_id, str(anchor), str(want)])
		_check(layout.count(map_index) - layout.ids(map_index, "puzzles").size() == expected,
			"map %d: one marker per entity (%d vs %d)" % [map_index, layout.count(map_index) - layout.ids(map_index, "puzzles").size(), expected])
		for kind in KINDS:
			for stable_id in layout.ids(map_index, kind):
				_check(not defs.entity_by_stable_id(kind, stable_id).is_empty(),
					"map %d %s %s exists in the contract" % [map_index, kind, stable_id])
		total += expected
	_check(total == 109, "all region scenes cover 109 entities (%d)" % total)


# --- Applying the authored layout changes nothing -------------------------

func _test_apply_is_identity() -> void:
	_begin("apply-identity")
	var legacy := WorldDefs.new()
	var resolved := WorldDefs.new()
	var layout := RegionLayout.new()
	layout.load_all()
	resolved.set_region_layout(layout)
	var compared := 0
	for kind in KINDS:
		var before: Array = legacy.all_entities(kind)
		var after: Array = resolved.all_entities(kind)
		_check(before.size() == after.size(), "%s count unchanged" % kind)
		for i in mini(before.size(), after.size()):
			compared += 1
			var stable_id := str(before[i].get("stable_id", "?"))
			var same := _same(before[i], after[i])
			_check(same, "%s %s identical after layout" % [kind, stable_id])
			if not same:
				print("  legacy: ", before[i])
				print("  layout: ", after[i])
	_check(compared == 109, "every entity compared (%d)" % compared)


# --- A layout without scenes keeps the legacy tables ----------------------

func _test_fallback_without_layout() -> void:
	_begin("fallback")
	var empty := RegionLayout.new()
	_check(not empty.has_map(1), "no map is authored before the scenes load")
	_check(empty.anchor(1, "npcs", KAKEK_ID) == null, "no anchor outside loaded maps")
	var legacy := WorldDefs.new()
	var fallback := WorldDefs.new()
	fallback.set_region_layout(empty)
	for kind in KINDS:
		_check(_same(legacy.all_entities(kind), fallback.all_entities(kind)),
			"empty layout keeps every %s record" % kind)
	var layout := RegionLayout.new()
	layout.load_all()
	_check(layout.has_map(1), "Hutan region scene loads")
	_check(layout.anchor(1, "npcs", KAKEK_ID) == null, "an entity only anchors on its own map")
	var resolved := WorldDefs.new()
	resolved.set_region_layout(layout)
	for kind in KINDS:
		_check(_same(legacy.entities_on(kind, 1), resolved.entities_on(kind, 1)),
			"map 1 %s keeps the legacy contract" % kind)
	var kakek := legacy.npc_by_stable_id(KAKEK_ID)
	_check(not kakek.is_empty(), "legacy NPC lookup still works")


# --- Moving a marker moves the entity -------------------------------------

func _test_moved_node() -> void:
	_begin("moved-node")
	var packed := load(KAMPUNG_SCENE) as PackedScene
	_check(packed != null, "Kampung scene is a PackedScene")
	if packed == null:
		return
	var root := packed.instantiate()
	var node := _find_entity_node(root, "npcs", KAKEK_ID) as Node2D
	_check(node != null, "Kakek marker found")
	if node != null:
		node.position = Vector2(200, 200)
	var layout := RegionLayout.new()
	layout.absorb_tree(0, root)
	root.free()
	var defs := WorldDefs.new()
	defs.set_region_layout(layout)
	var kakek := defs.entity_by_stable_id("npcs", KAKEK_ID)
	_check(_pair(kakek, "center") == Vector2(200, 200), "moved marker moves the NPC centre")
	_check(_pair(kakek, "position") == Vector2(192, 192), "moved marker moves the NPC position")
	_check(_tile(kakek) == Vector2i(12, 12), "moved marker moves the NPC tile")
	var other := defs.entity_by_stable_id("npcs", "npc:00-kampung-vektor:01-anak-vektor")
	_check(_pair(other, "center") == Vector2(168, 104), "other NPCs keep their place")


# --- Every kind round-trips on every map ----------------------------------

func _test_all_kinds_roundtrip() -> void:
	_begin("all-kinds")
	var legacy := WorldDefs.new()
	var layout := RegionLayout.new()
	for map_index in range(legacy.map_count()):
		var root := Node2D.new()
		root.name = "Map%d" % map_index
		for kind in KINDS:
			for rec in legacy.entities_on(kind, map_index):
				var marker := Marker2D.new()
				marker.position = _legacy_anchor(kind, rec)
				marker.set_meta("entity_kind", kind)
				marker.set_meta("entity_id", str(rec.get("stable_id", "")))
				root.add_child(marker)
		layout.absorb_tree(map_index, root)
		root.free()
	var resolved := WorldDefs.new()
	resolved.set_region_layout(layout)
	for kind in KINDS:
		var before: Array = legacy.all_entities(kind)
		var after: Array = resolved.all_entities(kind)
		_check(before.size() == after.size(), "%s count after every-map layout" % kind)
		for i in mini(before.size(), after.size()):
			_check(_same(before[i], after[i]),
				"%s %s exact after anchor round-trip" % [kind, str(before[i].get("stable_id", "?"))])


# --- The controller (gameplay) reads the same layout ----------------------

func _test_controller_reads_layout() -> void:
	_begin("controller")
	var packed := load(KAMPUNG_SCENE) as PackedScene
	if packed == null:
		_check(false, "Kampung scene is a PackedScene")
		return
	var root := packed.instantiate()
	var node := _find_entity_node(root, "npcs", KAKEK_ID) as Node2D
	if node != null:
		node.position = Vector2(200, 200)
	var layout := RegionLayout.new()
	layout.absorb_tree(0, root)
	root.free()
	var defs := WorldDefs.new()
	defs.set_region_layout(layout)
	var ctl := WorldController.new()
	ctl.setup(defs, WorldState.new())
	ctl.enter_map(0, Vector2(192, 192))
	ctl.fixed_tick()
	_check(str(ctl.nearest.get("id", "")) == KAKEK_ID, "controller finds the moved Kakek")
	var legacy_ctl := WorldController.new()
	legacy_ctl.setup(WorldDefs.new(), WorldState.new())
	legacy_ctl.enter_map(0, Vector2(192, 192))
	legacy_ctl.fixed_tick()
	_check(str(legacy_ctl.nearest.get("id", "")) != KAKEK_ID, "legacy fallback keeps Kakek at the old spot")
	ctl.free()
	legacy_ctl.free()

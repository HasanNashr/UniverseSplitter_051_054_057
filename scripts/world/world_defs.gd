extends RefCounted
## Read-only access to the legacy v1 contract for the Phase 4 world proof.
##
## Loads the extracted JSON (maps, entities, dialogues, quests, flags) once and
## answers world queries for maps 0 (Kampung Vektor) and 1 (Hutan Titik).
## Nothing here mutates the contract: data/legacy is the source of truth.

const MAPS_PATH := "res://data/legacy/v1/maps.json"
const ENTITIES_PATH := "res://data/legacy/v1/entities.json"
const FLAGS_PATH := "res://data/legacy/v1/flags.json"
const LegacyContent = preload("res://core/data/legacy_content.gd")

const TILE := 16
const SOLID_TILES: Array[int] = [1, 6]
const OOB_TILE := 1

## Story flag bits, mirroring data/legacy/v1/flags.json story_flags.
const FLAG_BITS := {
	"FLAG_QUEST": 1,
	"FLAG_ENDING": 2,
	"FLAG_KEY": 4,
	"FLAG_RELIC": 8,
	"FLAG_TOKEN": 16,
	"FLAG_BLESSING": 32,
	"FLAG_SHELL": 64,
	"FLAG_CUTSCENE_EAST": 128,
}

const ENTITY_KINDS: Array[String] = [
	"npcs", "signs", "chests", "portals", "gates", "enemies", "trainers", "plates", "crates",
]

var maps: Array = []
var entities: Dictionary = {}
var minimap_encoding: Dictionary = {}
## Optional authored placement (scripts/world/region_layout.gd). When set,
## entity records resolve through the region scene markers; records without a
## marker keep the legacy contract values.
var region_layout: RefCounted = null

## Port ke Rust (gdext): VvWorldDefs memegang aturan murni (geometri map,
## encoding minimap, anchor entity, graph/portal/gate lookup, ladder quest).
## Dokumen kontrak dan region_layout tetap di sini; tanpa ekstensi metode jatuh
## ke implementasi GDScript asli (_gd).
var _rust: Object = null

var _dialogues: Dictionary = {}
var _main_quest: Dictionary = {}
var _quests: Dictionary = {}
var _flags: Dictionary = {}
var _flag_bits: Dictionary = {}
var _by_map: Dictionary = {}
var _map_by_stable: Dictionary = {}
var _resolved: Dictionary = {}
var _resolved_all: Dictionary = {}
## map_index -> map_def view whose "tiles" come from the authored region scene.
## Only populated when a region layout is attached; the loaded contract itself
## is never mutated.
var _terrain_views: Dictionary = {}


func _init() -> void:
	_ensure_rust()
	var maps_doc := _load_doc(MAPS_PATH)
	maps = maps_doc.get("maps", [])
	minimap_encoding = (maps_doc.get("collision", {}) as Dictionary).get("minimap_tile_encoding", {})
	entities = _load_doc(ENTITIES_PATH)
	var dlg_doc := LegacyContent.load_document("dialogues")
	for d in dlg_doc.get("dialogues", []):
		if d is Dictionary:
			_dialogues[str(d.get("id", ""))] = d
	_quests = LegacyContent.load_document("quests")
	_main_quest = _quests.get("main_quest", {})
	_flags = _load_doc(FLAGS_PATH)
	for f in _flags.get("story_flags", []):
		if f is Dictionary:
			_flag_bits[str(f.get("name", ""))] = int(f.get("bit", 0))
	_index_entities()


func _ensure_rust() -> void:
	if _rust != null:
		return
	if ClassDB.class_exists("VvWorldDefs"):
		_rust = ClassDB.class_call_static("VvWorldDefs", "create")


func _load_doc(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	push_error("Legacy contract tidak bisa dibaca: " + path)
	return {}


func _index_entities() -> void:
	_by_map = {}
	_resolved = {}
	_resolved_all = {}
	for kind in ENTITY_KINDS:
		var per_map: Dictionary = {}
		var resolved_all: Array = []
		for rec in entities.get(kind, []):
			if not (rec is Dictionary):
				continue
			var resolved := _resolve_record(kind, rec)
			var m := int(resolved.get("map", -1))
			if not per_map.has(m):
				per_map[m] = []
			(per_map[m] as Array).append(resolved)
			resolved_all.append(resolved)
			var stable_id := str(resolved.get("stable_id", ""))
			if stable_id != "":
				_resolved[stable_id] = resolved
		_by_map[kind] = per_map
		_resolved_all[kind] = resolved_all


## Replaces entity placement with the authored region scenes (if any).
## Records without a scene marker keep the legacy contract values. Painted
## Terrain/Water layers in the region scene also become the map tile source, so
## edits made in the Godot editor are what the game runs.
func set_region_layout(layout: RefCounted) -> void:
	region_layout = layout
	_apply_region_terrain()
	_index_entities()


func _apply_region_terrain() -> void:
	_terrain_views.clear()
	for i in maps.size():
		if not region_layout.has_terrain(i):
			continue
		var d: Dictionary = maps[i]
		var tiles: Variant = region_layout.tiles(i, int(d.get("w", 0)), int(d.get("h", 0)))
		if tiles == null:
			push_error("Terrain region scene tidak cocok dengan maps.json: map %d" % i)
			continue
		var view: Dictionary = d.duplicate(false)
		view["tiles"] = tiles
		_terrain_views[i] = view


## Atlas coordinates painted in the editor for a terrain cell, or null when
## the region scene does not author terrain.
func terrain_atlas(index: int, cell: Vector2i) -> Variant:
	if region_layout == null:
		return null
	return region_layout.terrain_atlas(index, cell)


func water_atlas(index: int, cell: Vector2i) -> Variant:
	if region_layout == null:
		return null
	return region_layout.water_atlas(index, cell)


func _resolve_record(kind: String, rec: Dictionary) -> Dictionary:
	if region_layout == null:
		return rec
	var stable_id := str(rec.get("stable_id", ""))
	if stable_id == "":
		return rec
	var anchor: Variant = region_layout.anchor(int(rec.get("map", -1)), kind, stable_id)
	if not (anchor is Vector2):
		return rec
	if (anchor as Vector2).is_equal_approx(_record_anchor(kind, rec)):
		return rec
	var out := rec.duplicate(true)
	_apply_anchor(kind, out, anchor)
	return out


## The anchor a record already sits at, mirroring region_layout.gd. Kept
## separate from the scene reader so an unchanged marker returns the legacy
## record untouched (same reference, no coordinate drift).
func _record_anchor(kind: String, rec: Dictionary) -> Vector2:
	if _rust != null:
		return _rust.call("record_anchor", kind, rec, TILE)
	return _gd_record_anchor(kind, rec)


func _gd_record_anchor(kind: String, rec: Dictionary) -> Vector2:
	match kind:
		"npcs":
			var p: Array = rec.get("position", [0, 0])
			return Vector2(float(p[0]) + 8.0, float(p[1]) + 8.0)
		"signs", "chests", "plates":
			var t: Array = rec.get("tile", [0, 0])
			return Vector2(float(t[0]) * TILE + 8.0, float(t[1]) * TILE + 8.0)
		"portals":
			var r: Array = rec.get("rect", [0, 0, 0, 0])
			return Vector2(float(r[0]) + float(r[2]) * 0.5, float(r[1]) + float(r[3]) * 0.5)
		"gates":
			var g: Array = rec.get("rect_px", [0, 0, 0, 0])
			return Vector2(float(g[0]) + float(g[2]) * 0.5, float(g[1]) + float(g[3]))
		"enemies":
			var c: Array = rec.get("center", [0, 0])
			return Vector2(float(c[0]), float(c[1]))
		"trainers":
			var a: Array = (rec.get("patrol", {}) as Dictionary).get("a", [0, 0])
			return Vector2(float(a[0]) + 8.0, float(a[1]) + 8.0)
	return Vector2.ZERO


## Moves every field a consumer reads by the marker delta instead of
## recomputing it, so legacy quirks (an NPC tile that is not exactly
## floor(position / 16), portal center_tile, trainer patrol length) survive an
## unmoved marker byte for byte and shift coherently when one is moved.
func _apply_anchor(kind: String, rec: Dictionary, anchor: Vector2) -> void:
	if _rust != null:
		_rust.call("apply_anchor", kind, rec, anchor, TILE)
		return
	_gd_apply_anchor(kind, rec, anchor)


func _gd_apply_anchor(kind: String, rec: Dictionary, anchor: Vector2) -> void:
	var delta := anchor - _record_anchor(kind, rec)
	if delta == Vector2.ZERO:
		return
	match kind:
		"npcs":
			_shift_pair(rec, "position", delta)
			_shift_pair(rec, "center", delta)
			_shift_tile(rec, "tile", delta)
		"signs", "chests", "plates":
			_shift_pair(rec, "center", delta)
			_shift_tile(rec, "tile", delta)
		"portals":
			_shift_rect(rec, "rect", delta)
			_shift_tile(rec, "center_tile", delta)
		"gates":
			_shift_rect(rec, "rect_px", delta)
		"enemies":
			_shift_pair(rec, "center", delta)
			_shift_pair(rec, "position", delta)
		"trainers":
			var patrol: Dictionary = rec.get("patrol", {})
			_shift_pair(patrol, "a", delta)
			_shift_pair(patrol, "b", delta)
			rec["patrol"] = patrol


func _keep_number(original: Variant, value: float) -> Variant:
	if _rust != null:
		return _rust.call("keep_number", original, value)
	return _gd_keep_number(original, value)


func _gd_keep_number(original: Variant, value: float) -> Variant:
	if original is int and is_equal_approx(value, roundf(value)):
		return int(roundf(value))
	return value


func _shift_pair(rec: Dictionary, key: String, delta: Vector2) -> void:
	if _rust != null:
		_rust.call("shift_pair", rec, key, delta)
		return
	_gd_shift_pair(rec, key, delta)


func _gd_shift_pair(rec: Dictionary, key: String, delta: Vector2) -> void:
	if not rec.has(key):
		return
	var pair: Array = rec[key]
	if pair.size() < 2:
		return
	rec[key] = [
		_keep_number(pair[0], float(pair[0]) + delta.x),
		_keep_number(pair[1], float(pair[1]) + delta.y),
	]


## Tile coordinates follow the entity centre, so half-tile moves still land
## on a valid tile and an unmoved marker keeps the exact legacy tile.
func _shift_tile(rec: Dictionary, key: String, delta: Vector2) -> void:
	if _rust != null:
		_rust.call("shift_tile", rec, key, delta, TILE)
		return
	_gd_shift_tile(rec, key, delta)


func _gd_shift_tile(rec: Dictionary, key: String, delta: Vector2) -> void:
	if not rec.has(key):
		return
	var tile: Array = rec[key]
	var center := Vector2(float(tile[0]) * TILE + 8.0, float(tile[1]) * TILE + 8.0) + delta
	rec[key] = [floori(center.x / TILE), floori(center.y / TILE)]


## Only the origin moves; size (w, h) and any extra fields stay as authored.
func _shift_rect(rec: Dictionary, key: String, delta: Vector2) -> void:
	if _rust != null:
		_rust.call("shift_rect", rec, key, delta)
		return
	_gd_shift_rect(rec, key, delta)


func _gd_shift_rect(rec: Dictionary, key: String, delta: Vector2) -> void:
	if not rec.has(key):
		return
	var rect: Array = rec[key]
	if rect.size() < 2:
		return
	var out := rect.duplicate()
	out[0] = _keep_number(rect[0], float(rect[0]) + delta.x)
	out[1] = _keep_number(rect[1], float(rect[1]) + delta.y)
	rec[key] = out


# --- Map geometry --------------------------------------------------------

func map_count() -> int:
	return maps.size()


func map_def(index: int) -> Dictionary:
	if index < 0 or index >= maps.size():
		return {}
	if _terrain_views.has(index):
		return _terrain_views[index]
	return maps[index]


func map_name(index: int) -> String:
	return str(map_def(index).get("name", "?"))


func map_stable_id(index: int) -> String:
	return str(map_def(index).get("stable_id", ""))


func map_size_tiles(index: int) -> Vector2i:
	var d := map_def(index)
	return Vector2i(int(d.get("w", 0)), int(d.get("h", 0)))


func map_pixel_size(index: int) -> Vector2i:
	if _rust != null:
		return _rust.call("map_pixel_size", map_size_tiles(index), TILE)
	return _gd_map_pixel_size(index)


func _gd_map_pixel_size(index: int) -> Vector2i:
	return map_size_tiles(index) * TILE


func spawn(index: int) -> Vector2:
	if _rust != null:
		return _rust.call("spawn", map_def(index))
	return _gd_spawn(index)


func _gd_spawn(index: int) -> Vector2:
	var s: Array = map_def(index).get("spawn", [0, 0])
	return Vector2(float(s[0]), float(s[1]))


func tile_at(index: int, tx: int, ty: int) -> int:
	if _rust != null:
		var d := map_def(index)
		var tiles: Array = []
		tiles.assign(d.get("tiles", []))
		return int(_rust.call("tile_at", tiles, int(d.get("w", 0)), int(d.get("h", 0)), tx, ty, OOB_TILE))
	return _gd_tile_at(index, tx, ty)


func _gd_tile_at(index: int, tx: int, ty: int) -> int:
	var d := map_def(index)
	var w := int(d.get("w", 0))
	var h := int(d.get("h", 0))
	if tx < 0 or ty < 0 or tx >= w or ty >= h:
		return OOB_TILE
	var tiles: Array = d.get("tiles", [])
	return int(tiles[ty * w + tx])


func is_solid_tile(index: int, tx: int, ty: int) -> bool:
	if _rust != null:
		var solid: Array = []
		solid.assign(SOLID_TILES)
		return bool(_rust.call("is_solid_tile", tile_at(index, tx, ty), solid))
	return _gd_is_solid_tile(index, tx, ty)


func _gd_is_solid_tile(index: int, tx: int, ty: int) -> bool:
	return SOLID_TILES.has(tile_at(index, tx, ty))


## Legacy minimap encoding: {1: 1, 6: 2, other: 0} (collision section).
func minimap_value(tile_id: int) -> int:
	if _rust != null:
		return int(_rust.call("minimap_value", tile_id, minimap_encoding))
	return _gd_minimap_value(tile_id)


func _gd_minimap_value(tile_id: int) -> int:
	if minimap_encoding.has(str(tile_id)):
		return int(minimap_encoding[str(tile_id)])
	return int(minimap_encoding.get("other", 0))


# --- Entities ------------------------------------------------------------

func entities_on(kind: String, index: int) -> Array:
	var per_map: Dictionary = _by_map.get(kind, {})
	if per_map.has(index):
		return per_map[index]
	return []


func npcs_on(index: int) -> Array:
	return entities_on("npcs", index)


func signs_on(index: int) -> Array:
	return entities_on("signs", index)


func chests_on(index: int) -> Array:
	return entities_on("chests", index)


func portals_on(index: int) -> Array:
	return entities_on("portals", index)


func gates_on(index: int) -> Array:
	return entities_on("gates", index)


func enemies_on(index: int) -> Array:
	return entities_on("enemies", index)


func trainers_on(index: int) -> Array:
	return entities_on("trainers", index)


func gate_open(gate: Dictionary, flags: int) -> bool:
	var req: Variant = gate.get("requires_flag")
	if req is Dictionary:
		var raw_name: Variant = (req as Dictionary).get("name")
		if raw_name == null or str(raw_name) == "":
			return true
		var bit := flag_bit(str(raw_name))
		return bit != 0 and (flags & bit) != 0
	return true


func flag_bit(name: String) -> int:
	if _flag_bits.has(name):
		return int(_flag_bits[name])
	return int(FLAG_BITS.get(name, 0))


func npc_by_stable_id(stable_id: String) -> Dictionary:
	for n in all_entities("npcs"):
		if str(n.get("stable_id", "")) == stable_id:
			return n
	return {}


# --- Dialogues and objectives -------------------------------------------

func dialogue(id: String) -> Dictionary:
	return _dialogues.get(id, {})


func dialogue_pages(id: String) -> Array:
	if _rust != null:
		return _rust.call("dialogue_pages_text", dialogue(id).get("pages", []))
	return _gd_dialogue_pages(id)


func _gd_dialogue_pages(id: String) -> Array:
	var pages: Array = []
	for p in dialogue(id).get("pages", []):
		pages.append(str(p))
	return pages


func dialogue_speaker(id: String) -> String:
	return str(dialogue(id).get("speaker", ""))


## Main quest ladder: first matching stage in priority order
## (ending > key > quest > default), exactly like GameEngine::get_quest_text.
func main_quest_text(flags: int) -> String:
	if _rust != null:
		var bits: Dictionary = _flag_bits.duplicate()
		bits.merge(FLAG_BITS, false)
		return str(_rust.call("main_quest_text", _main_quest.get("stages", []), flags, bits))
	return _gd_main_quest_text(flags)


func _gd_main_quest_text(flags: int) -> String:
	for stage in _main_quest.get("stages", []):
		if not (stage is Dictionary):
			continue
		var flag_name: Variant = stage.get("flag")
		if flag_name == null:
			return str(stage.get("text", ""))
		var bit := flag_bit(str(flag_name))
		if bit != 0 and (flags & bit) != 0:
			return str(stage.get("text", ""))
	return ""


func main_quest_title() -> String:
	return str(_main_quest.get("title", "Kristal di Timur"))


# --- Phase 9: whole-contract access -------------------------------------

func map_index_by_stable_id(stable_id: String) -> int:
	if _map_by_stable.is_empty():
		for m in maps:
			if m is Dictionary:
				_map_by_stable[str(m.get("stable_id", ""))] = int(m.get("id", -1))
	return int(_map_by_stable.get(stable_id, -1))


func all_entities(kind: String) -> Array:
	return _resolved_all.get(kind, [])


func entity_by_stable_id(kind: String, stable_id: String) -> Dictionary:
	if _resolved.has(stable_id):
		return _resolved[stable_id]
	for rec in all_entities(kind):
		if str(rec.get("stable_id", "")) == stable_id:
			return rec
	return {}


func plates_on(index: int) -> Array:
	return entities_on("plates", index)


## Authored puzzle marker (`entity_kind = "puzzles"`) in the region scene, or
## null when the region has no such marker (callers use their resource fallback).
func puzzle_point(index: int, puzzle_id: String) -> Variant:
	if region_layout == null:
		return null
	return region_layout.anchor(index, "puzzles", puzzle_id)


func crates_on(index: int) -> Array:
	return entities_on("crates", index)


func graph_edges() -> Array:
	return (entities.get("world_graph", {}) as Dictionary).get("edges", [])


func graph_nodes() -> Array:
	return (entities.get("world_graph", {}) as Dictionary).get("nodes", [])


func neighbors(index: int) -> Array:
	if _rust != null:
		return _rust.call("neighbors", index, graph_edges())
	return _gd_neighbors(index)


func _gd_neighbors(index: int) -> Array:
	var out: Array = []
	for edge in graph_edges():
		var a := int(edge[0])
		var b := int(edge[1])
		if a == index:
			out.append(b)
		elif b == index:
			out.append(a)
	return out


func portal_between(from_map: int, to_map: int) -> Dictionary:
	if _rust != null:
		return _rust.call("portal_between", portals_on(from_map), to_map)
	return _gd_portal_between(from_map, to_map)


func _gd_portal_between(from_map: int, to_map: int) -> Dictionary:
	for p in portals_on(from_map):
		if int(p.get("target_map", -1)) == to_map:
			return p
	return {}


func gate_by_id(index: int, gate_id: int) -> Dictionary:
	if _rust != null:
		return _rust.call("gate_by_id", gates_on(index), gate_id)
	return _gd_gate_by_id(index, gate_id)


func _gd_gate_by_id(index: int, gate_id: int) -> Dictionary:
	for g in gates_on(index):
		if int(g.get("id", -1)) == gate_id:
			return g
	return {}


func quests_doc() -> Dictionary:
	return _quests


func main_quest_def() -> Dictionary:
	return _main_quest


func side_quest_def() -> Dictionary:
	return _quests.get("side_quest", {})


func forest_current_def() -> Dictionary:
	return _quests.get("forest_current", {})


func harbor_chart_def() -> Dictionary:
	return _quests.get("harbor_chart", {})


func vector_gate_def() -> Dictionary:
	return _quests.get("vector_gate", {})


func cutscene_east_def() -> Dictionary:
	return _quests.get("cutscene_east", {})


func flags_doc() -> Dictionary:
	return _flags


func progress_key_def(key: String) -> Dictionary:
	if _rust != null:
		return _rust.call("progress_key_def", _flags.get("progress_keys", []), key)
	return _gd_progress_key_def(key)


func _gd_progress_key_def(key: String) -> Dictionary:
	for entry in _flags.get("progress_keys", []):
		if str(entry.get("key", "")) == key:
			return entry
	return {}


func dialogue_doc(id: String) -> Dictionary:
	return _dialogues.get(id, {})


func dialogue_repeat_pages(id: String) -> Array:
	var pages: Array = []
	for p in dialogue_doc(id).get("repeat_pages", []):
		pages.append(str(p))
	return pages

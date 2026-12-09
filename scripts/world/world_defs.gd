extends RefCounted
## Read-only access to the legacy v1 contract for the Phase 4 world proof.
##
## Loads the extracted JSON (maps, entities, dialogues, quests, flags) once and
## answers world queries for maps 0 (Kampung Vektor) and 1 (Hutan Titik).
## Nothing here mutates the contract: data/legacy is the source of truth.

const MAPS_PATH := "res://data/legacy/v1/maps.json"
const ENTITIES_PATH := "res://data/legacy/v1/entities.json"
const DIALOGUES_PATH := "res://data/legacy/v1/dialogues.json"
const QUESTS_PATH := "res://data/legacy/v1/quests.json"
const FLAGS_PATH := "res://data/legacy/v1/flags.json"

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

var _dialogues: Dictionary = {}
var _main_quest: Dictionary = {}
var _quests: Dictionary = {}
var _flags: Dictionary = {}
var _flag_bits: Dictionary = {}
var _by_map: Dictionary = {}
var _map_by_stable: Dictionary = {}


func _init() -> void:
	var maps_doc := _load_doc(MAPS_PATH)
	maps = maps_doc.get("maps", [])
	minimap_encoding = (maps_doc.get("collision", {}) as Dictionary).get("minimap_tile_encoding", {})
	entities = _load_doc(ENTITIES_PATH)
	var dlg_doc := _load_doc(DIALOGUES_PATH)
	for d in dlg_doc.get("dialogues", []):
		if d is Dictionary:
			_dialogues[str(d.get("id", ""))] = d
	_quests = _load_doc(QUESTS_PATH)
	_main_quest = _quests.get("main_quest", {})
	_flags = _load_doc(FLAGS_PATH)
	for f in _flags.get("story_flags", []):
		if f is Dictionary:
			_flag_bits[str(f.get("name", ""))] = int(f.get("bit", 0))
	_index_entities()


func _load_doc(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	push_error("Legacy contract tidak bisa dibaca: " + path)
	return {}


func _index_entities() -> void:
	for kind in ENTITY_KINDS:
		var per_map: Dictionary = {}
		for rec in entities.get(kind, []):
			if not (rec is Dictionary):
				continue
			var m := int(rec.get("map", -1))
			if not per_map.has(m):
				per_map[m] = []
			(per_map[m] as Array).append(rec)
		_by_map[kind] = per_map


# --- Map geometry --------------------------------------------------------

func map_count() -> int:
	return maps.size()


func map_def(index: int) -> Dictionary:
	if index < 0 or index >= maps.size():
		return {}
	return maps[index]


func map_name(index: int) -> String:
	return str(map_def(index).get("name", "?"))


func map_stable_id(index: int) -> String:
	return str(map_def(index).get("stable_id", ""))


func map_size_tiles(index: int) -> Vector2i:
	var d := map_def(index)
	return Vector2i(int(d.get("w", 0)), int(d.get("h", 0)))


func map_pixel_size(index: int) -> Vector2i:
	return map_size_tiles(index) * TILE


func spawn(index: int) -> Vector2:
	var s: Array = map_def(index).get("spawn", [0, 0])
	return Vector2(float(s[0]), float(s[1]))


func tile_at(index: int, tx: int, ty: int) -> int:
	var d := map_def(index)
	var w := int(d.get("w", 0))
	var h := int(d.get("h", 0))
	if tx < 0 or ty < 0 or tx >= w or ty >= h:
		return OOB_TILE
	var tiles: Array = d.get("tiles", [])
	return int(tiles[ty * w + tx])


func is_solid_tile(index: int, tx: int, ty: int) -> bool:
	return SOLID_TILES.has(tile_at(index, tx, ty))


## Legacy minimap encoding: {1: 1, 6: 2, other: 0} (collision section).
func minimap_value(tile_id: int) -> int:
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
	for n in entities.get("npcs", []):
		if str(n.get("stable_id", "")) == stable_id:
			return n
	return {}


# --- Dialogues and objectives -------------------------------------------

func dialogue(id: String) -> Dictionary:
	return _dialogues.get(id, {})


func dialogue_pages(id: String) -> Array:
	var pages: Array = []
	for p in dialogue(id).get("pages", []):
		pages.append(str(p))
	return pages


func dialogue_speaker(id: String) -> String:
	return str(dialogue(id).get("speaker", ""))


## Main quest ladder: first matching stage in priority order
## (ending > key > quest > default), exactly like GameEngine::get_quest_text.
func main_quest_text(flags: int) -> String:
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
	var out: Array = []
	for rec in entities.get(kind, []):
		if rec is Dictionary:
			out.append(rec)
	return out


func entity_by_stable_id(kind: String, stable_id: String) -> Dictionary:
	for rec in all_entities(kind):
		if str(rec.get("stable_id", "")) == stable_id:
			return rec
	return {}


func plates_on(index: int) -> Array:
	return entities_on("plates", index)


func crates_on(index: int) -> Array:
	return entities_on("crates", index)


func graph_edges() -> Array:
	return (entities.get("world_graph", {}) as Dictionary).get("edges", [])


func graph_nodes() -> Array:
	return (entities.get("world_graph", {}) as Dictionary).get("nodes", [])


func neighbors(index: int) -> Array:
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
	for p in portals_on(from_map):
		if int(p.get("target_map", -1)) == to_map:
			return p
	return {}


func gate_by_id(index: int, gate_id: int) -> Dictionary:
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

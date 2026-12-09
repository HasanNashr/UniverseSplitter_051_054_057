extends RefCounted
## Mutable world state for the Phase 4 proof.
##
## Mirrors the legacy save model: story flags are one u8 bitmask (OR-merged,
## never cleared by the restore path), chest/crate progress and visited regions
## are sets, and quest-progress keys (sq/vg/fc) are small integers. Serializable
## to a Dictionary for SaveService round-trips.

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

const STAMINA_MAX := 100.0

var map_index := 0
var player_pos := Vector2.ZERO
var facing := Vector2.DOWN
var stamina := STAMINA_MAX
var sprinting := false
var flags := 0
var chest_taken: Dictionary = {}
var visited: Dictionary = {}
var clues: Dictionary = {}
var portal_uses := 0
var ticks := 0
## Quest progress keys from the legacy stage_state (forest current path).
var progress_fc := 0


func reset() -> void:
	map_index = 0
	player_pos = Vector2.ZERO
	facing = Vector2.DOWN
	stamina = STAMINA_MAX
	sprinting = false
	flags = 0
	chest_taken = {}
	visited = {}
	clues = {}
	portal_uses = 0
	ticks = 0
	progress_fc = 0


func has_flag(bit: int) -> bool:
	return bit != 0 and (flags & bit) != 0


func has_flag_name(name: String) -> bool:
	return has_flag(flag_bit(name))


## OR-merge one flag bit. Returns true when the mask actually changed.
func set_flag(bit: int) -> bool:
	if bit == 0 or (flags & bit) != 0:
		return false
	flags |= bit
	return true


func set_flag_name(name: String) -> bool:
	return set_flag(flag_bit(name))


func flag_bit(name: String) -> int:
	return int(FLAG_BITS.get(name, 0))


func add_clue(id: String, text: String) -> bool:
	if id == "" or clues.has(id):
		return false
	clues[id] = text
	return true


func mark_visited(index: int) -> void:
	visited[index] = true


func to_dict() -> Dictionary:
	return {
		"map_index": map_index,
		"player_x": player_pos.x,
		"player_y": player_pos.y,
		"facing_x": facing.x,
		"facing_y": facing.y,
		"stamina": stamina,
		"flags": flags,
		"chest_taken": chest_taken.keys(),
		"visited": visited.keys(),
		"clues": clues.duplicate(),
		"portal_uses": portal_uses,
		"ticks": ticks,
		"progress_fc": progress_fc,
	}


func from_dict(data: Dictionary) -> bool:
	if data.is_empty():
		return false
	map_index = int(data.get("map_index", 0))
	player_pos = Vector2(float(data.get("player_x", 0.0)), float(data.get("player_y", 0.0)))
	facing = Vector2(float(data.get("facing_x", 0.0)), float(data.get("facing_y", 1.0)))
	stamina = clampf(float(data.get("stamina", STAMINA_MAX)), 0.0, STAMINA_MAX)
	flags = int(data.get("flags", 0)) & 0xFF
	chest_taken = {}
	for id in data.get("chest_taken", []):
		chest_taken[str(id)] = true
	visited = {}
	for id in data.get("visited", []):
		visited[int(id)] = true
	clues = {}
	var raw_clues: Variant = data.get("clues", {})
	if raw_clues is Dictionary:
		for id in (raw_clues as Dictionary):
			clues[str(id)] = str(raw_clues[id])
	portal_uses = int(data.get("portal_uses", 0))
	ticks = int(data.get("ticks", 0))
	progress_fc = int(data.get("progress_fc", 0))
	return true

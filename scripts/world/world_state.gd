extends RefCounted
## Mutable world state for all eight Vector Valley regions (Phase 9).
##
## Legacy truth lives in RpgStageState (core/rpg): the same `f/e/t/c/coins/
## tonics/chart/report/sq/vg/fc` payload the old server stored, with the exact
## v1 parser/encoder. This class adds what the legacy client kept beside the
## slot: map/position, party HP, taken chests, visited regions and journal
## clues. `flags`, `progress_fc` and the quest keys are views over the stage so
## older Phase 4 call sites keep working without a second source of truth.

const TUNING := preload("res://core/tuning/game_tuning.tres")

var catalog: RpgCatalog
var stage: RpgStageState
var party: RpgParty

var map_index := 0
var player_pos := Vector2.ZERO
var facing := Vector2.DOWN
var stamina := TUNING.stamina_max
var sprinting := false
var chest_taken: Dictionary = {}
var visited: Dictionary = {}
var clues: Dictionary = {}
var talked: Dictionary = {}
var portal_uses := 0
var ticks := 0

## Views over the stage payload (kept for Phase 4 call sites and tests).
var flags: int:
	get:
		return stage.flags
	set(value):
		stage.flags = value & 0xFF

var progress_fc: int:
	get:
		return stage.fc
	set(value):
		stage.fc = clampi(value, 0, RpgStageState.MAX_FC)


func _init(p_catalog: RpgCatalog = null, p_stage: RpgStageState = null, p_party: RpgParty = null) -> void:
	catalog = p_catalog if p_catalog != null else RpgCatalog.from_legacy()
	# Optional injection: the Vector Flow menu and the world must share one
	# authoritative stage/party (RpgSession) instead of two drifting copies.
	stage = p_stage if p_stage != null else RpgStageState.new(catalog)
	party = p_party if p_party != null else RpgParty.new(catalog)
	reset()


func reset() -> void:
	map_index = 0
	player_pos = Vector2.ZERO
	facing = Vector2.DOWN
	stamina = TUNING.stamina_max
	sprinting = false
	chest_taken = {}
	visited = {}
	clues = {}
	talked = {}
	portal_uses = 0
	ticks = 0
	stage.reset()
	party.reset()


# --- Flags / quest progress ------------------------------------------------

func has_flag(bit: int) -> bool:
	return bit != 0 and (stage.flags & bit) != 0


func has_flag_name(name: String) -> bool:
	return has_flag(flag_bit(name))


## OR-merge one flag bit. Returns true when the mask actually changed.
func set_flag(bit: int) -> bool:
	if bit == 0 or (stage.flags & bit) != 0:
		return false
	stage.flags |= bit
	return true


func set_flag_name(name: String) -> bool:
	return set_flag(flag_bit(name))


func flag_bit(name: String) -> int:
	if catalog != null:
		return catalog.flag_bit(name)
	return 0


func all_flags(names: Array) -> bool:
	for name in names:
		if not has_flag_name(str(name)):
			return false
	return true


func add_clue(id: String, text: String) -> bool:
	if id == "" or clues.has(id):
		return false
	clues[id] = text
	return true


func mark_talked(id: String) -> void:
	if id != "":
		talked[id] = true


func was_talked(id: String) -> bool:
	return talked.has(id)


func mark_visited(index: int) -> void:
	visited[index] = true


# --- Enemies / trainers / crates ------------------------------------------

func enemy_cleared(stable_id: String) -> bool:
	return stage.is_enemy_cleared(stable_id)


func mark_enemy_cleared(stable_id: String) -> bool:
	return stage.set_enemy_cleared(stable_id, true)


func trainer_cleared(stable_id: String) -> bool:
	if catalog == null:
		return false
	for trainer in catalog.all_trainers():
		if str(trainer.get("stable_id", "")) == stable_id:
			var offset := int(trainer.get("save_bit", {}).get("global_offset", -1))
			return offset >= 0 and offset < stage.trainers.size() and stage.trainers[offset]
	return false


func mark_trainer_cleared(stable_id: String) -> bool:
	if catalog == null:
		return false
	for trainer in catalog.all_trainers():
		if str(trainer.get("stable_id", "")) == stable_id:
			var offset := int(trainer.get("save_bit", {}).get("global_offset", -1))
			if offset >= 0 and offset < stage.trainers.size():
				stage.trainers[offset] = true
				return true
	return false


func crate_tile(map: int) -> Vector2i:
	return stage.crate_tile(map)


func set_crate_tile(map: int, tile: Vector2i) -> void:
	if map < 0 or map >= stage.crates.size():
		return
	if (stage.crates[map] as Array).is_empty():
		return
	stage.crates[map][0] = tile


func plate_gate_open() -> bool:
	return stage.gate_open(2)


# --- Stage state text ----------------------------------------------------

func stage_state_text() -> String:
	return stage.encode()


func apply_stage_state(text: String) -> Dictionary:
	var result := stage.decode(text)
	if bool(result.get("ok", false)):
		_sync_chests_from_flags()
	return result


## Stage fields are authoritative for chests: a chest whose grant flag is set
## cannot be reopened after a reload.
func _sync_chests_from_flags() -> void:
	if catalog == null:
		return
	for source in catalog.flags.get("chest_flag_sources", []):
		if has_flag(int(source.get("flag_bit", 0))):
			chest_taken[str(source.get("chest", ""))] = true


# --- Serialisation -------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"map_index": map_index,
		"player_x": player_pos.x,
		"player_y": player_pos.y,
		"facing_x": facing.x,
		"facing_y": facing.y,
		"stamina": stamina,
		"stage": stage.to_dict(),
		"party": party.to_dict(),
		"chest_taken": chest_taken.keys(),
		"visited": visited.keys(),
		"clues": clues.duplicate(),
		"talked": talked.keys(),
		"portal_uses": portal_uses,
		"ticks": ticks,
	}


func from_dict(data: Dictionary) -> bool:
	if data.is_empty():
		return false
	map_index = int(data.get("map_index", 0))
	player_pos = Vector2(float(data.get("player_x", 0.0)), float(data.get("player_y", 0.0)))
	facing = Vector2(float(data.get("facing_x", 0.0)), float(data.get("facing_y", 1.0)))
	stamina = clampf(float(data.get("stamina", TUNING.stamina_max)), 0.0, TUNING.stamina_max)
	if data.has("stage"):
		stage.from_dict(data.get("stage", {}))
	else:
		# Phase 4 payloads stored the few fields they knew at the top level.
		stage.reset()
		stage.flags = int(data.get("flags", 0)) & 0xFF
		stage.fc = clampi(int(data.get("progress_fc", 0)), 0, RpgStageState.MAX_FC)
	party.from_dict(data.get("party", {}))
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
	talked = {}
	for id in data.get("talked", []):
		talked[str(id)] = true
	portal_uses = int(data.get("portal_uses", 0))
	ticks = int(data.get("ticks", 0))
	_sync_chests_from_flags()
	return true

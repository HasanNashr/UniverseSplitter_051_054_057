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
## Bab 4: the basis bridge stays open once solved, and the selected columns
## survive a reload so the panel reopens exactly where the player left it.
var basis_open := false
var basis_pair: Array = []
## Bab 5: weather state of the Markov chain plus the number of steps taken.
var weather_index := 0
var weather_turn := 0
## Bab 5: battle turn log keyed by a unique id ("<encounter>:<turn>") so a
## retried save can never append the same record twice.
var battle_log: Dictionary = {}
## Sprint 04 B1 and Sprint 05 L2. Additive fields in the world snapshot so
## the legacy stage codec and older save slots stay compatible.
var vault_unlocked := false
var mirror_puzzle_solved := false
var spl_calibrated := false
var lift_activated := false
var skill_rank_verified := false
## Sprint 05 L1 Altar Ortonormal and L3 Guardian Eigen.
var subspace_verified := false
var ortho_gate_unlocked := false
var tower_boss_defeated := false

## Port ke Rust (gdext): VvWorldState memegang aturan pembukuan murni (mask
## flag, clue/talked/visited, log battle idempoten, sinkron peti, proyeksi
## simpanan). Field hidup dan stage/party tetap di sini; tanpa ekstensi metode
## jatuh ke implementasi GDScript asli (_gd).
var _rust: Object = null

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
	_ensure_rust()
	catalog = p_catalog if p_catalog != null else RpgCatalog.from_legacy()
	# Optional injection: the Vector Flow menu and the world must share one
	# authoritative stage/party (RpgSession) instead of two drifting copies.
	stage = p_stage if p_stage != null else RpgStageState.new(catalog)
	party = p_party if p_party != null else RpgParty.new(catalog)
	reset()


func _ensure_rust() -> void:
	if _rust != null:
		return
	if ClassDB.class_exists("VvWorldState"):
		_rust = ClassDB.class_call_static("VvWorldState", "create")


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
	basis_open = false
	basis_pair = []
	weather_index = 0
	weather_turn = 0
	battle_log = {}
	vault_unlocked = false
	mirror_puzzle_solved = false
	spl_calibrated = false
	lift_activated = false
	skill_rank_verified = false
	subspace_verified = false
	ortho_gate_unlocked = false
	tower_boss_defeated = false
	stage.reset()
	party.reset()


# --- Flags / quest progress ------------------------------------------------

func has_flag(bit: int) -> bool:
	if _rust != null:
		return bool(_rust.call("has_flag", stage.flags, bit))
	return _gd_has_flag(bit)


func _gd_has_flag(bit: int) -> bool:
	return bit != 0 and (stage.flags & bit) != 0


func has_flag_name(name: String) -> bool:
	return has_flag(flag_bit(name))


## OR-merge one flag bit. Returns true when the mask actually changed.
func set_flag(bit: int) -> bool:
	if _rust != null:
		var result: Dictionary = _rust.call("set_flag", stage.flags, bit)
		if bool(result["changed"]):
			stage.flags = int(result["flags"])
			return true
		return false
	return _gd_set_flag(bit)


func _gd_set_flag(bit: int) -> bool:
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
	if _rust != null:
		return bool(_rust.call("add_clue", clues, id, text))
	return _gd_add_clue(id, text)


func _gd_add_clue(id: String, text: String) -> bool:
	if id == "" or clues.has(id):
		return false
	clues[id] = text
	return true


func mark_talked(id: String) -> void:
	if _rust != null:
		_rust.call("mark_talked", talked, id)
		return
	_gd_mark_talked(id)


func _gd_mark_talked(id: String) -> void:
	if id != "":
		talked[id] = true


func was_talked(id: String) -> bool:
	if _rust != null:
		return bool(_rust.call("was_talked", talked, id))
	return _gd_was_talked(id)


func _gd_was_talked(id: String) -> bool:
	return talked.has(id)


func mark_visited(index: int) -> void:
	if _rust != null:
		_rust.call("mark_visited", visited, index)
		return
	_gd_mark_visited(index)


func _gd_mark_visited(index: int) -> void:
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
	if _rust != null:
		if catalog == null:
			return
		var sources: Array = []
		sources.assign(catalog.flags.get("chest_flag_sources", []))
		_rust.call("sync_chests_from_flags", chest_taken, sources, stage.flags)
		return
	_gd_sync_chests_from_flags()


func _gd_sync_chests_from_flags() -> void:
	if catalog == null:
		return
	for source in catalog.flags.get("chest_flag_sources", []):
		if has_flag(int(source.get("flag_bit", 0))):
			chest_taken[str(source.get("chest", ""))] = true


# --- Serialisation -------------------------------------------------------

func to_dict() -> Dictionary:
	var snapshot: Dictionary
	if _rust != null:
		snapshot = _rust.call("to_dict", {
			"map_index": map_index,
			"player_pos": player_pos,
			"facing": facing,
			"stamina": stamina,
			"stage": stage.to_dict(),
			"party": party.to_dict(),
			"chest_taken": chest_taken,
			"visited": visited,
			"clues": clues,
			"talked": talked,
			"portal_uses": portal_uses,
			"ticks": ticks,
			"basis_open": basis_open,
			"basis_pair": basis_pair,
			"weather_index": weather_index,
			"weather_turn": weather_turn,
			"battle_log": battle_log,
		})
	else:
		snapshot = _gd_to_dict()
	snapshot["vault_unlocked"] = vault_unlocked
	snapshot["mirror_puzzle_solved"] = mirror_puzzle_solved
	snapshot["spl_calibrated"] = spl_calibrated
	snapshot["lift_activated"] = lift_activated
	snapshot["skill_rank_verified"] = skill_rank_verified
	snapshot["subspace_verified"] = subspace_verified
	snapshot["ortho_gate_unlocked"] = ortho_gate_unlocked
	snapshot["tower_boss_defeated"] = tower_boss_defeated
	return snapshot


func _gd_to_dict() -> Dictionary:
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
		"basis_open": basis_open,
		"basis_pair": basis_pair.duplicate(),
		"weather_index": weather_index,
		"weather_turn": weather_turn,
		"battle_log": battle_log.duplicate(true),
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
	basis_open = bool(data.get("basis_open", false))
	basis_pair = []
	for value in data.get("basis_pair", []):
		basis_pair.append(int(value))
	weather_index = clampi(int(data.get("weather_index", 0)), 0, 2)
	weather_turn = maxi(0, int(data.get("weather_turn", 0)))
	vault_unlocked = data.get("vault_unlocked", false) == true
	mirror_puzzle_solved = data.get("mirror_puzzle_solved", false) == true
	spl_calibrated = data.get("spl_calibrated", false) == true
	lift_activated = data.get("lift_activated", false) == true
	skill_rank_verified = data.get("skill_rank_verified", false) == true
	subspace_verified = data.get("subspace_verified", false) == true
	ortho_gate_unlocked = data.get("ortho_gate_unlocked", false) == true
	tower_boss_defeated = data.get("tower_boss_defeated", false) == true
	battle_log = {}
	var raw_log: Variant = data.get("battle_log", {})
	if raw_log is Dictionary:
		for key in (raw_log as Dictionary):
			var row: Variant = raw_log[key]
			if row is Dictionary:
				battle_log[str(key)] = (row as Dictionary).duplicate(true)
	_sync_chests_from_flags()
	return true


# --- Bab 4 / Bab 5 persistence -------------------------------------------

## Append one battle stance record under a unique key. Returns false when the
## key already exists, so retrying the same save is idempotent.
func record_battle_entry(key: String, row: Dictionary) -> bool:
	if _rust != null:
		return bool(_rust.call("record_battle_entry", battle_log, key, row))
	return _gd_record_battle_entry(key, row)


func _gd_record_battle_entry(key: String, row: Dictionary) -> bool:
	if key == "" or battle_log.has(key):
		return false
	battle_log[key] = row.duplicate(true)
	return true


func battle_log_size() -> int:
	if _rust != null:
		return int(_rust.call("battle_log_size", battle_log))
	return _gd_battle_log_size()


func _gd_battle_log_size() -> int:
	return battle_log.size()

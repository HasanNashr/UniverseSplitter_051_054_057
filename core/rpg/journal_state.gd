class_name RpgJournal
extends RefCounted
## Journal (quests), bestiary and map discovery. These are browser-local
## profile data in the legacy client, so they live outside the server-shaped
## slot save. Reward ids are idempotent: granting the same id twice pays once.
##
## Port ke Rust (gdext): VvJournalState memegang data profil dan aturan quest,
## bestiary, dan peta. RpgStageState belum di-port, jadi shim mengirim
## snapshot field stage yang dibutuhkan sebagai nilai biasa. Mutasi inventory
## dari hadiah diterapkan shim dari payload _apply. Bila ekstensi tidak
## dimuat, metode jatuh ke implementasi GDScript asli (_gd).

const RustBridge = preload("res://core/rust_bridge.gd")

var catalog: RpgCatalog
var discovered_maps: Array[bool] = []
var bestiary_seen: Dictionary = {}
var bestiary_defeated: Dictionary = {}
var granted_rewards: Dictionary = {}

var _rust: Object = null
var _synced_catalog: RpgCatalog = null


func _init(p_catalog: RpgCatalog = null) -> void:
	catalog = p_catalog
	if ClassDB.class_exists("VvJournalState"):
		_rust = ClassDB.class_call_static("VvJournalState", "create")
	reset()


func reset() -> void:
	if _rust != null:
		_sync()
		_rust.call("reset")
		_pull()
		return
	discovered_maps.clear()
	var count := catalog.map_count() if catalog != null else 0
	for i in count:
		discovered_maps.append(i == 0)
	bestiary_seen.clear()
	bestiary_defeated.clear()
	granted_rewards.clear()


# --- Discovery ---------------------------------------------------------

func visit_map(map: int) -> void:
	if _rust != null:
		_sync()
		_rust.call("visit_map", map)
		_pull()
		return
	if map < 0 or map >= discovered_maps.size():
		return
	discovered_maps[map] = true
	if catalog == null:
		return
	for enemy in catalog.enemies_of_map(map):
		bestiary_seen[str(enemy.get("stable_id", ""))] = true


func is_map_discovered(map: int) -> bool:
	if _rust != null:
		_sync()
		return _rust.call("is_map_discovered", map)
	return _gd_is_map_discovered(map)


func mark_enemy_seen(stable_id: String) -> void:
	if _rust != null:
		_sync()
		_rust.call("mark_enemy_seen", stable_id)
		_pull()
		return
	bestiary_seen[stable_id] = true


## Pull the cleared bits from the stage state into the bestiary.
func sync_from_stage(stage: RpgStageState) -> void:
	if _rust != null:
		_sync()
		_rust.call("sync_from_stage", RustBridge.plain(stage.cleared_enemy_ids()))
		_pull()
		return
	if catalog == null:
		return
	for enemy in catalog.all_enemies():
		var stable_id := str(enemy.get("stable_id", ""))
		if stage.is_enemy_cleared(stable_id):
			bestiary_seen[stable_id] = true
			bestiary_defeated[stable_id] = true


# --- Quest views -------------------------------------------------------

func main_quest(stage: RpgStageState) -> Dictionary:
	if _rust != null:
		_sync()
		return _rust.call("main_quest", stage.flags)
	return _gd_main_quest(stage)


func side_quest(stage: RpgStageState) -> Dictionary:
	if _rust != null:
		_sync()
		return _rust.call("side_quest", stage.sq)
	return _gd_side_quest(stage)


func puzzles(stage: RpgStageState) -> Array:
	if _rust != null:
		_sync()
		return _rust.call("puzzles", stage.vg, stage.fc, stage.chart, stage.report)
	return _gd_puzzles(stage)


# --- Bestiary ----------------------------------------------------------

## Grouped per enemy kind so the bestiary reads as species, not 24 clones.
func bestiary_entries() -> Array:
	if _rust != null:
		_sync()
		return _rust.call("bestiary_entries")
	return _gd_bestiary_entries()


# --- Maps --------------------------------------------------------------

func map_entries(stage: RpgStageState) -> Array:
	if _rust != null:
		_sync()
		return _rust.call(
			"map_entries",
			RustBridge.plain(stage.enemies),
			RustBridge.plain(stage.trainers)
		)
	return _gd_map_entries(stage)


# --- Rewards -----------------------------------------------------------

func grant_reward(reward_id: String, inventory: RpgInventory) -> Dictionary:
	if _rust != null:
		_sync()
		var out: Dictionary = _rust.call(
			"grant_reward",
			reward_id,
			inventory != null,
			inventory.max_tonics() if inventory != null else 0,
			inventory.tonics if inventory != null else 0
		)
		_pull()
		var apply: Variant = out.get("_apply")
		if apply is Dictionary and inventory != null:
			inventory.tonics = int((apply as Dictionary).get("tonics", inventory.tonics))
			inventory.add_coins(int((apply as Dictionary).get("coins", 0)))
			out.erase("_apply")
		return out
	return _gd_grant_reward(reward_id, inventory)


func is_reward_granted(reward_id: String) -> bool:
	if _rust != null:
		_sync()
		return _rust.call("is_reward_granted", reward_id)
	return _gd_is_reward_granted(reward_id)


# --- Serialization -----------------------------------------------------

func to_dict() -> Dictionary:
	if _rust != null:
		_sync()
		return _rust.call("to_dict")
	return _gd_to_dict()


func from_dict(data: Dictionary) -> void:
	if _rust != null:
		_sync()
		_rust.call("from_dict", data)
		_pull()
		return
	_gd_from_dict(data)


# --- Sinkronisasi Rust ---------------------------------------------------

func _sync() -> void:
	if _rust == null:
		return
	_sync_catalog()
	_rust.call(
		"sync",
		RustBridge.plain(discovered_maps),
		bestiary_seen,
		bestiary_defeated,
		granted_rewards
	)


func _sync_catalog() -> void:
	if catalog == _synced_catalog:
		return
	_synced_catalog = catalog
	if _rust == null:
		return
	var map_count := 0
	var enemies: Array = []
	var trainers: Array = []
	var map_names: Array = []
	var quests: Dictionary = {}
	var coin_rewards: Dictionary = {}
	var story_flags: Array = []
	if catalog != null:
		map_count = catalog.map_count()
		enemies = catalog.all_enemies()
		trainers = catalog.all_trainers()
		for i in map_count:
			map_names.append(catalog.map_name(i))
		quests = catalog.quests
		coin_rewards = catalog.coin_rewards()
		story_flags = catalog.flags.get("story_flags", [])
	_rust.call(
		"set_catalog",
		catalog != null,
		map_count,
		enemies,
		trainers,
		map_names,
		quests,
		coin_rewards,
		story_flags
	)


func _pull() -> void:
	if _rust == null:
		return
	var state: Dictionary = _rust.call("state")
	var discovered: Variant = state.get("discovered_maps")
	var rows: Array = RustBridge.plain(discovered as Array) if discovered is Array else []
	discovered_maps.clear()
	for value in rows:
		discovered_maps.append(bool(value))
	bestiary_seen = (state.get("bestiary_seen", {}) as Dictionary).duplicate()
	bestiary_defeated = (state.get("bestiary_defeated", {}) as Dictionary).duplicate()
	granted_rewards = (state.get("granted_rewards", {}) as Dictionary).duplicate()


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_is_map_discovered(map: int) -> bool:
	return map >= 0 and map < discovered_maps.size() and discovered_maps[map]


func _gd_main_quest(stage: RpgStageState) -> Dictionary:
	var quest: Dictionary = catalog.quests.get("main_quest", {}) if catalog != null else {}
	var chosen: Dictionary = {}
	for entry in quest.get("stages", []):
		var flag_value: Variant = entry.get("flag")
		var matches := flag_value == null
		if not matches and catalog != null:
			var mask := 0
			for flag_name in str(flag_value).split("|"):
				mask |= catalog.flag_bit(flag_name)
			matches = mask != 0 and (stage.flags & mask) != 0
		if matches:
			chosen = entry
			break
	return {
		"id": str(quest.get("id", "quest:main")),
		"title": str(quest.get("title", "Kristal di Timur")),
		"text": str(chosen.get("text", "")),
		"flag": chosen.get("flag"),
		"done": str(chosen.get("flag", "")) == "FLAG_ENDING",
	}


func _gd_side_quest(stage: RpgStageState) -> Dictionary:
	var quest: Dictionary = catalog.quests.get("side_quest", {}) if catalog != null else {}
	var stages: Array = quest.get("stages", ["none", "active", "boss_down", "done"])
	var index := clampi(stage.sq, 0, maxi(0, stages.size() - 1))
	var label := str(stages[index])
	var objectives: Dictionary = quest.get("objective_by_stage", {})
	return {
		"id": str(quest.get("id", "quest:side")),
		"title": str(quest.get("title", "Gema yang Hilang")),
		"stage": index,
		"stage_label": label,
		"text": str(objectives.get(label, objectives.get("none", ""))),
		"reward": quest.get("reward", {}),
	}


func _gd_puzzles(stage: RpgStageState) -> Array:
	return [
		{
			"id": "vector_gate",
			"title": "Gerbang Vektor",
			"detail": "Jumlahkan tiga arus lalu tulis resultan di Jurnal.",
			"progress": "selesai" if stage.vg else "belum",
			"value": 1 if stage.vg else 0,
			"max": 1,
		},
		{
			"id": "forest_current",
			"title": "Arus Hutan",
			"detail": "Pilih dua arus di kolam rahasia Hutan Titik.",
			"progress": ["belum baca papan", "aktif", "hadiah diambil"][clampi(stage.fc, 0, 2)],
			"value": stage.fc,
			"max": 2,
		},
		{
			"id": "harbor_chart",
			"title": "Bagan Pelabuhan",
			"detail": "Hitung dot product dua vektor untuk Kapten Perahu.",
			"progress": "laporan" if stage.report else ("bagan" if stage.chart else "belum"),
			"value": (2 if stage.report else 1) if stage.chart else 0,
			"max": 2,
		},
	]


func _gd_bestiary_entries() -> Array:
	var groups: Dictionary = {}
	var order: Array = []
	if catalog == null:
		return order
	for enemy in catalog.all_enemies():
		var kind := str(enemy.get("visual_kind_name", "Musuh"))
		if not groups.has(kind):
			groups[kind] = {
				"name": kind,
				"total": 0,
				"seen": 0,
				"defeated": 0,
				"hp_min": 9999,
				"hp_max": 0,
				"maps": [],
			}
			order.append(kind)
		var entry: Dictionary = groups[kind]
		var stable_id := str(enemy.get("stable_id", ""))
		entry["total"] = int(entry["total"]) + 1
		if bool(bestiary_seen.get(stable_id, false)):
			entry["seen"] = int(entry["seen"]) + 1
		if bool(bestiary_defeated.get(stable_id, false)):
			entry["defeated"] = int(entry["defeated"]) + 1
		var hit_points := int(enemy.get("hp", 0))
		entry["hp_min"] = mini(int(entry["hp_min"]), hit_points)
		entry["hp_max"] = maxi(int(entry["hp_max"]), hit_points)
		var map_name := catalog.map_name(int(enemy.get("map", 0)))
		if not (entry["maps"] as Array).has(map_name):
			entry["maps"].append(map_name)
		groups[kind] = entry
	var out: Array = []
	for kind in order:
		out.append(groups[kind])
	return out


func _gd_map_entries(stage: RpgStageState) -> Array:
	var out: Array = []
	if catalog == null:
		return out
	for i in catalog.map_count():
		var cleared := 0
		for enemy in catalog.enemies_of_map(i):
			var offset := int(enemy.get("save_bit", {}).get("global_offset", -1))
			if offset >= 0 and offset < stage.enemies.size() and stage.enemies[offset]:
				cleared += 1
		var trainers_cleared := 0
		for trainer in catalog.trainers_of_map(i):
			var offset := int(trainer.get("save_bit", {}).get("global_offset", -1))
			if offset >= 0 and offset < stage.trainers.size() and stage.trainers[offset]:
				trainers_cleared += 1
		out.append({
			"index": i,
			"name": catalog.map_name(i),
			"discovered": is_map_discovered(i),
			"enemies_total": catalog.enemies_of_map(i).size(),
			"enemies_cleared": cleared,
			"trainers_total": catalog.trainers_of_map(i).size(),
			"trainers_cleared": trainers_cleared,
		})
	return out


func _gd_grant_reward(reward_id: String, inventory: RpgInventory) -> Dictionary:
	if catalog == null or inventory == null:
		return RpgResult.fail("Hadiah tidak tersedia.")
	if granted_rewards.has(reward_id):
		return RpgResult.ok({"first_time": false, "coins": 0, "tonics": 0, "reason": "Hadiah sudah diambil."})
	var coin_table := catalog.coin_rewards()
	if not coin_table.has(reward_id) and reward_id != "side_quest":
		return RpgResult.fail("Hadiah tidak dikenal: " + reward_id)
	var coins := int(coin_table.get(reward_id, 0))
	var tonics := 0
	if reward_id == "side_quest":
		var reward: Dictionary = catalog.quests.get("side_quest", {}).get("reward", {})
		coins = int(reward.get("coins", coins))
		tonics = int(reward.get("tonics", 0))
		inventory.tonics = mini(inventory.max_tonics(), inventory.tonics + tonics)
	inventory.add_coins(coins)
	granted_rewards[reward_id] = true
	return RpgResult.ok({"first_time": true, "coins": coins, "tonics": tonics})


func _gd_is_reward_granted(reward_id: String) -> bool:
	return granted_rewards.has(reward_id)


func _gd_to_dict() -> Dictionary:
	return {
		"discovered_maps": discovered_maps.duplicate(),
		"bestiary_seen": bestiary_seen.duplicate(),
		"bestiary_defeated": bestiary_defeated.duplicate(),
		"granted_rewards": granted_rewards.duplicate(),
	}


func _gd_from_dict(data: Dictionary) -> void:
	var rows: Array = data.get("discovered_maps", [])
	for i in mini(rows.size(), discovered_maps.size()):
		discovered_maps[i] = bool(rows[i])
	bestiary_seen = (data.get("bestiary_seen", {}) as Dictionary).duplicate()
	bestiary_defeated = (data.get("bestiary_defeated", {}) as Dictionary).duplicate()
	granted_rewards = (data.get("granted_rewards", {}) as Dictionary).duplicate()

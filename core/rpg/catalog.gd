class_name RpgCatalog
extends RefCounted
## Typed view over the frozen legacy contract in data/legacy/v1. This module
## only reads definitions; mutable state lives in the sibling state classes.
##
## Port ke Rust (gdext): dokumen tetap dimuat di sini (ResourceLoader /
## FileAccess / LegacyContent adalah urusan IO), lalu seluruh lookup
## dijalankan oleh VvCatalog bila ekstensi dimuat. Jika tidak, metode jatuh
## ke implementasi GDScript asli (_gd).

const LEGACY_DIR := "res://data/legacy/v1/"
const LegacyContent = preload("res://core/data/legacy_content.gd")
const RustBridge = preload("res://core/rust_bridge.gd")

var allies: Array = []
var jobs: Array = []
var equipment: Array = []
var talismans: Array = []
var skills: Array = []
var consumables: Array = []
var coin_reward_table: Dictionary = {}
var maps: Array = []
var quests: Dictionary = {}
var flags: Dictionary = {}
var progression: Dictionary = {}
var entities: Dictionary = {}
var save_codec: Dictionary = {}

var _skill_by_id: Dictionary = {}
var _rust: Object = null


func _init() -> void:
	if ClassDB.class_exists("VvCatalog"):
		_rust = ClassDB.class_call_static("VvCatalog", "create")


static func from_legacy(dir: String = LEGACY_DIR) -> RpgCatalog:
	var catalog := RpgCatalog.new()
	catalog.load_legacy(dir)
	return catalog


func load_legacy(dir: String = LEGACY_DIR) -> void:
	_gd_load_legacy(dir)
	if _rust != null:
		_rust.call(
			"load_documents",
			allies,
			jobs,
			equipment,
			talismans,
			skills,
			consumables,
			coin_reward_table,
			maps,
			quests,
			flags,
			progression,
			entities,
			save_codec
		)


func _load_json(path: String) -> Variant:
	if ResourceLoader.exists(path):
		var resource: Variant = load(path)
		if resource is JSON:
			return (resource as JSON).data
	var handle := FileAccess.open(path, FileAccess.READ)
	if handle == null:
		push_error("RpgCatalog: gagal membaca " + path)
		return {}
	var parsed: Variant = JSON.parse_string(handle.get_as_text())
	handle.close()
	return parsed if parsed != null else {}


## Content documents come from the editable .tres when the default contract
## directory is used; a custom fixture directory keeps reading JSON.
func _load_document(dir: String, name: String) -> Variant:
	if dir == LEGACY_DIR:
		return LegacyContent.load_document(name)
	return _load_json(dir + name + ".json")


# --- Party definitions -------------------------------------------------

func ally(index: int) -> Dictionary:
	if _rust != null:
		return _rust.call("ally", index)
	return _gd_ally(index)


func ally_count() -> int:
	if _rust != null:
		return _rust.call("ally_count")
	return _gd_ally_count()


func job(index: int) -> Dictionary:
	if _rust != null:
		return _rust.call("job", index)
	return _gd_job(index)


func job_count() -> int:
	if _rust != null:
		return _rust.call("job_count")
	return _gd_job_count()


func job_name(index: int) -> String:
	if _rust != null:
		return _rust.call("job_name", index)
	return _gd_job_name(index)


func job_tree(job_index: int) -> Array:
	if _rust != null:
		return _rust.call("job_tree", job_index)
	return _gd_job_tree(job_index)


func tree_entry(job_index: int, tree_index: int) -> Dictionary:
	if _rust != null:
		return _rust.call("tree_entry", job_index, tree_index)
	return _gd_tree_entry(job_index, tree_index)


func equipment_entry(index: int) -> Dictionary:
	if _rust != null:
		return _rust.call("equipment_entry", index)
	return _gd_equipment_entry(index)


func equipment_count() -> int:
	if _rust != null:
		return _rust.call("equipment_count")
	return _gd_equipment_count()


func talisman_entry(index: int) -> Dictionary:
	if _rust != null:
		return _rust.call("talisman_entry", index)
	return _gd_talisman_entry(index)


func talisman_count() -> int:
	if _rust != null:
		return _rust.call("talisman_count")
	return _gd_talisman_count()


func skill_by_id(stable_id: String) -> Dictionary:
	if _rust != null:
		return _rust.call("skill_by_id", stable_id)
	return _gd_skill_by_id(stable_id)


func mastery_skill_for(job_index: int) -> String:
	if _rust != null:
		return _rust.call("mastery_skill_for", job_index)
	return _gd_mastery_skill_for(job_index)


# --- Numbers shared with the legacy engine -----------------------------

func max_jp() -> int:
	if _rust != null:
		return _rust.call("max_jp")
	return _gd_max_jp()


func jp_per_level() -> int:
	if _rust != null:
		return _rust.call("jp_per_level")
	return _gd_jp_per_level()


func mastery_threshold() -> int:
	if _rust != null:
		return _rust.call("mastery_threshold")
	return _gd_mastery_threshold()


func battle_jp_primary() -> int:
	if _rust != null:
		return _rust.call("battle_jp_primary")
	return _gd_battle_jp_primary()


func battle_jp_secondary() -> int:
	if _rust != null:
		return _rust.call("battle_jp_secondary")
	return _gd_battle_jp_secondary()


func battle_jp_cap() -> int:
	if _rust != null:
		return _rust.call("battle_jp_cap")
	return _gd_battle_jp_cap()


func supplies_initial() -> Dictionary:
	if _rust != null:
		return _rust.call("supplies_initial")
	return _gd_supplies_initial()


func tonic_definition() -> Dictionary:
	if _rust != null:
		return _rust.call("tonic_definition")
	return _gd_tonic_definition()


func coin_rewards() -> Dictionary:
	if _rust != null:
		return _rust.call("coin_rewards")
	return _gd_coin_rewards()


func tonic_heal() -> int:
	if _rust != null:
		return _rust.call("tonic_heal")
	return _gd_tonic_heal()


func tonic_price() -> int:
	if _rust != null:
		return _rust.call("tonic_price")
	return _gd_tonic_price()


func tonic_max() -> int:
	if _rust != null:
		return _rust.call("tonic_max")
	return _gd_tonic_max()


# --- World definitions -------------------------------------------------

func map_count() -> int:
	if _rust != null:
		return _rust.call("map_count")
	return _gd_map_count()


func map_info(index: int) -> Dictionary:
	if _rust != null:
		return _rust.call("map_info", index)
	return _gd_map_info(index)


func map_name(index: int) -> String:
	if _rust != null:
		return _rust.call("map_name", index)
	return _gd_map_name(index)


func map_width(index: int) -> int:
	if _rust != null:
		return _rust.call("map_width", index)
	return _gd_map_width(index)


func map_height(index: int) -> int:
	if _rust != null:
		return _rust.call("map_height", index)
	return _gd_map_height(index)


func all_enemies() -> Array:
	if _rust != null:
		return _rust.call("all_enemies")
	return _gd_all_enemies()


func all_trainers() -> Array:
	if _rust != null:
		return _rust.call("all_trainers")
	return _gd_all_trainers()


## Enemy records of one map in legacy array order.
func enemies_of_map(map: int) -> Array:
	if _rust != null:
		return _rust.call("enemies_of_map", map)
	return _gd_enemies_of_map(map)


func trainers_of_map(map: int) -> Array:
	if _rust != null:
		return _rust.call("trainers_of_map", map)
	return _gd_trainers_of_map(map)


func crate_tiles_of_map(map: int) -> Array:
	if _rust != null:
		return _rust.call("crate_tiles_of_map", map)
	return _gd_crate_tiles_of_map(map)


func plate_tiles_of_map(map: int) -> Array:
	if _rust != null:
		return _rust.call("plate_tiles_of_map", map)
	return _gd_plate_tiles_of_map(map)


# --- Story flags -------------------------------------------------------

func flag_bit(flag_name: String) -> int:
	if _rust != null:
		return _rust.call("flag_bit", flag_name)
	return _gd_flag_bit(flag_name)


func flag_mask(flag_names: Array) -> int:
	if _rust != null:
		return _rust.call("flag_mask", RustBridge.plain(flag_names))
	return _gd_flag_mask(flag_names)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_load_legacy(dir: String = LEGACY_DIR) -> void:
	var party := _load_document(dir, "party") as Dictionary
	var items := _load_document(dir, "items_skills") as Dictionary
	var progress := _load_json(dir + "progression.json") as Dictionary
	allies = party.get("allies", [])
	jobs = party.get("jobs", [])
	equipment = party.get("equipment", [])
	talismans = party.get("talismans", [])
	skills = items.get("skills", [])
	consumables = items.get("consumables", [])
	coin_reward_table = items.get("coin_rewards", {})
	quests = _load_document(dir, "quests") as Dictionary
	flags = _load_json(dir + "flags.json") as Dictionary
	progression = progress
	entities = _load_json(dir + "entities.json") as Dictionary
	save_codec = _load_json(dir + "save_codec.json") as Dictionary
	maps = (_load_json(dir + "maps.json") as Dictionary).get("maps", [])
	_skill_by_id.clear()
	for skill in skills:
		_skill_by_id[str(skill.get("stable_id", ""))] = skill


func _gd_ally(index: int) -> Dictionary:
	if index < 0 or index >= allies.size():
		return {}
	return allies[index]


func _gd_ally_count() -> int:
	return allies.size()


func _gd_job(index: int) -> Dictionary:
	if index < 0 or index >= jobs.size():
		return {}
	return jobs[index]


func _gd_job_count() -> int:
	return jobs.size()


func _gd_job_name(index: int) -> String:
	var job := self.job(index)
	if job.is_empty():
		return "Tidak ada"
	return str(job.get("name", "Job %d" % index))


func _gd_job_tree(job_index: int) -> Array:
	return job(job_index).get("tree", [])


func _gd_tree_entry(job_index: int, tree_index: int) -> Dictionary:
	var tree := job_tree(job_index)
	if tree_index < 0 or tree_index >= tree.size():
		return {}
	return tree[tree_index]


func _gd_equipment_entry(index: int) -> Dictionary:
	if index < 0 or index >= equipment.size():
		return {}
	return equipment[index]


func _gd_equipment_count() -> int:
	return equipment.size()


func _gd_talisman_entry(index: int) -> Dictionary:
	if index < 0 or index >= talismans.size():
		return {}
	return talismans[index]


func _gd_talisman_count() -> int:
	return talismans.size()


func _gd_skill_by_id(stable_id: String) -> Dictionary:
	return _skill_by_id.get(stable_id, {})


func _gd_mastery_skill_for(job_index: int) -> String:
	for row in progression.get("job_progression", {}).get("mastery_skill_by_job", []):
		if int(row.get("job", -1)) == job_index:
			return str(row.get("skill_id", ""))
	return ""


func _gd_max_jp() -> int:
	return int(progression.get("job_progression", {}).get("max_jp", 12))


func _gd_jp_per_level() -> int:
	return int(progression.get("job_progression", {}).get("jp_per_level", 4))


func _gd_mastery_threshold() -> int:
	return int(progression.get("job_progression", {}).get("mastery_threshold", 12))


func _gd_battle_jp_primary() -> int:
	return int(progression.get("job_progression", {}).get("battle_jp_reward", {}).get("primary_job", 2))


func _gd_battle_jp_secondary() -> int:
	return int(progression.get("job_progression", {}).get("battle_jp_reward", {}).get("secondary_job", 1))


func _gd_battle_jp_cap() -> int:
	return int(progression.get("job_progression", {}).get("battle_jp_reward", {}).get("cap", 12))


func _gd_supplies_initial() -> Dictionary:
	return progression.get("supplies", {}).get("initial", {"coins": 10, "tonics": 1})


func _gd_tonic_definition() -> Dictionary:
	return consumables[0] if not consumables.is_empty() else {}


func _gd_coin_rewards() -> Dictionary:
	return coin_reward_table


func _gd_tonic_heal() -> int:
	return int(tonic_definition().get("heal_amount", 20))


func _gd_tonic_price() -> int:
	return int(tonic_definition().get("shop_price", 5))


func _gd_tonic_max() -> int:
	return int(tonic_definition().get("max_hold", 9))


func _gd_map_count() -> int:
	return maps.size()


func _gd_map_info(index: int) -> Dictionary:
	if index < 0 or index >= maps.size():
		return {}
	return maps[index]


func _gd_map_name(index: int) -> String:
	return str(map_info(index).get("name", "Peta %d" % index))


func _gd_map_width(index: int) -> int:
	return int(map_info(index).get("w", 0))


func _gd_map_height(index: int) -> int:
	return int(map_info(index).get("h", 0))


func _gd_all_enemies() -> Array:
	return entities.get("enemies", [])


func _gd_all_trainers() -> Array:
	return entities.get("trainers", [])


## Enemy records of one map in legacy array order.
func _gd_enemies_of_map(map: int) -> Array:
	var out: Array = []
	for enemy in all_enemies():
		if int(enemy.get("map", -1)) == map:
			out.append(enemy)
	return out


func _gd_trainers_of_map(map: int) -> Array:
	var out: Array = []
	for trainer in all_trainers():
		if int(trainer.get("map", -1)) == map:
			out.append(trainer)
	return out


func _gd_crate_tiles_of_map(map: int) -> Array:
	var out: Array = []
	for crate in entities.get("crates", []):
		if int(crate.get("map", -1)) == map:
			out.append(crate.get("tile", [0, 0]))
	return out


func _gd_plate_tiles_of_map(map: int) -> Array:
	var out: Array = []
	for plate in entities.get("plates", []):
		if int(plate.get("map", -1)) == map:
			out.append(plate.get("tile", [0, 0]))
	return out


func _gd_flag_bit(flag_name: String) -> int:
	for entry in flags.get("story_flags", []):
		if str(entry.get("name", "")) == flag_name:
			return int(entry.get("bit", 0))
	return 0


func _gd_flag_mask(flag_names: Array) -> int:
	var mask := 0
	for name in flag_names:
		mask |= flag_bit(str(name))
	return mask

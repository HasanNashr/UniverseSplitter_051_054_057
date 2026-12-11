class_name RpgCatalog
extends RefCounted
## Typed view over the frozen legacy contract in data/legacy/v1. This module
## only reads definitions; mutable state lives in the sibling state classes.

const LEGACY_DIR := "res://data/legacy/v1/"
const LegacyContent = preload("res://core/data/legacy_content.gd")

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


static func from_legacy(dir: String = LEGACY_DIR) -> RpgCatalog:
	var catalog := RpgCatalog.new()
	catalog.load_legacy(dir)
	return catalog


func load_legacy(dir: String = LEGACY_DIR) -> void:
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
	if index < 0 or index >= allies.size():
		return {}
	return allies[index]


func ally_count() -> int:
	return allies.size()


func job(index: int) -> Dictionary:
	if index < 0 or index >= jobs.size():
		return {}
	return jobs[index]


func job_count() -> int:
	return jobs.size()


func job_name(index: int) -> String:
	var job := self.job(index)
	if job.is_empty():
		return "Tidak ada"
	return str(job.get("name", "Job %d" % index))


func job_tree(job_index: int) -> Array:
	return job(job_index).get("tree", [])


func tree_entry(job_index: int, tree_index: int) -> Dictionary:
	var tree := job_tree(job_index)
	if tree_index < 0 or tree_index >= tree.size():
		return {}
	return tree[tree_index]


func equipment_entry(index: int) -> Dictionary:
	if index < 0 or index >= equipment.size():
		return {}
	return equipment[index]


func equipment_count() -> int:
	return equipment.size()


func talisman_entry(index: int) -> Dictionary:
	if index < 0 or index >= talismans.size():
		return {}
	return talismans[index]


func talisman_count() -> int:
	return talismans.size()


func skill_by_id(stable_id: String) -> Dictionary:
	return _skill_by_id.get(stable_id, {})


func mastery_skill_for(job_index: int) -> String:
	for row in progression.get("job_progression", {}).get("mastery_skill_by_job", []):
		if int(row.get("job", -1)) == job_index:
			return str(row.get("skill_id", ""))
	return ""


# --- Numbers shared with the legacy engine -----------------------------

func max_jp() -> int:
	return int(progression.get("job_progression", {}).get("max_jp", 12))


func jp_per_level() -> int:
	return int(progression.get("job_progression", {}).get("jp_per_level", 4))


func mastery_threshold() -> int:
	return int(progression.get("job_progression", {}).get("mastery_threshold", 12))


func battle_jp_primary() -> int:
	return int(progression.get("job_progression", {}).get("battle_jp_reward", {}).get("primary_job", 2))


func battle_jp_secondary() -> int:
	return int(progression.get("job_progression", {}).get("battle_jp_reward", {}).get("secondary_job", 1))


func battle_jp_cap() -> int:
	return int(progression.get("job_progression", {}).get("battle_jp_reward", {}).get("cap", 12))


func supplies_initial() -> Dictionary:
	return progression.get("supplies", {}).get("initial", {"coins": 10, "tonics": 1})


func tonic_definition() -> Dictionary:
	return consumables[0] if not consumables.is_empty() else {}


func coin_rewards() -> Dictionary:
	return coin_reward_table


func tonic_heal() -> int:
	return int(tonic_definition().get("heal_amount", 20))


func tonic_price() -> int:
	return int(tonic_definition().get("shop_price", 5))


func tonic_max() -> int:
	return int(tonic_definition().get("max_hold", 9))


# --- World definitions -------------------------------------------------

func map_count() -> int:
	return maps.size()


func map_info(index: int) -> Dictionary:
	if index < 0 or index >= maps.size():
		return {}
	return maps[index]


func map_name(index: int) -> String:
	return str(map_info(index).get("name", "Peta %d" % index))


func map_width(index: int) -> int:
	return int(map_info(index).get("w", 0))


func map_height(index: int) -> int:
	return int(map_info(index).get("h", 0))


func all_enemies() -> Array:
	return entities.get("enemies", [])


func all_trainers() -> Array:
	return entities.get("trainers", [])


## Enemy records of one map in legacy array order.
func enemies_of_map(map: int) -> Array:
	var out: Array = []
	for enemy in all_enemies():
		if int(enemy.get("map", -1)) == map:
			out.append(enemy)
	return out


func trainers_of_map(map: int) -> Array:
	var out: Array = []
	for trainer in all_trainers():
		if int(trainer.get("map", -1)) == map:
			out.append(trainer)
	return out


func crate_tiles_of_map(map: int) -> Array:
	var out: Array = []
	for crate in entities.get("crates", []):
		if int(crate.get("map", -1)) == map:
			out.append(crate.get("tile", [0, 0]))
	return out


func plate_tiles_of_map(map: int) -> Array:
	var out: Array = []
	for plate in entities.get("plates", []):
		if int(plate.get("map", -1)) == map:
			out.append(plate.get("tile", [0, 0]))
	return out


# --- Story flags -------------------------------------------------------

func flag_bit(flag_name: String) -> int:
	for entry in flags.get("story_flags", []):
		if str(entry.get("name", "")) == flag_name:
			return int(entry.get("bit", 0))
	return 0


func flag_mask(flag_names: Array) -> int:
	var mask := 0
	for name in flag_names:
		mask |= flag_bit(str(name))
	return mask

class_name CombatData
extends RefCounted
## Combat catalog built from the legacy v1 contract documents
## (`data/legacy/v1/party.json` and `data/legacy/v1/items_skills.json`).
##
## The combat core never reads files on its own: `from_documents()` is pure and
## tests may feed any contract-shaped Dictionary. `legacy()` is the convenience
## factory used by the battle scene.

const LEGACY_DIR := "res://data/legacy/v1"


class Skill:
	extends RefCounted
	var id := ""
	var name := ""
	var cost := 0
	var power := 0
	var kind := CombatTypes.SkillKind.ATTACK
	var status := CombatTypes.Status.NONE

	func duplicate_skill() -> Skill:
		var copy := Skill.new()
		copy.id = id
		copy.name = name
		copy.cost = cost
		copy.power = power
		copy.kind = kind
		copy.status = status
		return copy


class AllyDef:
	extends RefCounted
	var stable_id := ""
	var index := 0
	var name := ""
	var role := ""
	var variant := 0
	var max_hp := 1
	var atk := 0
	var def := 0
	var speed := 0.0
	var skill_ids: Array[String] = []


class JobDef:
	extends RefCounted
	var index := 0
	var name := ""
	var short := ""
	var skill_ids: Array[String] = []
	var tree: Array[Dictionary] = []


var allies: Array = [] ## AllyDef
var jobs: Array[JobDef] = []
var skills: Dictionary = {} ## stable_id -> Skill
var mastery_skill_ids: Array[String] = []
var equipment: Array[Dictionary] = []
var talismans: Array[Dictionary] = []
var status_effects: Dictionary = {} ## "Burn"/"Poison" -> {turns, tick_damage, label}


static func legacy() -> CombatData:
	var party_doc: Dictionary = _read_json(LEGACY_DIR + "/party.json")
	var items_doc: Dictionary = _read_json(LEGACY_DIR + "/items_skills.json")
	return from_documents(party_doc, items_doc)


static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("CombatData: missing " + path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed as Dictionary if parsed is Dictionary else {}


static func from_documents(party_doc: Dictionary, items_doc: Dictionary) -> CombatData:
	var data := CombatData.new()
	for raw in items_doc.get("skills", []):
		var entry: Dictionary = raw
		var skill := Skill.new()
		skill.id = str(entry.get("stable_id", ""))
		skill.name = str(entry.get("name", ""))
		skill.cost = int(entry.get("ap_cost", 0))
		skill.power = int(entry.get("power", 0))
		skill.kind = _kind_from_name(str(entry.get("kind", "Attack")))
		skill.status = CombatTypes.status_from_contract(entry.get("status", null))
		data.skills[skill.id] = skill

	for raw in party_doc.get("allies", []):
		var entry: Dictionary = raw
		var ally := AllyDef.new()
		ally.stable_id = str(entry.get("stable_id", ""))
		ally.index = int(entry.get("index", data.allies.size()))
		ally.name = str(entry.get("name", ""))
		ally.role = str(entry.get("role", ""))
		ally.variant = int(entry.get("variant", 0))
		var stats: Dictionary = entry.get("base_stats", {})
		ally.max_hp = int(stats.get("max_hp", 1))
		ally.atk = int(stats.get("atk", 0))
		ally.def = int(stats.get("def", 0))
		ally.speed = float(stats.get("speed", 0.0))
		for id in entry.get("skill_ids", []):
			ally.skill_ids.append(str(id))
		data.allies.append(ally)

	for raw in party_doc.get("jobs", []):
		var entry: Dictionary = raw
		var job := JobDef.new()
		job.index = int(entry.get("index", data.jobs.size()))
		job.name = str(entry.get("name", ""))
		job.short = str(entry.get("short", ""))
		for id in entry.get("skill_ids", []):
			job.skill_ids.append(str(id))
		for node in entry.get("tree", []):
			job.tree.append(node)
		data.jobs.append(job)

	for id in party_doc.get("mastery_skill_ids", []):
		data.mastery_skill_ids.append(str(id))
	for entry in party_doc.get("equipment", []):
		data.equipment.append(entry)
	for entry in party_doc.get("talismans", []):
		data.talismans.append(entry)
	for entry in party_doc.get("status_effects", []):
		var status: Dictionary = entry
		data.status_effects[str(status.get("name", ""))] = status

	return data


static func _kind_from_name(name: String) -> int:
	match name:
		"Heavy":
			return CombatTypes.SkillKind.HEAVY
		"Heal":
			return CombatTypes.SkillKind.HEAL
		"Guard":
			return CombatTypes.SkillKind.GUARD
	return CombatTypes.SkillKind.ATTACK


func ally_def(index: int) -> AllyDef:
	return allies[index] if index >= 0 and index < allies.size() else null


func skill(id: String) -> Skill:
	return skills.get(id, null)


func base_job(ally: int) -> int:
	var def := ally_def(ally)
	if def == null:
		return 0
	for job in jobs:
		if job.name == def.role:
			return job.index
	return 0


func skills_for_ally(ally: int) -> Array:
	var out: Array = [] ## Skill
	var def := ally_def(ally)
	if def == null:
		return out
	for id in def.skill_ids:
		var entry := skill(id)
		if entry != null:
			out.append(entry)
	return out


func status_turns(status: int) -> int:
	match status:
		CombatTypes.Status.BURN:
			return int(status_effects.get("Burn", {}).get("turns", 2))
		CombatTypes.Status.POISON:
			return int(status_effects.get("Poison", {}).get("turns", 3))
	return 0


func status_tick(status: int) -> int:
	match status:
		CombatTypes.Status.BURN:
			return int(status_effects.get("Burn", {}).get("tick_damage", 4))
		CombatTypes.Status.POISON:
			return int(status_effects.get("Poison", {}).get("tick_damage", 3))
	return 0

class_name CombatData
extends RefCounted
## Combat catalog built from the legacy v1 contract documents
## (`data/legacy/v1/party.json` and `data/legacy/v1/items_skills.json`).
##
## The combat core never reads files on its own: `from_documents()` is pure and
## tests may feed any contract-shaped Dictionary. `legacy()` is the convenience
## factory used by the battle scene.
##
## Port ke Rust (gdext): from_documents membangun VvCombatData lewat ClassDB
## bila ekstensi dimuat dan mencerminkan field publik dari instance Rust; jika
## tidak, implementasi GDScript asli (_gd) yang dipakai. Inner class Skill,
## AllyDef dan JobDef tetap hidup di file ini.

const LegacyContent = preload("res://core/data/legacy_content.gd")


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

var _rust: Object = null


static func legacy() -> CombatData:
	var party_doc: Dictionary = LegacyContent.load_document("party")
	var items_doc: Dictionary = LegacyContent.load_document("items_skills")
	return from_documents(party_doc, items_doc)


static func from_documents(party_doc: Dictionary, items_doc: Dictionary) -> CombatData:
	if ClassDB.class_exists("VvCombatData"):
		var data := CombatData.new()
		data._rust = ClassDB.class_call_static("VvCombatData", "create", party_doc, items_doc)
		if data._rust != null:
			data._mirror()
			return data
	return _gd_from_documents(party_doc, items_doc)


## Salin field publik dari instance Rust (katalog tidak berubah setelah dibuat).
func _mirror() -> void:
	allies = []
	for entry in _rust.call("allies_data"):
		allies.append(_ally_def_from_dict(entry))
	jobs = []
	for entry in _rust.call("jobs_data"):
		jobs.append(_job_def_from_dict(entry))
	skills = {}
	for id in _rust.call("skill_ids"):
		var entry: Variant = _rust.call("skill", id)
		if entry != null and entry is Dictionary and not (entry as Dictionary).is_empty():
			skills[str(id)] = _skill_from_dict(entry)
	mastery_skill_ids.assign(_rust.call("mastery_data"))
	equipment.assign(_rust.call("equipment_data"))
	talismans.assign(_rust.call("talismans_data"))
	status_effects = _rust.call("status_effects_data")


func ally_def(index: int) -> AllyDef:
	if _rust != null:
		var entry: Dictionary = _rust.call("ally_def", index)
		return _ally_def_from_dict(entry) if not entry.is_empty() else null
	return _gd_ally_def(index)


func skill(id: String) -> Skill:
	if _rust != null:
		var entry: Variant = _rust.call("skill", id)
		if entry == null or not (entry is Dictionary) or (entry as Dictionary).is_empty():
			return null
		return _skill_from_dict(entry)
	return _gd_skill(id)


func base_job(ally: int) -> int:
	if _rust != null:
		return _rust.call("base_job", ally)
	return _gd_base_job(ally)


func skills_for_ally(ally: int) -> Array:
	if _rust != null:
		var out: Array = []
		for entry in _rust.call("skills_for_ally", ally):
			out.append(_skill_from_dict(entry))
		return out
	return _gd_skills_for_ally(ally)


func status_turns(status: int) -> int:
	if _rust != null:
		return _rust.call("status_turns", status)
	return _gd_status_turns(status)


func status_tick(status: int) -> int:
	if _rust != null:
		return _rust.call("status_tick", status)
	return _gd_status_tick(status)


func _skill_from_dict(entry: Dictionary) -> Skill:
	var skill := Skill.new()
	skill.id = str(entry.get("id", ""))
	skill.name = str(entry.get("name", ""))
	skill.cost = int(entry.get("cost", 0))
	skill.power = int(entry.get("power", 0))
	skill.kind = int(entry.get("kind", CombatTypes.SkillKind.ATTACK))
	skill.status = int(entry.get("status", CombatTypes.Status.NONE))
	return skill


func _ally_def_from_dict(entry: Dictionary) -> AllyDef:
	var ally := AllyDef.new()
	ally.stable_id = str(entry.get("stable_id", ""))
	ally.index = int(entry.get("index", 0))
	ally.name = str(entry.get("name", ""))
	ally.role = str(entry.get("role", ""))
	ally.variant = int(entry.get("variant", 0))
	ally.max_hp = int(entry.get("max_hp", 1))
	ally.atk = int(entry.get("atk", 0))
	ally.def = int(entry.get("def", 0))
	ally.speed = float(entry.get("speed", 0.0))
	ally.skill_ids.assign(entry.get("skill_ids", []))
	return ally


func _job_def_from_dict(entry: Dictionary) -> JobDef:
	var job := JobDef.new()
	job.index = int(entry.get("index", 0))
	job.name = str(entry.get("name", ""))
	job.short = str(entry.get("short", ""))
	job.skill_ids.assign(entry.get("skill_ids", []))
	job.tree.assign(entry.get("tree", []))
	return job


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


static func _gd_from_documents(party_doc: Dictionary, items_doc: Dictionary) -> CombatData:
	var data := CombatData.new()
	for raw in items_doc.get("skills", []):
		var entry: Dictionary = raw
		var skill := Skill.new()
		skill.id = str(entry.get("stable_id", ""))
		skill.name = str(entry.get("name", ""))
		skill.cost = int(entry.get("ap_cost", 0))
		skill.power = int(entry.get("power", 0))
		skill.kind = _gd_kind_from_name(str(entry.get("kind", "Attack")))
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


static func _gd_kind_from_name(name: String) -> int:
	match name:
		"Heavy":
			return CombatTypes.SkillKind.HEAVY
		"Heal":
			return CombatTypes.SkillKind.HEAL
		"Guard":
			return CombatTypes.SkillKind.GUARD
	return CombatTypes.SkillKind.ATTACK


func _gd_ally_def(index: int) -> AllyDef:
	return allies[index] if index >= 0 and index < allies.size() else null


func _gd_skill(id: String) -> Skill:
	return skills.get(id, null)


func _gd_base_job(ally: int) -> int:
	var def := _gd_ally_def(ally)
	if def == null:
		return 0
	for job in jobs:
		if job.name == def.role:
			return job.index
	return 0


func _gd_skills_for_ally(ally: int) -> Array:
	var out: Array = [] ## Skill
	var def := _gd_ally_def(ally)
	if def == null:
		return out
	for id in def.skill_ids:
		var entry := _gd_skill(id)
		if entry != null:
			out.append(entry)
	return out


func _gd_status_turns(status: int) -> int:
	match status:
		CombatTypes.Status.BURN:
			return int(status_effects.get("Burn", {}).get("turns", 2))
		CombatTypes.Status.POISON:
			return int(status_effects.get("Poison", {}).get("turns", 3))
	return 0


func _gd_status_tick(status: int) -> int:
	match status:
		CombatTypes.Status.BURN:
			return int(status_effects.get("Burn", {}).get("tick_damage", 4))
		CombatTypes.Status.POISON:
			return int(status_effects.get("Poison", {}).get("tick_damage", 3))
	return 0

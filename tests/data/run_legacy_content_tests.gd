extends SceneTree
## Structural guard for the editor-authored legacy content resources.
##
## `resources/legacy/*.tres` (baked by tools/bake_legacy_content.gd) are the
## authoring surface for party, items/skills, quests and dialogue. Like the
## region terrain guard, this does NOT freeze the resource against the legacy
## JSON: editing in the Inspector is the point. It checks the resources stay
## usable after any edit - documents load, metadata agrees, every section the
## runtime reads is present, ids are unique and cross references resolve.
##
## Run:
##   godot --headless --path . -s res://tests/data/run_legacy_content_tests.gd

const LegacyContent = preload("res://core/data/legacy_content.gd")
const LegacyContentDocument = preload("res://core/data/legacy_content_document.gd")

var passed := 0
var failed := 0
var _current := ""


func _init() -> void:
	_test_documents()
	_test_party()
	_test_items()
	_test_quests()
	_test_dialogues()
	print("")
	print("LEGACY CONTENT TESTS: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _begin(name: String) -> void:
	_current = name


func _check(cond: bool, what: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("FAIL [%s] %s" % [_current, what])


func _document(name: String) -> LegacyContentDocument:
	var path := _document_path(name)
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as LegacyContentDocument


func _document_path(name: String) -> String:
	if ClassDB.class_exists("VvLegacyContentRunTests"):
		return ClassDB.class_call_static("VvLegacyContentRunTests", "document_path", LegacyContent.DOCUMENTS, name)
	return _gd_document_path(name)


func _gd_document_path(name: String) -> String:
	return str(LegacyContent.DOCUMENTS.get(name, ""))


func _sorted_names() -> Array:
	if ClassDB.class_exists("VvLegacyContentRunTests"):
		return ClassDB.class_call_static("VvLegacyContentRunTests", "sorted_names", LegacyContent.DOCUMENTS)
	var keys := LegacyContent.DOCUMENTS.keys()
	keys.sort()
	return keys


# --- Documents load and expose the contract shape -------------------------

func _test_documents() -> void:
	_begin("documents")
	var names := _sorted_names()
	_check(names == ["dialogues", "items_skills", "party", "quests"], "four content documents registered")
	for name in names:
		var doc := _document(name)
		_check(doc != null, "%s resource loads" % name)
		if doc == null:
			continue
		_check(doc.document == name, "%s records its name" % name)
		_check(not doc.payload.is_empty(), "%s payload is not empty" % name)
		_check(doc.contract_version == str(doc.payload.get("contract_version", "")), "%s contract version matches" % name)
		_check(doc.schema == str(doc.payload.get("schema", "")), "%s schema matches" % name)
		_check(LegacyContent.load_document(name) == doc.payload, "%s loader returns the authored payload" % name)
		var legacy := LegacyContent.read_legacy_json(name)
		_check(not legacy.is_empty(), "%s legacy JSON still parses" % name)
		for key in legacy:
			_check(doc.payload.has(key), "%s keeps section %s" % [name, str(key)])


# --- Party roster ---------------------------------------------------------

func _test_party() -> void:
	_begin("party")
	var doc := _document("party")
	if doc == null:
		return
	var data := doc.payload
	var skills := {}
	for skill in _document("items_skills").payload.get("skills", []):
		skills[str(skill.get("stable_id", ""))] = true
	var allies: Array = data.get("allies", [])
	var jobs: Array = data.get("jobs", [])
	_check(allies.size() == 4, "four allies")
	_check(jobs.size() == 4, "four jobs")
	_check((data.get("equipment", []) as Array).size() == 3, "three equipment entries")
	_check((data.get("talismans", []) as Array).size() == 4, "four talismans")
	var ally_ids := {}
	for ally in allies:
		var id := str(ally.get("stable_id", ""))
		_check(id != "" and not ally_ids.has(id), "ally id unique: " + id)
		ally_ids[id] = true
		_check(int(ally.get("base_stats", {}).get("max_hp", 0)) > 0, "ally %s has HP" % id)
		for skill_id in ally.get("skill_ids", []):
			_check(skills.has(str(skill_id)), "ally %s skill %s resolves" % [id, str(skill_id)])
	var job_ids := {}
	for job in jobs:
		var id := str(job.get("stable_id", ""))
		_check(id != "" and not job_ids.has(id), "job id unique: " + id)
		job_ids[id] = true
		_check(not (job.get("tree", []) as Array).is_empty(), "job %s has a skill tree" % id)
		for entry in job.get("tree", []):
			var skill_id := str(entry.get("skill_id", ""))
			_check(skills.has(skill_id), "job %s tree skill %s resolves" % [id, skill_id])
			_check(int(entry.get("jp_cost", 0)) > 0, "job %s tree cost positive" % id)


# --- Items and skills -----------------------------------------------------

func _test_items() -> void:
	_begin("items")
	var doc := _document("items_skills")
	if doc == null:
		return
	var data := doc.payload
	var skills: Array = data.get("skills", [])
	_check(not skills.is_empty(), "skills exist")
	var ids := {}
	for skill in skills:
		var id := str(skill.get("stable_id", ""))
		_check(id != "" and not ids.has(id), "skill id unique: " + id)
		ids[id] = true
		_check(str(skill.get("name", "")) != "", "skill %s has a name" % id)
		_check(int(skill.get("ap_cost", -1)) >= 0, "skill %s has an AP cost" % id)
	var consumables: Array = data.get("consumables", [])
	_check(not consumables.is_empty(), "consumables exist")
	if not consumables.is_empty():
		var tonic: Dictionary = consumables[0]
		_check(str(tonic.get("stable_id", "")) != "", "consumable has an id")
		_check(int(tonic.get("heal_amount", 0)) > 0, "consumable heals")
		_check(int(tonic.get("shop_price", -1)) >= 0, "consumable has a price")
	_check((data.get("coin_rewards", {}) as Dictionary).has("trainer"), "coin rewards keep the trainer entry")


# --- Quests ---------------------------------------------------------------

func _test_quests() -> void:
	_begin("quests")
	var doc := _document("quests")
	if doc == null:
		return
	var data := doc.payload
	for section in ["main_quest", "side_quest", "vector_gate", "forest_current", "harbor_chart", "cutscene_east"]:
		_check(data.get(section, {}) is Dictionary and not (data.get(section, {}) as Dictionary).is_empty(), "quest section %s exists" % section)
		_check(str((data.get(section, {}) as Dictionary).get("id", "")) != "", "quest section %s has an id" % section)
	var main: Dictionary = data.get("main_quest", {})
	_check(not (main.get("stages", []) as Array).is_empty(), "main quest has stages")
	_check(str(main.get("title", "")) != "", "main quest has a title")
	var gate: Dictionary = data.get("vector_gate", {})
	_check((gate.get("resultant", []) as Array).size() == 2, "vector gate resultant is a pair")
	var chart: Dictionary = data.get("harbor_chart", {})
	_check(not (chart.get("terms", []) as Array).is_empty(), "harbor chart has terms")
	var forest: Dictionary = data.get("forest_current", {})
	_check(not (forest.get("currents", []) as Array).is_empty(), "forest current has currents")


# --- Dialogue -------------------------------------------------------------

func _test_dialogues() -> void:
	_begin("dialogues")
	var doc := _document("dialogues")
	if doc == null:
		return
	var records: Array = doc.payload.get("dialogues", [])
	_check(records.size() >= 77, "dialogue records present")
	var ids := {}
	for record in records:
		var id := str(record.get("id", ""))
		_check(id != "" and not ids.has(id), "dialogue id unique: " + id)
		ids[id] = true
		_check(str(record.get("kind", "")) != "", "dialogue %s has a kind" % id)
		_check(str(record.get("speaker", "")) != "", "dialogue %s has a speaker" % id)
		_check(record.get("pages", []) is Array, "dialogue %s pages are an array" % id)

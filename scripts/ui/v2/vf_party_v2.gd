class_name VfPartyV2
extends Control
## Vector Flow V2 party page.
##
## Presentation only: it reads the existing services (VfData, RpgSession) and
## fills the authored nodes - no gameplay state is written. `show_sample()`
## fills representative data for the isolated editor preview and never touches
## the real services or save data.

@export var sample_mode := false

var _rows: Dictionary = {}


func _ready() -> void:
	_rows = {
		"name": get_node_or_null("Identity/Name"),
		"role": get_node_or_null("Identity/Role"),
		"level": get_node_or_null("Identity/Level"),
		"hp_gauge": get_node_or_null("Resources/HpGauge"),
		"hp_value": get_node_or_null("Resources/HpValue"),
		"jp_value": get_node_or_null("Resources/JpValue"),
		"atk": get_node_or_null("Attributes/Atk/Value"),
		"def": get_node_or_null("Attributes/Def/Value"),
		"spd": get_node_or_null("Attributes/Spd/Value"),
		"equip": get_node_or_null("Loadout/EquipValue"),
		"talisman": get_node_or_null("Loadout/TalismanValue"),
		"skills": get_node_or_null("SkillsList"),
		"jobs": get_node_or_null("JobRows"),
	}
	if not sample_mode:
		show_character(VfData.shared().selected_ally)


## Fills the page for one ally from the real services.
func show_character(index: int) -> void:
	var data := VfData.shared()
	var rpg := RpgSession.shared()
	index = clampi(index, 0, maxi(0, data.ally_count() - 1))
	var job := int(rpg.party.primary_job(index))
	var progress: Dictionary = rpg.party.jobs.to_dict()
	var jp_rows: Array = progress.get("jp", [])
	var jp := 0
	if index < jp_rows.size() and job < (jp_rows[index] as Array).size():
		jp = int(jp_rows[index][job])
	var per_level := maxi(1, rpg.catalog.jp_per_level())
	var stats: Dictionary = rpg.party.effective_stats(index)
	var skills: Array = []
	for stable_id in rpg.party.skill_list(index):
		var skill := rpg.catalog.skill_by_id(stable_id)
		if not skill.is_empty():
			skills.append("%s  ·  %s  ·  %d AP" % [skill.get("name", "?"), skill.get("kind", "?"), int(skill.get("ap_cost", 0))])
	var jobs: Array = []
	for j in rpg.catalog.job_count():
		var job_jp := 0
		if index < jp_rows.size() and j < (jp_rows[index] as Array).size():
			job_jp = int(jp_rows[index][j])
		jobs.append({"name": rpg.catalog.job_name(j), "jp": job_jp, "active": j == job})
	_fill({
		"name": data.ally_name(index).to_upper(),
		"role": data.ally_role(index),
		"level": "LV %d" % [1 + jp / per_level],
		"jp_line": "%d JP  ·  mastery %d JP" % [jp, rpg.catalog.mastery_threshold()],
		"hp": int(rpg.party.hp[index]),
		"hp_max": int(rpg.party.max_hp(index)),
		"atk": int(stats.get("atk", 0)),
		"def": int(stats.get("def", 0)),
		"spd": str(rpg.catalog.ally(index).get("base_stats", {}).get("speed", 0.0)),
		"equip": str(rpg.catalog.equipment_entry(int(rpg.party.equipped[index])).get("name", "-")),
		"talisman": str(rpg.catalog.talisman_entry(int(rpg.party.talisman)).get("name", "-")),
		"skills": skills,
		"jobs": jobs,
	})


## Representative data for the editor preview. Deliberately self-contained:
## it never instantiates VfData/RpgSession, so opening the preview cannot
## touch real player state.
func show_sample() -> void:
	sample_mode = true
	_fill({
		"name": "VEKTOR",
		"role": "Penebas",
		"level": "LV 4",
		"jp_line": "36 JP  ·  mastery 12 JP",
		"hp": 84,
		"hp_max": 90,
		"atk": 14,
		"def": 6,
		"spd": "6.0",
		"equip": "Pedang Latih",
		"talisman": "Lencana Daya",
		"skills": ["Tebas  ·  Attack  ·  0 AP", "Hantam  ·  Heavy  ·  2 AP", "Tangkis  ·  Guard  ·  1 AP"],
		"jobs": [
			{"name": "Penebas", "jp": 36, "active": true},
			{"name": "Penyihir", "jp": 8, "active": false},
			{"name": "Penjaga", "jp": 0, "active": false},
			{"name": "Penyembuh", "jp": 4, "active": false},
		],
	})


func _fill(values: Dictionary) -> void:
	_set_label("name", values.get("name", ""))
	_set_label("role", values.get("role", ""))
	_set_label("level", values.get("level", ""))
	_set_label("hp_value", "HP %d/%d" % [int(values.get("hp", 0)), int(values.get("hp_max", 1))])
	_set_label("jp_value", str(values.get("jp_line", "")))
	_set_label("atk", str(values.get("atk", 0)))
	_set_label("def", str(values.get("def", 0)))
	_set_label("spd", str(values.get("spd", 0)))
	_set_label("equip", str(values.get("equip", "-")))
	_set_label("talisman", str(values.get("talisman", "-")))
	var gauge := _rows.get("hp_gauge") as ProgressBar
	if gauge != null:
		gauge.max_value = maxi(1, int(values.get("hp_max", 1)))
		gauge.value = int(values.get("hp", 0))
	var skills := _rows.get("skills") as Label
	if skills != null:
		skills.text = "\n".join(values.get("skills", []))
	var jobs := _rows.get("jobs") as VBoxContainer
	if jobs != null:
		for child in jobs.get_children():
			jobs.remove_child(child)
			child.queue_free()
		for entry in values.get("jobs", []):
			var row := Label.new()
			row.text = "%s%s   %d JP" % ["> " if bool(entry.get("active", false)) else "   ", str(entry.get("name", "?")), int(entry.get("jp", 0))]
			row.add_theme_font_size_override("font_size", 16)
			row.add_theme_color_override("font_color", Color("37cdbc") if bool(entry.get("active", false)) else Color("94a8ab"))
			jobs.add_child(row)


func _set_label(key: String, text: String) -> void:
	var label := _rows.get(key) as Label
	if label != null:
		label.text = text

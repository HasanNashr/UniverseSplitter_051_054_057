class_name VfPartyV2
extends Control
## Vector Flow V2 party page.
##
## Presentation only: it reads the existing services (VfData, RpgSession) and
## fills the authored nodes - no gameplay state is written. `show_sample()`
## fills representative data for the isolated editor preview and never touches
## the real services or save data.
##
## Port ke Rust (gdext): VvVfPartyV2 memegang keputusan murni (clamp index,
## format baris identitas/resource/atribut, payload _fill); node dan tombol
## anggota tetap di sini. Bila ekstensi tidak dimuat, metode jatuh ke
## implementasi GDScript asli (_gd).

signal member_selected(index: int)

@export var sample_mode := false

var _rows: Dictionary = {}
var _members: Array[Button] = []


func _ready() -> void:
	_rows = {
		"name": get_node_or_null("Identity/Name"),
		"role": get_node_or_null("Identity/Role"),
		"secondary": get_node_or_null("Identity/Secondary"),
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
		var members := get_node_or_null("Members") as HFlowContainer
		if members != null:
			var data := VfData.shared()
			for index in data.ally_count():
				var button := Button.new()
				button.name = "PartyMember%d" % index
				button.text = data.ally_name(index)
				button.toggle_mode = true
				button.theme_type_variation = "VfChoice"
				button.pressed.connect(member_selected.emit.bind(index))
				members.add_child(button)
				_members.append(button)
		show_character(VfData.shared().selected_ally)


## Fills the page for one ally from the real services.
func show_character(index: int) -> void:
	var data := VfData.shared()
	var rpg := RpgSession.shared()
	index = _clamp_index(index, data.ally_count())
	for member in _members.size():
		_members[member].set_pressed_no_signal(member == index)
	var job := int(rpg.party.primary_job(index))
	var secondary := int(rpg.party.secondary[index])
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
			skills.append(_skill_line(str(skill.get("name", "?")), str(skill.get("kind", "?")), int(skill.get("ap_cost", 0))))
	var jobs: Array = []
	for j in rpg.catalog.job_count():
		var job_jp := 0
		if index < jp_rows.size() and j < (jp_rows[index] as Array).size():
			job_jp = int(jp_rows[index][j])
		jobs.append({"name": rpg.catalog.job_name(j), "jp": job_jp, "active": j == job})
	_fill({
		"name": data.ally_name(index).to_upper(),
		"role": data.ally_role(index),
		"secondary": _secondary_text(rpg.catalog.job_name(secondary), secondary),
		"level": _level_text(jp, per_level),
		"jp_line": _jp_line(jp, rpg.catalog.mastery_threshold()),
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
	if not ClassDB.class_exists("VvVfPartyV2"):
		_gd_fill(values)
		return
	var state: Dictionary = ClassDB.class_call_static("VvVfPartyV2", "fill_state", values)
	_set_label("name", str(state.get("name", "")))
	_set_label("role", str(state.get("role", "")))
	_set_label("secondary", str(state.get("secondary", "")))
	var secondary := _rows.get("secondary") as Label
	if secondary != null:
		secondary.visible = bool(state.get("secondary_visible", false))
	_set_label("level", str(state.get("level", "")))
	_set_label("hp_value", str(state.get("hp_text", "")))
	_set_label("jp_value", str(state.get("jp_text", "")))
	_set_label("atk", str(state.get("atk_text", "")))
	_set_label("def", str(state.get("def_text", "")))
	_set_label("spd", str(state.get("spd_text", "")))
	_set_label("equip", str(state.get("equip_text", "")))
	_set_label("talisman", str(state.get("talisman_text", "")))
	var gauge := _rows.get("hp_gauge") as ProgressBar
	if gauge != null:
		gauge.max_value = float(state.get("gauge_max", 1))
		gauge.value = float(state.get("gauge_value", 0))
	var skills := _rows.get("skills") as Label
	if skills != null:
		skills.text = str(state.get("skills_text", ""))
	var jobs := _rows.get("jobs") as VBoxContainer
	if jobs != null:
		for child in jobs.get_children():
			jobs.remove_child(child)
			child.queue_free()
		for entry in state.get("jobs", []):
			var row := HBoxContainer.new()
			var caption := Label.new()
			var active := bool(entry.get("active", false))
			caption.text = str(entry.get("caption", "—"))
			caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			caption.add_theme_color_override("font_color", Color("37cdbc") if active else Color("94a8ab"))
			var jp := Label.new()
			jp.text = str(entry.get("jp", ""))
			row.add_child(caption)
			row.add_child(jp)
			jobs.add_child(row)


func _set_label(key: String, text: String) -> void:
	var label := _rows.get(key) as Label
	if label != null:
		label.text = text


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _clamp_index(index: int, count: int) -> int:
	if ClassDB.class_exists("VvVfPartyV2"):
		return int(ClassDB.class_call_static("VvVfPartyV2", "clamp_index", index, count))
	return clampi(index, 0, maxi(0, count - 1))


func _secondary_text(job_name: String, secondary: int) -> String:
	if ClassDB.class_exists("VvVfPartyV2"):
		return str(ClassDB.class_call_static("VvVfPartyV2", "secondary_text", job_name, secondary))
	return "Sekunder: %s" % job_name if secondary != 255 else ""


func _level_text(jp: int, per_level: int) -> String:
	if ClassDB.class_exists("VvVfPartyV2"):
		return str(ClassDB.class_call_static("VvVfPartyV2", "level_text", jp, per_level))
	return "Lv %d" % [1 + jp / per_level]


func _jp_line(jp: int, mastery: int) -> String:
	if ClassDB.class_exists("VvVfPartyV2"):
		return str(ClassDB.class_call_static("VvVfPartyV2", "jp_line", jp, mastery))
	return "%d JP · Mastery %d JP" % [jp, mastery]


func _skill_line(name: String, kind: String, ap_cost: int) -> String:
	if ClassDB.class_exists("VvVfPartyV2"):
		return str(ClassDB.class_call_static("VvVfPartyV2", "skill_line", name, kind, ap_cost))
	return "%s  ·  %s  ·  %d AP" % [name, kind, ap_cost]


func _gd_fill(values: Dictionary) -> void:
	_set_label("name", values.get("name", ""))
	_set_label("role", values.get("role", ""))
	_set_label("secondary", values.get("secondary", ""))
	var secondary := _rows.get("secondary") as Label
	if secondary != null:
		secondary.visible = not secondary.text.is_empty()
	_set_label("level", values.get("level", ""))
	_set_label("hp_value", "HP %d/%d" % [int(values.get("hp", 0)), int(values.get("hp_max", 1))])
	_set_label("jp_value", str(values.get("jp_line", "")))
	_set_label("atk", str(values.get("atk", 0)))
	_set_label("def", str(values.get("def", 0)))
	_set_label("spd", str(values.get("spd", 0)))
	_set_label("equip", "Perlengkapan · %s" % values.get("equip", "—"))
	_set_label("talisman", "Talisman · %s" % values.get("talisman", "—"))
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
			var row := HBoxContainer.new()
			var caption := Label.new()
			var active := bool(entry.get("active", false))
			caption.text = str(entry.get("name", "—")) + (" · Utama" if active else "")
			caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			caption.add_theme_color_override("font_color", Color("37cdbc") if active else Color("94a8ab"))
			var jp := Label.new()
			jp.text = "%d JP" % int(entry.get("jp", 0))
			row.add_child(caption)
			row.add_child(jp)
			jobs.add_child(row)

class_name VfGearV2
extends VBoxContainer
## Vector Flow V2 equipment page.
##
## Migrated presentation over the same RpgSession services as the legacy
## GearPage: equipment preview/compare, equip/unequip and the talisman. No
## gameplay rule is reimplemented here and nothing is applied on preview.
##
## Port ke Rust (gdext): VvVfGearV2 memegang keputusan murni (label opsi,
## teks pratinjau/konfirmasi, baris perbandingan stat, kartu talisman). Semua
## node dan mutasi RpgSession tetap di sini; fallback ke implementasi asli
## (_gd) bila ekstensi tidak dimuat.

var menu: VfMenuV2
var rpg: RpgSession

var _member_bar: HFlowContainer
var _current: Label
var _options: VBoxContainer
var _preview: Label
var _compare: GridContainer
var _talisman_options: HFlowContainer
var _talisman_preview: Label
var _confirm: Button
var _talisman_confirm: Button
var _cancel: Button
var _note: Label

var _candidate := -1
var _talisman_candidate := -1
var _tracked_ally := -1


func _ready() -> void:
	_member_bar = get_node_or_null("MemberBar") as HFlowContainer
	_current = get_node_or_null("Current") as Label
	_options = get_node_or_null("Options") as VBoxContainer
	_preview = get_node_or_null("PreviewCard/Preview") as Label
	_compare = get_node_or_null("PreviewCard/Compare") as GridContainer
	_talisman_options = get_node_or_null("TalismanOptions") as HFlowContainer
	_talisman_preview = get_node_or_null("TalismanPreview") as Label
	_confirm = get_node_or_null("Actions/Confirm") as Button
	_talisman_confirm = get_node_or_null("TalismanActions/TalismanConfirm") as Button
	_cancel = get_node_or_null("Actions/Cancel") as Button
	_note = get_node_or_null("Note") as Label
	rpg = RpgSession.shared()
	if _confirm != null:
		_confirm.pressed.connect(_on_confirm)
	if _talisman_confirm != null:
		_talisman_confirm.pressed.connect(_on_talisman_confirm)
	if _cancel != null:
		_cancel.pressed.connect(_on_cancel)
	_build_member_bar()
	_build_options()
	_build_talisman_chips()
	refresh()


## One toggle per party member; selection is the same VfData state the Regu
## page and the Q/E shortcuts use, so every page stays in sync.
func _build_member_bar() -> void:
	if _member_bar == null:
		return
	for i in VfData.shared().ally_count():
		var button := Button.new()
		button.name = "Member%d" % i
		button.toggle_mode = true
		button.theme_type_variation = "VfChoice"
		button.add_theme_font_size_override("font_size", 14)
		button.add_theme_color_override("font_color", Color("94a8ab"))
		button.add_theme_color_override("font_pressed_color", Color("f1e9d8"))
		button.set_meta("vf_ally", i)
		var index := i
		button.pressed.connect(func() -> void:
			if menu != null:
				menu.cue("select")
				menu.select_character(index)
			else:
				VfData.shared().select_ally(index)
			refresh()
		)
		_member_bar.add_child(button)


func _sync_member_bar() -> void:
	if _member_bar == null:
		return
	var data := VfData.shared()
	var selected := data.selected_ally
	for child in _member_bar.get_children():
		var button := child as Button
		if button == null or not button.has_meta("vf_ally"):
			continue
		var index := int(button.get_meta("vf_ally"))
		button.text = data.ally_name(index)
		button.set_pressed_no_signal(index == selected)


func _build_options() -> void:
	if _options == null:
		return
	for i in rpg.catalog.equipment_count():
		var option := Button.new()
		option.name = "Item%d" % i
		option.alignment = HORIZONTAL_ALIGNMENT_LEFT
		option.toggle_mode = true
		option.theme_type_variation = "VfChoice"
		option.add_theme_font_size_override("font_size", 15)
		option.set_meta("vf_item", i)
		var index := i
		option.pressed.connect(func() -> void:
			if menu != null:
				menu.cue("select")
			_candidate = index
			refresh()
		)
		_options.add_child(option)


func _build_talisman_chips() -> void:
	if _talisman_options == null:
		return
	for i in rpg.catalog.talisman_count():
		var chip := Button.new()
		chip.name = "Talisman%d" % i
		chip.text = str(rpg.catalog.talisman_entry(i).get("name", "Talisman %d" % i))
		chip.toggle_mode = true
		chip.theme_type_variation = "VfChoice"
		chip.add_theme_font_size_override("font_size", 14)
		chip.set_meta("vf_talisman", i)
		var index := i
		chip.pressed.connect(func() -> void:
			if menu != null:
				menu.cue("select")
			_talisman_candidate = index
			refresh()
		)
		_talisman_options.add_child(chip)


func refresh() -> void:
	if rpg == null or _confirm == null:
		return
	_sync_member_bar()
	var ally := VfData.shared().selected_ally
	if _tracked_ally != ally:
		_tracked_ally = ally
		_candidate = -1
		_talisman_candidate = -1
	var current := int(rpg.party.equipped[ally])
	var candidate := _candidate if _candidate >= 0 else current
	var model: Dictionary = rpg.party.equipment_preview(ally, candidate)
	var ally_name := str(rpg.catalog.ally(ally).get("name", "Anggota"))
	var current_name := str(rpg.catalog.equipment_entry(current).get("name", "-"))
	if _rust_available():
		_current.text = str(ClassDB.class_call_static("VvVfGearV2", "current_text", ally_name, current_name))
	else:
		_current.text = "Terpasang pada %s: %s" % [ally_name, current_name]
	for child in _options.get_children():
		var button := child as Button
		if button == null or not button.has_meta("vf_item"):
			continue
		var index := int(button.get_meta("vf_item"))
		var entry := rpg.catalog.equipment_entry(index)
		var unavailable := rpg.party.equipment_reason(ally, index)
		var option: Dictionary
		if _rust_available():
			option = ClassDB.class_call_static("VvVfGearV2", "option_state", entry, index, current, unavailable)
		else:
			option = _gd_option_state(entry, index, current, unavailable)
		button.text = str(option["text"])
		button.tooltip_text = str(option["tooltip"])
		button.set_pressed_no_signal(index == candidate)
	var texts: Dictionary
	if _rust_available():
		texts = ClassDB.class_call_static("VvVfGearV2", "gear_texts", model)
	else:
		texts = _gd_gear_texts(model)
	_preview.text = str(texts["preview_text"])
	_fill_stat_comparison("Atk", "atk", model)
	_fill_stat_comparison("Def", "def", model)
	_fill_stat_comparison("Hp", "max_hp", model)
	_fill_stat_comparison("Spd", "speed", model)
	_confirm.text = str(texts["confirm_text"])
	_confirm.disabled = bool(texts["confirm_disabled"])
	_confirm.tooltip_text = str(texts["confirm_tooltip"])

	var talisman_current := int(rpg.party.talisman)
	var talisman_candidate := _talisman_candidate if _talisman_candidate >= 0 else talisman_current
	var talisman_model: Dictionary = rpg.party.talisman_preview(talisman_candidate)
	if _talisman_options != null:
		for child in _talisman_options.get_children():
			var chip := child as Button
			if chip != null and chip.has_meta("vf_talisman"):
				chip.set_pressed_no_signal(int(chip.get_meta("vf_talisman")) == talisman_candidate)
	var talisman: Dictionary
	if _rust_available():
		talisman = ClassDB.class_call_static("VvVfGearV2", "talisman_state", talisman_model, str(rpg.catalog.talisman_entry(talisman_current).get("name", "—")), _talisman_candidate)
	else:
		talisman = _gd_talisman_state(talisman_model, talisman_current)
	_talisman_preview.text = str(talisman["preview_text"])
	_talisman_confirm.disabled = bool(talisman["confirm_disabled"])
	_talisman_confirm.text = str(talisman["confirm_text"])
	_talisman_confirm.tooltip_text = str(talisman["confirm_tooltip"])
	_cancel.disabled = bool(talisman["cancel_disabled"])


func _fill_stat_comparison(prefix: String, stat: String, model: Dictionary) -> void:
	if _compare == null:
		return
	var current := _compare.get_node_or_null(prefix + "Current") as Label
	var preview := _compare.get_node_or_null(prefix + "Preview") as Label
	var delta_label := _compare.get_node_or_null(prefix + "Delta") as Label
	if current == null or preview == null or delta_label == null:
		return
	var line: Dictionary
	if _rust_available():
		line = ClassDB.class_call_static("VvVfGearV2", "stat_line", model, stat)
	else:
		line = _gd_stat_line(model, stat)
	current.text = str(line["current"])
	preview.text = str(line["preview"])
	delta_label.text = str(line["delta_text"])
	match str(line["delta_state"]):
		"up":
			delta_label.add_theme_color_override("font_color", Color("37cdbc"))
		"down":
			delta_label.add_theme_color_override("font_color", Color("f5ad94"))
		_:
			delta_label.add_theme_color_override("font_color", Color("94a8ab"))


func _on_confirm() -> void:
	if menu != null:
		menu.cue("confirm")
	var ally := VfData.shared().selected_ally
	var target := _candidate if _candidate >= 0 else int(rpg.party.equipped[ally])
	var result: Dictionary = rpg.equip(ally, target)
	if not bool(result.get("ok", false)):
		_note.text = str(result.get("reason", "Tidak bisa memasang."))
		return
	_candidate = -1
	_note.text = "%s dipasang pada %s." % [
		str(rpg.catalog.equipment_entry(target).get("name", "-")),
		str(rpg.catalog.ally(ally).get("name", "Anggota")),
	]
	refresh()


func _on_talisman_confirm() -> void:
	if menu != null:
		menu.cue("confirm")
	var target := _talisman_candidate if _talisman_candidate >= 0 else int(rpg.party.talisman)
	var result: Dictionary = rpg.set_talisman(target)
	if not bool(result.get("ok", false)):
		_note.text = str(result.get("reason", "Tidak bisa memasang talisman."))
		return
	_talisman_candidate = -1
	_note.text = "%s dipasang." % str(result.get("name", "Talisman"))
	refresh()


func _on_cancel() -> void:
	if menu != null:
		menu.cue("back")
	_candidate = -1
	_talisman_candidate = -1
	_note.text = "Pilihan dibatalkan."
	refresh()


## --- Jembatan Rust + implementasi GDScript asli (fallback) ---


func _rust_available() -> bool:
	return ClassDB.class_exists("VvVfGearV2")


func _gd_option_state(entry: Dictionary, index: int, current: int, unavailable: String) -> Dictionary:
	var state := "Tersedia"
	if index == current:
		state = "Terpasang"
	elif unavailable != "":
		state = "Tidak tersedia"
	return {
		"text": "%s · %s" % [entry.get("name", "Perlengkapan %d" % index), state],
		"tooltip": unavailable,
	}


func _gd_gear_texts(model: Dictionary) -> Dictionary:
	var reason := str(model["reason"])
	var preview := "Pratinjau · %s" % model["item"]
	if bool(model["changed"]) and reason != "":
		preview += "\n" + reason
	return {
		"preview_text": preview,
		"confirm_text": "Pasang %s" % model["item"] if bool(model["changed"]) else "Pasang",
		"confirm_disabled": reason != "",
		"confirm_tooltip": reason if reason != "" else "Pasang perlengkapan terpilih.",
	}


func _gd_stat_line(model: Dictionary, stat: String) -> Dictionary:
	var delta := int(model["delta"][stat])
	var state := "flat"
	if delta > 0:
		state = "up"
	elif delta < 0:
		state = "down"
	return {
		"current": str(model["now"][stat]),
		"preview": str(model["preview"][stat]),
		"delta_text": "0" if delta == 0 else ("+" if delta > 0 else "") + str(delta),
		"delta_state": state,
	}


func _gd_talisman_state(model: Dictionary, talisman_current: int) -> Dictionary:
	var reason := str(model["reason"])
	var preview := "Aktif · %s" % rpg.catalog.talisman_entry(talisman_current).get("name", "—")
	if bool(model["changed"]):
		preview += "\nPratinjau · %s" % model["name"]
	var effect := str(model["effect"])
	if not effect.is_empty():
		preview += "\n" + effect
	if bool(model["changed"]) and reason != "":
		preview += "\n" + reason
	return {
		"preview_text": preview,
		"confirm_text": "Pasang %s" % model["name"] if bool(model["changed"]) else "Pasang talisman",
		"confirm_disabled": reason != "",
		"confirm_tooltip": reason if reason != "" else "Pasang talisman terpilih.",
		"cancel_disabled": not bool(model["changed"]) and _talisman_candidate < 0,
	}

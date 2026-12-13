class_name VfGearV2
extends VBoxContainer
## Vector Flow V2 equipment page.
##
## Migrated presentation over the same RpgSession services as the legacy
## GearPage: equipment preview/compare, equip/unequip and the talisman. No
## gameplay rule is reimplemented here and nothing is applied on preview.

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
	_current.text = "Terpasang pada %s: %s" % [
		str(rpg.catalog.ally(ally).get("name", "Anggota")),
		str(rpg.catalog.equipment_entry(current).get("name", "-")),
	]
	for child in _options.get_children():
		var button := child as Button
		if button == null or not button.has_meta("vf_item"):
			continue
		var index := int(button.get_meta("vf_item"))
		var entry := rpg.catalog.equipment_entry(index)
		var unavailable := rpg.party.equipment_reason(ally, index)
		var state := "Tersedia"
		if index == current:
			state = "Terpasang"
		elif unavailable != "":
			state = "Tidak tersedia"
		button.text = "%s · %s" % [entry.get("name", "Perlengkapan %d" % index), state]
		button.tooltip_text = unavailable
		button.set_pressed_no_signal(index == candidate)
	var reason := str(model["reason"])
	_preview.text = "Pratinjau · %s" % model["item"]
	if bool(model["changed"]) and reason != "":
		_preview.text += "\n" + reason
	_fill_stat_comparison("Atk", "atk", model)
	_fill_stat_comparison("Def", "def", model)
	_fill_stat_comparison("Hp", "max_hp", model)
	_fill_stat_comparison("Spd", "speed", model)
	_confirm.text = "Pasang %s" % model["item"] if bool(model["changed"]) else "Pasang"
	_confirm.disabled = reason != ""
	_confirm.tooltip_text = reason if reason != "" else "Pasang perlengkapan terpilih."

	var talisman_current := int(rpg.party.talisman)
	var talisman_candidate := _talisman_candidate if _talisman_candidate >= 0 else talisman_current
	var talisman_model: Dictionary = rpg.party.talisman_preview(talisman_candidate)
	if _talisman_options != null:
		for child in _talisman_options.get_children():
			var chip := child as Button
			if chip != null and chip.has_meta("vf_talisman"):
				chip.set_pressed_no_signal(int(chip.get_meta("vf_talisman")) == talisman_candidate)
	var talisman_reason := str(talisman_model["reason"])
	_talisman_preview.text = "Aktif · %s" % rpg.catalog.talisman_entry(talisman_current).get("name", "—")
	if bool(talisman_model["changed"]):
		_talisman_preview.text += "\nPratinjau · %s" % talisman_model["name"]
	var effect := str(talisman_model["effect"])
	if not effect.is_empty():
		_talisman_preview.text += "\n" + effect
	if bool(talisman_model["changed"]) and talisman_reason != "":
		_talisman_preview.text += "\n" + talisman_reason
	_talisman_confirm.disabled = talisman_reason != ""
	_talisman_confirm.text = "Pasang %s" % talisman_model["name"] if bool(talisman_model["changed"]) else "Pasang talisman"
	_talisman_confirm.tooltip_text = talisman_reason if talisman_reason != "" else "Pasang talisman terpilih."
	_cancel.disabled = not bool(model["changed"]) and _talisman_candidate < 0


func _fill_stat_comparison(prefix: String, stat: String, model: Dictionary) -> void:
	if _compare == null:
		return
	var current := _compare.get_node_or_null(prefix + "Current") as Label
	var preview := _compare.get_node_or_null(prefix + "Preview") as Label
	var delta_label := _compare.get_node_or_null(prefix + "Delta") as Label
	if current == null or preview == null or delta_label == null:
		return
	current.text = str(model["now"][stat])
	preview.text = str(model["preview"][stat])
	var delta := int(model["delta"][stat])
	if delta == 0:
		delta_label.text = "0"
		delta_label.add_theme_color_override("font_color", Color("94a8ab"))
	else:
		delta_label.text = ("+" if delta > 0 else "") + str(delta)
		delta_label.add_theme_color_override("font_color", Color("37cdbc") if delta > 0 else Color("f5ad94"))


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

class_name VfPagesSystem
extends RefCounted
## Setelan and Simpan: local preferences for this session and the existing
## SaveService slot (no new autoload, no second save format).


class SettingsPage:
	extends VfPage

	var _reduced: CheckButton
	var _audio: CheckButton
	var _scale_chips: Array[Button] = []
	var _info: Label

	func page_title() -> String:
		return "Setelan"

	func build() -> void:
		add_head("settings", "Setelan", "Gerak, teks, dan cue audio.")
		var body := add_scroll_body()

		body.add_child(VfWidgets.section("Aksesibilitas", 13))
		_reduced = CheckButton.new()
		_reduced.text = "Reduced motion (fade ≤ 80 ms, tanpa wipe)"
		_reduced.button_pressed = menu.motion.reduced
		_reduced.add_theme_font_size_override("font_size", 15)
		_reduced.toggled.connect(func(value: bool) -> void:
			menu.apply_reduced_motion(value)
			if menu != null:
				menu.cue("select")
		)
		mark_focus(_reduced, "settings.reduced_motion")
		body.add_child(_reduced)

		var scale_row := HBoxContainer.new()
		scale_row.add_theme_constant_override("separation", 6)
		scale_row.add_child(VfWidgets.label("Ukuran teks", 14, VfTheme.MUTED))
		for option in [100, 125, 150]:
			var chip := VfWidgets.chip("%d%%" % option)
			chip.toggle_mode = true
			chip.button_pressed = option == 100
			var value: int = option
			chip.pressed.connect(func() -> void:
				menu.apply_text_scale(float(value) / 100.0)
				for other in _scale_chips:
					other.set_pressed_no_signal(other == chip)
				if menu != null:
					menu.cue("select")
			)
			mark_focus(chip, "settings.text_scale.%d" % option)
			_scale_chips.append(chip)
			scale_row.add_child(chip)
		body.add_child(scale_row)

		_audio = CheckButton.new()
		_audio.text = "Cue audio menu"
		_audio.button_pressed = true
		_audio.add_theme_font_size_override("font_size", 15)
		_audio.toggled.connect(func(value: bool) -> void:
			menu.set_audio_enabled(value)
			if value:
				menu.cue("confirm")
		)
		mark_focus(_audio, "settings.audio")
		body.add_child(_audio)

		body.add_child(VfWidgets.section("Input", 13))
		body.add_child(VfWidgets.wrapped(
			"Keyboard: WASD/arah navigasi · Enter/Space pilih · Esc kembali satu tingkat. Gamepad: D-pad/analog + tombol selatan. Sentuh: ketuk tombol.",
			13, VfTheme.MUTED
		))

		body.add_child(VfWidgets.section("Tentang", 13))
		_info = VfWidgets.wrapped("", 12, VfTheme.MUTED)
		body.add_child(_info)

	func refresh() -> void:
		if _info == null:
			return
		var viewport := get_viewport().get_visible_rect().size
		_info.text = "Vector Valley · Godot %s · renderer %s · viewport %d×%d · kontrak legacy v1" % [
			str(Engine.get_version_info().get("string", "?")),
			RenderingServer.get_current_rendering_method(),
			int(viewport.x), int(viewport.y),
		]


class SavePage:
	extends VfPage

	const SLOT_MIN := 1
	const SLOT_MAX := 3

	var _profile: LineEdit
	var _profile_apply: Button
	var _slot_chips: HFlowContainer
	var _slot: Label
	var _local: Label
	var _status: Label
	var _save: Button
	var _load: Button
	var _clear: Button
	var _selected_slot := 1

	func page_title() -> String:
		return "Simpan"

	func build() -> void:
		add_head("save", "Simpan", "Slot profil dan data lokal terpisah.")
		var body := add_scroll_body()

		var profile_row := HBoxContainer.new()
		profile_row.add_theme_constant_override("separation", 8)
		profile_row.add_child(VfWidgets.label("Profil", 14, VfTheme.MUTED))
		_profile = LineEdit.new()
		_profile.text = rpg.profile_ref
		_profile.placeholder_text = "nama profil lokal"
		_profile.custom_minimum_size = Vector2(140, 34)
		_profile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		profile_row.add_child(_profile)
		_profile_apply = VfWidgets.button("Terapkan", false, 34)
		mark_focus(_profile_apply, "save.profile")
		_profile_apply.pressed.connect(_on_profile)
		profile_row.add_child(_profile_apply)
		body.add_child(profile_row)

		_slot_chips = HFlowContainer.new()
		_slot_chips.add_theme_constant_override("h_separation", 6)
		_slot_chips.add_theme_constant_override("v_separation", 4)
		body.add_child(_slot_chips)
		for slot in range(SLOT_MIN, SLOT_MAX + 1):
			var chip := VfWidgets.chip("Slot %d" % slot)
			var index := slot
			chip.pressed.connect(func() -> void:
				if menu != null:
					menu.cue("select")
				_selected_slot = index
				refresh()
			)
			mark_focus(chip, "save.slot.%d" % slot)
			chip.set_meta("vf_slot", slot)
			_slot_chips.add_child(chip)

		var card := VfWidgets.card()
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		box.add_child(VfWidgets.eyebrow("Slot simpan (stage_state)"))
		_slot = VfWidgets.label("", 15, VfTheme.IVORY)
		_slot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(_slot)
		box.add_child(VfWidgets.eyebrow("Data lokal profil (perlengkapan, jurnal, bestiary)"))
		_local = VfWidgets.wrapped("", 12, VfTheme.MUTED)
		box.add_child(_local)
		box.add_child(VfWidgets.wrapped(
			"Slot menyimpan posisi dan stage_state (koin/tonik ikut di dalamnya). Perlengkapan, talisman, job progress, jurnal, dan bestiary disimpan terpisah per profil; menimpa slot tidak menghapus data lokal.",
			12, VfTheme.MUTED
		))
		card.add_child(box)
		body.add_child(card)

		var actions := add_actions()
		_save = VfWidgets.button("Simpan", true)
		mark_focus(_save, "save.write")
		_save.pressed.connect(_on_save)
		actions.add_child(_save)
		_load = VfWidgets.button("Muat")
		mark_focus(_load, "save.load")
		_load.pressed.connect(_on_load)
		actions.add_child(_load)
		_clear = VfWidgets.button("Hapus")
		mark_focus(_clear, "save.clear")
		_clear.pressed.connect(_on_clear)
		actions.add_child(_clear)
		_status = VfWidgets.label("", 13, VfTheme.MUTED)
		_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		actions.add_child(_status)

	func refresh() -> void:
		if _save == null:
			return
		if not _profile.has_focus():
			_profile.text = rpg.profile_ref
		for child in _slot_chips.get_children():
			if child is Button and child.has_meta("vf_slot"):
				(child as Button).set_pressed_no_signal(int((child as Button).get_meta("vf_slot")) == _selected_slot)
		var row := _slot_row(_selected_slot)
		if bool(row.get("exists", false)) and bool(row.get("ok", false)):
			var summary: Dictionary = rpg.decode_stage_summary(str(row.get("stage_state", "")))
			_slot.text = "Slot %d · revisi %d · %s · peta %s · koin %d · tonik %d · flag %d · sq %d · vg %d · fc %d" % [
				_selected_slot, int(row.get("revision", 0)), str(row.get("saved_at", "?")),
				summary.get("map_name", "?"), int(summary.get("coins", 0)), int(summary.get("tonics", 0)),
				int(summary.get("flags", 0)), int(summary.get("sq", 0)), int(summary.get("vg", 0)), int(summary.get("fc", 0)),
			]
			_slot.add_theme_color_override("font_color", VfTheme.IVORY)
		elif bool(row.get("exists", false)):
			_slot.text = "Slot %d rusak: %s" % [_selected_slot, str(row.get("reason", "tidak terbaca"))]
			_slot.add_theme_color_override("font_color", VfTheme.DANGER)
		else:
			_slot.text = "Slot %d kosong." % _selected_slot
			_slot.add_theme_color_override("font_color", VfTheme.MUTED)
		var local: Dictionary = rpg.store.read_local()
		if bool(local.get("ok", false)):
			var envelope: Dictionary = local["envelope"]
			var party: Dictionary = envelope.get("party", {})
			var journal: Dictionary = envelope.get("journal", {})
			_local.text = "Tersimpan %s · HP %d anggota · perlengkapan %s · talisman %s · peta dikunjungi %d · bestiary %d entri." % [
				str(envelope.get("saved_at", "?")), (party.get("hp", []) as Array).size(),
				str(party.get("equipped", [])), str(party.get("talisman", 0)),
				(journal.get("discovered_maps", []) as Array).count(true),
				(journal.get("bestiary_seen", {}) as Dictionary).size(),
			]
		else:
			_local.text = str(local.get("reason", "Belum ada data lokal."))
		_load.disabled = not (bool(row.get("exists", false)) and bool(row.get("ok", false)))
		_clear.disabled = not bool(row.get("exists", false))

	func _slot_row(slot: int) -> Dictionary:
		for row in rpg.slot_summaries():
			if int(row.get("slot", 0)) == slot:
				return row
		return {}

	func _on_profile() -> void:
		if menu != null:
			menu.cue("confirm")
		rpg.set_profile(_profile.text)
		_status.text = "Profil: %s" % rpg.profile_ref
		refresh()

	func _on_save() -> void:
		if menu != null:
			menu.cue("confirm")
		var result: Dictionary = rpg.save_slot(_selected_slot)
		if bool(result.get("ok", false)):
			_status.text = "Tersimpan · slot %d revisi %d." % [int(result["slot"]), int(result["revision"])]
			_status.add_theme_color_override("font_color", VfTheme.TEAL)
			if menu != null:
				menu.status(_status.text)
		else:
			_status.text = "Gagal: %s" % str(result.get("reason", "tidak diketahui"))
			_status.add_theme_color_override("font_color", VfTheme.DANGER)
		refresh()

	func _on_load() -> void:
		if menu != null:
			menu.cue("confirm")
		var result: Dictionary = rpg.load_slot(_selected_slot)
		if bool(result.get("ok", false)):
			_status.text = "Dimuat · slot %d revisi %d." % [int(result["slot"]), int(result["revision"])]
			_status.add_theme_color_override("font_color", VfTheme.TEAL)
			if str(result.get("local_note", "")) != "":
				_status.text += " " + str(result["local_note"])
			if menu != null:
				menu.status(_status.text)
		else:
			_status.text = "Gagal: %s" % str(result.get("reason", "tidak diketahui"))
			_status.add_theme_color_override("font_color", VfTheme.DANGER)
		refresh()

	func _on_clear() -> void:
		if menu != null:
			menu.cue("back")
		var result: Dictionary = rpg.clear_slot(_selected_slot)
		if bool(result.get("ok", false)):
			_status.text = "Slot %d dihapus." % _selected_slot
			_status.add_theme_color_override("font_color", VfTheme.MUTED)
		else:
			_status.text = "Gagal menghapus: %s" % str(result.get("reason", "tidak diketahui"))
			_status.add_theme_color_override("font_color", VfTheme.DANGER)
		refresh()

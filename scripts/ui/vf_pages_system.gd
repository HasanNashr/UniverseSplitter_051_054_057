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
		add_head("settings", "Setelan", "Atur kenyamanan perjalananmu.")
		var body := add_scroll_body()

		body.add_child(VfWidgets.section("Aksesibilitas", 13))
		_reduced = CheckButton.new()
		_reduced.text = "Kurangi animasi dan efek gerak"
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
		body.add_child(VfWidgets.section("Suara", 13))
		if AudioService.director != null:
			var audio := AudioService.director
			_add_volume(body, "Musik", audio.music_db, func(value: float) -> void: audio.set_music_volume(value))
			_add_volume(body, "Efek suara", audio.sfx_db, func(value: float) -> void: audio.set_sfx_volume(value))
			var mute := CheckButton.new()
			mute.text = "Bisukan semua suara"
			mute.button_pressed = audio.muted
			mute.toggled.connect(audio.set_muted)
			mark_focus(mute, "settings.mute")
			body.add_child(mute)
		body.add_child(VfWidgets.section("Input", 13))
		body.add_child(VfWidgets.wrapped(
			"Keyboard: WASD/arah navigasi · Enter/Space pilih · Esc kembali satu tingkat. Gamepad: D-pad/analog + tombol selatan. Sentuh: ketuk tombol.",
			13, VfTheme.MUTED
		))

		body.add_child(VfWidgets.section("Tentang", 13))
		_info = VfWidgets.wrapped("", 12, VfTheme.MUTED)
		body.add_child(_info)

	func _add_volume(body: VBoxContainer, title: String, value: float, callback: Callable) -> void:
		var row := HBoxContainer.new()
		var label := VfWidgets.label(title, 14, VfTheme.IVORY)
		label.custom_minimum_size.x = 110
		row.add_child(label)
		var slider := HSlider.new()
		slider.min_value = -40
		slider.max_value = 0
		slider.step = 1
		slider.value = clampf(value, -40, 0)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.custom_minimum_size.y = 42
		slider.value_changed.connect(callback)
		mark_focus(slider, "settings.volume." + title)
		row.add_child(slider)
		body.add_child(row)

	func refresh() -> void:
		if _info == null:
			return
		var viewport := get_viewport().get_visible_rect().size
		_info.text = "Vector Valley · Ekspedisi Kristal di Timur"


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
		add_head("save", "Simpan perjalanan", "Tiga slot independen untuk perjalananmu.")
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
		box.add_child(VfWidgets.eyebrow("Slot simpan"))
		_slot = VfWidgets.label("", 15, VfTheme.IVORY)
		_slot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(_slot)
		box.add_child(VfWidgets.eyebrow("Catatan perjalanan"))
		_local = VfWidgets.wrapped("", 12, VfTheme.MUTED)
		box.add_child(_local)
		box.add_child(VfWidgets.wrapped(
			"Simpan posisi, persediaan, regu, perlengkapan, kemampuan dan catatan eksplorasimu pada slot pilihan. Slot lain tidak berubah.",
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
			_slot.text = "Slot %d  |  %s\n%s  ·  %d koin  ·  %d tonik" % [
				_selected_slot, str(row.get("saved_at", "?")), summary.get("map_name", "?"),
				int(summary.get("coins", 0)), int(summary.get("tonics", 0)),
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
			_local.text = "Catatan terakhir · %d anggota · %d wilayah ditemukan" % [
				(party.get("hp", []) as Array).size(), (journal.get("discovered_maps", []) as Array).count(true),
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
		if bool(result.get("needs_confirmation", false)):
			var selected := _selected_slot
			_ask("Ganti simpanan?", "Progres Slot %d akan diganti dengan perjalanan sekarang. Slot lain tetap aman." % selected, func() -> void:
				_report_save(rpg.save_slot(selected, true))
			)
			return
		_report_save(result)

	func _report_save(result: Dictionary) -> void:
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
		var selected := _selected_slot
		_ask("Hapus simpanan?", "Slot %d akan dihapus. Tindakan ini tidak mengubah slot lain." % selected, func() -> void:
			_clear_confirmed(selected)
		)

	func _ask(title: String, message: String, action: Callable) -> void:
		var dialog := ConfirmationDialog.new()
		dialog.title = title
		dialog.dialog_text = message
		dialog.ok_button_text = "Konfirmasi"
		dialog.cancel_button_text = "Batal"
		dialog.confirmed.connect(func() -> void:
			action.call()
			dialog.queue_free()
		)
		dialog.canceled.connect(dialog.queue_free)
		add_child(dialog)
		dialog.popup_centered(Vector2i(320, 180))

	func _clear_confirmed(slot: int) -> void:
		if menu != null:
			menu.cue("back")
		var result: Dictionary = rpg.clear_slot(slot)
		if bool(result.get("ok", false)):
			_status.text = "Slot %d dihapus." % _selected_slot
			_status.add_theme_color_override("font_color", VfTheme.MUTED)
		else:
			_status.text = "Gagal menghapus: %s" % str(result.get("reason", "tidak diketahui"))
			_status.add_theme_color_override("font_color", VfTheme.DANGER)
		refresh()

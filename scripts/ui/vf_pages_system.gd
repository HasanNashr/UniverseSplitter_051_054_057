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

	var _slot: Label
	var _status: Label
	var _save: Button
	var _load: Button
	var _clear: Button

	func page_title() -> String:
		return "Simpan"

	func build() -> void:
		add_head("save", "Simpan", "Slot lokal SaveService.")
		var body := add_scroll_body()
		var card := VfWidgets.card()
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		box.add_child(VfWidgets.eyebrow("Slot 1 · lokal"))
		_slot = VfWidgets.label("", 16, VfTheme.IVORY)
		box.add_child(_slot)
		box.add_child(VfWidgets.wrapped(
			"Format yang sama dengan SaveService fase 2 (schema v1). Simpanan web berada di IndexedDB browser.",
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
		if _slot == null:
			return
		var has := SaveService.has_save()
		if has:
			var stored := SaveService.load_game()
			_slot.text = "Ada simpanan · %s" % str(stored.get("saved_at", "?")) if not stored.is_empty() else "Ada simpanan (tidak terbaca)"
		else:
			_slot.text = "Slot kosong"
		_slot.add_theme_color_override("font_color", VfTheme.TEAL if has else VfTheme.MUTED)
		var persistent := "persisten" if SaveService.is_persistent() else "tidak persisten (sesi browser)"
		_slot.text += " · penyimpanan " + persistent
		_load.disabled = not has
		_clear.disabled = not has

	func _on_save() -> void:
		if menu != null:
			menu.cue("confirm")
		var err := SaveService.save_game(data.snapshot())
		if err == OK:
			_status.text = "Tersimpan."
			_status.add_theme_color_override("font_color", VfTheme.TEAL)
			if menu != null:
				menu.status("Simpanan lokal tersimpan.")
		else:
			_status.text = "Gagal: %s" % error_string(err)
			_status.add_theme_color_override("font_color", VfTheme.DANGER)
		refresh()

	func _on_load() -> void:
		if menu != null:
			menu.cue("confirm")
		var stored := SaveService.load_game()
		if stored.is_empty():
			_status.text = "Tidak ada simpanan valid."
			_status.add_theme_color_override("font_color", VfTheme.DANGER)
			return
		data.apply_snapshot(stored)
		_status.text = "Dimuat · %s" % str(stored.get("saved_at", "?"))
		_status.add_theme_color_override("font_color", VfTheme.TEAL)
		if menu != null:
			menu.status("Simpanan lokal dimuat.")

	func _on_clear() -> void:
		if menu != null:
			menu.cue("back")
		var err := SaveService.clear_save()
		_status.text = "Dihapus." if err == OK else "Gagal menghapus: %s" % error_string(err)
		_status.add_theme_color_override("font_color", VfTheme.MUTED if err == OK else VfTheme.DANGER)
		refresh()

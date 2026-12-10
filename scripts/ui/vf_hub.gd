class_name VfHub
extends VBoxContainer
## Hub ekspedisi: portrait stage + objective + roster. No actions besides the
## roster selection; Esc closes the menu from here (handled by VfMenu).

var data: VfData
var menu: Node

var _columns: HBoxContainer
var _art: Control
var _copy: VBoxContainer
var _portrait: TextureRect
var _ghost: TextureRect
var _objective: Label
var _roster: VBoxContainer
var _roster_scroll: ScrollContainer
var _quick_section: Label
var _quick: HFlowContainer
var _title_label: Label
var _eyebrow_row: HBoxContainer
var _nameplate: Label
var _roleplate: Label
var _hero_backdrop: VfBackdrop
var _crystal: VfWidgets.CrystalIdle
var _last_selected := -1


func setup(hub_data: VfData, hub_menu: Node) -> void:
	data = hub_data
	menu = hub_menu
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 0)
	_build()
	resized.connect(_apply_layout)
	_apply_layout()
	data.changed.connect(_refresh)
	_refresh()


func _build() -> void:
	_columns = HBoxContainer.new()
	_columns.add_theme_constant_override("separation", 20)
	_columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_columns)

	# --- art stage ---
	_art = Control.new()
	_art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_art.custom_minimum_size = Vector2(280, 220)
	_art.size_flags_stretch_ratio = 1.25
	var backdrop := VfBackdrop.new()
	_hero_backdrop = backdrop
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_art.add_child(backdrop)

	var stage := Control.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.add_child(stage)

	var art_margin := MarginContainer.new()
	art_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		art_margin.add_theme_constant_override("margin_" + side, 10)
	stage.add_child(art_margin)

	var portrait_box := Control.new()
	portrait_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	portrait_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait_box.clip_contents = true
	art_margin.add_child(portrait_box)

	_portrait = TextureRect.new()
	_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_box.add_child(_portrait)

	_ghost = TextureRect.new()
	_ghost.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ghost.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.modulate = Color(1, 1, 1, 0)
	portrait_box.add_child(_ghost)

	var plate := PanelContainer.new()
	plate.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	plate.offset_left = 10
	plate.offset_right = -10
	plate.offset_top = -94
	plate.offset_bottom = -8
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate_style := StyleBoxFlat.new()
	plate_style.bg_color = Color("#081725ec")
	plate_style.border_color = VfTheme.BORDER_GOLD
	plate_style.border_width_top = 2
	plate_style.content_margin_left = 10
	plate_style.content_margin_right = 10
	plate_style.content_margin_top = 4
	plate_style.content_margin_bottom = 4
	plate.add_theme_stylebox_override("panel", plate_style)
	var identity := VBoxContainer.new()
	identity.add_theme_constant_override("separation", 1)
	_nameplate = VfWidgets.label("", 34, VfTheme.IVORY)
	_roleplate = VfWidgets.label("", 15, VfTheme.GOLD)
	identity.add_child(_nameplate)
	identity.add_child(_roleplate)
	plate.add_child(identity)
	portrait_box.add_child(plate)

	_columns.add_child(_art)

	# --- copy column ---
	_copy = VBoxContainer.new()
	_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_copy.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_copy.add_theme_constant_override("separation", 10)
	_columns.add_child(_copy)

	var eyebrow_row := HBoxContainer.new()
	eyebrow_row.add_theme_constant_override("separation", 8)
	_crystal = VfWidgets.CrystalIdle.new(22)
	eyebrow_row.add_child(_crystal)
	eyebrow_row.add_child(VfWidgets.eyebrow("Catatan ekspedisi"))
	_copy.add_child(eyebrow_row)
	_eyebrow_row = eyebrow_row

	var title := VfWidgets.heading("Ekspedisi", 33)
	_title_label = title
	title.name = "HubTitle"
	title.focus_mode = Control.FOCUS_ALL
	title.set_meta("vf_focus", true)
	title.set_meta("vf_action", "hub.title")
	_copy.add_child(title)

	var objective_panel := PanelContainer.new()
	var objective_style := StyleBoxFlat.new()
	objective_style.bg_color = Color("#10283bb3")
	objective_style.border_color = VfTheme.GOLD
	objective_style.border_width_left = 2
	objective_style.content_margin_left = 12
	objective_style.content_margin_right = 12
	objective_style.content_margin_top = 8
	objective_style.content_margin_bottom = 8
	objective_panel.add_theme_stylebox_override("panel", objective_style)
	_objective = VfWidgets.label("", 14, VfTheme.IVORY)
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_panel.add_child(_objective)
	_copy.add_child(objective_panel)

	_copy.add_child(VfWidgets.section("Regu", 13))

	var roster_scroll := ScrollContainer.new()
	roster_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roster_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_roster = VBoxContainer.new()
	_roster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roster.add_theme_constant_override("separation", 5)
	roster_scroll.add_child(_roster)
	_copy.add_child(roster_scroll)
	_roster_scroll = roster_scroll

	_quick_section = VfWidgets.section("Aksi cepat", 13)
	_copy.add_child(_quick_section)
	var quick := HFlowContainer.new()
	quick.add_theme_constant_override("h_separation", 6)
	quick.add_theme_constant_override("v_separation", 4)
	for pair in [["Inventori", "inventory"], ["Perlengkapan", "gear"], ["Skill & Job", "jobs"]]:
		var target: String = str(pair[1])
		var chip := VfWidgets.chip(str(pair[0]))
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.set_meta("vf_focus", true)
		chip.set_meta("vf_action", "hub.quick." + target)
		chip.pressed.connect(func() -> void:
			if menu != null:
				menu.goto_page(target)
		)
		quick.add_child(chip)
	_copy.add_child(quick)
	_quick = quick


func _refresh() -> void:
	_objective.text = "Tujuan aktif: " + data.main_quest_text()
	for child in _roster.get_children():
		_roster.remove_child(child)
		child.queue_free()
	for i in data.ally_count():
		_roster.add_child(_member_row(i))
	var animate := data.selected_ally != _last_selected
	_last_selected = data.selected_ally
	_select_member(data.selected_ally, animate)


func _member_row(index: int) -> Button:
	var row := Button.new()
	row.custom_minimum_size = Vector2(0, 56)
	row.toggle_mode = true
	row.button_pressed = index == data.selected_ally
	row.add_theme_stylebox_override("normal", VfTheme.button_box(Color("#10283bcc"), VfTheme.BORDER_SOFT))
	row.add_theme_stylebox_override("hover", VfTheme.button_box(Color("#10283bdd"), VfTheme.BORDER_GOLD))
	row.add_theme_stylebox_override("pressed", VfTheme.button_box(VfTheme.TEAL_WASH, VfTheme.TEAL))
	row.add_theme_stylebox_override("focus", VfTheme.focus_box())
	row.set_meta("vf_focus", true)
	row.set_meta("vf_action", "hub.member.%d" % index)

	var box := HBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 10
	box.offset_right = -10
	box.add_theme_constant_override("separation", 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var portrait := TextureRect.new()
	var path := data.portrait_path(index)
	if path != "":
		portrait.texture = load(path)
	portrait.custom_minimum_size = Vector2(38, 38)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(portrait)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_row := HBoxContainer.new()
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_row.add_child(VfWidgets.label(data.ally_name(index), 14, VfTheme.IVORY))
	var role := VfWidgets.label(data.ally_role(index), 10, VfTheme.accent_for(index))
	name_row.add_child(role)
	info.add_child(name_row)
	var bar := VfWidgets.hp_bar(data.hp[index], data.ally_max_hp(index), VfTheme.accent_for(index), 5)
	info.add_child(bar)
	box.add_child(info)

	var hp_text := VfWidgets.label("%d/%d" % [data.hp[index], data.ally_max_hp(index)], 12, VfTheme.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	hp_text.custom_minimum_size = Vector2(56, 0)
	box.add_child(hp_text)

	row.add_child(box)
	row.pressed.connect(func() -> void:
		if menu != null:
			menu.cue("confirm")
		data.select_ally(index)
	)
	return row


func _select_member(index: int, animate: bool) -> void:
	var job := int(data.ally_primary_job(index))
	var level := int(data.jp_state(index, job)["level"])
	if _nameplate != null:
		_nameplate.text = data.ally_name(index).to_upper()
		_roleplate.text = "%s  /  LV %02d" % [data.ally_role(index), level]
	if _hero_backdrop != null:
		_hero_backdrop.accent = VfTheme.accent_for(index)
		_hero_backdrop.queue_redraw()
	var next: Texture2D = data.hero_art(index)
	if _portrait.texture == next:
		return
	var previous := _portrait.texture
	_portrait.texture = next
	if not animate or previous == null or next == null or menu == null:
		_ghost.modulate.a = 0.0
		return
	var motion: VfMotion = menu.motion
	var token: int = motion.begin()
	_ghost.texture = previous
	_ghost.modulate.a = 1.0
	var duration := motion.duration(VfMotion.PORTRAIT_MS)
	var fade_out := motion.tween_node(_ghost)
	fade_out.tween_property(_ghost, "modulate:a", 0.0, duration / 1000.0)
	var fade_in := motion.tween_node(_portrait)
	_portrait.modulate.a = 0.0
	fade_in.tween_property(_portrait, "modulate:a", 1.0, duration / 1000.0)
	motion.record("portrait", VfMotion.PORTRAIT_MS, duration)
	fade_out.finished.connect(func() -> void:
		if motion.is_current(token):
			_ghost.modulate.a = 0.0
	)


func _apply_layout() -> void:
	if _columns == null:
		return
	var w := size.x
	var h := size.y
	var narrow := w < 760.0
	var short := h < 420.0
	if narrow or short:
		_art.visible = false
		_columns.add_theme_constant_override("separation", 0)
		_copy.add_theme_constant_override("separation", 4 if short else 8)
	else:
		_art.visible = true
		_columns.add_theme_constant_override("separation", 20)
		_copy.add_theme_constant_override("separation", 10)
	# Short landscape has no vertical room for both a roster and quick
	# actions; the rail already carries the quick destinations.
	_quick_section.visible = not short
	_quick.visible = not short
	_eyebrow_row.visible = not short
	_title_label.add_theme_font_size_override("font_size", 20 if short else 33)
	var row_height := 36 if short else 56
	for row in _roster.get_children():
		if row is Control:
			(row as Control).custom_minimum_size = Vector2(0, row_height)
	_roster_scroll.custom_minimum_size = Vector2(0, 2 * (row_height + 5) - 5) if short else Vector2(0, 0)
	_copy.custom_minimum_size = Vector2(0, 0)


func set_reduced(reduced: bool) -> void:
	if _crystal != null:
		_crystal.set_reduced(reduced)

class_name VfHub
extends VBoxContainer
## Hub ekspedisi: portrait stage + objective + roster. No actions besides the
## roster selection; Esc closes the menu from here (handled by VfMenu).
## Layout lives in res://scenes/ui/VectorFlowHub.tscn; this script only binds
## data and the parts that are rebuilt per member.
##
## Port ke Rust (gdext): VvVfHub memegang keputusan murni (layout responsif,
## tabel tombol cepat, format teks/aksi); manipulasi node tetap di sini.
## Bila ekstensi tidak dimuat, metode jatuh ke implementasi GDScript asli
## (_gd).

var data: VfData
var menu: Node

@onready var _columns: HBoxContainer = $Columns
@onready var _art: Control = $Columns/Art
@onready var _copy: VBoxContainer = $Columns/Copy
@onready var _portrait: TextureRect = $Columns/Art/Stage/ArtMargin/PortraitBox/Portrait
@onready var _ghost: TextureRect = $Columns/Art/Stage/ArtMargin/PortraitBox/Ghost
@onready var _objective: Label = $Columns/Copy/ObjectivePanel/Objective
@onready var _roster: VBoxContainer = $Columns/Copy/RosterScroll/Roster
@onready var _roster_scroll: ScrollContainer = $Columns/Copy/RosterScroll
@onready var _quick_section: Label = $Columns/Copy/QuickSection
@onready var _quick: HFlowContainer = $Columns/Copy/Quick
@onready var _title_label: Label = $Columns/Copy/HubTitle
@onready var _eyebrow_row: HBoxContainer = $Columns/Copy/EyebrowRow
@onready var _nameplate: Label = $Columns/Art/Stage/ArtMargin/PortraitBox/Plate/Identity/Nameplate
@onready var _roleplate: Label = $Columns/Art/Stage/ArtMargin/PortraitBox/Plate/Identity/Roleplate
@onready var _hero_backdrop: VfBackdrop = $Columns/Art/HeroBackdrop
@onready var _crystal: VfCrystalIdle = $Columns/Copy/EyebrowRow/Crystal
var _last_selected := -1
var _quick_bound := false
var _rust: Object = null


func setup(hub_data: VfData, hub_menu: Node) -> void:
	data = hub_data
	menu = hub_menu
	_ensure_rust()
	resized.connect(_apply_layout)
	_apply_layout()
	_build_quick()
	data.changed.connect(_refresh)
	_refresh()


func _ensure_rust() -> void:
	if _rust != null:
		return
	if ClassDB.class_exists("VvVfHub"):
		_rust = ClassDB.class_call_static("VvVfHub", "create")


## The three shortcut chips are scene nodes (VectorFlowHub.tscn > Quick); this
## binds each one to its page. Only the roster rows stay code-built.
func _build_quick() -> void:
	if _quick_bound:
		return
	_quick_bound = true
	var chips: Array[Button] = []
	for child in _quick.get_children():
		if child is Button:
			chips.append(child as Button)
	if chips.is_empty():
		var entries: Array = _rust.call("quick_entries") if _rust != null else _gd_quick_entries()
		for pair in entries:
			var target: String = str(pair[1])
			var chip := VfWidgets.chip(str(pair[0]))
			chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			chip.set_meta("page", target)
			chip.set_meta("vf_focus", true)
			chip.set_meta("vf_action", _quick_action(target))
			_quick.add_child(chip)
			chips.append(chip)
	for chip in chips:
		var target := str(chip.get_meta("page", ""))
		if target != "":
			chip.pressed.connect(_on_quick_pressed.bind(target))


func _on_quick_pressed(target: String) -> void:
	if menu != null:
		menu.goto_page(target)


func _refresh() -> void:
	_objective.text = "Tujuan aktif: " + data.main_quest_text()
	for child in _roster.get_children():
		_roster.remove_child(child)
		child.queue_free()
	for i in data.ally_count():
		_roster.add_child(_member_row(i))
	var animate := _animate_selection(_last_selected, data.selected_ally)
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
	row.set_meta("vf_action", _member_action(index))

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

	var hp_text := VfWidgets.label(_hp_text(data.hp[index], data.ally_max_hp(index)), 12, VfTheme.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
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
		_roleplate.text = _identity_text(data.ally_role(index), level)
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
	if _rust == null:
		_gd_apply_layout()
		return
	var state: Dictionary = _rust.call("layout_state", size.x, size.y)
	_art.visible = bool(state["art_visible"])
	_columns.add_theme_constant_override("separation", int(state["columns_separation"]))
	_copy.add_theme_constant_override("separation", int(state["copy_separation"]))
	_quick_section.visible = bool(state["quick_visible"])
	_quick.visible = bool(state["quick_visible"])
	_eyebrow_row.visible = bool(state["eyebrow_visible"])
	_title_label.add_theme_font_size_override("font_size", int(state["title_font_size"]))
	var row_height := int(state["row_height"])
	for row in _roster.get_children():
		if row is Control:
			(row as Control).custom_minimum_size = Vector2(0, row_height)
	_roster_scroll.custom_minimum_size = state["roster_scroll_min"]
	_copy.custom_minimum_size = state["copy_min"]


func set_reduced(reduced: bool) -> void:
	if _crystal != null:
		_crystal.set_reduced(reduced)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_quick_entries() -> Array:
	return [["Inventori", "inventory"], ["Perlengkapan", "gear"], ["Skill & Job", "jobs"]]


func _quick_action(target: String) -> String:
	if _rust != null:
		return str(_rust.call("quick_action", target))
	return "hub.quick." + target


func _member_action(index: int) -> String:
	if _rust != null:
		return str(_rust.call("member_action", index))
	return "hub.member.%d" % index


func _hp_text(hp: int, max_hp: int) -> String:
	if _rust != null:
		return str(_rust.call("hp_text", hp, max_hp))
	return "%d/%d" % [hp, max_hp]


func _identity_text(role: String, level: int) -> String:
	if _rust != null:
		return str(_rust.call("identity_text", role, level))
	return "%s  /  LV %02d" % [role, level]


func _animate_selection(last_selected: int, selected: int) -> bool:
	if _rust != null:
		return bool(_rust.call("animate_selection", last_selected, selected))
	return selected != last_selected


func _gd_apply_layout() -> void:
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

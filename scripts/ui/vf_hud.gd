class_name VfHud
extends CanvasLayer
## Vector Flow field HUD: location/objective on the left, supplies and save
## state on the right, contextual prompt + toast above one bottom control row.
## Everything except the buttons is click-through.

signal menu_requested
signal save_requested
signal load_requested

var zone_label: Label
var pos_label: Label
var viewport_label: Label
var audio_label: Label
var save_label: Label
var prompt_label: Label
var toast_label: Label

var _root: Control
var _top_margin: MarginContainer
var _bottom_margin: MarginContainer
var _objective: Label
var _supplies: Label
var _hint: Label
var _menu_button: Button
var _save_button: Button
var _load_button: Button
var _brand: Label
var _qa_callback: Variant


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	get_viewport().size_changed.connect(_apply_layout)
	_apply_layout()
	VfData.shared().changed.connect(_refresh_supplies)
	_refresh_supplies()
	_qa_setup()


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# --- top bar ---
	_top_margin = MarginContainer.new()
	_top_margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_root.add_child(_top_margin)
	var top_panel := PanelContainer.new()
	top_panel.add_theme_stylebox_override("panel", _scrim())
	_top_margin.add_child(top_panel)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	top_panel.add_child(top)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(left)

	var brand_row := HBoxContainer.new()
	brand_row.add_theme_constant_override("separation", 6)
	left.add_child(brand_row)
	brand_row.add_child(VfWidgets.CrystalIdle.new(18))
	_brand = VfWidgets.label("VECTOR VALLEY", 12, VfTheme.GOLD)
	brand_row.add_child(_brand)
	zone_label = VfWidgets.label("", 16, VfTheme.IVORY)
	brand_row.add_child(zone_label)
	_objective = VfWidgets.label("", 12, VfTheme.MUTED)
	left.add_child(_objective)
	pos_label = VfWidgets.label("", 11, VfTheme.MUTED)
	left.add_child(pos_label)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 0)
	top.add_child(right)
	_supplies = VfWidgets.label("", 12, VfTheme.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	right.add_child(_supplies)
	save_label = VfWidgets.label("simpan: -", 11, VfTheme.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	right.add_child(save_label)
	audio_label = VfWidgets.label(AudioService.status(), 11, VfTheme.TEAL, HORIZONTAL_ALIGNMENT_RIGHT)
	right.add_child(audio_label)
	viewport_label = VfWidgets.label("", 11, VfTheme.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	right.add_child(viewport_label)

	# --- bottom bar ---
	_bottom_margin = MarginContainer.new()
	_bottom_margin.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_root.add_child(_bottom_margin)
	var bottom_panel := PanelContainer.new()
	bottom_panel.add_theme_stylebox_override("panel", _scrim())
	_bottom_margin.add_child(bottom_panel)
	var bottom := VBoxContainer.new()
	bottom.add_theme_constant_override("separation", 2)
	bottom_panel.add_child(bottom)

	prompt_label = VfWidgets.label("", 18, VfTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	bottom.add_child(prompt_label)
	toast_label = VfWidgets.label("", 14, VfTheme.TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	bottom.add_child(toast_label)

	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 6)
	bottom.add_child(controls)
	_menu_button = _control_button("Menu (Esc)")
	_menu_button.pressed.connect(func() -> void: menu_requested.emit())
	controls.add_child(_menu_button)
	_save_button = _control_button("Simpan (K)")
	_save_button.pressed.connect(func() -> void: save_requested.emit())
	controls.add_child(_save_button)
	_load_button = _control_button("Muat (L)")
	_load_button.pressed.connect(func() -> void: load_requested.emit())
	controls.add_child(_load_button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls.add_child(spacer)
	_hint = VfWidgets.label("", 11, VfTheme.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	controls.add_child(_hint)


func _control_button(text: String) -> Button:
	var button := VfWidgets.button(text, false, 32)
	button.add_theme_font_size_override("font_size", 12)
	button.focus_mode = Control.FOCUS_ALL
	return button


func _scrim() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.016, 0.04, 0.06, 0.62)
	box.content_margin_left = 10
	box.content_margin_right = 10
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	return box


func focus_menu_button() -> void:
	if _menu_button != null:
		_menu_button.grab_focus()


func set_prompt(text: String) -> void:
	prompt_label.text = text


func _refresh_supplies() -> void:
	if _supplies == null:
		return
	var data := VfData.shared()
	_supplies.text = "%d koin · %d tonik" % [data.coins, data.tonics]
	_objective.text = "Tujuan: " + data.main_quest_text()


func _apply_layout() -> void:
	if _root == null:
		return
	VfTheme.sync_window_scale(get_window())
	var size_px := get_viewport().get_visible_rect().size
	var short := size_px.y < 560.0
	var narrow := size_px.x < 720.0
	var pad := 8 if short else 14
	for side in ["left", "right", "top", "bottom"]:
		_top_margin.add_theme_constant_override("margin_" + side, pad)
		_bottom_margin.add_theme_constant_override("margin_" + side, pad)
	_brand.visible = not narrow
	_objective.visible = not short
	pos_label.visible = not short
	viewport_label.visible = not short and not narrow
	_hint.visible = not narrow
	prompt_label.add_theme_font_size_override("font_size", 14 if short else 18)
	toast_label.add_theme_font_size_override("font_size", 11 if short else 14)
	zone_label.add_theme_font_size_override("font_size", 13 if short else 16)
	_update_viewport_label()


func _update_viewport_label() -> void:
	if viewport_label == null:
		return
	var logical := get_viewport().get_visible_rect().size
	var window := DisplayServer.window_get_size()
	var orientation := "landscape" if window.x >= window.y else "portrait"
	viewport_label.text = "%dx%d logis · %s" % [int(logical.x), int(logical.y), orientation]


func _qa_setup() -> void:
	if not (OS.has_feature("web") and OS.has_feature("qa_bridge")):
		return
	_qa_callback = JavaScriptBridge.create_callback(_qa_command)
	var window := JavaScriptBridge.get_interface("window")
	window.__vvQa = _qa_callback
	JavaScriptBridge.eval("window.__vvReady = true;")


func _qa_command(args: Array) -> void:
	var command := str(args[0]) if not args.is_empty() else ""
	match command:
		"openMenu":
			menu_requested.emit()
		"save":
			save_requested.emit()
		"load":
			load_requested.emit()

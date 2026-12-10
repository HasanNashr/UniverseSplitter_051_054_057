class_name VfHud
extends CanvasLayer
## Vector Flow field HUD: location/objective on the left, supplies and save
## state on the right, contextual prompt + toast above one bottom control row.
## Everything except the buttons is click-through.
## Layout lives in res://scenes/ui/VectorFlowHud.tscn; this script binds the
## parts and keeps the data-driven text and state updates.

signal menu_requested
signal save_requested
signal load_requested

@onready var zone_label: Label = $Root/TopMargin/TopPanel/Top/Left/BrandRow/ZoneLabel
@onready var pos_label: Label = $Root/TopMargin/TopPanel/Top/Left/PosLabel
@onready var viewport_label: Label = $Root/TopMargin/TopPanel/Top/Right/ViewportLabel
@onready var audio_label: Label = $Root/TopMargin/TopPanel/Top/Right/AudioLabel
@onready var save_label: Label = $Root/TopMargin/TopPanel/Top/Right/SaveLabel
@onready var prompt_label: Label = $Root/BottomMargin/BottomPanel/Bottom/PromptLabel
@onready var toast_label: Label = $Root/BottomMargin/BottomPanel/Bottom/ToastLabel

@onready var _root: Control = $Root
@onready var _top_margin: MarginContainer = $Root/TopMargin
@onready var _bottom_margin: MarginContainer = $Root/BottomMargin
@onready var _objective: Label = $Root/TopMargin/TopPanel/Top/Left/Objective
@onready var _supplies: Label = $Root/TopMargin/TopPanel/Top/Right/Supplies
@onready var _hint: Label = $Root/BottomMargin/BottomPanel/Bottom/Controls/Hint
@onready var _menu_button: Button = $Root/BottomMargin/BottomPanel/Bottom/Controls/MenuButton
@onready var _save_button: Button = $Root/BottomMargin/BottomPanel/Bottom/Controls/SaveButton
@onready var _load_button: Button = $Root/BottomMargin/BottomPanel/Bottom/Controls/LoadButton
@onready var _brand: Label = $Root/TopMargin/TopPanel/Top/Left/BrandRow/Brand

var _qa_callback: Variant


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	audio_label.text = AudioService.status()
	_menu_button.pressed.connect(func() -> void: menu_requested.emit())
	_save_button.pressed.connect(func() -> void: save_requested.emit())
	_load_button.pressed.connect(func() -> void: load_requested.emit())
	get_viewport().size_changed.connect(_apply_layout)
	_apply_layout()
	VfData.shared().changed.connect(_refresh_supplies)
	_refresh_supplies()
	_qa_setup()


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

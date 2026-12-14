class_name VfHud
extends CanvasLayer
## Vector Flow field HUD: location/objective on the left, supplies and save
## state on the right, contextual prompt + toast above one bottom control row.
## Everything except the buttons is click-through.
## Layout lives in res://scenes/ui/VectorFlowHud.tscn; this script binds the
## parts and keeps the data-driven text and state updates.
##
## Port ke Rust (gdext): VvVfHud memegang keputusan murni (layout responsif,
## teks viewport, format teks, pemetaan perintah QA); node dan sinyal tetap di
## sini. Bila ekstensi tidak dimuat, metode jatuh ke implementasi GDScript
## asli (_gd).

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
var _rust: Object = null


func _ready() -> void:
	_ensure_rust()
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


func _ensure_rust() -> void:
	if _rust != null:
		return
	if ClassDB.class_exists("VvVfHud"):
		_rust = ClassDB.class_call_static("VvVfHud", "create")


func focus_menu_button() -> void:
	if _menu_button != null:
		_menu_button.grab_focus()


func set_prompt(text: String) -> void:
	prompt_label.text = text


func _refresh_supplies() -> void:
	if _supplies == null:
		return
	if _rust == null:
		_gd_refresh_supplies()
		return
	var data := VfData.shared()
	_supplies.text = str(_rust.call("supplies_text", data.coins, data.tonics))
	_objective.text = str(_rust.call("objective_text", data.main_quest_text()))


func _apply_layout() -> void:
	if _root == null:
		return
	VfTheme.sync_window_scale(get_window())
	if _rust == null:
		_gd_apply_layout()
		return
	var size_px := get_viewport().get_visible_rect().size
	var state: Dictionary = _rust.call("layout_state", size_px)
	var pad := int(state["pad"])
	for side in ["left", "right", "top", "bottom"]:
		_top_margin.add_theme_constant_override("margin_" + side, pad)
		_bottom_margin.add_theme_constant_override("margin_" + side, pad)
	_brand.visible = bool(state["brand_visible"])
	_objective.visible = bool(state["objective_visible"])
	pos_label.visible = bool(state["pos_visible"])
	viewport_label.visible = bool(state["viewport_visible"])
	_hint.visible = bool(state["hint_visible"])
	prompt_label.add_theme_font_size_override("font_size", int(state["prompt_font_size"]))
	toast_label.add_theme_font_size_override("font_size", int(state["toast_font_size"]))
	zone_label.add_theme_font_size_override("font_size", int(state["zone_font_size"]))
	_update_viewport_label()


func _update_viewport_label() -> void:
	if viewport_label == null:
		return
	if _rust != null:
		viewport_label.text = str(_rust.call("viewport_text", get_viewport().get_visible_rect().size, DisplayServer.window_get_size()))
		return
	_gd_update_viewport_label()


func _qa_setup() -> void:
	if not (OS.has_feature("web") and OS.has_feature("qa_bridge")):
		return
	_qa_callback = JavaScriptBridge.create_callback(_qa_command)
	var window := JavaScriptBridge.get_interface("window")
	window.__vvQa = _qa_callback
	JavaScriptBridge.eval("window.__vvReady = true;")


func _qa_command(args: Array) -> void:
	var command := str(args[0]) if not args.is_empty() else ""
	var action := str(_rust.call("qa_action", command)) if _rust != null else _gd_qa_action(command)
	match action:
		"menu":
			menu_requested.emit()
		"save":
			save_requested.emit()
		"load":
			load_requested.emit()


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_refresh_supplies() -> void:
	var data := VfData.shared()
	_supplies.text = "%d koin · %d tonik" % [data.coins, data.tonics]
	_objective.text = "Tujuan: " + data.main_quest_text()


func _gd_apply_layout() -> void:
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
	_gd_update_viewport_label()


func _gd_update_viewport_label() -> void:
	if viewport_label == null:
		return
	var logical := get_viewport().get_visible_rect().size
	var window := DisplayServer.window_get_size()
	var orientation := "landscape" if window.x >= window.y else "portrait"
	viewport_label.text = "%dx%d logis · %s" % [int(logical.x), int(logical.y), orientation]


func _gd_qa_action(command: String) -> String:
	match command:
		"openMenu":
			return "menu"
		"save":
			return "save"
		"load":
			return "load"
	return ""

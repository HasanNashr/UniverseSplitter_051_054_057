extends Control
## Title proof screen: Play, Continue (local save), audio unlock status, viewport readout.

const COL_BG := Color("#081725")
const COL_SURFACE := Color("#10283b")
const COL_TEAL := Color("#37cdbc")
const COL_IVORY := Color("#f1e9d8")
const COL_GOLD := Color("#d8b478")
const COL_MUTED := Color("#9cb6b8")

var _audio_label: Label
var _save_label: Label
var _viewport_label: Label


func _ready() -> void:
	_build()
	_update_viewport()
	get_viewport().size_changed.connect(_update_viewport)
	App.mark("title_ready")
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__vvReady = true;")
	_publish_qa_state()


func _build() -> void:
	var box: VBoxContainer = $Center/Box

	var title := Label.new()
	title.text = "VECTOR VALLEY"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", COL_GOLD)
	box.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Godot Web Proof - Phase 2"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 20)
	subtitle.add_theme_color_override("font_color", COL_TEAL)
	box.add_child(subtitle)

	var engine_label := Label.new()
	engine_label.text = "engine: %s" % str(Engine.get_version_info().get("string", "?"))
	engine_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	engine_label.add_theme_font_size_override("font_size", 13)
	engine_label.add_theme_color_override("font_color", COL_MUTED)
	box.add_child(engine_label)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 18)
	box.add_child(gap)

	var play := _make_button("Mainkan (Play)")
	play.pressed.connect(_on_play)
	box.add_child(play)
	play.grab_focus()

	var continue_button := _make_button("Lanjutkan Simpanan", not SaveService.has_save())
	continue_button.pressed.connect(_on_continue)
	box.add_child(continue_button)

	_audio_label = Label.new()
	_audio_label.text = AudioService.status()
	_audio_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_audio_label.add_theme_font_size_override("font_size", 14)
	_audio_label.add_theme_color_override("font_color", COL_TEAL)
	box.add_child(_audio_label)

	_save_label = Label.new()
	if SaveService.has_save():
		_save_label.text = "simpanan lokal: ada · penyimpanan %s" % ("persisten" if SaveService.is_persistent() else "tidak persisten")
	else:
		_save_label.text = "simpanan lokal: belum ada · penyimpanan %s" % ("persisten" if SaveService.is_persistent() else "tidak persisten")
	_save_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_save_label.add_theme_font_size_override("font_size", 13)
	_save_label.add_theme_color_override("font_color", COL_MUTED)
	box.add_child(_save_label)

	var hint := Label.new()
	hint.text = "Klik tombol = gesture audio · WASD/arah = gerak · E = portal · Esc = menu · K/L = simpan/muat · resize/rotasi = uji viewport"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(560, 0)
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", COL_MUTED)
	box.add_child(hint)

	_viewport_label = Label.new()
	_viewport_label.add_theme_font_size_override("font_size", 13)
	_viewport_label.add_theme_color_override("font_color", COL_MUTED)
	# Debug readout only in the QA bridge build, not the shipped game.
	_viewport_label.visible = OS.has_feature("qa_bridge")
	add_child(_viewport_label)
	_viewport_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_viewport_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_viewport_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_viewport_label.offset_right = -12
	_viewport_label.offset_bottom = -12


func _make_button(text: String, disabled: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.disabled = disabled
	button.custom_minimum_size = Vector2(360, 54)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 22)
	return button


func _on_play() -> void:
	AudioService.click()
	_audio_label.text = AudioService.status()
	_publish_qa_state()
	App.go_field(false)


func _on_continue() -> void:
	AudioService.click()
	_audio_label.text = AudioService.status()
	_publish_qa_state()
	App.go_field(true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("quick_load") and SaveService.has_save():
		get_viewport().set_input_as_handled()
		_on_continue()


func _publish_qa_state() -> void:
	if not (OS.has_feature("web") and OS.has_feature("qa_bridge")):
		return
	var state := {
		"has_save": SaveService.has_save(),
		"persistent": SaveService.is_persistent(),
		"audio_unlocked": AudioService.unlocked,
	}
	JavaScriptBridge.eval("window.__vvTitle = %s;" % JSON.stringify(state))


func _update_viewport() -> void:
	if _viewport_label == null:
		return
	var logical := get_viewport().get_visible_rect().size
	var window := DisplayServer.window_get_size()
	var orientation := "landscape" if window.x >= window.y else "portrait"
	_viewport_label.text = "viewport: %dx%d logis | %dx%d jendela | %s" % [
		int(logical.x), int(logical.y), window.x, window.y, orientation
	]
	# Keep the two main buttons usable on narrow (mobile) screens.
	var width := maxf(240.0, minf(360.0, logical.x - 48.0))
	for child in $Center/Box.get_children():
		if child is Button:
			(child as Button).custom_minimum_size.x = width

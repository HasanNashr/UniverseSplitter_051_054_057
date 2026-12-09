class_name VfTitle
extends Control
## Vector Flow title screen: crystal lockup, primary entry actions and the
## same footer language as the menu. The first button owns focus so Enter
## works without a pointer.

const TAGLINE := "Ekspedisi kristal di Lembah Sinar"

var _root: Control
var _title: Label
var _sub: Label
var _tagline: Label
var _play: Button
var _continue: Button
var _viewport: Label
var _crystal: VfWidgets.CrystalIdle
var _qa_callback: Variant
var _motion: VfMotion


func _ready() -> void:
	_root = self
	_root.theme = VfTheme.build_theme()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_motion = VfMotion.new()
	_build()
	get_viewport().size_changed.connect(_apply_layout)
	_apply_layout()
	_play.grab_focus()
	_play_enter()
	_qa_setup()
	App.mark("title_ready")
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__vvReady = true;")


func _build() -> void:
	var bg := TextureRect.new()
	bg.texture = _gradient()
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var backdrop := VfBackdrop.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)

	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)

	var lockup := HBoxContainer.new()
	lockup.alignment = BoxContainer.ALIGNMENT_CENTER
	lockup.add_theme_constant_override("separation", 12)
	column.add_child(lockup)
	_crystal = VfWidgets.CrystalIdle.new(44)
	lockup.add_child(_crystal)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", -6)
	lockup.add_child(words)
	_title = VfWidgets.label("VECTOR VALLEY", 56, VfTheme.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	words.add_child(_title)
	_sub = VfWidgets.label("V E C T O R   F L O W", 14, VfTheme.TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	words.add_child(_sub)

	_tagline = VfWidgets.label(TAGLINE, 15, VfTheme.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	column.add_child(_tagline)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 16)
	column.add_child(gap)

	var buttons := VBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 10)
	column.add_child(buttons)
	_play = _action_button("Mainkan")
	_play.pressed.connect(_on_play)
	buttons.add_child(_play)
	_continue = _action_button("Lanjutkan Simpanan")
	_continue.disabled = not SaveService.has_save()
	if _continue.disabled:
		_continue.tooltip_text = "Belum ada simpanan lokal."
	_continue.pressed.connect(_on_continue)
	buttons.add_child(_continue)

	var hint := VfWidgets.label(
		"Enter/Space pilih · Esc keluar · WASD/arah navigasi · klik = gesture audio",
		12, VfTheme.MUTED, HORIZONTAL_ALIGNMENT_CENTER
	)
	column.add_child(hint)

	_viewport = VfWidgets.label("", 11, VfTheme.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_viewport.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_viewport.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_viewport.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_viewport.offset_right = -14
	_viewport.offset_bottom = -10
	add_child(_viewport)


func _action_button(text: String) -> Button:
	var button := VfWidgets.button(text, true, 48)
	button.custom_minimum_size = Vector2(320, 48)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return button


func _gradient() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, VfTheme.NAVY)
	gradient.set_color(1, VfTheme.SURFACE)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 256
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.35)
	texture.fill_to = Vector2(1.05, 1.0)
	return texture


func _play_enter() -> void:
	var duration := _motion.duration(VfMotion.OPEN_MS)
	for part in [_title, _sub, _tagline, _play, _continue]:
		var control := part as Control
		control.modulate.a = 0.0
		var tween := _motion.tween_node(control)
		tween.tween_property(control, "modulate:a", 1.0, duration / 1000.0)
	_motion.record("title_open", VfMotion.OPEN_MS, duration)


func _apply_layout() -> void:
	if _title == null:
		return
	VfTheme.sync_window_scale(get_window())
	var s := get_viewport().get_visible_rect().size
	var short := s.y < 560.0
	var narrow := s.x < 720.0
	_title.add_theme_font_size_override("font_size", 30 if short else (38 if narrow else 56))
	_sub.add_theme_font_size_override("font_size", 10 if short else 14)
	_tagline.visible = not short
	_crystal.custom_minimum_size = Vector2(30 if short else 44, 30 if short else 44)
	_play.custom_minimum_size = Vector2(220 if narrow else 320, 40 if short else 48)
	_continue.custom_minimum_size = _play.custom_minimum_size
	_viewport.text = "%dx%d · Godot %s" % [int(s.x), int(s.y), str(Engine.get_version_info().get("string", "?"))]


func _on_play() -> void:
	AudioService.click()
	App.go_field(false)


func _on_continue() -> void:
	AudioService.click()
	App.go_field(true)


func _qa_setup() -> void:
	if not (OS.has_feature("web") and OS.has_feature("qa_bridge")):
		return
	_qa_callback = JavaScriptBridge.create_callback(_qa_command)
	var window := JavaScriptBridge.get_interface("window")
	window.__vvQa = _qa_callback
	var state := {
		"has_save": SaveService.has_save(),
		"persistent": SaveService.is_persistent(),
		"audio_unlocked": AudioService.unlocked,
	}
	JavaScriptBridge.eval("window.__vvTitle = %s;" % JSON.stringify(state))


func _qa_command(args: Array) -> void:
	var command := str(args[0]) if not args.is_empty() else ""
	match command:
		"play":
			_on_play()
		"continue":
			if SaveService.has_save():
				_on_continue()

class_name VfTitle
extends Control
## Vector Flow title screen: crystal lockup, primary entry actions and the
## same footer language as the menu. The first button owns focus so Enter
## works without a pointer.
## Layout lives in res://scenes/ui/TitleScreen.tscn; this script binds the
## parts and keeps the responsive/data-driven updates.

const TAGLINE := "Ekspedisi kristal di Lembah Sinar"

@onready var _title: Label = $Margin/Row/Deck/Title
@onready var _sub: Label = $Margin/Row/Deck/Sub
@onready var _tagline: Label = $Margin/Row/Deck/Tagline
@onready var _play: Button = $Margin/Row/Deck/ButtonBox/PlayButton
@onready var _continue: Button = $Margin/Row/Deck/ButtonBox/ContinueButton
@onready var _guide: Button = $Margin/Row/Deck/ButtonBox/GuideButton
@onready var _crystal: VfCrystalIdle = $Margin/Row/Deck/Lockup/Crystal
@onready var _margin: MarginContainer = $Margin
@onready var _deck: VBoxContainer = $Margin/Row/Deck
@onready var _lockup: HBoxContainer = $Margin/Row/Deck/Lockup
@onready var _art_space: Control = $Margin/Row/ArtSpace
@onready var _shade: TextureRect = $Shade
@onready var _hint: Label = $Margin/Row/Deck/Hint

var _qa_callback: Variant
var _motion: VfMotion
var _dialog: Control


func _ready() -> void:
	theme = VfTheme.build_theme()
	_motion = VfMotion.new()
	AudioService.play_title()
	_continue.disabled = not _has_any_save()
	if _continue.disabled:
		_continue.tooltip_text = "Belum ada simpanan lokal."
	_play.pressed.connect(_on_play)
	_continue.pressed.connect(_on_continue)
	_guide.pressed.connect(_open_guide)
	get_viewport().size_changed.connect(_apply_layout)
	_apply_layout()
	_play.grab_focus()
	_play_enter()
	_qa_setup()
	App.mark("title_ready")
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__vvReady = true;")


func _has_any_save() -> bool:
	if SaveService.has_save():
		return true
	for row in RpgSession.shared().slot_summaries():
		if bool(row.get("ok", false)):
			return true
	return false


func _make_shade(narrow: bool) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.50, 1.0])
	gradient.colors = PackedColorArray([Color("#061521b3"), Color("#0717258c"), Color("#07172516")]) if not narrow else PackedColorArray([Color("#07172542"), Color("#0717259c"), Color("#071725ed")])
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.width = 256
	tex.height = 256
	tex.fill_from = Vector2.ZERO
	tex.fill_to = Vector2(0, 1) if narrow else Vector2(1, 0)
	return tex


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
	var view_size := get_viewport().get_visible_rect().size
	var short := view_size.y < 540.0
	var narrow := view_size.x < 720.0
	for side in ["left", "right"]:
		_margin.add_theme_constant_override("margin_" + side, 22 if narrow else 64)
	for side in ["top", "bottom"]:
		_margin.add_theme_constant_override("margin_" + side, 12 if short else 30)
	_art_space.visible = not narrow
	_deck.size_flags_stretch_ratio = 0.9
	_deck.add_theme_constant_override("separation", 5 if short else 10)
	_title.text = "VECTOR VALLEY" if short else "VECTOR\nVALLEY"
	_title.add_theme_font_size_override("font_size", 38 if short else (52 if narrow else 76))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if narrow else HORIZONTAL_ALIGNMENT_LEFT
	_sub.horizontal_alignment = _title.horizontal_alignment
	_sub.add_theme_font_size_override("font_size", 11 if short else 14)
	_tagline.visible = not short
	_tagline.horizontal_alignment = _title.horizontal_alignment
	_lockup.alignment = BoxContainer.ALIGNMENT_CENTER if narrow else BoxContainer.ALIGNMENT_BEGIN
	_crystal.custom_minimum_size = Vector2(28 if short else 36, 28 if short else 36)
	for button in [_play, _continue, _guide]:
		button.custom_minimum_size = Vector2(230 if narrow else 310, 39 if short else 48)
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if narrow else Control.SIZE_SHRINK_BEGIN
	_hint.visible = not short
	_shade.texture = _make_shade(narrow)


func _on_play() -> void:
	AudioService.click()
	App.go_field(false)


func _on_continue() -> void:
	AudioService.click()
	var deck := _open_dialog("Pilih perjalanan")
	if SaveService.has_save():
		var quick := VfWidgets.button("Simpanan cepat", true, 47)
		quick.pressed.connect(func() -> void: App.go_field(true))
		deck.add_child(quick)
	for row in RpgSession.shared().slot_summaries():
		var slot := int(row.get("slot", 0))
		var valid := bool(row.get("ok", false))
		var label := "Slot %d  ·  %s" % [slot, str(row.get("map_name", "Kosong")) if valid else "Tidak tersedia"]
		var button := VfWidgets.button(label, valid, 46)
		button.disabled = not valid
		button.pressed.connect(func() -> void: App.go_field(true, slot))
		deck.add_child(button)
	_add_back(deck)


func _open_guide() -> void:
	var deck := _open_dialog("Panduan perjalanan")
	for text in ["Jelajahi delapan wilayah dan ikuti petunjuk kristal.", "WASD / panah: bergerak · Shift: lari · E: bicara atau interaksi.", "M: menu · F: tantangan matematika · Sentuh tombol di layar mobile.", "Saat bertarung, pilih aksi, gunakan Boost dan perhatikan timing tangkis.", "Simpan lewat menu. Tantangan vektor membantu membuka jalur baru."]:
		deck.add_child(VfWidgets.wrapped(text, 15, VfTheme.IVORY))
	_add_back(deck)


func _open_dialog(title: String) -> VBoxContainer:
	if _dialog != null:
		_dialog.queue_free()
	_dialog = Control.new()
	_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_dialog)
	var dim := ColorRect.new()
	dim.color = Color("#071725dc")
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialog.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialog.add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(minf(490, get_viewport().get_visible_rect().size.x - 24), 0)
	card.add_theme_stylebox_override("panel", VfTheme.panel_box(Color("#0b2435")))
	center.add_child(card)
	var deck := VBoxContainer.new()
	deck.add_theme_constant_override("separation", 9)
	card.add_child(deck)
	deck.add_child(VfWidgets.heading(title, 24))
	return deck


func _add_back(deck: VBoxContainer) -> void:
	var back := VfWidgets.button("Kembali (Esc)", false, 42)
	back.pressed.connect(_close_dialog)
	deck.add_child(back)
	for child in deck.get_children():
		if child is Button and not child.disabled:
			child.grab_focus.call_deferred()
			break


func _close_dialog() -> void:
	if _dialog == null:
		return
	_dialog.queue_free()
	_dialog = null
	_play.grab_focus()


func _input(event: InputEvent) -> void:
	if _dialog != null and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_dialog()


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
			if _has_any_save():
				_on_continue()

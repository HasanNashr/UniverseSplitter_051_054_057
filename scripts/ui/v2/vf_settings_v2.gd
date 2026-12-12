class_name VfSettingsV2
extends VBoxContainer
## Vector Flow V2 settings page.
##
## Same behaviour as the legacy settings page, same services: the menu owns
## reduced motion and cue audio, the window owns the text scale, and
## AudioService.director owns music/SFX volume. Nothing is reimplemented here.

## Assigned by VfMenuV2 before the page enters the tree.
var menu: VfMenuV2
var _reduced: CheckButton
var _audio: CheckButton
var _scale_row: HBoxContainer
var _sound: VBoxContainer
var _info: Label
var _scale_chips: Array[Button] = []


func _ready() -> void:
	_reduced = get_node_or_null("A11y/ReducedMotion") as CheckButton
	_audio = get_node_or_null("A11y/CueAudio") as CheckButton
	_scale_row = get_node_or_null("A11y/TextScaleRow") as HBoxContainer
	_sound = get_node_or_null("SoundRows") as VBoxContainer
	_info = get_node_or_null("Info") as Label
	if _reduced != null:
		_reduced.button_pressed = menu != null and menu.reduced_motion
		_reduced.toggled.connect(func(value: bool) -> void:
			if menu != null:
				menu.apply_reduced_motion(value)
				menu.cue("select")
		)
	if _audio != null:
		_audio.button_pressed = true
		_audio.toggled.connect(func(value: bool) -> void:
			if menu != null:
				menu.set_audio_enabled(value)
				if value:
					menu.cue("confirm")
		)
	_build_scale_chips()
	_build_sound()
	if _info != null:
		_info.text = "Perubahan langsung berlaku. Ukuran teks memakai skala jendela; pengaturan audio mengikuti AudioService."


func _build_scale_chips() -> void:
	if _scale_row == null:
		return
	var caption := Label.new()
	caption.text = "Ukuran teks"
	caption.add_theme_font_size_override("font_size", 14)
	caption.add_theme_color_override("font_color", Color("94a8ab"))
	_scale_row.add_child(caption)
	for option in [100, 125, 150]:
		var chip := Button.new()
		chip.text = "%d%%" % option
		chip.toggle_mode = true
		chip.button_pressed = option == 100
		chip.add_theme_font_size_override("font_size", 14)
		var value: int = option
		chip.pressed.connect(func() -> void:
			if menu != null:
				menu.apply_text_scale(float(value) / 100.0)
				menu.cue("select")
			for other in _scale_chips:
				other.set_pressed_no_signal(other == chip)
		)
		_scale_chips.append(chip)
		_scale_row.add_child(chip)


## Volume rows exist only when the audio director is available, exactly like
## the legacy page (same service, same labels).
func _build_sound() -> void:
	if _sound == null or AudioService.director == null:
		return
	var audio := AudioService.director
	_add_volume("Musik", audio.music_db, func(value: float) -> void: audio.set_music_volume(value))
	_add_volume("Efek suara", audio.sfx_db, func(value: float) -> void: audio.set_sfx_volume(value))
	var mute := CheckButton.new()
	mute.text = "Bisukan semua suara"
	mute.button_pressed = audio.muted
	mute.add_theme_font_size_override("font_size", 15)
	mute.toggled.connect(audio.set_muted)
	_sound.add_child(mute)


func _add_volume(title: String, value: float, callback: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var label := Label.new()
	label.text = title
	label.custom_minimum_size.x = 110
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color("f1e9d8"))
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = -40
	slider.max_value = 6
	slider.step = 1
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(callback)
	row.add_child(slider)
	_sound.add_child(row)

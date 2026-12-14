class_name VfSettingsV2
extends VBoxContainer
## Vector Flow V2 settings page.
##
## Same behaviour as the legacy settings page, same services: the menu owns
## reduced motion and cue audio, the window owns the text scale, and
## AudioService.director owns music/SFX volume. Nothing is reimplemented here.
##
## Port ke Rust (gdext): VvVfSettingsV2 memegang keputusan murni (breakpoint
## section, nilai chip skala teks, label volume); chip, slider, dan sinyal tetap
## di sini. Bila ekstensi tidak dimuat, metode jatuh ke implementasi GDScript
## asli (_gd).

@export_range(480, 1000) var column_breakpoint := 660

## Assigned by the menu when it binds the page.
var menu: VfMenuV2

var _sections: BoxContainer
var _reduced: CheckButton


func _ready() -> void:
	_sections = get_node_or_null("Sections") as BoxContainer
	if _sections != null:
		resized.connect(_resize_sections)
		_resize_sections()
	_reduced = get_node_or_null("Sections/Accessibility/A11yCard/A11y/ReducedMotion") as CheckButton
	var audio_toggle := get_node_or_null("Sections/Accessibility/A11yCard/A11y/CueAudio") as CheckButton
	if _reduced != null:
		_reduced.button_pressed = menu != null and menu.reduced_motion
		_reduced.toggled.connect(func(value: bool) -> void:
			if menu != null:
				menu.apply_reduced_motion(value)
				menu.cue("select")
		)
	if audio_toggle != null:
		audio_toggle.set_pressed_no_signal(menu == null or menu.audio_enabled)
		audio_toggle.toggled.connect(func(value: bool) -> void:
			if menu != null:
				menu.set_audio_enabled(value)
				if value:
					menu.cue("confirm")
		)
	_bind_scale_chips()
	_bind_sound()


func _resize_sections() -> void:
	if _sections == null:
		return
	if ClassDB.class_exists("VvVfSettingsV2"):
		_sections.vertical = bool(ClassDB.class_call_static("VvVfSettingsV2", "sections_vertical", size.x, column_breakpoint))
		return
	_gd_resize_sections()


func sync_reduced_motion() -> void:
	if _reduced != null and menu != null:
		_reduced.set_pressed_no_signal(menu.reduced_motion)


func _bind_scale_chips() -> void:
	var scale_row := get_node_or_null("Sections/Accessibility/A11yCard/A11y/TextScaleRow") as HFlowContainer
	if scale_row == null:
		return
	for option in [100, 125, 150]:
		var chip := scale_row.get_node_or_null("TextScale%d" % option) as Button
		if chip != null:
			var scale := _scale_value(option)
			chip.set_pressed_no_signal(_scale_selected(option))
			chip.pressed.connect(func() -> void:
				if menu != null:
					menu.apply_text_scale(scale)
					menu.cue("select")
			)


func _bind_sound() -> void:
	var sound := get_node_or_null("Sections/Sound/SoundCard/SoundRows") as VBoxContainer
	if sound == null:
		return
	var audio := AudioService.director
	if audio == null:
		$Sections/Sound.hide()
		return
	_bind_volume(sound.get_node("Music/MusicVolume"), sound.get_node("Music/Heading/Level"),
		audio.music_db, audio.set_music_volume)
	_bind_volume(sound.get_node("Sfx/SfxVolume"), sound.get_node("Sfx/Heading/Level"),
		audio.sfx_db, audio.set_sfx_volume)
	var mute := sound.get_node("MasterMute") as CheckButton
	mute.set_pressed_no_signal(audio.muted)
	mute.toggled.connect(audio.set_muted)


func _bind_volume(slider: HSlider, label: Label, initial: float, change_volume: Callable) -> void:
	slider.set_value_no_signal(initial)
	label.text = _volume_label(slider.value)
	slider.value_changed.connect(func(value: float) -> void:
		change_volume.call(value)
		label.text = _volume_label(value)
	)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_resize_sections() -> void:
	_sections.vertical = size.x < column_breakpoint


func _scale_value(option: int) -> float:
	if ClassDB.class_exists("VvVfSettingsV2"):
		return float(ClassDB.class_call_static("VvVfSettingsV2", "scale_value", option))
	return float(option) / 100.0


func _scale_selected(option: int) -> bool:
	if ClassDB.class_exists("VvVfSettingsV2"):
		return bool(ClassDB.class_call_static("VvVfSettingsV2", "scale_selected", option, VfTheme.session_text_scale))
	return is_equal_approx(float(option) / 100.0, VfTheme.session_text_scale)


func _volume_label(value: float) -> String:
	if ClassDB.class_exists("VvVfSettingsV2"):
		return str(ClassDB.class_call_static("VvVfSettingsV2", "volume_label", value))
	return "%d dB" % roundi(value)

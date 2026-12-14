extends Control
## Host harness for the Phase 10 cinematic and audio systems.
##
## Demonstrates the documented integration surface a world scene would use:
## - instantiate KristalTimur.tscn and call play(script, ledger)
## - react to finished(skipped, first_time) to open the Kakek dialogue
## - restore field BGM/ambience afterwards
## - persisted music/SFX volume and mute
## - Web autoplay gate status
##
## It is also the QA scene for the Web export: every control has a stable
## unique label so the browser driver can click it.
##
## Port ke Rust (gdext): VvCinematicDemo memegang aturan paging dialog dan teks
## hint; Control ini tetap memegang UI, field dan alur. Bila ekstensi tidak
## dimuat, metode jatuh ke implementasi GDScript asli (_gd).

const CINEMATIC_SCENE := preload("res://scenes/cinematics/KristalTimur.tscn")
const RustBridge = preload("res://core/rust_bridge.gd")

var ledger := CinematicLedger.new()
var script_data: CinematicScript
var cinematic: CinematicPlayer
var audio: AudioDirector

var status_label: Label
var marks_label: Label
var movement_label: Label
var audio_status_label: Label
var speaker_label: Label
var text_label: Label
var hint_label: Label
var dialogue_panel: PanelContainer
var audio_panel: PanelContainer
var talk_button: Button
var reset_button: Button
var skip_note_button: Button
var mute_check: CheckBox
var music_slider: HSlider
var sfx_slider: HSlider

var dialogue_active := false
var dialogue_pages: Array[String] = []
var dialogue_index := 0
var kakek_talked := false
var started_distance := 0.0
var moved_distance := 0.0

var _field_rect := Rect2(40, 170, 1200, 400)
var _ground: ColorRect
var _road: ColorRect
var _pond: ColorRect
var _name_label: Label
var _player: Node2D
var _kakek: Node2D

var _rust: Object = null


func _init() -> void:
	if ClassDB.class_exists("VvCinematicDemo"):
		_rust = ClassDB.class_call_static("VvCinematicDemo", "create")


func _ready() -> void:
	script_data = EastCrystalScript.build()
	ledger.load_from()
	_build_ui()
	_build_field()
	audio = AudioDirector.new()
	audio.name = "HostAudio"
	add_child(audio)
	audio.bgm_changed.connect(_on_audio_changed)
	audio.ambience_changed.connect(_on_audio_changed)
	audio.sfx_played.connect(_on_audio_changed)
	audio.audio_unlocked.connect(_refresh_audio)
	audio.settings_changed.connect(_on_settings_changed)
	audio.play_bgm("field_kampung")
	audio.play_ambience("village_dawn")
	if OS.has_feature("web"):
		audio.require_gesture = true
	_layout()
	resized.connect(_layout)
	_refresh_audio()
	_refresh_marks()
	_set_status("Dekati Kakek lalu tekan E / klik tombol. Adegan tidak diputar ulang bila FLAG_CUTSCENE_EAST sudah ada.")


func _on_audio_changed(_id: String = "") -> void:
	_refresh_audio()


func _on_settings_changed(_m: float, _s: float, _x: bool) -> void:
	_refresh_audio()


# --- UI -----------------------------------------------------------------

func _build_ui() -> void:
	var background := ColorRect.new()
	background.name = "Background"
	background.color = Color("#0b1018")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var glow := ColorRect.new()
	glow.name = "Glow"
	glow.color = Color("#12303a")
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)

	var title := Label.new()
	title.name = "Title"
	title.text = "Vector Valley - Phase 10: Sinematik Kristal di Timur & Audio"
	title.position = Vector2(28, 16)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("#f1e9d8"))
	add_child(title)

	status_label = Label.new()
	status_label.name = "Status"
	status_label.position = Vector2(28, 50)
	status_label.size = Vector2(1100, 48)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 16)
	status_label.add_theme_color_override("font_color", Color("#9cb6b8"))
	add_child(status_label)

	marks_label = Label.new()
	marks_label.name = "Marks"
	marks_label.position = Vector2(28, 100)
	marks_label.add_theme_font_size_override("font_size", 16)
	marks_label.add_theme_color_override("font_color", Color("#d8b478"))
	add_child(marks_label)

	movement_label = Label.new()
	movement_label.name = "Movement"
	movement_label.position = Vector2(28, 124)
	movement_label.add_theme_font_size_override("font_size", 16)
	movement_label.add_theme_color_override("font_color", Color("#37cdbc"))
	add_child(movement_label)

	talk_button = _make_button("Bicara dengan Kakek (E)")
	talk_button.name = "TalkButton"
	talk_button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	talk_button.offset_left = 24
	talk_button.offset_top = -118
	talk_button.offset_right = 324
	talk_button.offset_bottom = -66
	talk_button.pressed.connect(_on_talk_pressed)
	add_child(talk_button)

	var reset := _make_button("Reset tanda cerita")
	reset.name = "ResetButton"
	reset.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	reset.offset_left = 336
	reset.offset_top = -118
	reset.offset_right = 536
	reset.offset_bottom = -66
	reset.pressed.connect(_on_reset_pressed)
	add_child(reset)
	reset_button = reset

	var skip_note := _make_button("Lewati adegan: tombol di layar atau Esc")
	skip_note.name = "SkipNote"
	skip_note.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	skip_note.offset_left = 24
	skip_note.offset_top = -56
	skip_note.offset_right = 536
	skip_note.offset_bottom = -18
	skip_note.disabled = true
	add_child(skip_note)
	skip_note_button = skip_note

	_build_audio_panel()
	_build_dialogue_panel()


func _build_audio_panel() -> void:
	audio_panel = PanelContainer.new()
	audio_panel.name = "AudioPanel"
	audio_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	audio_panel.offset_left = -364
	audio_panel.offset_top = 150
	audio_panel.offset_right = -24
	audio_panel.offset_bottom = 600
	add_child(audio_panel)

	var box := VBoxContainer.new()
	box.name = "AudioBox"
	box.add_theme_constant_override("separation", 6)
	audio_panel.add_child(box)

	var heading := Label.new()
	heading.text = "Audio (bus Music / SFX)"
	heading.add_theme_font_size_override("font_size", 18)
	heading.add_theme_color_override("font_color", Color("#f1e9d8"))
	box.add_child(heading)

	box.add_child(_small_label("Volume musik"))
	music_slider = HSlider.new()
	music_slider.name = "MusicSlider"
	music_slider.min_value = -40
	music_slider.max_value = 0
	music_slider.step = 1
	music_slider.value = audio.music_db if audio != null else -4
	music_slider.custom_minimum_size = Vector2(300, 24)
	music_slider.value_changed.connect(_on_music_slider)
	box.add_child(music_slider)

	box.add_child(_small_label("Volume SFX"))
	sfx_slider = HSlider.new()
	sfx_slider.name = "SfxSlider"
	sfx_slider.min_value = -40
	sfx_slider.max_value = 0
	sfx_slider.step = 1
	sfx_slider.value = -2
	sfx_slider.custom_minimum_size = Vector2(300, 24)
	sfx_slider.value_changed.connect(_on_sfx_slider)
	box.add_child(sfx_slider)

	mute_check = CheckBox.new()
	mute_check.name = "MuteCheck"
	mute_check.text = "Mute semua audio"
	mute_check.toggled.connect(_on_mute_toggled)
	box.add_child(mute_check)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	row.add_child(_audio_button("BGM Field", "field_kampung"))
	row.add_child(_audio_button("BGM Battle", "battle_hutan"))

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 6)
	box.add_child(row2)
	row2.add_child(_audio_button("Ambience Hutan", "forest"))
	row2.add_child(_audio_button("SFX Kristal", "crystal_chime"))

	audio_status_label = _small_label("audio: ...")
	audio_status_label.name = "AudioStatus"
	audio_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	audio_status_label.custom_minimum_size = Vector2(300, 60)
	box.add_child(audio_status_label)


func _audio_button(label: String, id: String) -> Button:
	var button := Button.new()
	button.name = "Audio_" + id
	button.text = label
	button.custom_minimum_size = Vector2(145, 34)
	button.pressed.connect(func() -> void:
		if AudioDirector.BGM.has(id):
			audio.play_bgm(id)
		elif AudioDirector.AMBIENCE.has(id):
			audio.play_ambience(id)
		else:
			audio.play_sfx(id)
		_refresh_audio()
	)
	return button


func _build_dialogue_panel() -> void:
	dialogue_panel = PanelContainer.new()
	dialogue_panel.name = "DialoguePanel"
	dialogue_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dialogue_panel.offset_left = 40
	dialogue_panel.offset_top = -310
	dialogue_panel.offset_right = -40
	dialogue_panel.offset_bottom = -90
	dialogue_panel.visible = false
	dialogue_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dialogue_panel)

	var box := VBoxContainer.new()
	box.name = "DialogueBox"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 4)
	dialogue_panel.add_child(box)

	speaker_label = Label.new()
	speaker_label.name = "Speaker"
	speaker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speaker_label.add_theme_font_size_override("font_size", 18)
	speaker_label.add_theme_color_override("font_color", Color("#d8b478"))
	box.add_child(speaker_label)

	text_label = Label.new()
	text_label.name = "DialogueText"
	text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.custom_minimum_size = Vector2(0, 70)
	text_label.add_theme_font_size_override("font_size", 18)
	text_label.add_theme_color_override("font_color", Color("#f1e9d8"))
	box.add_child(text_label)

	hint_label = Label.new()
	hint_label.name = "DialogueHint"
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_label.text = "E / klik untuk lanjut"
	hint_label.add_theme_font_size_override("font_size", 13)
	hint_label.add_theme_color_override("font_color", Color("#9cb6b8"))
	box.add_child(hint_label)
	dialogue_panel.gui_input.connect(_on_dialogue_input)


func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", 16)
	return button


func _small_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color("#9cb6b8"))
	return label


# --- Field --------------------------------------------------------------

func _build_field() -> void:
	_ground = ColorRect.new()
	_ground.name = "Ground"
	_ground.color = Color("#16302a")
	_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ground)

	_road = ColorRect.new()
	_road.name = "Road"
	_road.color = Color("#3a4a3a")
	_road.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_road)

	_pond = ColorRect.new()
	_pond.name = "Pond"
	_pond.color = Color("#2a5a8a")
	_pond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pond)

	_kakek = Node2D.new()
	_kakek.name = "Kakek"
	add_child(_kakek)
	_kakek.draw.connect(_draw_kakek)

	_name_label = Label.new()
	_name_label.name = "KakekName"
	_name_label.text = "Kakek Vektor"
	_name_label.size = Vector2(120, 20)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.add_theme_font_size_override("font_size", 14)
	_name_label.add_theme_color_override("font_color", Color("#d8b478"))
	add_child(_name_label)

	_player = Node2D.new()
	_player.name = "PlayerMarker"
	add_child(_player)
	_player.draw.connect(_draw_player)


func _layout() -> void:
	var view := get_viewport_rect().size
	_field_rect = Rect2(40, 170, maxf(200, view.x - 80), maxf(160, view.y - 380))
	_ground.position = _field_rect.position
	_ground.size = _field_rect.size
	_road.position = _field_rect.position + Vector2(0, _field_rect.size.y * 0.62)
	_road.size = Vector2(_field_rect.size.x, 48)
	_pond.position = _field_rect.position + Vector2(_field_rect.size.x * 0.62, _field_rect.size.y * 0.16)
	_pond.size = Vector2(minf(220, _field_rect.size.x * 0.3), 80)
	_kakek.position = _field_rect.position + Vector2(_field_rect.size.x * 0.62, _field_rect.size.y * 0.55)
	_name_label.position = _kakek.position + Vector2(-60, -72)
	_player.position = _field_rect.position + Vector2(_field_rect.size.x * 0.36, _field_rect.size.y * 0.62)
	started_distance = _player.position.distance_to(_kakek.position)
	_kakek.queue_redraw()
	_player.queue_redraw()
	audio_panel.visible = view.x >= 720 and view.y >= 620
	status_label.size = Vector2(maxf(240, minf(760, view.x - 48)), 44)
	# Keep the bottom bar usable in portrait: shrink and reflow the buttons.
	var narrow := view.x < 560
	talk_button.offset_left = 24
	talk_button.offset_top = -118
	talk_button.offset_right = (view.x - 150) if narrow else 324
	talk_button.offset_bottom = -66
	reset_button.offset_left = (view.x - 126) if narrow else 336
	reset_button.offset_top = -118
	reset_button.offset_right = view.x - 24
	reset_button.offset_bottom = -66
	skip_note_button.offset_left = 24
	skip_note_button.offset_right = view.x - 24


func _draw_kakek() -> void:
	_kakek.draw_circle(Vector2(0, -18), 14, Color("#e8b98a"))
	_kakek.draw_rect(Rect2(-12, -6, 24, 30), Color("#4a3a5a"))
	_kakek.draw_rect(Rect2(-18, -30, 36, 12), Color("#d8d8e8"))
	_kakek.draw_circle(Vector2(-4, -20), 2, Color("#241f2b"))
	_kakek.draw_circle(Vector2(4, -20), 2, Color("#241f2b"))
	_kakek.draw_line(Vector2(14, 10), Vector2(30, 34), Color("#8a6a4a"), 3)


func _draw_player() -> void:
	_player.draw_rect(Rect2(-8, -20, 16, 20), Color("#37cdbc"))
	_player.draw_circle(Vector2(0, -24), 6, Color("#f1e9d8"))


func _process(delta: float) -> void:
	if dialogue_active or (cinematic != null and cinematic.is_playing()):
		return
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if direction == Vector2.ZERO:
		return
	var before := _player.position
	_player.position += direction * 180.0 * delta
	_player.position = _player.position.clamp(
		_field_rect.position + Vector2(20, 40),
		_field_rect.position + _field_rect.size - Vector2(20, 20)
	)
	moved_distance += before.distance_to(_player.position)
	movement_label.text = "Kontrol aktif - jarak gerak %.0f px (awal %.0f px dari Kakek)" % [
		moved_distance, started_distance]


# --- Flow ---------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		if dialogue_active:
			_advance_dialogue()
		elif cinematic == null or not cinematic.is_playing():
			_on_talk_pressed()
		get_viewport().set_input_as_handled()


func _on_talk_pressed() -> void:
	if dialogue_active or (cinematic != null and cinematic.is_playing()):
		return
	audio.play_sfx("ui_click")
	if ledger.has_flag(script_data.completion_flag):
		_set_status("FLAG_CUTSCENE_EAST sudah ada - adegan tidak diputar ulang.")
		kakek_talked = true
		_show_dialogue(script_data.repeat_pages)
		return
	_start_cinematic()


func _start_cinematic() -> void:
	if cinematic == null:
		cinematic = CINEMATIC_SCENE.instantiate() as CinematicPlayer
		add_child(cinematic)
		cinematic.finished.connect(_on_cinematic_finished)
		cinematic.story_flag_set.connect(_on_story_flag_set)
		cinematic.reduced_motion = cinematic.detect_reduced_motion()
	audio.stop_ambience()
	audio.stop_bgm()
	_set_status("Adegan berjalan. Klik 'Lewati' atau tekan Esc kapan saja.")
	talk_button.disabled = true
	cinematic.play(script_data, ledger)


func _on_story_flag_set(flag: String, first: bool) -> void:
	_set_status("Cerita: %s ditandai %s." % [flag, "pertama kali" if first else "sudah pernah"])
	_refresh_marks()


func _on_cinematic_finished(did_skip: bool, first_time: bool) -> void:
	talk_button.disabled = false
	kakek_talked = true
	ledger.save_to()
	_refresh_marks()
	audio.play_bgm("field_kampung")
	audio.play_ambience("village_dawn")
	_set_status("Adegan %s (tanda %s). Dialog Kakek terbuka; kontrol pulih setelah dialog." % [
		"dilewati" if did_skip else "selesai",
		"pertama kali" if first_time else "sudah ada",
	])
	_show_dialogue(script_data.dialogue_pages)


func _show_dialogue(pages: Array[String]) -> void:
	if _rust != null:
		var out: Dictionary = _rust.call("start_dialogue", RustBridge.plain(pages))
		if not bool(out["active"]):
			_after_dialogue()
			return
		dialogue_pages = pages.duplicate()
		dialogue_index = 0
		dialogue_active = true
		dialogue_panel.visible = true
		speaker_label.text = script_data.dialogue_speaker
		text_label.text = str(out["text"])
		hint_label.text = str(out["hint"])
		return
	_gd_show_dialogue(pages)


func _gd_show_dialogue(pages: Array[String]) -> void:
	if pages.is_empty():
		_after_dialogue()
		return
	dialogue_pages = pages.duplicate()
	dialogue_index = 0
	dialogue_active = true
	dialogue_panel.visible = true
	speaker_label.text = script_data.dialogue_speaker
	text_label.text = dialogue_pages[0]
	hint_label.text = "E / klik untuk lanjut (%d/%d)" % [1, dialogue_pages.size()]


func _advance_dialogue() -> void:
	audio.play_sfx("ui_click")
	if _rust != null:
		var out: Dictionary = _rust.call("advance_dialogue", dialogue_index, dialogue_pages.size())
		dialogue_index = int(out["index"])
		if bool(out["done"]):
			dialogue_active = false
			dialogue_panel.visible = false
			_after_dialogue()
			return
		text_label.text = dialogue_pages[dialogue_index]
		hint_label.text = str(out["hint"])
		return
	_gd_advance_dialogue()


func _gd_advance_dialogue() -> void:
	audio.play_sfx("ui_click")
	dialogue_index += 1
	if dialogue_index >= dialogue_pages.size():
		dialogue_active = false
		dialogue_panel.visible = false
		_after_dialogue()
		return
	text_label.text = dialogue_pages[dialogue_index]
	hint_label.text = "E / klik untuk lanjut (%d/%d)" % [dialogue_index + 1, dialogue_pages.size()]


func _after_dialogue() -> void:
	_set_status("Kontrol pulih: WASD/panah untuk gerak, E untuk bicara lagi (baris ulang).")
	movement_label.text = "Kontrol pulih - gerak dengan WASD/panah"


func _on_dialogue_input(event: InputEvent) -> void:
	if dialogue_active and event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_advance_dialogue()


func _on_reset_pressed() -> void:
	ledger.reset()
	ledger.save_to()
	kakek_talked = false
	movement_label.text = ""
	_refresh_marks()
	_set_status("Tanda direset. Adegan bisa diputar lagi untuk uji skip/finish.")


func _on_music_slider(value: float) -> void:
	audio.set_music_volume(value)
	_refresh_audio()


func _on_sfx_slider(value: float) -> void:
	audio.set_sfx_volume(value)
	audio.play_sfx("ui_click")
	_refresh_audio()


func _on_mute_toggled(pressed: bool) -> void:
	audio.set_muted(pressed)
	_refresh_audio()


func _refresh_marks() -> void:
	marks_label.text = "Tanda cerita: FLAG_CUTSCENE_EAST=%s - quest '%s' ditandai %d kali" % [
		"ya" if ledger.has_flag(script_data.completion_flag) else "belum",
		script_data.quest_id,
		ledger.quest_mark_count(script_data.quest_id),
	]


func _refresh_audio() -> void:
	if audio == null or audio_status_label == null:
		return
	if music_slider != null and not music_slider.has_focus():
		music_slider.set_value_no_signal(audio.music_db)
	if sfx_slider != null and not sfx_slider.has_focus():
		sfx_slider.set_value_no_signal(audio.sfx_db)
	if mute_check != null and mute_check.button_pressed != audio.muted:
		mute_check.set_pressed_no_signal(audio.muted)
	audio_status_label.text = "audio: %s - BGM %s, ambience %s - musik %.0f dB, sfx %.0f dB, mute %s" % [
		"terbuka" if audio.is_unlocked() else "terkunci (butuh gesture)",
		audio.current_bgm if audio.current_bgm != "" else "-",
		audio.current_ambience if audio.current_ambience != "" else "-",
		audio.music_db,
		audio.sfx_db,
		"ya" if audio.muted else "tidak",
	]


func _set_status(text: String) -> void:
	status_label.text = text

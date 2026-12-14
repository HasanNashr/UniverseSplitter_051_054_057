extends Node
## Phase 10 scene tests: real CinematicPlayer playback, skip by button click
## and by Esc through the viewport input pipeline, natural finish, ledger
## once-only marking, audio director and the demo host flow.
##
## Run:
##   godot --headless --path . res://tests/cinematics/CinematicRunner.tscn

const CINEMATIC_SCENE := preload("res://scenes/cinematics/KristalTimur.tscn")
const DEMO_SCENE := preload("res://scenes/cinematics/CinematicDemo.tscn")

var checks := 0
var failures := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	print("== Phase 10 cinematic/audio scene tests ==")
	await _test_play_pause_button_skip()
	await _test_escape_skip()
	await _test_natural_finish_and_replay()
	await _test_audio_director()
	await _test_demo_flow()
	print("== SCENE TESTS: %d checks, %d failures ==" % [checks, failures])
	get_tree().quit(1 if failures > 0 else 0)


func check(condition: bool, name: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		print("FAIL: ", name)


func eq(actual: Variant, expected: Variant, name: String) -> void:
	checks += 1
	if actual != expected:
		failures += 1
		print("FAIL: %s (expected %s, got %s)" % [name, str(expected), str(actual)])


func _spawn() -> CinematicPlayer:
	var player := CINEMATIC_SCENE.instantiate() as CinematicPlayer
	add_child(player)
	await get_tree().process_frame
	return player


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _click(control: Control) -> void:
	var at := _rect_center(control.get_global_rect())
	var motion := InputEventMouseMotion.new()
	motion.position = at
	get_viewport().push_input(motion)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		get_viewport().push_input(event)


func _press_escape() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.physical_keycode = KEY_ESCAPE
	event.pressed = true
	get_viewport().push_input(event)


# --- Tests --------------------------------------------------------------

func _test_play_pause_button_skip() -> void:
	var player := await _spawn()
	var ledger := CinematicLedger.new()
	var finished_calls: Array = []
	player.finished.connect(func(did_skip: bool, first: bool) -> void:
		finished_calls.append([did_skip, first])
	)
	player.play(EastCrystalScript.build(), ledger)
	check(player.is_playing(), "player: berjalan setelah play")
	eq(player.phase, CinematicPlayer.Phase.PAN, "player: mulai fase PAN")
	check(get_tree().paused, "player: tree dipause selama adegan")
	check(player.animation_player.get_animation_library("").has_animation(CinematicPlayer.ANIMATION_NAME), "player: animasi dibuat")
	var anim := player.animation_player.get_animation_library("").get_animation(CinematicPlayer.ANIMATION_NAME)
	check(anim.length > 16.0, "player: durasi animasi > 16 s")
	check(anim.get_track_count() >= 6, "player: trek kamera/shot/cue ada")

	check(player.skip_button.visible and not player.skip_button.disabled, "player: tombol lewati aktif")
	var skip_rect := player.skip_button.get_global_rect()
	check(_rect_encloses(get_viewport().get_visible_rect(), skip_rect), "player: tombol lewati di layar")
	# Headless has no real mouse, so the pressed signal is emitted directly;
	# the real click is covered by the browser QA run (see docs).
	player.skip_button.pressed.emit()
	check(not player.is_playing(), "player: klik tombol menghentikan adegan")
	check(not get_tree().paused, "player: pause dipulihkan setelah skip")
	check(ledger.has_flag("FLAG_CUTSCENE_EAST"), "player: flag ditandai saat skip")
	eq(ledger.quest_mark_count("cutscene:kristal-di-timur"), 1, "player: quest ditandai sekali")
	eq(player.last_skip_reason, "button", "player: alasan skip = button")
	eq(finished_calls.size(), 1, "player: finished sekali")
	if finished_calls.size() == 1:
		eq(finished_calls[0][0], true, "player: finished(skipped=true)")
		eq(finished_calls[0][1], true, "player: first_time=true")
	player.queue_free()
	await get_tree().process_frame


func _test_escape_skip() -> void:
	var player := await _spawn()
	player.pause_tree = false
	var ledger := CinematicLedger.new()
	player.play(EastCrystalScript.build(), ledger)
	_press_escape()
	check(not player.is_playing(), "escape: adegan berhenti")
	eq(player.last_skip_reason, "escape", "escape: alasan skip = escape")
	check(ledger.has_flag("FLAG_CUTSCENE_EAST"), "escape: flag ditandai")
	eq(ledger.quest_mark_count("cutscene:kristal-di-timur"), 1, "escape: quest sekali")
	player.queue_free()
	await get_tree().process_frame


func _test_natural_finish_and_replay() -> void:
	var player := await _spawn()
	player.pause_tree = false
	var ledger := CinematicLedger.new()
	var script := EastCrystalScript.build()
	var finished_calls: Array = []
	player.finished.connect(func(did_skip: bool, first: bool) -> void:
		finished_calls.append([did_skip, first])
	)
	player.play(script, ledger)
	# Walk the timeline with real AnimationPlayer advancement and check that
	# method cues (subtitle, phase, flag) actually fire.
	player.animation_player.advance(1.0)
	await _frames(2)
	check(player.subtitle.text != "", "timeline: subtitle pan tampil")
	check(player.fade.modulate.a < 1.0, "timeline: fade berjalan")
	eq(player.phase, CinematicPlayer.Phase.PAN, "timeline: masih fase PAN di 1 s")
	player.animation_player.advance(2.0)
	await _frames(2)
	eq(player.phase, CinematicPlayer.Phase.INSERT, "timeline: fase INSERT")
	eq(player.shot_index, 0, "timeline: shot kampung aktif di awal insert")
	player.animation_player.advance(3.5)
	await _frames(2)
	eq(player.shot_index, 1, "timeline: shot Vektor aktif")
	check(absf(player.camera.position.x - 1920.0) < 120.0, "timeline: kamera di panel Vektor")
	player.animation_player.advance(5.0)
	await _frames(2)
	eq(player.shot_index, 2, "timeline: shot Kristal aktif")
	check(absf(player.camera.position.x - 3200.0) < 120.0, "timeline: kamera di panel Kristal")
	player.animation_player.advance(4.0)
	await _frames(2)
	eq(player.phase, CinematicPlayer.Phase.RETURN, "timeline: fase RETURN")
	check(ledger.has_flag("FLAG_CUTSCENE_EAST"), "timeline: flag ditandai saat insert selesai")
	player.animation_player.advance(2.0)
	await _frames(2)
	check(not player.is_playing(), "finish: animasi selesai")
	eq(finished_calls.size(), 1, "finish: finished sekali")
	if finished_calls.size() == 1:
		eq(finished_calls[0][0], false, "finish: bukan skip")
		eq(finished_calls[0][1], true, "finish: pertama kali")
	eq(ledger.quest_mark_count("cutscene:kristal-di-timur"), 1, "finish: quest sekali")

	# Replay on the same ledger: the quest must not advance twice.
	player.play(script, ledger)
	check(player.is_playing(), "replay: adegan kedua berjalan")
	player.request_skip("replay")
	check(not player.is_playing(), "replay: selesai")
	eq(ledger.quest_mark_count("cutscene:kristal-di-timur"), 1, "replay: quest tetap sekali")
	eq(finished_calls.size(), 2, "replay: finished kedua")
	if finished_calls.size() == 2:
		eq(finished_calls[1][1], false, "replay: first_time=false")
	player.queue_free()
	await get_tree().process_frame


func _test_audio_director() -> void:
	var test_root := OS.get_environment("VV_QA_SAVE_ROOT")
	var director := AudioDirector.new()
	if test_root != "": director.settings_path = test_root.path_join("audio_scene_test.cfg")
	add_child(director)
	await get_tree().process_frame
	for bus_name in [AudioDirector.MUSIC_BUS, AudioDirector.SFX_BUS, AudioDirector.AMBIENCE_BUS]:
		check(AudioServer.get_bus_index(bus_name) >= 0, "audio: bus %s ada" % bus_name)

	check(director.play_bgm("field_kampung"), "audio: BGM field diputar")
	eq(director.current_bgm, "field_kampung", "audio: track field aktif")
	check(director.stream_length("field_kampung") > 10.0, "audio: field > 10 s")
	check(director.play_bgm("battle_hutan"), "audio: BGM battle diputar")
	eq(director.current_bgm, "battle_hutan", "audio: track battle aktif")
	check(director.restore_previous_bgm(), "audio: BGM sebelumnya dipulihkan")
	eq(director.current_bgm, "field_kampung", "audio: kembali ke field")
	check(director.play_ambience("village_dawn"), "audio: ambience diputar")
	eq(director.current_ambience, "village_dawn", "audio: ambience aktif")

	var voice := director.play_sfx("crystal_chime")
	check(voice != null, "audio: SFX mengembalikan voice")
	if voice != null:
		check(voice.stream != null, "audio: voice punya stream")
		eq(voice.bus, AudioDirector.SFX_BUS, "audio: voice di bus SFX")

	director.set_music_volume(-10.0)
	director.set_sfx_volume(-6.0)
	var music_index := AudioServer.get_bus_index(AudioDirector.MUSIC_BUS)
	var sfx_index := AudioServer.get_bus_index(AudioDirector.SFX_BUS)
	eq(AudioServer.get_bus_volume_db(music_index), -10.0, "audio: volume musik diterapkan")
	eq(AudioServer.get_bus_volume_db(sfx_index), -6.0, "audio: volume SFX diterapkan")
	director.set_muted(true)
	check(AudioServer.is_bus_mute(0), "audio: mute Master")
	director.set_muted(false)
	check(not AudioServer.is_bus_mute(0), "audio: unmute Master")

	# Web autoplay gate: playback waits for the first gesture.
	var gated := AudioDirector.new()
	gated.settings_path = director.settings_path
	gated.require_gesture = true
	gated.unlocked = false
	add_child(gated)
	await get_tree().process_frame
	check(not gated.play_bgm("field_kampung"), "autoplay: ditahan sebelum gesture")
	eq(gated.current_bgm, "", "autoplay: belum berbunyi")
	eq(gated.pending_bgm, "field_kampung", "autoplay: track menunggu")
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	get_viewport().push_input(key)
	check(gated.is_unlocked(), "autoplay: gesture membuka audio")
	eq(gated.current_bgm, "field_kampung", "autoplay: track tertunda berbunyi")

	# Settings persistence.
	director.set_music_volume(-12.0)
	director.set_sfx_volume(-7.0)
	director.set_muted(true)
	var reloaded := AudioDirector.new()
	reloaded.settings_path = director.settings_path
	add_child(reloaded)
	await get_tree().process_frame
	check(reloaded.load_settings(), "audio: setelan dimuat")
	eq(reloaded.music_db, -12.0, "audio: musik bertahan")
	eq(reloaded.sfx_db, -7.0, "audio: SFX bertahan")
	eq(reloaded.muted, true, "audio: mute bertahan")
	reloaded.set_muted(false)
	reloaded.set_music_volume(-4.0)
	reloaded.set_sfx_volume(-2.0)
	director.queue_free()
	gated.queue_free()
	reloaded.queue_free()
	await get_tree().process_frame


func _test_demo_flow() -> void:
	var demo := DEMO_SCENE.instantiate()
	add_child(demo)
	await get_tree().process_frame
	demo.ledger.reset()
	demo._on_talk_pressed()
	check(demo.cinematic != null, "demo: cinematic dibuat")
	if demo.cinematic == null:
		demo.queue_free()
		return
	check(demo.cinematic.is_playing(), "demo: adegan berjalan")
	demo.cinematic.request_skip("test")
	check(not demo.cinematic.is_playing(), "demo: adegan selesai")
	check(demo.dialogue_panel.visible, "demo: dialog Kakek terbuka")
	check(demo.dialogue_active, "demo: dialog aktif")
	for i in demo.dialogue_pages.size():
		demo._advance_dialogue()
	check(not demo.dialogue_active, "demo: dialog selesai")
	check(not demo.dialogue_panel.visible, "demo: panel dialog tertutup")
	eq(demo.ledger.quest_mark_count("cutscene:kristal-di-timur"), 1, "demo: quest sekali")
	demo.ledger.reset()
	demo.ledger.save_to()
	demo.queue_free()
	await get_tree().process_frame


## --- Shim Rust (VvRunSceneTests) + fallback GDScript asli ---
##
## Semua check/eq dan nilai golden tetap di file ini. Helper di bawah hanya
## meneruskan geometri murni ke Rust bila ekstensi dimuat.


func _rect_center(rect: Rect2) -> Vector2:
	if ClassDB.class_exists("VvRunSceneTests"):
		return ClassDB.class_call_static("VvRunSceneTests", "rect_center", rect)
	return _gd_rect_center(rect)


func _gd_rect_center(rect: Rect2) -> Vector2:
	return rect.get_center()


func _rect_encloses(outer: Rect2, inner: Rect2) -> bool:
	if ClassDB.class_exists("VvRunSceneTests"):
		return ClassDB.class_call_static("VvRunSceneTests", "rect_encloses", outer, inner)
	return _gd_rect_encloses(outer, inner)


func _gd_rect_encloses(outer: Rect2, inner: Rect2) -> bool:
	return outer.encloses(inner)

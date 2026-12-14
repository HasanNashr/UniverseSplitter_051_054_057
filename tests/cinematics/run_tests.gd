extends SceneTree
## Phase 10 data tests: cinematic script from the legacy contract, ledger
## idempotence/persistence, and the audio manifest.
##
## Run:
##   godot --headless --path . -s tests/cinematics/run_tests.gd

const EastCrystal = preload("res://scripts/cinematics/east_crystal_script.gd")
const Ledger = preload("res://scripts/cinematics/cinematic_ledger.gd")
const AudioDirectorScript = preload("res://scripts/cinematics/audio_director.gd")

const TEST_LEDGER_PATH := "user://test_phase10_ledger.json"

var checks := 0
var failures := 0


class FakeHost:
	var flags: Dictionary = {}

	func has_flag_name(flag_name: String) -> bool:
		if ClassDB.class_exists("VvCinematicsRunTests"):
			return ClassDB.class_call_static("VvCinematicsRunTests", "host_has_flag", flags, flag_name)
		return bool(flags.get(flag_name, false))

	func set_flag_name(flag_name: String) -> bool:
		if ClassDB.class_exists("VvCinematicsRunTests"):
			var result: Dictionary = ClassDB.class_call_static("VvCinematicsRunTests", "host_set_flag", flags, flag_name)
			flags = result["flags"]
			return bool(result["changed"])
		if bool(flags.get(flag_name, false)):
			return false
		flags[flag_name] = true
		return true


func _init() -> void:
	print("== Phase 10 cinematic/audio data tests ==")
	_test_script_contract()
	_test_timing_resource()
	_test_timeline_resource()
	_test_ledger_once()
	_test_ledger_host()
	_test_ledger_roundtrip()
	_test_audio_manifest()
	print("== %d checks, %d failures ==" % [checks, failures])
	quit(1 if failures > 0 else 0)


func check(condition: bool, name: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		print("FAIL: ", name)


## The authored timing resource must stay usable: ordered marks that fit
## inside the insert. Values are not frozen against the legacy JSON.
func _test_timing_resource() -> void:
	var timing := load("res://resources/cinematics/east_crystal_timing.tres") as CinematicTiming
	check(timing != null, "timing resource loads")
	if timing == null:
		return
	check(timing.insert_duration > 0.0, "insert duration positive")
	check(timing.return_duration >= 0.0, "return duration non-negative")
	check(timing.pan_fallback_ticks > 0.0, "pan fallback positive")
	check(timing.shot_marks.size() == timing.shot_titles.size(), "one title per shot mark")
	for i in timing.shot_marks.size():
		check(timing.shot_marks[i] >= 0.0 and timing.shot_marks[i] < timing.insert_duration, "shot mark %d inside insert" % i)
		if i > 0:
			check(timing.shot_marks[i] > timing.shot_marks[i - 1], "shot marks ascending at %d" % i)
	var last := -1.0
	for entry in timing.subtitle_marks:
		check(entry is Array and (entry as Array).size() == 2, "subtitle entry is [time, text]")
		if entry is Array and (entry as Array).size() == 2:
			check(float(entry[0]) >= last, "subtitle marks ascending")
			last = float(entry[0])
			check(str(entry[1]) != "", "subtitle text not empty")


## The authored AnimationPlayer timeline must exist and stay usable. It is not
## frozen against the script data: re-bake with
## tools/bake_cinematic_timeline.gd --force after intentional changes.
func _test_timeline_resource() -> void:
	var packed := load("res://scenes/cinematics/KristalTimur.tscn") as PackedScene
	check(packed != null, "cinematic scene loads")
	if packed == null:
		return
	var scene := packed.instantiate()
	var anim_player := scene.get_node_or_null("AnimationPlayer") as AnimationPlayer
	check(anim_player != null, "cinematic has AnimationPlayer")
	if anim_player != null:
		check(anim_player.has_animation_library(""), "timeline library is authored")
		if anim_player.has_animation_library(""):
			var lib := anim_player.get_animation_library("")
			check(lib.has_animation("east_crystal"), "east_crystal timeline is authored")
			if lib.has_animation("east_crystal"):
				var anim := lib.get_animation("east_crystal")
				check(anim.get_track_count() > 0, "timeline has tracks")
				check(anim.length > 0.0, "timeline has a length")
	scene.free()


func eq(actual: Variant, expected: Variant, name: String) -> void:
	checks += 1
	if actual != expected:
		failures += 1
		print("FAIL: %s (expected %s, got %s)" % [name, str(expected), str(actual)])


func near(actual: float, expected: float, tolerance: float, name: String) -> void:
	checks += 1
	if absf(actual - expected) > tolerance:
		failures += 1
		print("FAIL: %s (expected %.4f +- %.4f, got %.4f)" % [name, expected, tolerance, actual])


# --- Cinematic script ---------------------------------------------------

func _test_script_contract() -> void:
	var script: CinematicScript = EastCrystal.build()
	eq(script.id, "cutscene:kristal-di-timur", "script: id dari quests.json")
	eq(script.completion_flag, "FLAG_CUTSCENE_EAST", "script: completion flag legacy")
	eq(script.quest_id, "cutscene:kristal-di-timur", "script: quest id")
	near(script.pan_duration, 160.0 / 60.0, 0.0001, "script: pan 160 tick = 2.667 s")
	eq(script.pan_px, 170.0, "script: pan 170 px dari kontrak")
	eq(script.insert_duration, 12.0, "script: insert 12 s setara legacy")
	eq(script.return_duration, 1.5, "script: return 90 tick = 1.5 s")
	near(script.duration(), 16.1667, 0.001, "script: total durasi")

	eq(script.shots.size(), 3, "script: tiga shot")
	if script.shots.size() == 3:
		near(float(script.shots[0]["start"]), script.insert_start(), 0.0001, "script: shot 1 mulai saat insert")
		near(float(script.shots[1]["start"]), script.insert_start() + 3.0, 0.0001, "script: shot 2 di 3 s")
		near(float(script.shots[2]["start"]), script.insert_start() + 7.0, 0.0001, "script: shot 3 di 7 s")
		near(float(script.shots[2]["end"]), script.return_start(), 0.0001, "script: shot 3 berakhir saat return")

	eq(script.dialogue_pages.size(), 4, "script: empat baris Kakek dari dialogues.json")
	eq(script.repeat_pages.size(), 2, "script: dua baris ulang Kakek")
	eq(script.dialogue_speaker, "Kakek Vektor", "script: speaker Kakek")
	check(script.dialogue_pages[0].contains("cahaya kristal dari timur"), "script: baris pertama asli")

	eq(script.cues_of(CinematicScript.KIND_PHASE).size(), 3, "script: tiga cue fase")
	eq(script.cues_of(CinematicScript.KIND_FLAG).size(), 1, "script: satu cue flag")
	eq(script.cues_of(CinematicScript.KIND_CRYSTAL).size(), 4, "script: empat cue cahaya kristal")
	eq(script.cues_of(CinematicScript.KIND_MUSIC).size(), 1, "script: satu cue musik")
	eq(script.cues_of(CinematicScript.KIND_AMBIENCE).size(), 1, "script: satu cue ambience")
	eq(script.subtitle_at(0.2), "Ke timur, Vektor. Lihat kristal di perbukitan itu.", "script: subtitle pan dari quests.json")
	eq(script.shot_at(script.insert_start() + 4.0), 1, "script: shot_at 4 s = shot Vektor")


# --- Ledger -------------------------------------------------------------

func _test_ledger_once() -> void:
	var ledger := Ledger.new()
	eq(ledger.mark_once("FLAG_CUTSCENE_EAST", "cutscene:kristal-di-timur"), true, "ledger: tanda pertama")
	eq(ledger.mark_once("FLAG_CUTSCENE_EAST", "cutscene:kristal-di-timur"), false, "ledger: tanda kedua ditolak")
	eq(ledger.mark_once("FLAG_CUTSCENE_EAST", "cutscene:kristal-di-timur"), false, "ledger: tanda ketiga ditolak")
	eq(ledger.quest_mark_count("cutscene:kristal-di-timur"), 1, "ledger: quest ditandai tepat sekali")
	check(ledger.has_flag("FLAG_CUTSCENE_EAST"), "ledger: flag tersimpan")
	check(not ledger.has_flag("FLAG_QUEST"), "ledger: flag lain tidak ikut")
	eq(ledger.mark_once("FLAG_QUEST", "quest:main"), true, "ledger: flag lain bisa ditandai")
	eq(ledger.quest_mark_count("cutscene:kristal-di-timur"), 1, "ledger: quest pertama tidak berubah")


func _test_ledger_host() -> void:
	var host := FakeHost.new()
	var ledger := Ledger.new()
	ledger.host = host
	eq(ledger.mark_once("FLAG_CUTSCENE_EAST", "cutscene:kristal-di-timur"), true, "ledger host: tanda pertama")
	check(host.has_flag_name("FLAG_CUTSCENE_EAST"), "ledger host: host ikut ditandai")
	eq(ledger.mark_once("FLAG_CUTSCENE_EAST", "cutscene:kristal-di-timur"), false, "ledger host: kedua ditolak")

	var pre := FakeHost.new()
	pre.flags["FLAG_CUTSCENE_EAST"] = true
	var ledger2 := Ledger.new()
	ledger2.host = pre
	check(ledger2.has_flag("FLAG_CUTSCENE_EAST"), "ledger host: flag host terbaca")
	eq(ledger2.mark_once("FLAG_CUTSCENE_EAST", "cutscene:kristal-di-timur"), false, "ledger host: tidak menandai ulang")
	eq(ledger2.quest_mark_count("cutscene:kristal-di-timur"), 0, "ledger host: quest tidak bertambah")


func _test_ledger_roundtrip() -> void:
	var test_root := OS.get_environment("VV_QA_SAVE_ROOT")
	var path := _ledger_path(test_root)
	var ledger := Ledger.new()
	ledger.mark_once("FLAG_CUTSCENE_EAST", "cutscene:kristal-di-timur")
	eq(ledger.save_to(path), OK, "ledger: simpan")
	var loaded := Ledger.new()
	check(loaded.load_from(path), "ledger: muat")
	check(loaded.has_flag("FLAG_CUTSCENE_EAST"), "ledger: flag bertahan")
	eq(loaded.quest_mark_count("cutscene:kristal-di-timur"), 1, "ledger: jumlah quest bertahan")
	eq(loaded.mark_once("FLAG_CUTSCENE_EAST", "cutscene:kristal-di-timur"), false, "ledger: tetap sekali setelah muat")
	DirAccess.remove_absolute(path)


# --- Audio manifest -----------------------------------------------------

func _test_audio_manifest() -> void:
	for id in ["field_kampung", "battle_hutan", "cinematic_east"]:
		check(AudioDirectorScript.BGM.has(id), "audio: BGM %s terdaftar" % id)
	for id in ["village_dawn", "forest"]:
		check(AudioDirectorScript.AMBIENCE.has(id), "audio: ambience %s terdaftar" % id)
	for id in ["ui_click", "crystal_chime", "wind_gust", "whoosh", "crystal_dim", "battle_hit", "footstep"]:
		check(AudioDirectorScript.SFX.has(id), "audio: SFX %s terdaftar" % id)

	var all_tables := [
		AudioDirectorScript.BGM, AudioDirectorScript.AMBIENCE, AudioDirectorScript.SFX
	]
	for table in all_tables:
		for id in table:
			var path := _audio_path(str(table[id]))
			check(FileAccess.file_exists(path), "audio: berkas ada %s" % path)
			if not FileAccess.file_exists(path):
				continue
			var stream := load(path) as AudioStream
			check(stream != null, "audio: bisa dimuat %s" % path)
			if stream != null:
				check(stream.get_length() > 0.05, "audio: durasi > 0 %s" % path)

	var field := load(_audio_path(str(AudioDirectorScript.BGM["field_kampung"]))) as AudioStream
	var battle := load(_audio_path(str(AudioDirectorScript.BGM["battle_hutan"]))) as AudioStream
	if field != null:
		near(field.get_length(), 16.0, 0.1, "audio: field BGM 16 s")
	if battle != null:
		near(battle.get_length(), 12.0, 0.1, "audio: battle BGM 12 s")


## --- Shim Rust (VvCinematicsRunTests) + fallback GDScript asli ---
##
## Semua check/eq/near dan nilai golden tetap di file ini. Helper di bawah
## hanya meneruskan utilitas murni ke Rust bila ekstensi dimuat.


func _ledger_path(test_root: String) -> String:
	if ClassDB.class_exists("VvCinematicsRunTests"):
		return ClassDB.class_call_static("VvCinematicsRunTests", "ledger_path", test_root, TEST_LEDGER_PATH)
	return _gd_ledger_path(test_root)


func _gd_ledger_path(test_root: String) -> String:
	return test_root.path_join("ledger_qa_test.json") if test_root != "" else TEST_LEDGER_PATH


func _audio_path(relative: String) -> String:
	if ClassDB.class_exists("VvCinematicsRunTests"):
		return ClassDB.class_call_static("VvCinematicsRunTests", "audio_path", relative)
	return _gd_audio_path(relative)


func _gd_audio_path(relative: String) -> String:
	return "res://assets/audio/" + relative

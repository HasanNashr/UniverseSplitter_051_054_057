class_name EastCrystalScript
extends RefCounted
## Builds the "Kristal di Timur" opening cinematic from the frozen legacy
## contract (data/legacy/v1/dialogues.json and quests.json) plus the shot
## timing of the legacy browser insert (public/cutscene-east.mjs).
##
## Nothing is retyped from the Rust source: pan ticks, phase names, completion
## flag, quest id and Kakek's dialogue all come from the JSON contract.
##
## Port ke Rust (gdext): build() dan kakek_record() memanggil
## VvEastCrystalScript lewat ClassDB bila ekstensi dimuat; jika tidak,
## implementasi GDScript asli (akhiran _gd) dipakai. Pemuatan dokumen kontrak
## dan resource timing tetap di sini supaya konstanta punya satu rumah.

const LegacyContent = preload("res://core/data/legacy_content.gd")
const RustBridge = preload("res://core/rust_bridge.gd")
const KAKEK_SPEAKER := "Kakek Vektor"

## Legacy insert timing (12 s) and shot marks, from cutscene-east.mjs.
## Timing, shot marks and captions are authored in the Inspector
## (resources/cinematics/east_crystal_timing.tres).
const TIMING := preload("res://resources/cinematics/east_crystal_timing.tres")

## World layout of the shot panels inside the cinematic SubViewport.
const PANEL := Vector2(1280, 720)


static func build() -> CinematicScript:
	if ClassDB.class_exists("VvEastCrystalScript"):
		return _build_from_rust()
	return _gd_build()


## --- Jalur Rust: pasang data yang dihitung VvEastCrystalScript ke CinematicScript ---


static func _build_from_rust() -> CinematicScript:
	var quest: Dictionary = LegacyContent.load_document("quests").get("cutscene_east", {})
	var data: Dictionary = ClassDB.class_call_static(
		"VvEastCrystalScript",
		"build",
		quest,
		kakek_record(),
		KAKEK_SPEAKER,
		TIMING.insert_duration,
		TIMING.return_duration,
		TIMING.pan_fallback_ticks,
		RustBridge.plain(TIMING.shot_marks),
		RustBridge.plain(TIMING.shot_titles),
		RustBridge.plain(TIMING.subtitle_marks)
	)
	var script := CinematicScript.new()
	script.id = str(data.get("id", ""))
	script.title = str(data.get("title", ""))
	script.pan_duration = float(data.get("pan_duration", 0.0))
	script.pan_px = float(data.get("pan_px", 170.0))
	script.insert_duration = float(data.get("insert_duration", 0.0))
	script.return_duration = float(data.get("return_duration", 0.0))
	script.completion_flag = str(data.get("completion_flag", ""))
	script.quest_id = str(data.get("quest_id", ""))
	script.dialogue_speaker = str(data.get("dialogue_speaker", ""))
	for page in data.get("dialogue_pages", []):
		script.dialogue_pages.append(str(page))
	for page in data.get("repeat_pages", []):
		script.repeat_pages.append(str(page))
	for shot in data.get("shots", []):
		script.add_shot(shot)
	for cue in data.get("cues", []):
		script.cues.append(cue)
	for subtitle in data.get("subtitles", []):
		script.subtitles.append(subtitle)
	return script


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


static func _gd_build() -> CinematicScript:
	var quest: Dictionary = LegacyContent.load_document("quests").get("cutscene_east", {})
	var kakek := _gd_kakek_record()
	var pan_ticks := float(quest.get("pan_ticks", TIMING.pan_fallback_ticks))

	var script := CinematicScript.new()
	script.id = str(quest.get("id", "cutscene:kristal-di-timur"))
	script.title = "Kristal di Timur"
	script.pan_duration = pan_ticks / 60.0
	script.pan_px = float(quest.get("pan_px", 170.0))
	script.insert_duration = TIMING.insert_duration
	script.return_duration = TIMING.return_duration
	script.completion_flag = str(quest.get("completion_flag", "FLAG_CUTSCENE_EAST"))
	script.quest_id = str(quest.get("id", "cutscene:kristal-di-timur"))
	script.dialogue_speaker = KAKEK_SPEAKER
	for page in kakek.get("pages", []):
		script.dialogue_pages.append(str(page))
	for page in kakek.get("repeat_pages", []):
		script.repeat_pages.append(str(page))

	_gd_build_shots(script)
	_gd_build_cues(script, quest)
	return script


static func kakek_record() -> Dictionary:
	if ClassDB.class_exists("VvEastCrystalScript"):
		return ClassDB.class_call_static(
			"VvEastCrystalScript",
			"kakek_record",
			LegacyContent.load_document("dialogues"),
			KAKEK_SPEAKER
		)
	return _gd_kakek_record()


static func _gd_kakek_record() -> Dictionary:
	var data := LegacyContent.load_document("dialogues")
	for record in data.get("dialogues", []):
		if not record is Dictionary:
			continue
		if str(record.get("speaker", "")) == KAKEK_SPEAKER and str(record.get("kind", "")) == "npc":
			return record
	return {}


static func _gd_build_shots(script: CinematicScript) -> void:
	var insert_start := script.insert_start()
	for i in TIMING.shot_titles.size():
		var start := insert_start + TIMING.shot_marks[i]
		var end := insert_start + TIMING.insert_duration
		if i + 1 < TIMING.shot_marks.size():
			end = insert_start + TIMING.shot_marks[i + 1]
		script.add_shot({
			"index": i,
			"title": TIMING.shot_titles[i],
			"start": start,
			"end": end,
			"camera": Vector2(PANEL.x * (float(i) + 0.5), PANEL.y * 0.5),
			# Legacy CSS keyframes: slow push-in / pan per shot.
			"zoom_from": [1.10, 1.02, 1.05][i],
			"zoom_to": [1.03, 1.12, 1.13][i],
			"drift": [Vector2(-36, 0), Vector2(0, -10), Vector2(0, -14)][i],
		})


static func _gd_build_cues(script: CinematicScript, quest: Dictionary) -> void:
	var pan := script.pan_duration
	var insert := script.insert_start()
	var ret := script.return_start()

	# Phase cues mirror the Rust phase machine (1 pan, 2 insert, 3 return).
	script.add_cue(0.0, CinematicScript.KIND_PHASE, "pan")
	script.add_cue(insert, CinematicScript.KIND_PHASE, "insert")
	script.add_cue(ret, CinematicScript.KIND_PHASE, "return")
	# The story step is completed when the insert ends, exactly like legacy
	# (finish_east_crystal_insert sets the flag before the camera returns).
	script.add_cue(ret, CinematicScript.KIND_FLAG, script.completion_flag)

	# Kakek's pointing line during the pan (legacy sets it as the dialogue).
	var pan_line := "Ke timur, Vektor. Lihat kristal di perbukitan itu."
	var quest_lines: Array = quest.get("dialogue", [])
	if not quest_lines.is_empty():
		pan_line = str(quest_lines[0])
	script.add_subtitle(0.15, pan_line)
	for entry in TIMING.subtitle_marks:
		script.add_subtitle(insert + float(entry[0]), str(entry[1]))

	script.add_cue(0.0, CinematicScript.KIND_MUSIC, "cinematic_east")
	script.add_cue(0.0, CinematicScript.KIND_AMBIENCE, "village_dawn")
	script.add_cue(0.1, CinematicScript.KIND_SFX, "wind_gust")
	script.add_cue(insert + 3.0, CinematicScript.KIND_SFX, "wind_gust")
	script.add_cue(insert + 7.0, CinematicScript.KIND_SFX, "crystal_chime")
	script.add_cue(insert + 9.8, CinematicScript.KIND_SFX, "crystal_dim")
	script.add_cue(insert + 11.4, CinematicScript.KIND_SFX, "crystal_chime")
	script.add_cue(ret, CinematicScript.KIND_SFX, "whoosh")

	# Crystal light fades exactly with the third shot (matches the CSS glow).
	script.add_cue(insert + 7.0, CinematicScript.KIND_CRYSTAL, "light", {"value": 1.0})
	script.add_cue(insert + 10.2, CinematicScript.KIND_CRYSTAL, "light", {"value": 0.55})
	script.add_cue(insert + 12.0, CinematicScript.KIND_CRYSTAL, "light", {"value": 0.15})
	script.add_cue(insert + 14.0, CinematicScript.KIND_CRYSTAL, "light", {"value": 0.0})


static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("Berkas kontrak legacy tidak ditemukan: " + path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("Tidak bisa membaca " + path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		return parsed
	push_warning("JSON bukan dictionary: " + path)
	return {}

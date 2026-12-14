class_name CinematicScript
extends RefCounted
## Data for one scripted cinematic: phase durations, shots, subtitle/cue marks
## and the story step it completes.
##
## Pure data only (no Node, no clock) so it can be unit-tested and reused by
## any host scene. The player turns it into an AnimationPlayer timeline.
##
## Port ke Rust (gdext): metode turunan/query memanggil VvCinematicScript lewat
## ClassDB bila ekstensi dimuat; jika tidak, implementasi GDScript asli
## (akhiran _gd) dipakai. Data publik (var) tetap di sini karena host membaca
## dan menambah isinya langsung (shots, cues, dialogue_pages, ...).

const RustBridge = preload("res://core/rust_bridge.gd")

const KIND_SHOT := "shot"
const KIND_SUBTITLE := "subtitle"
const KIND_SFX := "sfx"
const KIND_MUSIC := "music"
const KIND_AMBIENCE := "ambience"
const KIND_CRYSTAL := "crystal"
const KIND_FLAG := "flag"
const KIND_PHASE := "phase"

## Legacy phase names, same order as the Rust engine (0 none, 1 pan, 2 insert, 3 return).
const PHASE_NAMES: Array[String] = ["none", "pan", "insert", "return"]

var id := ""
var title := ""
var pan_duration := 0.0
var insert_duration := 0.0
var return_duration := 0.0
## Camera distance of the legacy pan, in logical pixels.
var pan_px := 170.0

## Each shot: {index, title, start, end, camera: Vector2, zoom_from, zoom_to, drift: Vector2}
var shots: Array[Dictionary] = []
## Each cue: {at: float, kind: String, id: String, data: Dictionary}
var cues: Array[Dictionary] = []
## Each subtitle: {at: float, text: String}
var subtitles: Array[Dictionary] = []

var completion_flag := ""
var quest_id := ""
var dialogue_speaker := ""
var dialogue_pages: Array[String] = []
var repeat_pages: Array[String] = []


func duration() -> float:
	if ClassDB.class_exists("VvCinematicScript"):
		return ClassDB.class_call_static(
			"VvCinematicScript", "duration", pan_duration, insert_duration, return_duration
		)
	return _gd_duration()


func insert_start() -> float:
	if ClassDB.class_exists("VvCinematicScript"):
		return ClassDB.class_call_static("VvCinematicScript", "insert_start", pan_duration)
	return _gd_insert_start()


func return_start() -> float:
	if ClassDB.class_exists("VvCinematicScript"):
		return ClassDB.class_call_static(
			"VvCinematicScript", "return_start", pan_duration, insert_duration
		)
	return _gd_return_start()


func add_cue(at: float, kind: String, cue_id: String, data: Dictionary = {}) -> void:
	if ClassDB.class_exists("VvCinematicScript"):
		cues.append(ClassDB.class_call_static("VvCinematicScript", "make_cue", at, kind, cue_id, data))
		return
	_gd_add_cue(at, kind, cue_id, data)


func add_subtitle(at: float, text: String) -> void:
	if ClassDB.class_exists("VvCinematicScript"):
		subtitles.append(ClassDB.class_call_static("VvCinematicScript", "make_subtitle", at, text))
		add_cue(at, KIND_SUBTITLE, text)
		return
	_gd_add_subtitle(at, text)


func add_shot(shot: Dictionary) -> void:
	# Data murni: tidak ada logika yang perlu didelegasikan.
	shots.append(shot)


func cues_of(kind: String) -> Array[Dictionary]:
	if ClassDB.class_exists("VvCinematicScript"):
		var out: Array[Dictionary] = []
		out.assign(
			ClassDB.class_call_static("VvCinematicScript", "cues_of", kind, RustBridge.plain(cues))
		)
		return out
	return _gd_cues_of(kind)


func subtitle_at(time: float) -> String:
	if ClassDB.class_exists("VvCinematicScript"):
		return ClassDB.class_call_static(
			"VvCinematicScript", "subtitle_at", time, RustBridge.plain(subtitles)
		)
	return _gd_subtitle_at(time)


func shot_at(time: float) -> int:
	if ClassDB.class_exists("VvCinematicScript"):
		return ClassDB.class_call_static(
			"VvCinematicScript", "shot_at", time, RustBridge.plain(shots)
		)
	return _gd_shot_at(time)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_duration() -> float:
	return pan_duration + insert_duration + return_duration


func _gd_insert_start() -> float:
	return pan_duration


func _gd_return_start() -> float:
	return pan_duration + insert_duration


func _gd_add_cue(at: float, kind: String, cue_id: String, data: Dictionary = {}) -> void:
	cues.append({"at": maxf(0.0, at), "kind": kind, "id": cue_id, "data": data})


func _gd_add_subtitle(at: float, text: String) -> void:
	subtitles.append({"at": maxf(0.0, at), "text": text})
	_gd_add_cue(at, KIND_SUBTITLE, text)


func _gd_cues_of(kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for cue in cues:
		if str(cue.get("kind", "")) == kind:
			out.append(cue)
	return out


func _gd_subtitle_at(time: float) -> String:
	var text := ""
	for entry in subtitles:
		if time >= float(entry.get("at", 0.0)):
			text = str(entry.get("text", ""))
	return text


func _gd_shot_at(time: float) -> int:
	for i in shots.size():
		var shot := shots[i]
		if time >= float(shot.get("start", 0.0)) and time < float(shot.get("end", 0.0)):
			return i
	return -1

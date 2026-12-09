class_name CinematicScript
extends RefCounted
## Data for one scripted cinematic: phase durations, shots, subtitle/cue marks
## and the story step it completes.
##
## Pure data only (no Node, no clock) so it can be unit-tested and reused by
## any host scene. The player turns it into an AnimationPlayer timeline.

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
	return pan_duration + insert_duration + return_duration


func insert_start() -> float:
	return pan_duration


func return_start() -> float:
	return pan_duration + insert_duration


func add_cue(at: float, kind: String, cue_id: String, data: Dictionary = {}) -> void:
	cues.append({"at": maxf(0.0, at), "kind": kind, "id": cue_id, "data": data})


func add_subtitle(at: float, text: String) -> void:
	subtitles.append({"at": maxf(0.0, at), "text": text})
	add_cue(at, KIND_SUBTITLE, text)


func add_shot(shot: Dictionary) -> void:
	shots.append(shot)


func cues_of(kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for cue in cues:
		if str(cue.get("kind", "")) == kind:
			out.append(cue)
	return out


func subtitle_at(time: float) -> String:
	var text := ""
	for entry in subtitles:
		if time >= float(entry.get("at", 0.0)):
			text = str(entry.get("text", ""))
	return text


func shot_at(time: float) -> int:
	for i in shots.size():
		var shot := shots[i]
		if time >= float(shot.get("start", 0.0)) and time < float(shot.get("end", 0.0)):
			return i
	return -1

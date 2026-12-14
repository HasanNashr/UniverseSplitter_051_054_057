class_name CinematicTiming
extends Resource
## Editable timing for the "Kristal di Timur" opening insert.
##
## Behavior stays in EastCrystalScript; this resource only owns durations,
## shot marks and subtitle marks, so they can be tuned in the Inspector without
## touching code. Saved at resources/cinematics/east_crystal_timing.tres.
##
## Port ke Rust (gdext): properti @export tetap menjadi permukaan editor/.tres.
## Saat ekstensi dimuat, instance ini memegang VvCinematicTiming: getter
## membaca dari mirror Rust dan setiap setter memanggil _sync() lebih dulu.
## Tanpa ekstensi, properti memakai storage GDScript asli.

const RustBridge = preload("res://core/rust_bridge.gd")

# Mirror Rust (dibuat lewat factory create di _init).
var _rust: Object = null

# Storage GDScript asli (fallback saat ekstensi tidak dimuat).
var _insert_duration := 12.0
var _return_duration := 1.5
var _pan_fallback_ticks := 160.0
var _shot_marks: Array[float] = [0.0, 3.0, 7.0]
var _shot_titles: Array[String] = ["Kampung Vektor", "Vektor menoleh", "Kristal di timur"]
var _subtitle_marks: Array = [
	[0.0, "Kampung Vektor, pagi itu. Cahaya kristal di timur mulai redup."],
	[3.0, "Vektor berhenti. Angin membawa bisikan dari timur."],
	[7.0, "Kristal penjaga berkedip di kejauhan..."],
	[10.2, "...lalu cahayanya meredup."],
]

@export var insert_duration := 12.0:
	get:
		if _rust != null:
			return float(_rust.call("insert_duration"))
		return _insert_duration
	set(value):
		_insert_duration = value
		_sync()

@export var return_duration := 1.5:
	get:
		if _rust != null:
			return float(_rust.call("return_duration"))
		return _return_duration
	set(value):
		_return_duration = value
		_sync()

## Used when quests.json has no pan_ticks for the cutscene.
@export var pan_fallback_ticks := 160.0:
	get:
		if _rust != null:
			return float(_rust.call("pan_fallback_ticks"))
		return _pan_fallback_ticks
	set(value):
		_pan_fallback_ticks = value
		_sync()

@export var shot_marks: Array[float] = [0.0, 3.0, 7.0]:
	get:
		if _rust != null:
			var out: Array[float] = []
			out.assign(_rust.call("shot_marks"))
			return out
		return _shot_marks
	set(value):
		_shot_marks = value
		_sync()

@export var shot_titles: Array[String] = ["Kampung Vektor", "Vektor menoleh", "Kristal di timur"]:
	get:
		if _rust != null:
			var out: Array[String] = []
			out.assign(_rust.call("shot_titles"))
			return out
		return _shot_titles
	set(value):
		_shot_titles = value
		_sync()

## [time, subtitle] pairs relative to the insert start, same text as the
## legacy browser overlay.
@export var subtitle_marks: Array = [
	[0.0, "Kampung Vektor, pagi itu. Cahaya kristal di timur mulai redup."],
	[3.0, "Vektor berhenti. Angin membawa bisikan dari timur."],
	[7.0, "Kristal penjaga berkedip di kejauhan..."],
	[10.2, "...lalu cahayanya meredup."],
]:
	get:
		if _rust != null:
			return _rust.call("subtitle_marks")
		return _subtitle_marks
	set(value):
		_subtitle_marks = value
		_sync()


func _init() -> void:
	_rebuild_rust()


func _rebuild_rust() -> void:
	_rust = null
	if not ClassDB.class_exists("VvCinematicTiming"):
		return
	_rust = ClassDB.class_call_static(
		"VvCinematicTiming",
		"create",
		_insert_duration,
		_return_duration,
		_pan_fallback_ticks,
		RustBridge.plain(_shot_marks),
		RustBridge.plain(_shot_titles),
		RustBridge.plain(_subtitle_marks)
	)


## Dorong state GDScript ke mirror Rust. Mengembalikan false bila mirror tidak
## tersedia (pakai storage GDScript).
func _sync() -> bool:
	if _rust == null:
		return false
	_rust.call(
		"set_data",
		_insert_duration,
		_return_duration,
		_pan_fallback_ticks,
		RustBridge.plain(_shot_marks),
		RustBridge.plain(_shot_titles),
		RustBridge.plain(_subtitle_marks)
	)
	return true

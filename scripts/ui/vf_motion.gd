class_name VfMotion
extends RefCounted
## Motion budget for Vector Flow, straight from the storyboard:
## open 220 ms, submenu 120-160 ms, character 100-140 ms, close 140-180 ms,
## selection 60-90 ms, visible feedback <= 50 ms, reduced motion fade <= 80 ms.
## Every animation is a one-shot Tween that a new action may cancel.
##
## Port ke Rust (gdext): VvVfMotion memegang budget gerak (flag reduced,
## token one-shot, durasi tercatat); Tween dan node targetnya tetap di sini.
## Bila ekstensi tidak dimuat, metode jatuh ke implementasi GDScript asli
## (_gd).

const OPEN_MS := 220
const PAGE_MS := 140
const PAGE_MIN_MS := 120
const PAGE_MAX_MS := 160
const PORTRAIT_MS := 120
const PORTRAIT_MIN_MS := 100
const PORTRAIT_MAX_MS := 140
const CLOSE_MS := 180
const CLOSE_MIN_MS := 140
const CLOSE_MAX_MS := 180
const SELECT_MS := 70
const FEEDBACK_MS := 50
const REDUCED_CAP_MS := 80

const EASE_OUT := Tween.EASE_OUT
const EASE_IN := Tween.EASE_IN
const TRANS_CRYSTAL := Tween.TRANS_QUART

var _tweens: Array[Tween] = []
var _token := 0
var last_durations: Dictionary = {}
var _reduced := false
var _rust: Object = null

## API publik yang sama seperti sebelumnya (`var reduced := false`); nilainya
## kini dipegang helper Rust saat ekstensi dimuat.
var reduced: bool:
	get:
		if _rust != null:
			return bool(_rust.call("is_reduced"))
		return _reduced
	set(value):
		_reduced = value
		if _rust != null:
			_rust.call("set_reduced", value)


func _init(prefer_reduced: bool = false) -> void:
	if ClassDB.class_exists("VvVfMotion"):
		_rust = ClassDB.class_call_static("VvVfMotion", "create", prefer_reduced)
	reduced = prefer_reduced or prefers_reduced_motion()


## Web honours the OS/browser media query; native has no portable API, so the
## Settings toggle is the source there.
static func prefers_reduced_motion() -> bool:
	if OS.has_feature("web"):
		var value: Variant = JavaScriptBridge.eval(
			"Boolean(window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches)",
			true
		)
		return bool(value)
	return false


func duration(base_ms: int) -> int:
	if _rust != null:
		return int(_rust.call("duration", base_ms))
	return _gd_duration(base_ms)


func begin() -> int:
	if _rust != null:
		_token = int(_rust.call("begin"))
		cancel()
		return _token
	_token += 1
	cancel()
	return _token


func is_current(token: int) -> bool:
	if _rust != null:
		return bool(_rust.call("is_current", token))
	return token == _token


func cancel() -> void:
	for tween in _tweens:
		if tween != null and tween.is_valid():
			tween.kill()
	_tweens.clear()


## Track a tween so the next action can interrupt it. Returns the same tween.
func track(tween: Tween) -> Tween:
	_tweens.append(tween)
	return tween


func tween_node(node: Node) -> Tween:
	var tween := node.create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	return track(tween)


func record(kind: String, target_ms: int, actual_ms: int, wall_ms: int = -1) -> void:
	last_durations[kind] = {
		"target_ms": target_ms,
		"actual_ms": actual_ms,
		"wall_ms": wall_ms,
		"reduced": reduced,
	}
	if _rust != null:
		_rust.call("record", kind, target_ms, actual_ms, wall_ms)


func summary() -> Dictionary:
	if _rust != null:
		return _rust.call("summary")
	return _gd_summary()


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_duration(base_ms: int) -> int:
	if reduced:
		return mini(base_ms, REDUCED_CAP_MS)
	return base_ms


func _gd_summary() -> Dictionary:
	return {
		"reduced": reduced,
		"open_ms": _gd_duration(OPEN_MS),
		"page_ms": _gd_duration(PAGE_MS),
		"portrait_ms": _gd_duration(PORTRAIT_MS),
		"close_ms": _gd_duration(CLOSE_MS),
		"selection_ms": _gd_duration(SELECT_MS),
		"feedback_ms": _gd_duration(FEEDBACK_MS),
		"last": last_durations.duplicate(true),
	}

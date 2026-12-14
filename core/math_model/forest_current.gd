extends RefCounted
## Pure state for the Hutan Titik current puzzle (legacy progress key `fc`).
##
## Legacy contract (data/legacy/v1/quests.json -> forest_current):
## - reading the sign sets fc = max(fc, 1)
## - toggling is allowed only while fc == 1, at most two currents selected
## - trying requires exactly two; a wrong sum is free and clears the selection
## - a correct sum sets fc = 2 and grants 20 coins once
## - the try text index is chosen by the selected pair bitmask:
##   0b110 -> 0, 0b101 -> 1, otherwise 2
##
## The target sum is held privately and never returned; previews only ever
## show pond_tile + the sum the player selected.
##
## Port ke Rust (gdext): instance ini memegang VvForestCurrent bila ekstensi
## dimuat; jika tidak, metode jatuh ke implementasi GDScript asli (_gd).

const MathRules = preload("res://core/math_model/math_rules.gd")
const RustBridge = preload("res://core/rust_bridge.gd")

const PROGRESS_KEY := "fc"
const MAP_INDEX := 1
const REWARD_COINS := 20
const MAX_SELECTED := 2
const STAGE_LOCKED := 0
const STAGE_ACTIVE := 1
const STAGE_DONE := 2
const SIGN_TILE := Vector2i(40, 21)
const POND_TILE := Vector2i(43, 19)
const HINT_DELTA := Vector2i(3, -2)
const GUARD_NPC_POSITION := Vector2(688, 304)
const LEGACY_CURRENTS: Array[Vector2i] = [Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1)]
const CURRENT_NAMES: Array[String] = ["arus barat", "arus utara", "pusar"]
const _LEGACY_TARGET := Vector2i(2, 1)

var _currents: Array[Vector2i] = []
var _selected: Array[int] = []
var _stage := STAGE_LOCKED
var _target := _LEGACY_TARGET
var _rust: Object = null


func _init(currents: Array = LEGACY_CURRENTS) -> void:
	setup(currents)


func setup(currents: Array, target: Vector2i = _LEGACY_TARGET) -> void:
	_currents.clear()
	for current in currents:
		_currents.append(MathRules.to_vec2i(current))
	_selected.clear()
	_stage = STAGE_LOCKED
	_target = target
	_rust = null
	if ClassDB.class_exists("VvForestCurrent"):
		_rust = ClassDB.class_call_static("VvForestCurrent", "create", RustBridge.plain(_currents), target)


func currents() -> Array:
	if _rust != null:
		return _rust.call("currents")
	return _gd_currents()


func stage() -> int:
	if _rust != null:
		return _rust.call("stage")
	return _gd_stage()


func is_done() -> bool:
	if _rust != null:
		return _rust.call("is_done")
	return _gd_is_done()


func selected_indices() -> Array:
	if _rust != null:
		return _rust.call("selected_indices")
	return _gd_selected_indices()


func selected_mask() -> int:
	if _rust != null:
		return _rust.call("selected_mask")
	return _gd_selected_mask()


## Reading the sign is idempotent and never regresses a finished puzzle.
func read_sign() -> int:
	if _rust != null:
		return _rust.call("read_sign")
	return _gd_read_sign()


func can_toggle() -> bool:
	if _rust != null:
		return _rust.call("can_toggle")
	return _gd_can_toggle()


## Select/deselect one current. Returns {"changed", "reason", "selected", "mask"};
## reason is "selected", "deselected", "full", "invalid" or "locked".
func toggle(index: int) -> Dictionary:
	if _rust != null:
		return _rust.call("toggle", index)
	return _gd_toggle(index)


## Add the two selected currents. Returns a fixed-shape result:
## {"tried", "reason", "correct", "sum", "preview_tile", "text_index",
##  "reward_coins", "stage"}. A wrong sum clears the selection but keeps fc = 1.
func try_sum() -> Dictionary:
	if _rust != null:
		return _rust.call("try_sum")
	return _gd_try_sum()


## Legacy text selection: 0b110 -> text 0, 0b101 -> text 1, otherwise text 2.
static func text_index_for_mask(mask: int) -> int:
	if ClassDB.class_exists("VvForestCurrent"):
		return ClassDB.class_call_static("VvForestCurrent", "text_index_for_mask", mask)
	return _gd_text_index_for_mask(mask)


## Data for the pond diagram. No target/answer key is included.
func diagram() -> Dictionary:
	if _rust != null:
		return _rust.call("diagram")
	return _gd_diagram()


func to_dict() -> Dictionary:
	if _rust != null:
		return _rust.call("to_dict")
	return _gd_to_dict()


## Mirror the legacy stage-state parse: invalid => 0, then clamp to 2.
func from_dict(data: Dictionary) -> bool:
	if _rust != null:
		return _rust.call("from_dict", data)
	return _gd_from_dict(data)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_currents() -> Array:
	return _currents.duplicate()


func _gd_stage() -> int:
	return _stage


func _gd_is_done() -> bool:
	return _stage == STAGE_DONE


func _gd_selected_indices() -> Array:
	return _selected.duplicate()


func _gd_selected_mask() -> int:
	var mask := 0
	for index in _selected:
		mask |= 1 << index
	return mask


func _gd_read_sign() -> int:
	if _stage < STAGE_ACTIVE:
		_stage = STAGE_ACTIVE
	return _stage


func _gd_can_toggle() -> bool:
	return _stage == STAGE_ACTIVE


func _gd_toggle(index: int) -> Dictionary:
	if _stage != STAGE_ACTIVE:
		return _gd_toggle_result(false, "locked")
	if index < 0 or index >= _currents.size():
		return _gd_toggle_result(false, "invalid")
	if _selected.has(index):
		_selected.erase(index)
		return _gd_toggle_result(true, "deselected")
	if _selected.size() >= MAX_SELECTED:
		return _gd_toggle_result(false, "full")
	_selected.append(index)
	return _gd_toggle_result(true, "selected")


func _gd_toggle_result(changed: bool, reason: String) -> Dictionary:
	return {
		"changed": changed,
		"reason": reason,
		"selected": _gd_selected_indices(),
		"mask": _gd_selected_mask(),
	}


func _gd_try_sum() -> Dictionary:
	if _stage != STAGE_ACTIVE:
		return _gd_try_result(false, "locked")
	if _selected.size() != MAX_SELECTED:
		return _gd_try_result(false, "need_two")
	var total := Vector2i.ZERO
	for index in _selected:
		total += _currents[index]
	var mask := _gd_selected_mask()
	var text_index := _gd_text_index_for_mask(mask)
	var preview := POND_TILE + total
	var correct := total == _target
	var reward := 0
	if correct:
		_stage = STAGE_DONE
		reward = REWARD_COINS
	else:
		_selected.clear()
	return _gd_try_result(true, "ok", {
		"correct": correct,
		"sum": total,
		"preview_tile": preview,
		"text_index": text_index,
		"reward_coins": reward,
	})


func _gd_try_result(tried: bool, reason: String, extra: Dictionary = {}) -> Dictionary:
	var result := {
		"tried": tried,
		"reason": reason,
		"correct": false,
		"sum": Vector2i.ZERO,
		"preview_tile": Vector2i.ZERO,
		"text_index": -1,
		"reward_coins": 0,
		"stage": _stage,
	}
	result.merge(extra, true)
	return result


static func _gd_text_index_for_mask(mask: int) -> int:
	if mask == 0b110:
		return 0
	if mask == 0b101:
		return 1
	return 2


func _gd_diagram() -> Dictionary:
	var arrows: Array = []
	for i in _currents.size():
		arrows.append({
			"index": i,
			"x": _currents[i].x,
			"y": _currents[i].y,
			"name": CURRENT_NAMES[i] if i < CURRENT_NAMES.size() else "arus",
			"selected": _selected.has(i),
		})
	var preview: Array = []
	if _selected.size() == MAX_SELECTED:
		var tile := POND_TILE + _gd_selected_total()
		preview = [tile.x, tile.y]
	return {
		"kind": "vector_sum",
		"map_index": MAP_INDEX,
		"pond_tile": [POND_TILE.x, POND_TILE.y],
		"hint_delta": [HINT_DELTA.x, HINT_DELTA.y],
		"currents": arrows,
		"selected_mask": _gd_selected_mask(),
		"preview_tile": preview,
		"stage": _stage,
	}


func _gd_selected_total() -> Vector2i:
	var total := Vector2i.ZERO
	for index in _selected:
		total += _currents[index]
	return total


func _gd_to_dict() -> Dictionary:
	return {PROGRESS_KEY: _stage}


func _gd_from_dict(data: Dictionary) -> bool:
	if not data.has(PROGRESS_KEY):
		return false
	_stage = clampi(int(data[PROGRESS_KEY]), STAGE_LOCKED, STAGE_DONE)
	return true
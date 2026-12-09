extends RefCounted
## Pure state for the Menara Prisma vector gate (legacy progress key `vg`).
##
## Legacy contract (data/legacy/v1/quests.json -> vector_gate):
## - the three terms are summed; only the exact resultant is accepted
## - accepted only near the sign, only once (vg 0 -> 1)
## - a wrong answer is rejected silently and the form stays open
## - the gate opens only on map 5, gate id 3, with vg == 1
##
## The model never exposes the resultant: callers get per-component status
## only (see answer_check.gd).

const MathRules = preload("res://core/math_model/math_rules.gd")
const AnswerCheck = preload("res://core/math_model/answer_check.gd")

const PROGRESS_KEY := "vg"
const MAP_INDEX := 5
const GATE_ID := 3
const SIGN_TILE := Vector2i(12, 3)
const LEGACY_TERMS: Array[Vector2i] = [Vector2i(2, -1), Vector2i(3, 2), Vector2i(-1, 4)]

var _terms: Array[Vector2i] = []
var _progress := 0


func _init(terms: Array = LEGACY_TERMS) -> void:
	setup(terms)


func setup(terms: Array) -> void:
	_terms.clear()
	for term in terms:
		_terms.append(MathRules.to_vec2i(term))


func terms() -> Array:
	return _terms.duplicate()


func progress_value() -> int:
	return _progress


func is_solved() -> bool:
	return _progress == 1


func gate_open(map_index: int, gate_id: int) -> bool:
	return map_index == MAP_INDEX and gate_id == GATE_ID and _progress == 1


## Try one submitted resultant. `near_sign` is the proximity requirement.
## Returns {"accepted", "reason", "feedback", "progress"}; reason is one of
## "ok", "not_near", "already_solved", "wrong_x", "wrong_y", "wrong_xy".
func solve(answer: Vector2i, near_sign: bool) -> Dictionary:
	if _progress == 1:
		return _result(false, "already_solved", {})
	if not near_sign:
		return _result(false, "not_near", {})
	var feedback := AnswerCheck.check_vector_sum(_terms, answer)
	if not bool(feedback["accepted"]):
		return _result(false, _wrong_reason(feedback), feedback)
	_progress = 1
	return _result(true, "ok", feedback)


static func _wrong_reason(feedback: Dictionary) -> String:
	var x_wrong := str(feedback["x"]) == AnswerCheck.STATUS_WRONG
	var y_wrong := str(feedback["y"]) == AnswerCheck.STATUS_WRONG
	if x_wrong and y_wrong:
		return "wrong_xy"
	if x_wrong:
		return "wrong_x"
	return "wrong_y"


func _result(accepted: bool, reason: String, feedback: Dictionary) -> Dictionary:
	return {"accepted": accepted, "reason": reason, "feedback": feedback, "progress": _progress}


## Data for the journal diagram: public terms and empty answer slots.
## The resultant is never part of the payload, solved or not.
func diagram() -> Dictionary:
	var arrows: Array = []
	for i in _terms.size():
		arrows.append({
			"index": i,
			"x": _terms[i].x,
			"y": _terms[i].y,
			"label": "(%d, %d)" % [_terms[i].x, _terms[i].y],
		})
	return {
		"kind": "vector_sum",
		"terms": arrows,
		"solved": _progress == 1,
		"slots": ["x", "y"],
	}


func to_dict() -> Dictionary:
	return {PROGRESS_KEY: _progress}


## Mirror the legacy stage-state parse: only the value 1 counts as solved.
func from_dict(data: Dictionary) -> bool:
	if not data.has(PROGRESS_KEY):
		return false
	_progress = 1 if int(data[PROGRESS_KEY]) == 1 else 0
	return true

extends RefCounted
## Pure state for the Pelabuhan Titik harbor chart (dot product).
##
## Legacy contract (data/legacy/v1/quests.json -> harbor_chart):
## - terms (3,-1) and (2,4); the accepted answer is their dot product
## - chart: not in battle, not solved yet, near Kapten Perahu
## - report: not in battle, not claimed yet, enemy 0 of map 7 cleared,
##   near Kapten Perahu; grants 30 coins once
##
## The expected dot product is never returned: feedback is a status string.
##
## Port ke Rust (gdext): instance ini memegang VvHarborChart bila ekstensi
## dimuat; jika tidak, metode jatuh ke implementasi GDScript asli (_gd).

const MathRules = preload("res://core/math_model/math_rules.gd")
const AnswerCheck = preload("res://core/math_model/answer_check.gd")
const RustBridge = preload("res://core/rust_bridge.gd")

const MAP_INDEX := 7
const REWARD_COINS := 30
const ENEMY_INDEX := 0
const LEGACY_TERMS: Array[Vector2i] = [Vector2i(3, -1), Vector2i(2, 4)]

var _terms: Array[Vector2i] = []
var _chart := false
var _report := false
var _enemy_cleared := false
var _rust: Object = null


func _init(terms: Array = LEGACY_TERMS) -> void:
	setup(terms)


func setup(terms: Array) -> void:
	_terms.clear()
	for term in terms:
		_terms.append(MathRules.to_vec2i(term))
	_rust = null
	if ClassDB.class_exists("VvHarborChart"):
		_rust = ClassDB.class_call_static("VvHarborChart", "create", RustBridge.plain(_terms))


func terms() -> Array:
	if _rust != null:
		return _rust.call("terms")
	return _gd_terms()


func chart_solved() -> bool:
	if _rust != null:
		return _rust.call("chart_solved")
	return _gd_chart_solved()


func report_claimed() -> bool:
	if _rust != null:
		return _rust.call("report_claimed")
	return _gd_report_claimed()


func enemy_cleared() -> bool:
	if _rust != null:
		return _rust.call("enemy_cleared")
	return _gd_enemy_cleared()


## Set when enemy 0 of Pelabuhan Titik is defeated (cleared_enemies[7][0]).
func mark_enemy_cleared() -> void:
	if _rust != null:
		_rust.call("mark_enemy_cleared")
		return
	_gd_mark_enemy_cleared()


## Submit the dot product. Returns {"accepted", "reason", "feedback", "progress"};
## reason is "ok", "in_battle", "already_solved", "not_near", "invalid_terms"
## or "wrong".
func solve_chart(answer: int, near_captain: bool, in_battle: bool) -> Dictionary:
	if _rust != null:
		return _rust.call("solve_chart", answer, near_captain, in_battle)
	return _gd_solve_chart(answer, near_captain, in_battle)


func can_report(near_captain: bool, in_battle: bool) -> bool:
	if _rust != null:
		return _rust.call("can_report", near_captain, in_battle)
	return _gd_can_report(near_captain, in_battle)


## Hand the chart in to the captain. Returns {"accepted", "reason",
## "reward_coins", "progress"}; the 30 coins are only paid once.
func report(near_captain: bool, in_battle: bool) -> Dictionary:
	if _rust != null:
		return _rust.call("report", near_captain, in_battle)
	return _gd_report(near_captain, in_battle)


## Data for the chart diagram: the public terms and progress, never the answer.
func diagram() -> Dictionary:
	if _rust != null:
		return _rust.call("diagram")
	return _gd_diagram()


func to_dict() -> Dictionary:
	if _rust != null:
		return _rust.call("to_dict")
	return _gd_to_dict()


## Mirror the legacy stage-state parse: only the value 1 is true.
func from_dict(data: Dictionary) -> bool:
	if _rust != null:
		return _rust.call("from_dict", data)
	return _gd_from_dict(data)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_terms() -> Array:
	return _terms.duplicate()


func _gd_chart_solved() -> bool:
	return _chart


func _gd_report_claimed() -> bool:
	return _report


func _gd_enemy_cleared() -> bool:
	return _enemy_cleared


func _gd_mark_enemy_cleared() -> void:
	_enemy_cleared = true


func _gd_solve_chart(answer: int, near_captain: bool, in_battle: bool) -> Dictionary:
	if in_battle:
		return _gd_chart_result(false, "in_battle")
	if _chart:
		return _gd_chart_result(false, "already_solved")
	if not near_captain:
		return _gd_chart_result(false, "not_near")
	if _terms.size() != 2:
		return _gd_chart_result(false, "invalid_terms")
	var feedback := AnswerCheck.check_dot(_terms[0], _terms[1], answer)
	if not bool(feedback["accepted"]):
		return _gd_chart_result(false, "wrong", feedback)
	_chart = true
	return _gd_chart_result(true, "ok", feedback)


func _gd_chart_result(accepted: bool, reason: String, feedback: Dictionary = {}) -> Dictionary:
	return {"accepted": accepted, "reason": reason, "feedback": feedback, "progress": to_dict()}


func _gd_can_report(near_captain: bool, in_battle: bool) -> bool:
	return not in_battle and not _report and _enemy_cleared and near_captain


func _gd_report(near_captain: bool, in_battle: bool) -> Dictionary:
	if in_battle:
		return _gd_report_result(false, "in_battle")
	if _report:
		return _gd_report_result(false, "already_claimed")
	if not _enemy_cleared:
		return _gd_report_result(false, "enemy_not_cleared")
	if not near_captain:
		return _gd_report_result(false, "not_near")
	_report = true
	return _gd_report_result(true, "ok", REWARD_COINS)


func _gd_report_result(accepted: bool, reason: String, reward: int = 0) -> Dictionary:
	return {"accepted": accepted, "reason": reason, "reward_coins": reward, "progress": to_dict()}


func _gd_diagram() -> Dictionary:
	var arrows: Array = []
	for i in _terms.size():
		arrows.append({
			"index": i,
			"x": _terms[i].x,
			"y": _terms[i].y,
			"label": "(%d, %d)" % [_terms[i].x, _terms[i].y],
		})
	return {
		"kind": "dot_product",
		"terms": arrows,
		"answer_slot": "scalar",
		"chart_solved": _chart,
		"report_claimed": _report,
	}


func _gd_to_dict() -> Dictionary:
	return {"chart": 1 if _chart else 0, "report": 1 if _report else 0}


func _gd_from_dict(data: Dictionary) -> bool:
	if not data.has("chart") and not data.has("report"):
		return false
	_chart = int(data.get("chart", 0)) == 1
	_report = int(data.get("report", 0)) == 1
	return true
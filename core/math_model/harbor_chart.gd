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

const MathRules = preload("res://core/math_model/math_rules.gd")
const AnswerCheck = preload("res://core/math_model/answer_check.gd")

const MAP_INDEX := 7
const REWARD_COINS := 30
const ENEMY_INDEX := 0
const LEGACY_TERMS: Array[Vector2i] = [Vector2i(3, -1), Vector2i(2, 4)]

var _terms: Array[Vector2i] = []
var _chart := false
var _report := false
var _enemy_cleared := false


func _init(terms: Array = LEGACY_TERMS) -> void:
	setup(terms)


func setup(terms: Array) -> void:
	_terms.clear()
	for term in terms:
		_terms.append(MathRules.to_vec2i(term))


func terms() -> Array:
	return _terms.duplicate()


func chart_solved() -> bool:
	return _chart


func report_claimed() -> bool:
	return _report


func enemy_cleared() -> bool:
	return _enemy_cleared


## Set when enemy 0 of Pelabuhan Titik is defeated (cleared_enemies[7][0]).
func mark_enemy_cleared() -> void:
	_enemy_cleared = true


## Submit the dot product. Returns {"accepted", "reason", "feedback", "progress"};
## reason is "ok", "in_battle", "already_solved", "not_near", "invalid_terms"
## or "wrong".
func solve_chart(answer: int, near_captain: bool, in_battle: bool) -> Dictionary:
	if in_battle:
		return _chart_result(false, "in_battle")
	if _chart:
		return _chart_result(false, "already_solved")
	if not near_captain:
		return _chart_result(false, "not_near")
	if _terms.size() != 2:
		return _chart_result(false, "invalid_terms")
	var feedback := AnswerCheck.check_dot(_terms[0], _terms[1], answer)
	if not bool(feedback["accepted"]):
		return _chart_result(false, "wrong", feedback)
	_chart = true
	return _chart_result(true, "ok", feedback)


func _chart_result(accepted: bool, reason: String, feedback: Dictionary = {}) -> Dictionary:
	return {"accepted": accepted, "reason": reason, "feedback": feedback, "progress": to_dict()}


func can_report(near_captain: bool, in_battle: bool) -> bool:
	return not in_battle and not _report and _enemy_cleared and near_captain


## Hand the chart in to the captain. Returns {"accepted", "reason",
## "reward_coins", "progress"}; the 30 coins are only paid once.
func report(near_captain: bool, in_battle: bool) -> Dictionary:
	if in_battle:
		return _report_result(false, "in_battle")
	if _report:
		return _report_result(false, "already_claimed")
	if not _enemy_cleared:
		return _report_result(false, "enemy_not_cleared")
	if not near_captain:
		return _report_result(false, "not_near")
	_report = true
	return _report_result(true, "ok", REWARD_COINS)


func _report_result(accepted: bool, reason: String, reward: int = 0) -> Dictionary:
	return {"accepted": accepted, "reason": reason, "reward_coins": reward, "progress": to_dict()}


## Data for the chart diagram: the public terms and progress, never the answer.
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
		"kind": "dot_product",
		"terms": arrows,
		"answer_slot": "scalar",
		"chart_solved": _chart,
		"report_claimed": _report,
	}


func to_dict() -> Dictionary:
	return {"chart": 1 if _chart else 0, "report": 1 if _report else 0}


## Mirror the legacy stage-state parse: only the value 1 is true.
func from_dict(data: Dictionary) -> bool:
	if not data.has("chart") and not data.has("report"):
		return false
	_chart = int(data.get("chart", 0)) == 1
	_report = int(data.get("report", 0)) == 1
	return true

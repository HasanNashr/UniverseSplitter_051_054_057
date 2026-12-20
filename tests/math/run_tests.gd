extends SceneTree
## Headless test suite for the Phase 7 math parity models.
##
## Run:
##   godot --headless --path . -s tests/math/run_tests.gd
##
## Covers the legacy math contract (formulas.json + quests.json): integer
## vector addition and dot product, the linalg float rules, component-wise
## answer checking that never leaks the expected result, the Menara Prisma
## vector gate, the Hutan currents, the Pelabuhan harbor chart and their
## save/reload persistence.

const MathRules = preload("res://core/math_model/math_rules.gd")
const AnswerCheck = preload("res://core/math_model/answer_check.gd")
const VectorGate = preload("res://core/math_model/vector_gate.gd")
const ForestCurrent = preload("res://core/math_model/forest_current.gd")
const HarborChart = preload("res://core/math_model/harbor_chart.gd")
const BasisBridge = preload("res://core/math_model/basis_bridge.gd")
const MarkovChain = preload("res://core/math_model/markov_chain.gd")
const WeatherChain = preload("res://core/math_model/weather_chain.gd")
const RustBridge = preload("res://core/rust_bridge.gd")

const QUESTS_PATH := "res://data/legacy/v1/quests.json"
const FORMULAS_PATH := "res://data/legacy/v1/formulas.json"

const ANSWER_KEYS: Array[String] = [
	"answer", "expected", "result", "resultant", "solution", "target",
]

var passed := 0
var failed := 0
var _current := ""
var _quests: Dictionary = {}
var _formulas: Dictionary = {}


func _init() -> void:
	_quests = _load_json(QUESTS_PATH)
	_formulas = _load_json(FORMULAS_PATH)
	_test_legacy_goldens()
	_test_vector_rules()
	_test_float_rules()
	_test_component_check()
	_test_answer_parsing()
	_test_vector_gate()
	_test_forest_current()
	_test_harbor_chart()
	_test_basis_bridge()
	_test_markov_chain()
	_test_weather_chain()
	_test_persistence()
	_test_no_answer_leak()
	print("")
	print("MATH TESTS: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _begin(name: String) -> void:
	_current = name


func _check(cond: bool, what: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("FAIL [%s] %s" % [_current, what])


func _check_eq(actual: Variant, expected: Variant, what: String) -> void:
	_check(_same(actual, expected), "%s: actual=%s expected=%s" % [what, str(actual), str(expected)])


func _check_near(actual: float, expected: float, tol: float, what: String) -> void:
	_check(absf(actual - expected) <= tol, "%s: actual=%f expected=%f tol=%f" % [what, actual, expected, tol])


func _same(a: Variant, b: Variant) -> bool:
	if ClassDB.class_exists("VvMathRunTests"):
		return ClassDB.class_call_static("VvMathRunTests", "same", a, b)
	return _gd_same(a, b)


func _gd_same(a: Variant, b: Variant) -> bool:
	if a is Array and b is Array:
		var aa: Array = a as Array
		var bb: Array = b as Array
		if aa.size() != bb.size():
			return false
		for i in aa.size():
			if not _gd_same(aa[i], bb[i]):
				return false
		return true
	return a == b


func _load_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	push_error("cannot read " + path)
	return {}


func _to_vec2i_array(values: Array) -> Array:
	var out: Array = []
	for value in values:
		out.append(MathRules.to_vec2i(value))
	return out


func _sorted_keys(data: Dictionary) -> Array:
	if ClassDB.class_exists("VvMathRunTests"):
		return ClassDB.class_call_static("VvMathRunTests", "sorted_keys", data)
	return _gd_sorted_keys(data)


func _gd_sorted_keys(data: Dictionary) -> Array:
	var keys := data.keys()
	keys.sort()
	return keys


func _has_forbidden_key(value: Variant, forbidden: Array) -> bool:
	if ClassDB.class_exists("VvMathRunTests"):
		return ClassDB.class_call_static("VvMathRunTests", "has_forbidden_key", value, RustBridge.plain(forbidden))
	return _gd_has_forbidden_key(value, forbidden)


func _gd_has_forbidden_key(value: Variant, forbidden: Array) -> bool:
	if value is Dictionary:
		var dict: Dictionary = value as Dictionary
		for key in dict:
			if forbidden.has(str(key)):
				return true
			if _gd_has_forbidden_key(dict[key], forbidden):
				return true
	elif value is Array:
		for item in value:
			if _gd_has_forbidden_key(item, forbidden):
				return true
	return false


func _values_are_text_or_bool(data: Dictionary) -> bool:
	if ClassDB.class_exists("VvMathRunTests"):
		return ClassDB.class_call_static("VvMathRunTests", "values_are_text_or_bool", data)
	return _gd_values_are_text_or_bool(data)


func _gd_values_are_text_or_bool(data: Dictionary) -> bool:
	for key in data:
		var value: Variant = data[key]
		if not (value is String or value is bool):
			return false
	return true


# --- 1. Legacy contract goldens -----------------------------------------

func _test_legacy_goldens() -> void:
	_begin("legacy-goldens")
	var gate_data: Dictionary = _quests.get("vector_gate", {})
	_check(not gate_data.is_empty(), "quests.json has the vector gate contract")
	var gate := VectorGate.new()
	_check_eq(gate.terms(), _to_vec2i_array(gate_data.get("terms", [])), "vector gate terms match legacy")
	_check_eq(MathRules.add_terms(gate_data.get("terms", [])), MathRules.to_vec2i(gate_data.get("resultant", [])), "legacy resultant equals the term sum")
	_check_eq(VectorGate.PROGRESS_KEY, str(gate_data.get("progress_key", "")), "vg progress key")
	_check_eq(VectorGate.GATE_ID, int(gate_data.get("gate_id", -1)), "vector gate id")
	_check_eq(VectorGate.MAP_INDEX, int(gate_data.get("map", -1)), "vector gate map")
	_check_eq(VectorGate.SIGN_TILE, MathRules.to_vec2i(gate_data.get("sign_tile", [])), "vector gate sign tile")

	var fc_data: Dictionary = _quests.get("forest_current", {})
	var fc := ForestCurrent.new()
	_check_eq(fc.currents(), _to_vec2i_array(fc_data.get("currents", [])), "forest currents match legacy")
	_check_eq(ForestCurrent.PROGRESS_KEY, str(fc_data.get("progress_key", "")), "fc progress key")
	_check_eq(ForestCurrent.MAP_INDEX, int(fc_data.get("map", -1)), "forest map")
	_check_eq(ForestCurrent.SIGN_TILE, MathRules.to_vec2i(fc_data.get("sign_tile", [])), "forest sign tile")
	_check_eq(ForestCurrent.POND_TILE, MathRules.to_vec2i(fc_data.get("pond_tile", [])), "forest pond tile")
	_check_eq(ForestCurrent.HINT_DELTA, MathRules.to_vec2i(fc_data.get("hint_delta", [])), "forest hint delta")
	_check_eq(ForestCurrent.REWARD_COINS, int(fc_data.get("reward_coins", -1)), "forest reward")
	_check_eq(ForestCurrent.SIGN_TILE + ForestCurrent.HINT_DELTA, ForestCurrent.POND_TILE, "sign + hint points at the pond")
	var legacy_target := MathRules.to_vec2i(fc_data.get("target", []))
	var matching_pair: Array = []
	for i in 3:
		for j in range(i + 1, 3):
			if fc.currents()[i] + fc.currents()[j] == legacy_target:
				matching_pair = [i, j]
	_check_eq(matching_pair, [0, 1], "legacy target is the sum of currents 0+1")

	var hb_data: Dictionary = _quests.get("harbor_chart", {})
	var hb := HarborChart.new()
	_check_eq(hb.terms(), _to_vec2i_array(hb_data.get("terms", [])), "harbor terms match legacy")
	_check_eq(str(hb_data.get("operation", "")), "dot", "harbor operation is dot")
	_check_eq(str(hb_data.get("npc", "")), "Kapten Perahu", "harbor puzzle belongs to the captain")
	_check_eq(int(hb_data.get("answer", 0)), MathRules.dot_i(hb.terms()[0], hb.terms()[1]), "harbor legacy answer equals the dot product")
	_check_eq(HarborChart.REWARD_COINS, int(hb_data.get("reward_coins", -1)), "harbor reward")

	var math_ids: Array = []
	for rule in _formulas.get("math", []):
		math_ids.append(str((rule as Dictionary).get("id", "")))
	_check_eq(math_ids, ["math.dot", "math.norm", "math.normalize", "math.project_onto", "math.slide_along_wall"], "formulas.json math rules are all modelled")


# --- 2. Integer vector rules ---------------------------------------------

func _test_vector_rules() -> void:
	_begin("vector-rules")
	_check_eq(MathRules.to_vec2i([2, -1]), Vector2i(2, -1), "array to vector")
	_check_eq(MathRules.to_vec2i(Vector2(3.9, -2.2)), Vector2i(3, -2), "float vector truncates")
	_check_eq(MathRules.to_vec2i("nope"), Vector2i.ZERO, "invalid value is zero")
	_check_eq(MathRules.add_terms([]), Vector2i.ZERO, "empty sum")
	_check_eq(MathRules.add_terms([[2, -1], [3, 2], [-1, 4]]), Vector2i(4, 5), "legacy gate terms sum to (4,5)")
	_check_eq(MathRules.add_terms([Vector2i(1, 1), Vector2i(-1, -1)]), Vector2i.ZERO, "opposite vectors cancel")
	var typed_term: Array[int] = [2, -1]
	_check_eq(MathRules.add_terms([typed_term, Vector2i(3, 2)]), Vector2i(5, 1), "add_terms reads nested typed arrays")
	_check_eq(MathRules.dot_i(Vector2i(3, -1), Vector2i(2, 4)), 2, "(3,-1) dot (2,4) = 2")
	_check_eq(MathRules.dot_i(Vector2i(2, 0), Vector2i(0, 1)), 0, "orthogonal currents have zero dot")
	_check_eq(MathRules.dot_i(Vector2i(-1, 4), Vector2i(3, 2)), 5, "dot with a negative component")
	_check_eq(MathRules.dot_i(Vector2i.ZERO, Vector2i(7, 9)), 0, "zero dot")


# --- 3. Float linalg rules ------------------------------------------------

func _test_float_rules() -> void:
	_begin("float-rules")
	_check_near(MathRules.dot(Vector2(3, 4), Vector2(1, 2)), 11.0, 0.000001, "dot float")
	_check_near(MathRules.norm(Vector2(3, 4)), 5.0, 0.000001, "norm 3-4-5")
	_check_near(MathRules.norm(Vector2.ZERO), 0.0, 0.000001, "norm zero")
	var n := MathRules.normalize(Vector2(3, 4))
	_check_near(n.x, 0.6, 0.000001, "normalize x")
	_check_near(n.y, 0.8, 0.000001, "normalize y")
	_check_eq(MathRules.normalize(Vector2.ZERO), Vector2.ZERO, "normalize zero")
	_check_eq(MathRules.normalize(Vector2(1e-7, 0)), Vector2.ZERO, "normalize below epsilon")
	var p := MathRules.project_onto(Vector2(2, 3), Vector2(1, 1))
	_check_near(p.x, 2.5, 0.000001, "project onto x")
	_check_near(p.y, 2.5, 0.000001, "project onto y")
	_check_eq(MathRules.project_onto(Vector2(1, 2), Vector2.ZERO), Vector2.ZERO, "project onto zero")
	_check_eq(MathRules.project_onto(Vector2(1, 2), Vector2(1e-7, 0)), Vector2.ZERO, "project below epsilon")
	var s := MathRules.slide_along_wall(Vector2(2, 3), Vector2(0, 1))
	_check_near(s.x, 2.0, 0.000001, "slide keeps the tangent")
	_check_near(s.y, 0.0, 0.000001, "slide removes the normal")
	_check(MathRules.in_cone(Vector2(1, 0), Vector2(1, 0), 60.0), "target ahead is in the cone")
	_check(MathRules.in_cone(Vector2(cos(deg_to_rad(20.0)), sin(deg_to_rad(20.0))), Vector2(1, 0), 60.0), "20 degrees is inside")
	_check(not MathRules.in_cone(Vector2(cos(deg_to_rad(40.0)), sin(deg_to_rad(40.0))), Vector2(1, 0), 60.0), "40 degrees is outside")
	_check(not MathRules.in_cone(Vector2(-1, 0), Vector2(1, 0), 60.0), "behind is outside")


# --- 4. Component-wise checking -----------------------------------------

func _test_component_check() -> void:
	_begin("component-check")
	var terms: Array = _to_vec2i_array((_quests["vector_gate"] as Dictionary)["terms"])
	var wrong_x := AnswerCheck.check_vector_sum(terms, Vector2i(0, 5))
	_check_eq(str(wrong_x["x"]), AnswerCheck.STATUS_WRONG, "wrong X is flagged")
	_check_eq(str(wrong_x["y"]), AnswerCheck.STATUS_CORRECT, "wrong X keeps Y correct")
	_check(not bool(wrong_x["accepted"]), "wrong X is rejected")
	var wrong_y := AnswerCheck.check_vector_sum(terms, Vector2i(4, 0))
	_check_eq(str(wrong_y["x"]), AnswerCheck.STATUS_CORRECT, "wrong Y keeps X correct")
	_check_eq(str(wrong_y["y"]), AnswerCheck.STATUS_WRONG, "wrong Y is flagged")
	_check(not bool(wrong_y["accepted"]), "wrong Y is rejected")
	var both := AnswerCheck.check_vector_sum(terms, Vector2i(0, 0))
	_check_eq(str(both["x"]), AnswerCheck.STATUS_WRONG, "both wrong: X")
	_check_eq(str(both["y"]), AnswerCheck.STATUS_WRONG, "both wrong: Y")
	_check(not bool(both["accepted"]), "both wrong is rejected")
	var near_miss := AnswerCheck.check_vector_sum(terms, Vector2i(5, 4))
	_check(not bool(near_miss["accepted"]), "swapped components rejected")
	var right := AnswerCheck.check_vector_sum(terms, Vector2i(4, 5))
	_check_eq(str(right["x"]), AnswerCheck.STATUS_CORRECT, "correct X")
	_check_eq(str(right["y"]), AnswerCheck.STATUS_CORRECT, "correct Y")
	_check(bool(right["accepted"]), "correct answer accepted")
	_check_eq(_sorted_keys(right), ["accepted", "x", "y"], "vector feedback shape")
	for feedback in [wrong_x, wrong_y, both, right]:
		_check(_values_are_text_or_bool(feedback as Dictionary), "feedback carries no numbers")
	var harbor_terms: Array = _to_vec2i_array((_quests["harbor_chart"] as Dictionary)["terms"])
	var dot_right := AnswerCheck.check_dot(harbor_terms[0], harbor_terms[1], 2)
	_check(bool(dot_right["accepted"]), "dot answer 2 accepted")
	_check_eq(str(dot_right["status"]), AnswerCheck.STATUS_CORRECT, "dot correct status")
	for wrong in [1, 3, 0, -2]:
		var dot_wrong := AnswerCheck.check_dot(harbor_terms[0], harbor_terms[1], wrong)
		_check(not bool(dot_wrong["accepted"]), "dot answer %d rejected" % wrong)
		_check_eq(str(dot_wrong["status"]), AnswerCheck.STATUS_WRONG, "dot wrong status")
		_check(_values_are_text_or_bool(dot_wrong), "dot feedback carries no numbers")


# --- 5. Answer parsing ---------------------------------------------------

func _test_answer_parsing() -> void:
	_begin("answer-parsing")
	_check(not bool(AnswerCheck.parse_int("")["valid"]), "blank is invalid")
	_check(not bool(AnswerCheck.parse_int("   ")["valid"]), "spaces are invalid")
	_check(not bool(AnswerCheck.parse_int("4x")["valid"]), "non-numeric is invalid")
	_check_eq(int(AnswerCheck.parse_int(" -12 ")["value"]), -12, "negative integer parses")
	_check_eq(int(AnswerCheck.parse_int("7")["value"]), 7, "integer parses")
	_check(not bool(AnswerCheck.parse_vector("4", "")["valid"]), "blank Y rejects the pair")
	_check(not bool(AnswerCheck.parse_vector("", "5")["valid"]), "blank X rejects the pair")
	var pair := AnswerCheck.parse_vector("4", "5")
	_check(bool(pair["valid"]), "both components parse")
	_check_eq(pair["value"], Vector2i(4, 5), "parsed vector")


# --- 6. Vector gate ------------------------------------------------------

func _test_vector_gate() -> void:
	_begin("vector-gate")
	var gate := VectorGate.new()
	_check_eq(gate.progress_value(), 0, "starts at vg=0")
	_check(not gate.gate_open(5, 3), "gate closed at vg=0")
	var correct := MathRules.add_terms((_quests["vector_gate"] as Dictionary)["terms"])
	var far := gate.solve(correct, false)
	_check(not bool(far["accepted"]), "correct answer far from the sign is rejected")
	_check_eq(str(far["reason"]), "not_near", "far reason")
	_check_eq(gate.progress_value(), 0, "far solve keeps vg=0")
	var wrong_x := gate.solve(Vector2i(correct.x - 4, correct.y), true)
	_check_eq(str(wrong_x["reason"]), "wrong_x", "wrong X reason")
	_check_eq(str((wrong_x["feedback"] as Dictionary)["x"]), AnswerCheck.STATUS_WRONG, "wrong X feedback")
	_check(not bool(wrong_x["accepted"]) and gate.progress_value() == 0, "wrong X keeps the gate closed")
	var wrong_y := gate.solve(Vector2i(correct.x, correct.y - 5), true)
	_check_eq(str(wrong_y["reason"]), "wrong_y", "wrong Y reason")
	_check_eq(str((wrong_y["feedback"] as Dictionary)["y"]), AnswerCheck.STATUS_WRONG, "wrong Y feedback")
	var both := gate.solve(Vector2i(correct.x - 4, correct.y - 5), true)
	_check_eq(str(both["reason"]), "wrong_xy", "both wrong reason")
	_check(not bool(both["accepted"]) and gate.progress_value() == 0, "both wrong keeps the gate closed")
	var ok := gate.solve(correct, true)
	_check(bool(ok["accepted"]), "correct near the sign is accepted")
	_check_eq(str(ok["reason"]), "ok", "accepted reason")
	_check_eq(gate.progress_value(), 1, "vg=1 after solving")
	_check(gate.gate_open(5, 3), "gate opens on map 5 gate 3")
	_check(not gate.gate_open(4, 3), "gate stays closed on another map")
	_check(not gate.gate_open(5, 2), "gate stays closed for another gate id")
	var again := gate.solve(correct, true)
	_check(not bool(again["accepted"]), "solving twice is rejected")
	_check_eq(str(again["reason"]), "already_solved", "second solve reason")
	_check_eq(gate.progress_value(), 1, "vg stays 1")


# --- 7. Forest currents --------------------------------------------------

func _test_forest_current() -> void:
	_begin("forest-current")
	var fc := ForestCurrent.new()
	_check_eq(fc.stage(), ForestCurrent.STAGE_LOCKED, "starts locked")
	var locked := fc.toggle(0)
	_check(not bool(locked["changed"]), "toggle is locked before reading the sign")
	_check_eq(str(locked["reason"]), "locked", "locked toggle reason")
	_check(not bool(fc.try_sum()["tried"]), "try is locked before reading the sign")
	_check_eq(fc.read_sign(), ForestCurrent.STAGE_ACTIVE, "reading the sign activates")
	_check_eq(fc.read_sign(), ForestCurrent.STAGE_ACTIVE, "reading again keeps fc=1")
	_check(bool(fc.toggle(0)["changed"]), "select current 0")
	_check_eq(fc.selected_mask(), 0b001, "mask after one select")
	_check_eq(str(fc.toggle(0)["reason"]), "deselected", "toggle again deselects")
	_check_eq(fc.selected_mask(), 0, "mask after deselect")
	fc.toggle(0)
	fc.toggle(1)
	var full := fc.toggle(2)
	_check(not bool(full["changed"]), "third current is rejected")
	_check_eq(str(full["reason"]), "full", "full reason")
	_check_eq(fc.selected_mask(), 0b011, "mask stays at two")
	fc.toggle(0)
	var one := fc.try_sum()
	_check(not bool(one["tried"]), "try needs two currents")
	_check_eq(str(one["reason"]), "need_two", "need_two reason")
	fc.toggle(2)
	var wrong := fc.try_sum()
	_check(bool(wrong["tried"]), "wrong pair is tried")
	_check(not bool(wrong["correct"]), "pair 1+2 is not the target")
	_check_eq(wrong["sum"], Vector2i(1, 2), "pair 1+2 sums to (1,2)")
	_check_eq(int(wrong["text_index"]), 0, "mask 0b110 uses text 0")
	_check_eq(wrong["preview_tile"], Vector2i(44, 21), "preview (44,21)")
	_check_eq(int(wrong["reward_coins"]), 0, "wrong is free")
	_check_eq(fc.stage(), ForestCurrent.STAGE_ACTIVE, "wrong keeps fc=1")
	_check_eq(fc.selected_mask(), 0, "wrong clears the selection")
	fc.toggle(0)
	fc.toggle(2)
	var wrong2 := fc.try_sum()
	_check(not bool(wrong2["correct"]), "pair 0+2 is not the target")
	_check_eq(int(wrong2["text_index"]), 1, "mask 0b101 uses text 1")
	_check_eq(wrong2["preview_tile"], Vector2i(46, 20), "preview (46,20)")
	fc.toggle(0)
	fc.toggle(1)
	var right := fc.try_sum()
	_check(bool(right["correct"]), "pair 0+1 hits the target")
	_check_eq(int(right["text_index"]), 2, "mask 0b011 uses text 2")
	_check_eq(right["preview_tile"], Vector2i(45, 20), "preview (45,20) at the pond edge")
	_check_eq(int(right["reward_coins"]), ForestCurrent.REWARD_COINS, "correct grants 20")
	_check_eq(fc.stage(), ForestCurrent.STAGE_DONE, "correct sets fc=2")
	var again := fc.try_sum()
	_check(not bool(again["tried"]), "no second try after done")
	_check_eq(int(again["reward_coins"]), 0, "no second reward")
	_check_eq(str(fc.toggle(0)["reason"]), "locked", "toggle is locked at fc=2")
	_check_eq(ForestCurrent.text_index_for_mask(0b110), 0, "text mask 0b110 -> 0")
	_check_eq(ForestCurrent.text_index_for_mask(0b101), 1, "text mask 0b101 -> 1")
	_check_eq(ForestCurrent.text_index_for_mask(0b011), 2, "text mask 0b011 -> 2")
	var texts: Array = (_quests["forest_current"] as Dictionary)["try_texts"]
	_check(str(texts[0]).contains("= (1,2)"), "legacy text 0 matches pair 1+2")
	_check(str(texts[1]).contains("= (3,1)"), "legacy text 1 matches pair 0+2")
	_check(str(texts[2]).contains("= (2,1)"), "legacy text 2 matches pair 0+1")


# --- 8. Harbor chart -----------------------------------------------------

func _test_harbor_chart() -> void:
	_begin("harbor-chart")
	var hb := HarborChart.new()
	var answer := int((_quests["harbor_chart"] as Dictionary)["answer"])
	_check(not bool(hb.solve_chart(answer, false, false)["accepted"]), "chart needs the captain")
	_check_eq(str(hb.solve_chart(answer, true, true)["reason"]), "in_battle", "no chart in battle")
	var wrong := hb.solve_chart(answer + 1, true, false)
	_check(not bool(wrong["accepted"]), "wrong dot is rejected")
	_check_eq(str(wrong["reason"]), "wrong", "wrong dot reason")
	_check(not hb.chart_solved(), "wrong keeps the chart unsolved")
	var ok := hb.solve_chart(answer, true, false)
	_check(bool(ok["accepted"]), "legacy dot answer accepted near the captain")
	_check(hb.chart_solved(), "chart solved")
	_check_eq(str(hb.solve_chart(answer, true, false)["reason"]), "already_solved", "chart is solved once")
	var early := hb.report(true, false)
	_check(not bool(early["accepted"]), "report needs the cleared enemy")
	_check_eq(str(early["reason"]), "enemy_not_cleared", "enemy prerequisite reason")
	_check_eq(str(hb.report(true, true)["reason"]), "in_battle", "no report in battle")
	hb.mark_enemy_cleared()
	_check_eq(str(hb.report(false, false)["reason"]), "not_near", "report needs the captain")
	_check(hb.can_report(true, false), "can report after the enemy is cleared near the captain")
	_check(not hb.can_report(false, false), "cannot report away from the captain")
	_check(not hb.can_report(true, true), "cannot report in battle")
	var rep := hb.report(true, false)
	_check(bool(rep["accepted"]), "report accepted")
	_check_eq(int(rep["reward_coins"]), HarborChart.REWARD_COINS, "report pays 30")
	var rep2 := hb.report(true, false)
	_check(not bool(rep2["accepted"]), "report is claimed once")
	_check_eq(int(rep2["reward_coins"]), 0, "no second reward")
	_check(hb.report_claimed(), "report claimed")


# --- 9. Basis bridge (Bab 4) ---------------------------------------------

func _test_basis_bridge() -> void:
	_begin("basis-bridge")
	# Determinant / span rules on the authored A-D vectors.
	_check_near(BasisBridge.determinant(Vector2(1, 2), Vector2(2, 4)), 0.0, 1e-9, "det(A,B) = 0")
	_check(not BasisBridge.spans_plane(Vector2(1, 2), Vector2(2, 4)), "A and B do not span R^2")
	_check_near(BasisBridge.determinant(Vector2(1, 1), Vector2(1, -1)), -2.0, 1e-9, "det(C,D) = -2")
	_check(BasisBridge.spans_plane(Vector2(1, 1), Vector2(1, -1)), "C and D span R^2")
	_check(BasisBridge.spans_plane(Vector2(1, 2), Vector2(1, -1)), "A and D span R^2")
	var c: Variant = BasisBridge.coordinates_in_basis(Vector2(1, 1), Vector2(1, -1), Vector2(4, 2))
	_check(c is Vector2, "coordinates exist for a basis")
	if c is Vector2:
		_check_near((c as Vector2).x, 3.0, 1e-6, "c1 = 3")
		_check_near((c as Vector2).y, 1.0, 1e-6, "c2 = 1")
	var swapped: Variant = BasisBridge.coordinates_in_basis(Vector2(1, -1), Vector2(1, 1), Vector2(4, 2))
	if swapped is Vector2:
		_check_near((swapped as Vector2).x, 1.0, 1e-6, "swapped basis c1 = 1")
		_check_near((swapped as Vector2).y, 3.0, 1e-6, "swapped basis c2 = 3")
	else:
		_check(false, "swapped basis has coordinates")
	_check(BasisBridge.coordinates_in_basis(Vector2(1, 2), Vector2(2, 4), Vector2(4, 2)) == null,
		"dependent columns have no unique coordinates")

	# Pair selection rejects parallel vectors and keeps them for feedback.
	var bridge := BasisBridge.new()
	var dependent := bridge.select_pair(0, 1)
	_check(not bool(dependent.get("accepted", true)), "A + B rejected")
	_check_eq(str(dependent.get("reason", "")), "dependent", "dependent pair reason")
	_check_eq(bridge.pair_indices(), [0, 1], "dependent pair stays selected for inspection")
	_check_eq(str(bridge.select_pair(2, 2).get("reason", "")), "same_vector", "same vector rejected")
	_check_eq(str(bridge.select_pair(0, 9).get("reason", "")), "invalid", "out-of-range index rejected")
	var basis := bridge.select_pair(2, 3)
	_check(bool(basis.get("accepted", false)), "C + D accepted")
	_check_near(float(basis.get("determinant", 0.0)), -2.0, 1e-9, "pair determinant reported")
	_check_eq(bridge.pair_letters(), "C D", "pair letters")
	_check_eq(str(bridge.pair_status().get("reason", "")), "basis", "pair status names the basis")
	_check(bool(bridge.pair_status().get("span", false)), "pair status reports the span")

	# Coordinate submission.
	_check_eq(str(bridge.submit_coordinates(Vector2(3, 1), false).get("reason", "")), "not_near", "far coordinates rejected")
	_check_eq(str(bridge.submit_coordinates(Vector2(2, 1), true).get("reason", "")), "wrong_first", "wrong c1 flagged")
	_check_eq(str(bridge.submit_coordinates(Vector2(3, 0), true).get("reason", "")), "wrong_second", "wrong c2 flagged")
	_check_eq(str(bridge.submit_coordinates(Vector2(0, 0), true).get("reason", "")), "wrong_both", "both components flagged")
	var solved := bridge.submit_coordinates(Vector2(3, 1), true)
	_check(bool(solved.get("accepted", false)), "c = (3,1) opens the bridge")
	_check(bridge.is_open(), "bridge state is open")
	_check_eq(str(bridge.select_pair(2, 3).get("reason", "")), "already_open", "pair locked after solving")
	_check_eq(str(bridge.submit_coordinates(Vector2(3, 1), true).get("reason", "")), "already_open", "submit locked after solving")

	# No target coordinates leak in the diagram payload.
	var diagram := bridge.diagram()
	_check(not _has_forbidden_key(diagram, ANSWER_KEYS), "basis diagram has no coordinate answer")
	_check_eq((diagram["vectors"] as Array).size(), 4, "basis diagram has four candidate arrows")

	# Persistence: partial selection and the solved bit.
	var pair_saved := BasisBridge.new()
	pair_saved.select_pair(2, 3)
	_check_eq(pair_saved.to_dict(), {"basis_open": 0, "basis_pair": [2, 3]}, "basis save keys")
	var clearable := BasisBridge.new()
	clearable.select_pair(2, 3)
	clearable.clear_pair()
	_check_eq(clearable.pair_indices(), [], "clearing drops the pair")
	var pair_loaded := BasisBridge.new()
	_check(pair_loaded.from_dict(pair_saved.to_dict()), "basis pair from_dict accepts")
	_check_eq(pair_loaded.pair_indices(), [2, 3], "basis pair restored")
	var open_loaded := BasisBridge.new()
	_check(open_loaded.from_dict({"basis_open": 1, "basis_pair": [2, 3]}), "solved basis from_dict accepts")
	_check(open_loaded.is_open() and open_loaded.pair_indices().is_empty(), "solved basis clears the pair")
	var bad_loaded := BasisBridge.new()
	bad_loaded.from_dict({"basis_pair": [1]})
	_check_eq(bad_loaded.pair_indices(), [], "incomplete pair is dropped")


# --- 10. Markov chain (Bab 5) --------------------------------------------

func _test_markov_chain() -> void:
	_begin("markov")
	var matrix: Array = MarkovChain.ATTACK_DEFEND
	_check(MarkovChain.columns_sum_to_one(matrix), "stance matrix is column stochastic")
	# Vector2 is 32-bit in Godot, so the vector results are checked at 1e-6.
	var x1 := MarkovChain.advance(matrix, Vector2(1, 0))
	_check_near(x1.x, 0.8, 1e-6, "x(1) attack = 0.8")
	_check_near(x1.y, 0.2, 1e-6, "x(1) defend = 0.2")
	_check_near(x1.x + x1.y, 1.0, 1e-6, "x(1) sums to one")
	var x2 := MarkovChain.advance(matrix, x1)
	_check_near(x2.x, 0.7, 1e-6, "x(2) attack = 0.7")
	_check_near(x2.y, 0.3, 1e-6, "x(2) defend = 0.3")
	var pi := MarkovChain.stationary(matrix)
	_check_near(float(pi[0]), 0.6, 1e-6, "stationary attack = 0.6")
	_check_near(float(pi[1]), 0.4, 1e-6, "stationary defend = 0.4")
	_check_near(float(pi[0]) + float(pi[1]), 1.0, 1e-9, "stationary sums to one")
	_check_near(MarkovChain.distance(MarkovChain.advance_state(matrix, pi), pi), 0.0, 1e-6, "P pi = pi")
	_check_eq(MarkovChain.sample([0.8, 0.2], 0.0), 0, "roll 0 picks attack")
	_check_eq(MarkovChain.sample([0.8, 0.2], 0.79), 0, "roll 0.79 picks attack")
	_check_eq(MarkovChain.sample([0.8, 0.2], 0.81), 1, "roll 0.81 picks defend")
	_check_eq(MarkovChain.sample([0.8, 0.2], 0.999), 1, "roll 0.999 picks the last state")
	var bad: Array = [[0.5, 0.5], [0.2, 0.2]]
	_check(not MarkovChain.columns_sum_to_one(bad), "non-stochastic matrix rejected")
	_check_eq(MarkovChain.stationary(bad), [0.5, 0.5], "invalid matrix falls back to uniform")
	var integer_row: Array[int] = [0, 1]
	var float_row: Array[float] = [1.0, 0.0]
	var typed_matrix: Array = [integer_row, float_row]
	var integer_state: Array[int] = [1, 0]
	_check(MarkovChain.columns_sum_to_one(typed_matrix), "typed rows are column stochastic")
	_check_eq(MarkovChain.advance(typed_matrix, Vector2.RIGHT), Vector2.DOWN, "advance reads typed rows")
	_check_eq(MarkovChain.advance_state(typed_matrix, integer_state), [0.0, 1.0], "advance reads integer components")
	_check_eq(MarkovChain.as_vec2(integer_state), Vector2.RIGHT, "as_vec2 reads typed integer arrays")
	_check_eq(MarkovChain.sample(integer_state, 0.5), 0, "sample reads integer probabilities")
	_check_near(MarkovChain.distance(integer_state, [0, 1]), 2.0, 1e-6, "distance reads integer components")


# --- 11. Weather chain (Bab 5) -------------------------------------------

func _test_weather_chain() -> void:
	_begin("weather")
	_check(MarkovChain.columns_sum_to_one(WeatherChain.MATRIX), "weather matrix is column stochastic")
	_check_eq(WeatherChain.STATES.size(), 3, "three weather states")
	var odds := WeatherChain.next_odds(0)
	_check_near(float(odds[0]), 0.7, 1e-9, "clear to clear = 0.7")
	_check_near(float(odds[1]), 0.2, 1e-9, "clear to drizzle = 0.2")
	_check_near(float(odds[2]), 0.1, 1e-9, "clear to storm = 0.1")
	_check_eq(WeatherChain.next_index(0, 0.69), 0, "roll 0.69 stays clear")
	_check_eq(WeatherChain.next_index(0, 0.71), 1, "roll 0.71 turns to drizzle")
	_check_eq(WeatherChain.next_index(0, 0.91), 2, "roll 0.91 turns to storm")
	var pi := WeatherChain.stationary()
	_check_near(float(pi[0]), 22.0 / 47.0, 1e-5, "stationary clear")
	_check_near(float(pi[1]), 16.0 / 47.0, 1e-5, "stationary drizzle")
	_check_near(float(pi[2]), 9.0 / 47.0, 1e-5, "stationary storm")
	_check_near(MarkovChain.distance(MarkovChain.advance_state(WeatherChain.MATRIX, pi), pi), 0.0, 1e-5, "weather pi is a fixed point")
	_check_eq(WeatherChain.label(-1), "Cerah", "low state clamps to clear")
	_check_eq(WeatherChain.label(99), "Badai", "high state clamps to storm")


# --- 12. Save / reload ---------------------------------------------------

func _test_persistence() -> void:
	_begin("persistence")
	var gate := VectorGate.new()
	gate.solve(MathRules.add_terms((_quests["vector_gate"] as Dictionary)["terms"]), true)
	_check_eq(gate.to_dict(), {"vg": 1}, "vg save key")
	var gate2 := VectorGate.new()
	_check(gate2.from_dict(gate.to_dict()), "gate from_dict accepts")
	_check(gate2.is_solved(), "vg restored")
	_check(gate2.gate_open(5, 3), "restored gate opens")
	var gate3 := VectorGate.new()
	_check(not gate3.from_dict({}), "gate rejects an empty payload")
	gate3.from_dict({"vg": 2})
	_check_eq(gate3.progress_value(), 0, "vg=2 sanitizes to 0 like the save codec")
	gate3.from_dict({"vg": "1"})
	_check(gate3.is_solved(), "vg='1' from a raw save field is solved")

	var fc := ForestCurrent.new()
	fc.read_sign()
	fc.toggle(0)
	fc.toggle(1)
	fc.try_sum()
	_check_eq(fc.to_dict(), {"fc": 2}, "fc save key")
	var fc2 := ForestCurrent.new()
	_check(fc2.from_dict(fc.to_dict()), "forest from_dict accepts")
	_check_eq(fc2.stage(), ForestCurrent.STAGE_DONE, "fc restored")
	_check_eq(str(fc2.toggle(0)["reason"]), "locked", "restored fc=2 is done")
	fc2.from_dict({"fc": 9})
	_check_eq(fc2.stage(), ForestCurrent.STAGE_DONE, "fc=9 clamps to 2")
	fc2.from_dict({"fc": "1"})
	_check_eq(fc2.stage(), ForestCurrent.STAGE_ACTIVE, "fc='1' from a raw save field is active")

	var hb := HarborChart.new()
	hb.solve_chart(int((_quests["harbor_chart"] as Dictionary)["answer"]), true, false)
	hb.mark_enemy_cleared()
	hb.report(true, false)
	_check_eq(hb.to_dict(), {"chart": 1, "report": 1}, "harbor save keys")
	var hb2 := HarborChart.new()
	_check(hb2.from_dict(hb.to_dict()), "harbor from_dict accepts")
	_check(hb2.chart_solved() and hb2.report_claimed(), "harbor progress restored")
	hb2.from_dict({"chart": 2, "report": "x"})
	_check(not hb2.chart_solved() and not hb2.report_claimed(), "non-1 values sanitize to false")
	var hb3 := HarborChart.new([])
	_check_eq(str(hb3.solve_chart(0, true, false)["reason"]), "invalid_terms", "harbor needs two terms")


# --- 13. No answer leak --------------------------------------------------

func _test_no_answer_leak() -> void:
	_begin("no-leak")
	var gate := VectorGate.new()
	var gate_diagram := gate.diagram()
	_check_eq(_sorted_keys(gate_diagram), ["kind", "slots", "solved", "terms"], "gate diagram shape")
	_check(not _has_forbidden_key(gate_diagram, ANSWER_KEYS), "gate diagram has no answer key")
	_check_eq((gate_diagram["terms"] as Array).size(), 3, "gate diagram has three term arrows")
	gate.solve(MathRules.add_terms((_quests["vector_gate"] as Dictionary)["terms"]), true)
	_check(not _has_forbidden_key(gate.diagram(), ANSWER_KEYS), "solved gate diagram still has no result key")

	var fc := ForestCurrent.new()
	fc.read_sign()
	var fc_diagram := fc.diagram()
	_check_eq(_sorted_keys(fc_diagram), ["currents", "hint_delta", "kind", "map_index", "pond_tile", "preview_tile", "selected_mask", "stage"], "forest diagram shape")
	_check(not _has_forbidden_key(fc_diagram, ANSWER_KEYS), "forest diagram has no target key")
	_check_eq(fc_diagram["preview_tile"], [], "no preview before a pair is selected")
	fc.toggle(0)
	fc.toggle(1)
	_check_eq(fc.diagram()["preview_tile"], [45, 20], "preview for the selected pair")

	var hb := HarborChart.new()
	var hb_diagram := hb.diagram()
	_check_eq(_sorted_keys(hb_diagram), ["answer_slot", "chart_solved", "kind", "report_claimed", "terms"], "harbor diagram shape")
	_check(not _has_forbidden_key(hb_diagram, ANSWER_KEYS), "harbor diagram has no answer key")

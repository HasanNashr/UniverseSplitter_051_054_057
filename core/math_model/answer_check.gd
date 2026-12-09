extends RefCounted
## Component-wise answer checking that never returns the expected result.
##
## Feedback only says which submitted components are wrong (strings) or
## whether the answer was accepted (bool). It deliberately carries no number
## from the expected answer, so a UI cannot display the solution by accident.

const MathRules = preload("res://core/math_model/math_rules.gd")

const STATUS_CORRECT := "correct"
const STATUS_WRONG := "wrong"


## Parse one journal field. Blank or non-numeric text is rejected.
static func parse_int(text: String) -> Dictionary:
	var trimmed := text.strip_edges()
	if trimmed.is_empty() or not trimmed.is_valid_int():
		return {"valid": false, "value": 0}
	return {"valid": true, "value": trimmed.to_int()}


## Parse the X/Y pair of the vector-gate form.
static func parse_vector(text_x: String, text_y: String) -> Dictionary:
	var px := parse_int(text_x)
	var py := parse_int(text_y)
	return {
		"valid": bool(px["valid"]) and bool(py["valid"]),
		"value": Vector2i(int(px["value"]), int(py["value"])),
	}


## Per-component status for a submitted vector sum. The expected resultant is
## computed locally and never copied into the result.
static func check_vector_sum(terms: Array, answer: Vector2i) -> Dictionary:
	var expected := MathRules.add_terms(terms)
	var x_ok := answer.x == expected.x
	var y_ok := answer.y == expected.y
	return {
		"x": STATUS_CORRECT if x_ok else STATUS_WRONG,
		"y": STATUS_CORRECT if y_ok else STATUS_WRONG,
		"accepted": x_ok and y_ok,
	}


## Scalar status for a submitted dot product.
static func check_dot(a: Vector2i, b: Vector2i, answer: int) -> Dictionary:
	var accepted := MathRules.dot_i(a, b) == answer
	return {"status": STATUS_CORRECT if accepted else STATUS_WRONG, "accepted": accepted}

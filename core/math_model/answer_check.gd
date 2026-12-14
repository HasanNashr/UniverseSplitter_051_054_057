extends RefCounted
## Component-wise answer checking that never returns the expected result.
##
## Feedback only says which submitted components are wrong (strings) or
## whether the answer was accepted (bool). It deliberately carries no number
## from the expected answer, so a UI cannot display the solution by accident.
##
## Port ke Rust (gdext): fungsi publik di bawah memanggil VvAnswerCheck
## lewat ClassDB bila ekstensi dimuat; jika tidak, jatuh ke implementasi
## GDScript asli (akhiran _gd). Konstanta tetap hidup di file ini.

const MathRules = preload("res://core/math_model/math_rules.gd")
const RustBridge = preload("res://core/rust_bridge.gd")

const STATUS_CORRECT := "correct"
const STATUS_WRONG := "wrong"


## Parse one journal field. Blank or non-numeric text is rejected.
static func parse_int(text: String) -> Dictionary:
	if ClassDB.class_exists("VvAnswerCheck"):
		return ClassDB.class_call_static("VvAnswerCheck", "parse_int", text)
	return _gd_parse_int(text)


## Parse the X/Y pair of the vector-gate form.
static func parse_vector(text_x: String, text_y: String) -> Dictionary:
	if ClassDB.class_exists("VvAnswerCheck"):
		return ClassDB.class_call_static("VvAnswerCheck", "parse_vector", text_x, text_y)
	return _gd_parse_vector(text_x, text_y)


## Per-component status for a submitted vector sum. The expected resultant is
## computed locally and never copied into the result.
static func check_vector_sum(terms: Array, answer: Vector2i) -> Dictionary:
	if ClassDB.class_exists("VvAnswerCheck"):
		return ClassDB.class_call_static("VvAnswerCheck", "check_vector_sum", RustBridge.plain(terms), answer)
	return _gd_check_vector_sum(terms, answer)


## Scalar status for a submitted dot product.
static func check_dot(a: Vector2i, b: Vector2i, answer: int) -> Dictionary:
	if ClassDB.class_exists("VvAnswerCheck"):
		return ClassDB.class_call_static("VvAnswerCheck", "check_dot", a, b, answer)
	return _gd_check_dot(a, b, answer)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


static func _gd_parse_int(text: String) -> Dictionary:
	var trimmed := text.strip_edges()
	if trimmed.is_empty() or not trimmed.is_valid_int():
		return {"valid": false, "value": 0}
	return {"valid": true, "value": trimmed.to_int()}


static func _gd_parse_vector(text_x: String, text_y: String) -> Dictionary:
	var px := _gd_parse_int(text_x)
	var py := _gd_parse_int(text_y)
	return {
		"valid": bool(px["valid"]) and bool(py["valid"]),
		"value": Vector2i(int(px["value"]), int(py["value"])),
	}


static func _gd_check_vector_sum(terms: Array, answer: Vector2i) -> Dictionary:
	var expected := MathRules.add_terms(terms)
	var x_ok := answer.x == expected.x
	var y_ok := answer.y == expected.y
	return {
		"x": STATUS_CORRECT if x_ok else STATUS_WRONG,
		"y": STATUS_CORRECT if y_ok else STATUS_WRONG,
		"accepted": x_ok and y_ok,
	}


static func _gd_check_dot(a: Vector2i, b: Vector2i, answer: int) -> Dictionary:
	var accepted := MathRules.dot_i(a, b) == answer
	return {"status": STATUS_CORRECT if accepted else STATUS_WRONG, "accepted": accepted}
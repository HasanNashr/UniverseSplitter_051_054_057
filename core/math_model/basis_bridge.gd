extends RefCounted
## Bab 4 - Ruang Vektor Umum: determinant, span and coordinates in a basis.
##
## Pure model for the Hutan bridge. The player picks two candidate vectors (the
## columns of B = [a b]); a parallel pair must be rejected with |det| ~ 0, an
## independent pair forms a basis. Then the player types the coordinates c of the
## target t and B c = t is solved with Cramer's rule. Nothing here touches the
## scene tree, the clock or IO, so the same rules run headless in tests and in
## the live game.

const BasisBridgeData = preload("res://core/math_model/basis_bridge_data.gd")
const EPSILON := 1e-6

var data: BasisBridgeData
var _pair: Array[int] = []
var _open := false


func _init(p_data: BasisBridgeData = null) -> void:
	data = p_data if p_data != null else BasisBridgeData.new()


# --- Pure linear algebra (Bab 4 core) ------------------------------------

## Determinant of the 2x2 matrix whose columns are a and b: a.x*b.y - a.y*b.x.
static func determinant(a: Vector2, b: Vector2) -> float:
	return a.x * b.y - a.y * b.x


## True when the two vectors are linearly independent, i.e. they span R^2.
static func spans_plane(a: Vector2, b: Vector2, epsilon := EPSILON) -> bool:
	return absf(determinant(a, b)) > epsilon


## Coordinates of t in the ordered basis B = [a b]. Returns null when the
## columns are dependent (no unique solution). Cramer's rule:
##   c1 = det(t, b) / det(a, b), c2 = det(a, t) / det(a, b).
static func coordinates_in_basis(a: Vector2, b: Vector2, t: Vector2, epsilon := EPSILON) -> Variant:
	var det := determinant(a, b)
	if absf(det) <= epsilon:
		return null
	var c1 := determinant(t, b) / det
	var c2 := determinant(a, t) / det
	return Vector2(c1, c2)


# --- Puzzle state --------------------------------------------------------

func vector(index: int) -> Vector2:
	var vectors := data.vectors()
	if index < 0 or index >= vectors.size():
		return Vector2.ZERO
	return vectors[index]


func target() -> Vector2:
	return data.target


func pair_indices() -> Array[int]:
	return _pair.duplicate()


func pair_letters() -> String:
	if _pair.size() != 2:
		return ""
	var letters := BasisBridgeData.letters()
	return "%s %s" % [letters[_pair[0]], letters[_pair[1]]]


func is_open() -> bool:
	return _open


## Determinant of the currently selected pair (0 when no pair is selected).
func pair_determinant() -> float:
	if _pair.size() != 2:
		return 0.0
	return determinant(vector(_pair[0]), vector(_pair[1]))


## Pick columns for B = [first second]. Returns
## {"accepted", "reason", "span", "determinant", "pair"}.
## reason: "ok", "already_open", "same_vector", "invalid", "dependent".
func select_pair(first: int, second: int) -> Dictionary:
	if _open:
		return _result(false, "already_open")
	var vectors := data.vectors()
	if first < 0 or second < 0 or first >= vectors.size() or second >= vectors.size():
		return _result(false, "invalid")
	if first == second:
		return _result(false, "same_vector")
	_pair = [first, second]
	var det := determinant(vectors[first], vectors[second])
	if absf(det) <= data.epsilon:
		return _result(false, "dependent", det)
	return _result(true, "ok", det)


## Drop the current column selection (the player deselected a vector).
func clear_pair() -> void:
	if not _open:
		_pair = []


## Submit the typed coordinates c for the selected basis. Returns
## {"accepted", "reason", "feedback", "open"}; reason is
## "ok", "already_open", "not_near", "no_pair", "dependent_basis",
## "wrong_first", "wrong_second", "wrong_both".
func submit_coordinates(coordinates: Vector2, near_board: bool) -> Dictionary:
	if _open:
		return _submit_result(false, "already_open", {})
	if not near_board:
		return _submit_result(false, "not_near", {})
	if _pair.size() != 2:
		return _submit_result(false, "no_pair", {})
	var expected: Variant = coordinates_in_basis(
		vector(_pair[0]), vector(_pair[1]), data.target, data.epsilon
	)
	if expected == null:
		_pair = []
		return _submit_result(false, "dependent_basis", {})
	var want: Vector2 = expected
	var first_ok := absf(coordinates.x - want.x) <= data.coordinate_tolerance
	var second_ok := absf(coordinates.y - want.y) <= data.coordinate_tolerance
	var feedback := {
		"first": "correct" if first_ok else "wrong",
		"second": "correct" if second_ok else "wrong",
	}
	if first_ok and second_ok:
		_open = true
		return _submit_result(true, "ok", feedback)
	if not first_ok and not second_ok:
		return _submit_result(false, "wrong_both", feedback)
	if not first_ok:
		return _submit_result(false, "wrong_first", feedback)
	return _submit_result(false, "wrong_second", feedback)


## Show the pair's determinant status in the panel without leaking the answer.
## reason: "none", "dependent", "basis".
func pair_status() -> Dictionary:
	if _pair.size() != 2:
		return {"reason": "none", "determinant": 0.0, "span": false}
	var det := pair_determinant()
	var span := absf(det) > data.epsilon
	return {
		"reason": "basis" if span else "dependent",
		"determinant": det,
		"span": span,
	}


func _result(accepted: bool, reason: String, det := 0.0) -> Dictionary:
	return {
		"accepted": accepted,
		"reason": reason,
		"span": absf(det) > data.epsilon,
		"determinant": det,
		"pair": _pair.duplicate(),
	}


func _submit_result(accepted: bool, reason: String, feedback: Dictionary) -> Dictionary:
	return {"accepted": accepted, "reason": reason, "feedback": feedback, "open": _open}


# --- Persistence ---------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"basis_open": 1 if _open else 0,
		"basis_pair": _pair.duplicate(),
	}


func from_dict(source: Dictionary) -> bool:
	if source.is_empty():
		return false
	_open = int(source.get("basis_open", 0)) == 1
	_pair = []
	for value in source.get("basis_pair", []):
		var index := int(value)
		if index >= 0 and index < data.vectors().size() and not _pair.has(index):
			_pair.append(index)
	if _pair.size() != 2:
		_pair = []
	if _open:
		_pair = []
	return true


## Payload for the journal diagram: letters, vectors, selection and target.
func diagram() -> Dictionary:
	var rows: Array = []
	var vectors := data.vectors()
	for i in vectors.size():
		rows.append({
			"index": i,
			"letter": BasisBridgeData.letters()[i],
			"x": vectors[i].x,
			"y": vectors[i].y,
			"selected": _pair.has(i),
		})
	return {
		"kind": "basis_bridge",
		"vectors": rows,
		"goal": {"x": data.target.x, "y": data.target.y},
		"pair": pair_letters(),
		"solved": _open,
	}

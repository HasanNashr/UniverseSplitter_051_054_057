extends RefCounted
## Bab 4 - Ruang Vektor Umum: determinant, span and coordinates in a basis.
##
## Pure model for the Hutan bridge. The player picks two candidate vectors (the
## columns of B = [a b]); a parallel pair must be rejected with |det| ~ 0, an
## independent pair forms a basis. Then the player types the coordinates c of the
## target t and B c = t is solved with Cramer's rule. Nothing here touches the
## scene tree, the clock or IO, so the same rules run headless in tests and in
## the live game.
##
## Port ke Rust (gdext): instance ini memegang VvBasisBridge bila ekstensi
## dimuat; setiap metode memanggil set_data lebih dulu lewat _sync(), jadi
## perubahan pada `data` selalu ikut terbawa ke sisi Rust. Jika ekstensi tidak
## dimuat, metode jatuh ke implementasi GDScript asli (akhiran _gd).

const BasisBridgeData = preload("res://core/math_model/basis_bridge_data.gd")
const RustBridge = preload("res://core/rust_bridge.gd")
const EPSILON := 1e-6

var data: BasisBridgeData
var _pair: Array[int] = []
var _open := false
var _rust: Object = null


func _init(p_data: BasisBridgeData = null) -> void:
	data = p_data if p_data != null else BasisBridgeData.new()
	_rebuild_rust()


## Bangun ulang mirror Rust dari `data` saat ini.
func _rebuild_rust() -> void:
	_rust = null
	if not ClassDB.class_exists("VvBasisBridge"):
		return
	_rust = ClassDB.class_call_static(
		"VvBasisBridge",
		"create",
		RustBridge.plain(data.vectors()),
		data.target,
		data.epsilon,
		data.coordinate_tolerance
	)


## Dorong `data` saat ini ke mirror Rust. Mengembalikan true bila mirror
## tersedia (pemanggil boleh mendelegasi); false berarti pakai fallback GDScript.
func _sync() -> bool:
	if _rust == null:
		return false
	_rust.call(
		"set_data",
		RustBridge.plain(data.vectors()),
		data.target,
		data.epsilon,
		data.coordinate_tolerance
	)
	return true


# --- Pure linear algebra (Bab 4 core) ------------------------------------

## Determinant of the 2x2 matrix whose columns are a and b: a.x*b.y - a.y*b.x.
static func determinant(a: Vector2, b: Vector2) -> float:
	if ClassDB.class_exists("VvBasisBridge"):
		return ClassDB.class_call_static("VvBasisBridge", "determinant", a, b)
	return _gd_determinant(a, b)


## True when the two vectors are linearly independent, i.e. they span R^2.
static func spans_plane(a: Vector2, b: Vector2, epsilon := EPSILON) -> bool:
	if ClassDB.class_exists("VvBasisBridge"):
		return ClassDB.class_call_static("VvBasisBridge", "spans_plane", a, b, epsilon)
	return _gd_spans_plane(a, b, epsilon)


## Coordinates of t in the ordered basis B = [a b]. Returns null when the
## columns are dependent (no unique solution). Cramer's rule:
##   c1 = det(t, b) / det(a, b), c2 = det(a, t) / det(a, b).
static func coordinates_in_basis(a: Vector2, b: Vector2, t: Vector2, epsilon := EPSILON) -> Variant:
	if ClassDB.class_exists("VvBasisBridge"):
		return ClassDB.class_call_static("VvBasisBridge", "coordinates_in_basis", a, b, t, epsilon)
	return _gd_coordinates_in_basis(a, b, t, epsilon)


# --- Puzzle state --------------------------------------------------------

func vector(index: int) -> Vector2:
	if _sync():
		return _rust.call("vector", index)
	return _gd_vector(index)


func target() -> Vector2:
	if _sync():
		return _rust.call("target")
	return _gd_target()


func pair_indices() -> Array[int]:
	if _sync():
		var out: Array[int] = []
		out.assign(_rust.call("pair_indices"))
		return out
	return _gd_pair_indices()


func pair_letters() -> String:
	if _sync():
		return str(_rust.call("pair_letters"))
	return _gd_pair_letters()


func is_open() -> bool:
	if _sync():
		return _rust.call("is_open")
	return _gd_is_open()


## Determinant of the currently selected pair (0 when no pair is selected).
func pair_determinant() -> float:
	if _sync():
		return _rust.call("pair_determinant")
	return _gd_pair_determinant()


## Pick columns for B = [first second]. Returns
## {"accepted", "reason", "span", "determinant", "pair"}.
## reason: "ok", "already_open", "same_vector", "invalid", "dependent".
func select_pair(first: int, second: int) -> Dictionary:
	if _sync():
		return _rust.call("select_pair", first, second)
	return _gd_select_pair(first, second)


## Drop the current column selection (the player deselected a vector).
func clear_pair() -> void:
	if _sync():
		_rust.call("clear_pair")
		return
	_gd_clear_pair()


## Submit the typed coordinates c for the selected basis. Returns
## {"accepted", "reason", "feedback", "open"}; reason is
## "ok", "already_open", "not_near", "no_pair", "dependent_basis",
## "wrong_first", "wrong_second", "wrong_both".
func submit_coordinates(coordinates: Vector2, near_board: bool) -> Dictionary:
	if _sync():
		return _rust.call("submit_coordinates", coordinates, near_board)
	return _gd_submit_coordinates(coordinates, near_board)


## Show the pair's determinant status in the panel without leaking the answer.
## reason: "none", "dependent", "basis".
func pair_status() -> Dictionary:
	if _sync():
		return _rust.call("pair_status")
	return _gd_pair_status()


# --- Persistence ---------------------------------------------------------

func to_dict() -> Dictionary:
	if _sync():
		return _rust.call("to_dict")
	return _gd_to_dict()


func from_dict(source: Dictionary) -> bool:
	if _sync():
		return _rust.call("from_dict", source)
	return _gd_from_dict(source)


## Payload for the journal diagram: letters, vectors, selection and target.
func diagram() -> Dictionary:
	if _sync():
		return _rust.call("diagram")
	return _gd_diagram()


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


static func _gd_determinant(a: Vector2, b: Vector2) -> float:
	return a.x * b.y - a.y * b.x


static func _gd_spans_plane(a: Vector2, b: Vector2, epsilon := EPSILON) -> bool:
	return absf(_gd_determinant(a, b)) > epsilon


static func _gd_coordinates_in_basis(a: Vector2, b: Vector2, t: Vector2, epsilon := EPSILON) -> Variant:
	var det := _gd_determinant(a, b)
	if absf(det) <= epsilon:
		return null
	var c1 := _gd_determinant(t, b) / det
	var c2 := _gd_determinant(a, t) / det
	return Vector2(c1, c2)


func _gd_vector(index: int) -> Vector2:
	var vectors := data.vectors()
	if index < 0 or index >= vectors.size():
		return Vector2.ZERO
	return vectors[index]


func _gd_target() -> Vector2:
	return data.target


func _gd_pair_indices() -> Array[int]:
	return _pair.duplicate()


func _gd_pair_letters() -> String:
	if _pair.size() != 2:
		return ""
	var letters := BasisBridgeData.letters()
	return "%s %s" % [letters[_pair[0]], letters[_pair[1]]]


func _gd_is_open() -> bool:
	return _open


func _gd_pair_determinant() -> float:
	if _pair.size() != 2:
		return 0.0
	return _gd_determinant(_gd_vector(_pair[0]), _gd_vector(_pair[1]))


func _gd_select_pair(first: int, second: int) -> Dictionary:
	if _open:
		return _gd_result(false, "already_open")
	var vectors := data.vectors()
	if first < 0 or second < 0 or first >= vectors.size() or second >= vectors.size():
		return _gd_result(false, "invalid")
	if first == second:
		return _gd_result(false, "same_vector")
	_pair = [first, second]
	var det := _gd_determinant(vectors[first], vectors[second])
	if absf(det) <= data.epsilon:
		return _gd_result(false, "dependent", det)
	return _gd_result(true, "ok", det)


func _gd_clear_pair() -> void:
	if not _open:
		_pair = []


func _gd_submit_coordinates(coordinates: Vector2, near_board: bool) -> Dictionary:
	if _open:
		return _gd_submit_result(false, "already_open", {})
	if not near_board:
		return _gd_submit_result(false, "not_near", {})
	if _pair.size() != 2:
		return _gd_submit_result(false, "no_pair", {})
	var expected: Variant = _gd_coordinates_in_basis(
		_gd_vector(_pair[0]), _gd_vector(_pair[1]), data.target, data.epsilon
	)
	if expected == null:
		_pair = []
		return _gd_submit_result(false, "dependent_basis", {})
	var want: Vector2 = expected
	var first_ok := absf(coordinates.x - want.x) <= data.coordinate_tolerance
	var second_ok := absf(coordinates.y - want.y) <= data.coordinate_tolerance
	var feedback := {
		"first": "correct" if first_ok else "wrong",
		"second": "correct" if second_ok else "wrong",
	}
	if first_ok and second_ok:
		_open = true
		return _gd_submit_result(true, "ok", feedback)
	if not first_ok and not second_ok:
		return _gd_submit_result(false, "wrong_both", feedback)
	if not first_ok:
		return _gd_submit_result(false, "wrong_first", feedback)
	return _gd_submit_result(false, "wrong_second", feedback)


func _gd_pair_status() -> Dictionary:
	if _pair.size() != 2:
		return {"reason": "none", "determinant": 0.0, "span": false}
	var det := _gd_pair_determinant()
	var span := absf(det) > data.epsilon
	return {
		"reason": "basis" if span else "dependent",
		"determinant": det,
		"span": span,
	}


func _gd_result(accepted: bool, reason: String, det := 0.0) -> Dictionary:
	return {
		"accepted": accepted,
		"reason": reason,
		"span": absf(det) > data.epsilon,
		"determinant": det,
		"pair": _pair.duplicate(),
	}


func _gd_submit_result(accepted: bool, reason: String, feedback: Dictionary) -> Dictionary:
	return {"accepted": accepted, "reason": reason, "feedback": feedback, "open": _open}


func _gd_to_dict() -> Dictionary:
	return {
		"basis_open": 1 if _open else 0,
		"basis_pair": _pair.duplicate(),
	}


func _gd_from_dict(source: Dictionary) -> bool:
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


func _gd_diagram() -> Dictionary:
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
		"pair": _gd_pair_letters(),
		"solved": _open,
	}

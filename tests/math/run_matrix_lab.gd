extends SceneTree
## Focused Starter 4/5 numerical contract checks for both the public bridge
## and the GDScript fallback. No persistent game state is used.

const MatrixLab = preload("res://core/math_model/matrix_lab.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	if "--require-rust" in OS.get_cmdline_user_args() and not ClassDB.class_exists("VvMatrixLab"):
		push_error("VvMatrixLab Rust extension was not registered")
		quit(1)
		return
	var module := MatrixLab.new()
	for prefix in ["", "_gd_"]:
		_run_contract(module, prefix)
	print("Matrix Lab: %d checks, %d failures (extension loaded: %s)" % [
		checks, failures, ClassDB.class_exists("VvMatrixLab"),
	])
	quit(0 if failures == 0 else 1)


func _run_contract(module: RefCounted, prefix: String) -> void:
	var a := [[2, 3, -1], [4, 5, 7]]
	_expect(module.call(prefix + "multiply", a, [[1], [-2], [3]]), [[-7], [15]], "rectangular product")
	_expect(module.call(prefix + "multiply", a, a), null, "mismatched product")
	_expect(module.call(prefix + "det_obe", a), null, "non-square determinant")
	_expect(module.call(prefix + "inverse_gauss_jordan", a), null, "non-square inverse")
	_expect(module.call(prefix + "det_obe", [[0, 3], [4, 2]]), -12.0, "row-swap sign")
	_expect(module.call(prefix + "det_obe", [[1, 2], [3, 6]]), 0.0, "singular determinant")
	_expect(module.call(prefix + "det_obe", [[1, 2, 3], [0, 4, 5], [1, 0, 6]]), 22.0, "3x3 determinant")
	var row0: Array[int] = [0, 1, 2]
	var matrix := [row0, [1, 2, 1], [2, 0, 1]]
	var inverse: Variant = module.call(prefix + "inverse_gauss_jordan", matrix)
	_expect(inverse, [[-2.0 / 7, 1.0 / 7, 3.0 / 7], [-1.0 / 7, 4.0 / 7, -2.0 / 7], [4.0 / 7, -2.0 / 7, 1.0 / 7]], "inverse entries")
	if inverse is Array:
		_expect(module.call(prefix + "multiply", matrix, inverse), [[1, 0, 0], [0, 1, 0], [0, 0, 1]], "inverse identity")
	else:
		_expect(inverse, [], "inverse product unavailable")
	_expect(module.call(prefix + "inverse_gauss_jordan", [[0, 1], [0, 2]]), null, "singular inverse")
	_expect(module.call(prefix + "apply_linear_transform", [3, -2], [4, 1], [-1, 2]), [5, 4], "column transform")
	_expect(module.call(prefix + "apply_matrix_operator", [[2, 0], [-1, 1]], [[1, -3], [4, 2]], [[1, 2], [0, -1]]), [[2, 10], [3, 1]], "two-sided matrix operator")
	_expect(module.call(prefix + "det_obe", [[1, 2], [3]]), null, "ragged matrix")
	_expect(module.call(prefix + "multiply", [[INF]], [[1]]), null, "non-finite matrix")
	_expect(module.call(prefix + "apply_linear_transform", [1, 0], [0, 1], [NAN, 0]), null, "non-finite vector")
	_expect(module.call(prefix + "det_obe", [["1"]]), null, "non-numeric entry")
	_expect(module.call(prefix + "apply_matrix_operator", [[1]], [[2]], [[3]]), null, "non-2x2 operator")
	_expect(module.call(prefix + "solve_spl_non_homogen", [[1, 1, 3], [1, -1, 1]]),
		{"status": "unique", "solution": [2, 1], "basis": []}, "unique non-homogeneous system")
	_expect(module.call(prefix + "solve_spl_non_homogen", [[1, 1, 2], [2, 2, 4]]),
		{"status": "infinite", "solution": [2, 0], "basis": [[-1, 1]]}, "infinite non-homogeneous system")
	_expect(module.call(prefix + "solve_spl_non_homogen", [[1, 1, 2], [1, 1, 5]]),
		{"status": "inconsistent", "solution": [], "basis": []}, "inconsistent non-homogeneous system")
	_expect(module.call(prefix + "solve_spl_non_homogen", [[1, 2], [3]]), null, "ragged augmented matrix")
	_expect(module.call(prefix + "solve_spl_homogen", [[1, 2], [2, 4]]),
		{"trivial": false, "basis": [[-2, 1]]}, "non-trivial homogeneous system")
	_expect(module.call(prefix + "solve_spl_homogen", [[1, 0], [0, 1]]),
		{"trivial": true, "basis": []}, "trivial homogeneous system")
	_expect(module.call(prefix + "cross_product_3d", [2, -1, 3], [1, 4, -2]), [-10, 7, 9], "3D cross product")
	_expect(module.call(prefix + "cross_product_3d", [1, 2], [3, 4]), null, "cross product needs 3D vectors")
	_expect(module.call(prefix + "transpose", [[1, 2, 3], [4, 5, 6]]), [[1, 4], [2, 5], [3, 6]], "rectangular transpose")
	_expect(module.call(prefix + "transpose", [[1, 2], [3]]), null, "ragged transpose")
	_expect(module.call(prefix + "rank_and_nullity", [[2, 4, 1], [1, 2, 3], [3, 6, 4]]),
		{"rank": 2, "nullity": 1}, "rank and nullity")
	_expect(module.call(prefix + "rank_and_nullity", [[1, 2], [3, 6]]),
		{"rank": 1, "nullity": 1}, "rank-deficient matrix")
	_expect(module.call(prefix + "rank_and_nullity", []), null, "empty rank matrix")


func _expect(actual: Variant, expected: Variant, label: String) -> void:
	checks += 1
	if not _matches(actual, expected):
		failures += 1
		push_error("%s: expected %s, got %s" % [label, expected, actual])


func _matches(actual: Variant, expected: Variant) -> bool:
	if expected is Array:
		if not actual is Array or actual.size() != expected.size():
			return false
		for i in expected.size():
			if not _matches(actual[i], expected[i]):
				return false
		return true
	if expected is Dictionary:
		if not actual is Dictionary:
			return false
		for key in expected:
			if not actual.has(key) or not _matches(actual[key], expected[key]):
				return false
		return true
	if expected is int or expected is float:
		return (actual is float or actual is int) and absf(float(actual) - float(expected)) <= MatrixLab.EPS
	return actual == expected

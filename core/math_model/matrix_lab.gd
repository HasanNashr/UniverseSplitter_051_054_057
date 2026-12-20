extends RefCounted
## Starter 4 and 5 matrix operations. All matrices are row-major. The Rust
## implementation is preferred when the GDExtension is available. Invalid
## shape/non-finite data returns null, as does an inverse of a singular matrix.

const EPS := 1e-6
const RustBridge = preload("res://core/rust_bridge.gd")


static func multiply(a: Array, b: Array) -> Variant:
	if ClassDB.class_exists("VvMatrixLab"):
		return ClassDB.class_call_static("VvMatrixLab", "multiply", RustBridge.plain(a), RustBridge.plain(b))
	return _gd_multiply(a, b)


static func det_obe(a: Array) -> Variant:
	if ClassDB.class_exists("VvMatrixLab"):
		return ClassDB.class_call_static("VvMatrixLab", "det_obe", RustBridge.plain(a))
	return _gd_det_obe(a)


static func inverse_gauss_jordan(a: Array) -> Variant:
	if ClassDB.class_exists("VvMatrixLab"):
		return ClassDB.class_call_static("VvMatrixLab", "inverse_gauss_jordan", RustBridge.plain(a))
	return _gd_inverse_gauss_jordan(a)


## The columns of a 2x2 transformation are supplied separately.
static func apply_linear_transform(col0: Array, col1: Array, v: Array) -> Variant:
	if ClassDB.class_exists("VvMatrixLab"):
		return ClassDB.class_call_static(
			"VvMatrixLab", "apply_linear_transform", RustBridge.plain(col0), RustBridge.plain(col1), RustBridge.plain(v))
	return _gd_apply_linear_transform(col0, col1, v)


static func apply_matrix_operator(a: Array, m: Array, b: Array) -> Variant:
	if ClassDB.class_exists("VvMatrixLab"):
		return ClassDB.class_call_static(
			"VvMatrixLab", "apply_matrix_operator", RustBridge.plain(a), RustBridge.plain(m), RustBridge.plain(b))
	return _gd_apply_matrix_operator(a, m, b)


static func _is_numeric_vector(row: Array) -> bool:
	for value in row:
		if not (value is int or value is float) or not is_finite(float(value)):
			return false
	return true


## Return untyped rows of floating point values to avoid truncating fractions
## when the caller supplies a typed integer array.
static func _numeric_matrix(a: Array) -> Array:
	if a.is_empty() or not a[0] is Array or a[0].is_empty():
		return []
	var cols: int = a[0].size()
	var out: Array = []
	for row in a:
		if not row is Array or row.size() != cols or not _is_numeric_vector(row):
			return []
		var entries: Array = []
		for value in row:
			entries.append(float(value))
		out.append(entries)
	return out


static func _gd_multiply(a: Array, b: Array) -> Variant:
	var left := _numeric_matrix(a)
	var right := _numeric_matrix(b)
	if left.is_empty() or right.is_empty() or left[0].size() != right.size():
		return null
	var out: Array = []
	for i in left.size():
		var row: Array = []
		for j in right[0].size():
			var total := 0.0
			for k in right.size():
				total += left[i][k] * right[k][j]
			if not is_finite(total):
				return null
			row.append(total)
		out.append(row)
	return out


static func _pivot_row(matrix: Array, column: int) -> int:
	var pivot := column
	for row in range(column + 1, matrix.size()):
		if absf(matrix[row][column]) > absf(matrix[pivot][column]):
			pivot = row
	return pivot


static func _gd_det_obe(a: Array) -> Variant:
	var work := _numeric_matrix(a)
	var n := work.size()
	if work.is_empty() or work[0].size() != n:
		return null
	var determinant := 1.0
	for column in n:
		var pivot := _pivot_row(work, column)
		if absf(work[pivot][column]) <= EPS:
			return 0.0
		if pivot != column:
			var temp: Array = work[pivot]
			work[pivot] = work[column]
			work[column] = temp
			determinant = -determinant
		var diagonal: float = work[column][column]
		determinant *= diagonal
		for row in range(column + 1, n):
			var factor: float = work[row][column] / diagonal
			for j in range(column + 1, n):
				work[row][j] -= factor * work[column][j]
			work[row][column] = 0.0
			if not _is_numeric_vector(work[row]):
				return null
	if not is_finite(determinant):
		return null
	return determinant


static func _gd_inverse_gauss_jordan(a: Array) -> Variant:
	var work := _numeric_matrix(a)
	var n := work.size()
	if work.is_empty() or work[0].size() != n:
		return null
	for i in n:
		for j in n:
			work[i].append(1.0 if i == j else 0.0)
	for column in n:
		var pivot := _pivot_row(work, column)
		if absf(work[pivot][column]) <= EPS:
			return null
		var temp: Array = work[pivot]
		work[pivot] = work[column]
		work[column] = temp
		var diagonal: float = work[column][column]
		for j in 2 * n:
			work[column][j] /= diagonal
		if not _is_numeric_vector(work[column]):
			return null
		for row in n:
			if row == column:
				continue
			var factor: float = work[row][column]
			for j in 2 * n:
				work[row][j] -= factor * work[column][j]
			if not _is_numeric_vector(work[row]):
				return null
	var out: Array = []
	for row in work:
		out.append(row.slice(n))
	return out


static func _gd_apply_linear_transform(col0: Array, col1: Array, v: Array) -> Variant:
	for vec in [col0, col1, v]:
		if vec.size() != 2 or not _is_numeric_vector(vec):
			return null
	var out: Array = [
		float(col0[0]) * float(v[0]) + float(col1[0]) * float(v[1]),
		float(col0[1]) * float(v[0]) + float(col1[1]) * float(v[1]),
	]
	return out if _is_numeric_vector(out) else null


static func _gd_apply_matrix_operator(a: Array, m: Array, b: Array) -> Variant:
	for matrix in [a, m, b]:
		var numeric := _numeric_matrix(matrix)
		if numeric.size() != 2 or numeric[0].size() != 2:
			return null
	var am: Variant = _gd_multiply(a, m)
	if am == null:
		return null
	return _gd_multiply(am, b)

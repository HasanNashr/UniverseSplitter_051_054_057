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


## Solve A x = b from the augmented matrix [A | b]. The result carries a
## status of "unique", "infinite" or "inconsistent" plus a particular
## solution and a null space basis.
static func solve_spl_non_homogen(augmented: Array) -> Variant:
	if ClassDB.class_exists("VvMatrixLab"):
		return ClassDB.class_call_static("VvMatrixLab", "solve_spl_non_homogen", RustBridge.plain(augmented))
	return _gd_solve_spl_non_homogen(augmented)


## Solve A x = 0: either the trivial solution only or a null space basis.
static func solve_spl_homogen(a: Array) -> Variant:
	if ClassDB.class_exists("VvMatrixLab"):
		return ClassDB.class_call_static("VvMatrixLab", "solve_spl_homogen", RustBridge.plain(a))
	return _gd_solve_spl_homogen(a)


## Right-hand-rule cross product of two 3D vectors.
static func cross_product_3d(a: Array, b: Array) -> Variant:
	if ClassDB.class_exists("VvMatrixLab"):
		return ClassDB.class_call_static("VvMatrixLab", "cross_product_3d", RustBridge.plain(a), RustBridge.plain(b))
	return _gd_cross_product_3d(a, b)


static func transpose(a: Array) -> Variant:
	if ClassDB.class_exists("VvMatrixLab"):
		return ClassDB.class_call_static("VvMatrixLab", "transpose", RustBridge.plain(a))
	return _gd_transpose(a)


static func rank_and_nullity(a: Array) -> Variant:
	if ClassDB.class_exists("VvMatrixLab"):
		return ClassDB.class_call_static("VvMatrixLab", "rank_and_nullity", RustBridge.plain(a))
	return _gd_rank_and_nullity(a)


## Check the three subspace axioms on the supplied samples. `rule` is a
## membership descriptor: {"kind": "linear", "coefficients": [a, b, c],
## "rhs": d} for ax + by + cz = d, or {"kind": "integer"} for Z^3.
static func is_subspace_under_samples(rule: Dictionary, samples: Array, scalars: Array) -> bool:
	if ClassDB.class_exists("VvMatrixLab"):
		return bool(ClassDB.class_call_static(
			"VvMatrixLab", "is_subspace_under_samples",
			rule, RustBridge.plain(samples), RustBridge.plain(scalars)))
	return _gd_is_subspace_under_samples(rule, samples, scalars)


## Gram-Schmidt orthonormalisation in R^3. Returns [e1, e2, e3] in input
## order; signs are free. Dependent or non-finite input returns null.
static func gram_schmidt_3d(v1: Array, v2: Array, v3: Array) -> Variant:
	if ClassDB.class_exists("VvMatrixLab"):
		return ClassDB.class_call_static(
			"VvMatrixLab", "gram_schmidt_3d", RustBridge.plain(v1), RustBridge.plain(v2), RustBridge.plain(v3))
	return _gd_gram_schmidt_3d(v1, v2, v3)


## Eigenvalues of a 2x2 matrix ordered ascending, or null for complex roots
## and invalid input. A discriminant within EPS of zero counts as a double root.
static func eigenvalues_2x2(a: Array) -> Variant:
	if ClassDB.class_exists("VvMatrixLab"):
		return ClassDB.class_call_static("VvMatrixLab", "eigenvalues_2x2", RustBridge.plain(a))
	return _gd_eigenvalues_2x2(a)


## One nonzero eigenvector for `eigenvalue`; any nonzero scalar multiple is
## valid. Returns null when the value is outside the spectrum of A.
static func eigenspace_basis_2x2(a: Array, eigenvalue: float) -> Variant:
	if ClassDB.class_exists("VvMatrixLab"):
		return ClassDB.class_call_static(
			"VvMatrixLab", "eigenspace_basis_2x2", RustBridge.plain(a), float(eigenvalue))
	return _gd_eigenspace_basis_2x2(a, eigenvalue)


## Verify a nonzero eigenvector using the relative residual
## ||A v - eigenvalue v|| <= tol * ||v||. Zero vectors and invalid input fail.
static func verify_eigenvector(a: Array, eigenvalue: float, v: Array, tol: float) -> bool:
	if ClassDB.class_exists("VvMatrixLab"):
		return bool(ClassDB.class_call_static(
			"VvMatrixLab", "verify_eigenvector", RustBridge.plain(a), float(eigenvalue), RustBridge.plain(v), float(tol)))
	return _gd_verify_eigenvector(a, eigenvalue, v, tol)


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


## Reduced row echelon form with partial pivoting. Returns the pivot columns
## in increasing order and normalizes entries within EPS of zero to zero.
static func _rref(work: Array) -> Array:
	var rows: int = work.size()
	var cols: int = work[0].size()
	var pivots: Array = []
	var row := 0
	for column in cols:
		if row >= rows:
			break
		var pivot := row
		for candidate in range(row + 1, rows):
			if absf(work[candidate][column]) > absf(work[pivot][column]):
				pivot = candidate
		if absf(work[pivot][column]) <= EPS:
			continue
		var temp: Array = work[pivot]
		work[pivot] = work[row]
		work[row] = temp
		var diagonal: float = work[row][column]
		for j in cols:
			work[row][j] /= diagonal
		for r in rows:
			if r == row:
				continue
			var factor: float = work[r][column]
			for j in cols:
				work[r][j] -= factor * work[row][j]
		pivots.append(column)
		row += 1
	for r in rows:
		for j in cols:
			if absf(work[r][j]) <= EPS:
				work[r][j] = 0.0
	return pivots


static func _null_space_basis(work: Array, pivots: Array, variables: int) -> Array:
	var basis: Array = []
	for free in range(variables):
		if free in pivots:
			continue
		var vector: Array = []
		for column in variables:
			vector.append(0.0)
		vector[free] = 1.0
		for pivot_row in pivots.size():
			vector[pivots[pivot_row]] = -work[pivot_row][free]
		basis.append(vector)
	return basis


static func _gd_solve_spl_non_homogen(augmented: Array) -> Variant:
	var work := _numeric_matrix(augmented)
	if work.is_empty():
		return null
	var variables: int = work[0].size() - 1
	var pivots := _rref(work)
	for row in work:
		var zero_coefficients := true
		for column in variables:
			if absf(row[column]) > EPS:
				zero_coefficients = false
				break
		if zero_coefficients and absf(row[variables]) > EPS:
			return {"status": "inconsistent", "solution": [], "basis": []}
	var solution: Array = []
	for column in variables:
		solution.append(0.0)
	for pivot_row in pivots.size():
		solution[pivots[pivot_row]] = work[pivot_row][variables]
	var basis := _null_space_basis(work, pivots, variables)
	var status := "unique" if pivots.size() == variables else "infinite"
	return {"status": status, "solution": solution, "basis": basis}


static func _gd_solve_spl_homogen(a: Array) -> Variant:
	var work := _numeric_matrix(a)
	if work.is_empty():
		return null
	var variables: int = work[0].size()
	var pivots := _rref(work)
	if pivots.size() == variables:
		return {"trivial": true, "basis": []}
	return {"trivial": false, "basis": _null_space_basis(work, pivots, variables)}


static func _gd_cross_product_3d(a: Array, b: Array) -> Variant:
	for vec in [a, b]:
		if vec.size() != 3 or not _is_numeric_vector(vec):
			return null
	var out: Array = [
		float(a[1]) * float(b[2]) - float(a[2]) * float(b[1]),
		float(a[2]) * float(b[0]) - float(a[0]) * float(b[2]),
		float(a[0]) * float(b[1]) - float(a[1]) * float(b[0]),
	]
	return out if _is_numeric_vector(out) else null


static func _gd_transpose(a: Array) -> Variant:
	var work := _numeric_matrix(a)
	if work.is_empty():
		return null
	var out: Array = []
	for column in work[0].size():
		var row: Array = []
		for source in work:
			row.append(source[column])
		out.append(row)
	return out


static func _gd_rank_and_nullity(a: Array) -> Variant:
	var work := _numeric_matrix(a)
	if work.is_empty():
		return null
	var variables: int = work[0].size()
	var rank := _rref(work).size()
	return {"rank": rank, "nullity": variables - rank}


static func _numeric_vec3(v: Array) -> Variant:
	if v.size() != 3 or not _is_numeric_vector(v):
		return null
	return [float(v[0]), float(v[1]), float(v[2])]


static func _numeric_vec2(v: Array) -> Variant:
	if v.size() != 2 or not _is_numeric_vector(v):
		return null
	return [float(v[0]), float(v[1])]


static func _subspace_contains(rule: Dictionary, coefficients: Array, rhs: float, v: Array) -> bool:
	if not _is_numeric_vector(v):
		return false
	if str(rule.get("kind", "")) == "integer":
		for component in v:
			if absf(float(component) - roundf(float(component))) > EPS:
				return false
		return true
	var value: float = (
		float(coefficients[0]) * float(v[0])
		+ float(coefficients[1]) * float(v[1])
		+ float(coefficients[2]) * float(v[2])
		- rhs
	)
	return is_finite(value) and absf(value) <= EPS


static func _gd_is_subspace_under_samples(rule: Dictionary, samples: Array, scalars: Array) -> bool:
	if not rule is Dictionary:
		return false
	var kind := str(rule.get("kind", ""))
	var coefficients: Array = [0.0, 0.0, 0.0]
	var rhs := 0.0
	match kind:
		"linear":
			var raw_coefficients: Variant = rule.get("coefficients", null)
			if not raw_coefficients is Array:
				return false
			var parsed_coefficients: Variant = _numeric_vec3(raw_coefficients)
			if parsed_coefficients == null:
				return false
			coefficients = parsed_coefficients
			var raw_rhs: Variant = rule.get("rhs", 0.0)
			if not (raw_rhs is int or raw_rhs is float) or not is_finite(float(raw_rhs)):
				return false
			rhs = float(raw_rhs)
		"integer":
			pass
		_:
			return false
	var parsed_scalars: Array = []
	for value in scalars:
		if not (value is int or value is float) or not is_finite(float(value)):
			return false
		parsed_scalars.append(float(value))
	var parsed_samples: Array = []
	for raw in samples:
		if not raw is Array:
			return false
		var parsed_sample: Variant = _numeric_vec3(raw)
		if parsed_sample == null:
			return false
		parsed_samples.append(parsed_sample)
	if not _subspace_contains(rule, coefficients, rhs, [0.0, 0.0, 0.0]):
		return false
	var members: Array = []
	for sample in parsed_samples:
		if _subspace_contains(rule, coefficients, rhs, sample):
			members.append(sample)
	for i in members.size():
		var u: Array = members[i]
		for j in range(i, members.size()):
			var w: Array = members[j]
			var total := [u[0] + w[0], u[1] + w[1], u[2] + w[2]]
			if not _is_numeric_vector(total) or not _subspace_contains(rule, coefficients, rhs, total):
				return false
		for scalar in parsed_scalars:
			var scaled := [scalar * u[0], scalar * u[1], scalar * u[2]]
			if not _is_numeric_vector(scaled) or not _subspace_contains(rule, coefficients, rhs, scaled):
				return false
	return true


static func _gd_gram_schmidt_3d(v1: Array, v2: Array, v3: Array) -> Variant:
	var inputs: Array = []
	for raw in [v1, v2, v3]:
		if not raw is Array:
			return null
		var parsed: Variant = _numeric_vec3(raw)
		if parsed == null:
			return null
		inputs.append(parsed)
	var basis: Array = []
	for source in inputs:
		var residual: Array = [float(source[0]), float(source[1]), float(source[2])]
		for previous in basis:
			var projection: float = (
				residual[0] * previous[0] + residual[1] * previous[1] + residual[2] * previous[2]
			)
			for axis in 3:
				residual[axis] -= projection * float(previous[axis])
		var length := sqrt(residual[0] * residual[0] + residual[1] * residual[1] + residual[2] * residual[2])
		if not is_finite(length) or length <= EPS * (1.0 + 1e-9):
			return null
		basis.append([residual[0] / length, residual[1] / length, residual[2] / length])
	return basis


static func _gd_eigenvalues_2x2(a: Array) -> Variant:
	var matrix := _numeric_matrix(a)
	if matrix.size() != 2 or matrix[0].size() != 2:
		return null
	var trace: float = matrix[0][0] + matrix[1][1]
	var determinant: float = matrix[0][0] * matrix[1][1] - matrix[0][1] * matrix[1][0]
	var discriminant: float = trace * trace - 4.0 * determinant
	if not is_finite(trace) or not is_finite(determinant) or not is_finite(discriminant):
		return null
	if discriminant < -EPS:
		return null
	var root := 0.0 if discriminant <= EPS else sqrt(discriminant)
	var small := (trace - root) / 2.0
	var large := (trace + root) / 2.0
	if not is_finite(small) or not is_finite(large):
		return null
	return [small, large] if small <= large else [large, small]


static func _gd_eigenspace_basis_2x2(a: Array, eigenvalue: float) -> Variant:
	var matrix := _numeric_matrix(a)
	if matrix.size() != 2 or matrix[0].size() != 2:
		return null
	if not is_finite(float(eigenvalue)):
		return null
	var lam := float(eigenvalue)
	var spectrum: Variant = _gd_eigenvalues_2x2(matrix)
	if not spectrum is Array or spectrum.size() != 2:
		return null
	if absf(lam - float(spectrum[0])) > EPS and absf(lam - float(spectrum[1])) > EPS:
		return null
	var shifted := [
		[matrix[0][0] - lam, matrix[0][1]],
		[matrix[1][0], matrix[1][1] - lam],
	]
	var row0 := maxf(absf(shifted[0][0]), absf(shifted[0][1]))
	var row1 := maxf(absf(shifted[1][0]), absf(shifted[1][1]))
	var p: float = shifted[0][0]
	var q: float = shifted[0][1]
	if row1 > row0:
		p = shifted[1][0]
		q = shifted[1][1]
	var x := 1.0
	var y := 0.0
	if maxf(row0, row1) > EPS:
		x = q
		y = -p
	if not is_finite(x) or not is_finite(y) or sqrt(x * x + y * y) <= EPS:
		return null
	return [x, y]


static func _gd_verify_eigenvector(a: Array, eigenvalue: float, v: Array, tol: float) -> bool:
	var matrix := _numeric_matrix(a)
	if matrix.size() != 2 or matrix[0].size() != 2:
		return false
	if not is_finite(float(eigenvalue)) or not is_finite(float(tol)) or float(tol) < 0.0:
		return false
	if not v is Array:
		return false
	var parsed: Variant = _numeric_vec2(v)
	if parsed == null:
		return false
	var lam := float(eigenvalue)
	var scale := maxf(absf(parsed[0]), absf(parsed[1]))
	if not is_finite(scale) or scale <= 0.0:
		return false
	var ux: float = parsed[0] / scale
	var uy: float = parsed[1] / scale
	var unit_norm := sqrt(ux * ux + uy * uy)
	if not is_finite(unit_norm) or scale * unit_norm <= EPS:
		return false
	var rx: float = matrix[0][0] * ux + matrix[0][1] * uy - lam * ux
	var ry: float = matrix[1][0] * ux + matrix[1][1] * uy - lam * uy
	if not is_finite(rx) or not is_finite(ry):
		return false
	return sqrt(rx * rx + ry * ry) <= float(tol) * unit_norm

extends RefCounted
## Bab 5 - Rantai Markov: one-step matrix-vector multiply and the stationary
## distribution.
##
## A transition matrix P is stored row-major and column-stochastic:
## P[i][j] = probability of moving from state j to state i, so every column
## sums to one and x(n+1) = P x(n) keeps the probabilities summing to one.
##
## The battle stance chain uses the jobsheet matrix
##   P = [[0.8, 0.3],
##        [0.2, 0.7]]
## with states 0 = Serang (attack) and 1 = Bertahan (defend).
##
## Port ke Rust (gdext): fungsi publik di bawah memanggil VvMarkovChain
## lewat ClassDB bila ekstensi dimuat; jika tidak, jatuh ke implementasi
## GDScript asli (akhiran _gd). Konstanta tetap hidup di file ini.

const EPSILON := 1e-9
const ATTACK := 0
const DEFEND := 1
const STANCE_NAMES: Array[String] = ["Serang", "Bertahan"]
const ATTACK_DEFEND: Array = [
	[0.8, 0.3],
	[0.2, 0.7],
]
const RustBridge = preload("res://core/rust_bridge.gd")


## x(n+1) = P x(n) for a two-state column vector.
static func advance(matrix: Array, x: Vector2) -> Vector2:
	if ClassDB.class_exists("VvMarkovChain"):
		return ClassDB.class_call_static("VvMarkovChain", "advance", RustBridge.plain(matrix), x)
	return _gd_advance(matrix, x)


## Generic matrix-vector product, y[i] = sum_j P[i][j] * x[j].
static func advance_state(matrix: Array, x: Array) -> Array:
	if ClassDB.class_exists("VvMarkovChain"):
		return ClassDB.class_call_static("VvMarkovChain", "advance_state", RustBridge.plain(matrix), RustBridge.plain(x))
	return _gd_advance_state(matrix, x)


## Stationary distribution solved by power iteration (x(k+1) = P x(k) until the
## largest component change is below the tolerance). Returns a plain Array of
## probabilities summing to one; falls back to uniform for a non-stochastic
## matrix so callers never divide by zero.
static func stationary(matrix: Array, tolerance := EPSILON, max_iterations := 128) -> Array:
	if ClassDB.class_exists("VvMarkovChain"):
		return ClassDB.class_call_static(
			"VvMarkovChain", "stationary", RustBridge.plain(matrix), tolerance, max_iterations
		)
	return _gd_stationary(matrix, tolerance, max_iterations)


static func as_vec2(values: Array) -> Vector2:
	if ClassDB.class_exists("VvMarkovChain"):
		return ClassDB.class_call_static("VvMarkovChain", "as_vec2", RustBridge.plain(values))
	return _gd_as_vec2(values)


## True when every column sums to 1 within tolerance (a valid Markov matrix).
static func columns_sum_to_one(matrix: Array, tolerance := 1e-6) -> bool:
	if ClassDB.class_exists("VvMarkovChain"):
		return ClassDB.class_call_static("VvMarkovChain", "columns_sum_to_one", RustBridge.plain(matrix), tolerance)
	return _gd_columns_sum_to_one(matrix, tolerance)


## Inverse-CDF sampling: roll in [0, 1) picks the first state whose cumulative
## probability passes it. The final state absorbs rounding so a roll of 0.999
## still returns a valid action.
static func sample(probabilities: Array, roll: float) -> int:
	if ClassDB.class_exists("VvMarkovChain"):
		return ClassDB.class_call_static("VvMarkovChain", "sample", RustBridge.plain(probabilities), roll)
	return _gd_sample(probabilities, roll)


## Total-variation distance between two distributions (used by the tests to
## compare P*pi with pi).
static func distance(a: Array, b: Array) -> float:
	if ClassDB.class_exists("VvMarkovChain"):
		return ClassDB.class_call_static("VvMarkovChain", "distance", RustBridge.plain(a), RustBridge.plain(b))
	return _gd_distance(a, b)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


static func _gd_advance(matrix: Array, x: Vector2) -> Vector2:
	var next := _gd_advance_state(matrix, [x.x, x.y])
	return Vector2(float(next[0]), float(next[1]))


static func _gd_advance_state(matrix: Array, x: Array) -> Array:
	var out: Array = []
	for row in matrix:
		var total := 0.0
		for j in (row as Array).size():
			if j >= x.size():
				break
			total += float(row[j]) * float(x[j])
		out.append(total)
	return out


static func _gd_stationary(matrix: Array, tolerance := EPSILON, max_iterations := 128) -> Array:
	var size := matrix.size()
	if size == 0:
		return []
	if not _gd_columns_sum_to_one(matrix):
		var uniform: Array = []
		for i in size:
			uniform.append(1.0 / float(size))
		return uniform
	var x: Array = []
	for i in size:
		x.append(1.0 / float(size))
	for _iteration in max_iterations:
		var next := _gd_advance_state(matrix, x)
		next = _gd_normalized(next)
		var delta := 0.0
		for i in size:
			delta = maxf(delta, absf(float(next[i]) - float(x[i])))
		x = next
		if delta <= tolerance:
			break
	return x


static func _gd_as_vec2(values: Array) -> Vector2:
	if values.size() < 2:
		return Vector2.ZERO
	return Vector2(float(values[0]), float(values[1]))


static func _gd_columns_sum_to_one(matrix: Array, tolerance := 1e-6) -> bool:
	if matrix.is_empty():
		return false
	var size := matrix.size()
	for row in matrix:
		if (row as Array).size() != size:
			return false
	for j in size:
		var total := 0.0
		for i in size:
			total += float((matrix[i] as Array)[j])
		if absf(total - 1.0) > tolerance:
			return false
	return true


static func _gd_sample(probabilities: Array, roll: float) -> int:
	var total := 0.0
	var clamped := clampf(roll, 0.0, 0.999999)
	for i in probabilities.size():
		total += float(probabilities[i])
		if clamped < total:
			return i
	return maxi(0, probabilities.size() - 1)


static func _gd_distance(a: Array, b: Array) -> float:
	var total := 0.0
	for i in mini(a.size(), b.size()):
		total += absf(float(a[i]) - float(b[i]))
	return total


static func _gd_normalized(values: Array) -> Array:
	var total := 0.0
	for value in values:
		total += float(value)
	if total <= 0.0:
		return values
	var out: Array = []
	for value in values:
		out.append(float(value) / total)
	return out

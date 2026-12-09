extends RefCounted
## Pure math rules shared by the educational puzzles.
##
## Integer rules (component addition and the dot product) drive the three
## legacy puzzles; the float helpers mirror game_wasm/src/linalg.rs as recorded
## in data/legacy/v1/formulas.json (math.*). Nothing here touches the scene
## tree, the clock or IO, so the same code runs in headless tests and in game.

## ||v|| below this is treated as zero (math.normalize).
const NORMALIZE_EPSILON := 1e-6
## a.a below this projects to (0,0) (math.project_onto).
const PROJECT_EPSILON := 1e-12


## Accept Vector2i, Vector2 or a two-element array (JSON shape).
static func to_vec2i(value: Variant) -> Vector2i:
	if value is Vector2i:
		return value as Vector2i
	if value is Vector2:
		var f: Vector2 = value as Vector2
		return Vector2i(int(f.x), int(f.y))
	if value is Array and (value as Array).size() >= 2:
		var a: Array = value as Array
		return Vector2i(int(a[0]), int(a[1]))
	return Vector2i.ZERO


## Component-wise addition of any number of integer terms.
static func add_terms(terms: Array) -> Vector2i:
	var total := Vector2i.ZERO
	for term in terms:
		total += to_vec2i(term)
	return total


## Integer dot product: ux*vx + uy*vy (math.dot).
static func dot_i(a: Vector2i, b: Vector2i) -> int:
	return a.x * b.x + a.y * b.y


static func dot(u: Vector2, v: Vector2) -> float:
	return u.dot(v)


static func norm(v: Vector2) -> float:
	return sqrt(dot(v, v))


static func normalize(v: Vector2) -> Vector2:
	var length := norm(v)
	if length < NORMALIZE_EPSILON:
		return Vector2.ZERO
	return v / length


static func project_onto(u: Vector2, a: Vector2) -> Vector2:
	var aa := dot(a, a)
	if aa < PROJECT_EPSILON:
		return Vector2.ZERO
	return a * (dot(u, a) / aa)


static func slide_along_wall(v: Vector2, n: Vector2) -> Vector2:
	return v - project_onto(v, n)


## Trainer vision rule: inside the cone when the normalized dot product is at
## least cos(fov/2) (formulas.json trainer.fov_cos).
static func in_cone(direction_to_target: Vector2, facing: Vector2, fov_degrees: float) -> bool:
	return normalize(direction_to_target).dot(normalize(facing)) >= cos(deg_to_rad(fov_degrees) * 0.5)

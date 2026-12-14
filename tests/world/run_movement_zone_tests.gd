extends SceneTree
## Focused checks for the optional movement zones (Opsi Tantangan 1 & 3):
## wind force addition, ice momentum, and wall-normal projection.
##
##   godot --headless --path . -s tests/world/run_movement_zone_tests.gd
##
## Pure PlayerMover math only - no scene tree, no autoloads.

const PlayerMover = preload("res://scripts/world/player_mover.gd")

var failures := 0


func _init() -> void:
	_check_wind()
	_check_ice()
	_check_projection()
	print("MOVEMENT ZONE TESTS: %d failures" % failures)
	quit(0 if failures == 0 else 1)


func _check_wind() -> void:
	var motion := PlayerMover.velocity(Vector2(1, 0), false)
	_check(_with_wind(motion, Vector2(0.2, -0.1)) == motion + Vector2(0.2, -0.1),
		"wind adds its vector to the intended motion")
	_check(_with_wind(Vector2.ZERO, Vector2.ZERO) == Vector2.ZERO,
		"zero wind keeps zero motion")


func _check_ice() -> void:
	var velocity := PlayerMover.WALK_SPEED * Vector2.RIGHT
	var next := _ice_step(velocity, Vector2.ZERO, false)
	_check(next.x > 0.0 and next.x < velocity.x, "ice keeps momentum and decays without input")
	var slide := _ice_slide(next, 200)
	next = slide["velocity"]
	var slides: int = slide["steps"]
	_check(next == Vector2.ZERO and slides < 200, "ice momentum eventually stops")
	var driven := _ice_drive(Vector2.RIGHT, true, 200)
	_check(absf(driven.x - PlayerMover.ICE_SPRINT_SPEED) < 0.01 and absf(driven.y) < 0.01,
		"ice with sprint input converges to the legacy ice sprint speed")
	var slower := _ice_drive(Vector2.RIGHT, false, 60)
	_check(slower.x < driven.x, "walk input on ice is slower than sprint input")
	_check(PlayerMover.ICE_WALK_SPEED > PlayerMover.WALK_SPEED and PlayerMover.ICE_SPRINT_SPEED > PlayerMover.SPRINT_SPEED,
		"ice target speed is faster than normal ground (legacy movement.ice_target_speed)")


func _check_projection() -> void:
	var v := Vector2(1.2, -0.8)
	_check(_project_on_normal(v, true, false) == Vector2(0.0, -0.8),
		"blocked X keeps the tangential Y speed")
	_check(_project_on_normal(v, false, true) == Vector2(1.2, 0.0),
		"blocked Y keeps the tangential X speed")
	_check(_project_on_normal(v, true, true) == Vector2.ZERO,
		"corner collision removes both components")


func _check(passed: bool, description: String) -> void:
	if not passed:
		failures += 1
	print("%s %s" % ["PASS" if passed else "FAIL", description])


## --- Shim Rust (VvRunMovementZoneTests) + fallback GDScript asli ---
##
## Semua _check dan nilai golden tetap di file ini. Helper di bawah hanya
## meneruskan aritmetika murni ke Rust bila ekstensi dimuat.


func _with_wind(motion: Vector2, wind: Vector2) -> Vector2:
	if ClassDB.class_exists("VvRunMovementZoneTests"):
		return ClassDB.class_call_static("VvRunMovementZoneTests", "with_wind", motion, wind)
	return _gd_with_wind(motion, wind)


func _ice_step(velocity: Vector2, dir: Vector2, sprinting: bool, friction: float = 0.9) -> Vector2:
	if ClassDB.class_exists("VvRunMovementZoneTests"):
		return ClassDB.class_call_static("VvRunMovementZoneTests", "ice_step", velocity, dir, sprinting,
			PlayerMover.ICE_WALK_SPEED, PlayerMover.ICE_SPRINT_SPEED, friction)
	return _gd_ice_step(velocity, dir, sprinting, friction)


func _ice_slide(velocity: Vector2, max_steps: int) -> Dictionary:
	if ClassDB.class_exists("VvRunMovementZoneTests"):
		return ClassDB.class_call_static("VvRunMovementZoneTests", "ice_slide", velocity,
			PlayerMover.ICE_WALK_SPEED, PlayerMover.ICE_SPRINT_SPEED, 0.9, max_steps)
	return _gd_ice_slide(velocity, max_steps)


func _ice_drive(dir: Vector2, sprinting: bool, steps: int) -> Vector2:
	if ClassDB.class_exists("VvRunMovementZoneTests"):
		return ClassDB.class_call_static("VvRunMovementZoneTests", "ice_drive", dir, sprinting, steps,
			PlayerMover.ICE_WALK_SPEED, PlayerMover.ICE_SPRINT_SPEED, 0.9)
	return _gd_ice_drive(dir, sprinting, steps)


func _project_on_normal(v: Vector2, blocked_x: bool, blocked_y: bool) -> Vector2:
	if ClassDB.class_exists("VvRunMovementZoneTests"):
		return ClassDB.class_call_static("VvRunMovementZoneTests", "project_on_normal", v, blocked_x, blocked_y)
	return _gd_project_on_normal(v, blocked_x, blocked_y)


func _gd_with_wind(motion: Vector2, wind: Vector2) -> Vector2:
	return PlayerMover.with_wind(motion, wind)


func _gd_ice_step(velocity: Vector2, dir: Vector2, sprinting: bool, friction: float) -> Vector2:
	return PlayerMover.ice_velocity(velocity, dir, sprinting, friction)


func _gd_ice_slide(velocity: Vector2, max_steps: int) -> Dictionary:
	var next := velocity
	var steps := 0
	while next.length() > 0.0 and steps < max_steps:
		next = PlayerMover.ice_velocity(next, Vector2.ZERO, false)
		steps += 1
	return {"velocity": next, "steps": steps}


func _gd_ice_drive(dir: Vector2, sprinting: bool, steps: int) -> Vector2:
	var driven := Vector2.ZERO
	for i in steps:
		driven = PlayerMover.ice_velocity(driven, dir, sprinting)
	return driven


func _gd_project_on_normal(v: Vector2, blocked_x: bool, blocked_y: bool) -> Vector2:
	return PlayerMover.project_on_normal(v, blocked_x, blocked_y)

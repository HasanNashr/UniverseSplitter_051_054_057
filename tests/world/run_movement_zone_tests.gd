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
	_check(PlayerMover.with_wind(motion, Vector2(0.2, -0.1)) == motion + Vector2(0.2, -0.1),
		"wind adds its vector to the intended motion")
	_check(PlayerMover.with_wind(Vector2.ZERO, Vector2.ZERO) == Vector2.ZERO,
		"zero wind keeps zero motion")


func _check_ice() -> void:
	var velocity := PlayerMover.WALK_SPEED * Vector2.RIGHT
	var next := PlayerMover.ice_velocity(velocity, Vector2.ZERO, false)
	_check(next.x > 0.0 and next.x < velocity.x, "ice keeps momentum and decays without input")
	var slides := 0
	while next.length() > 0.0 and slides < 200:
		next = PlayerMover.ice_velocity(next, Vector2.ZERO, false)
		slides += 1
	_check(next == Vector2.ZERO and slides < 200, "ice momentum eventually stops")
	var driven := Vector2.ZERO
	for i in 200:
		driven = PlayerMover.ice_velocity(driven, Vector2.RIGHT, true)
	_check(absf(driven.x - PlayerMover.ICE_SPRINT_SPEED) < 0.01 and absf(driven.y) < 0.01,
		"ice with sprint input converges to the legacy ice sprint speed")
	var slower := Vector2.ZERO
	for i in 60:
		slower = PlayerMover.ice_velocity(slower, Vector2.RIGHT, false)
	_check(slower.x < driven.x, "walk input on ice is slower than sprint input")
	_check(PlayerMover.ICE_WALK_SPEED > PlayerMover.WALK_SPEED and PlayerMover.ICE_SPRINT_SPEED > PlayerMover.SPRINT_SPEED,
		"ice target speed is faster than normal ground (legacy movement.ice_target_speed)")


func _check_projection() -> void:
	var v := Vector2(1.2, -0.8)
	_check(PlayerMover.project_on_normal(v, true, false) == Vector2(0.0, -0.8),
		"blocked X keeps the tangential Y speed")
	_check(PlayerMover.project_on_normal(v, false, true) == Vector2(1.2, 0.0),
		"blocked Y keeps the tangential X speed")
	_check(PlayerMover.project_on_normal(v, true, true) == Vector2.ZERO,
		"corner collision removes both components")


func _check(passed: bool, description: String) -> void:
	if not passed:
		failures += 1
	print("%s %s" % ["PASS" if passed else "FAIL", description])

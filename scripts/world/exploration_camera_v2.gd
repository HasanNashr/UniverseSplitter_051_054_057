extends Camera2D
## Framing for the rendered world only. Coordinates remain in logical pixels.
##
## Port ke Rust (gdext): matematika follow (clamp, look-ahead, smoothing,
## grace gerak, latch reduced-motion platform) dipegang VvExplorationCameraV2
## bila ekstensi dimuat; jika tidak, metode jatuh ke implementasi GDScript
## asli (_gd_). @export dan node Camera2D tetap di sini.

@export_range(0.0, 24.0, 1.0) var look_ahead_pixels := 12.0
@export_range(1.0, 30.0, 0.5) var follow_rate := 12.0
@export_range(1.0, 30.0, 0.5) var look_ahead_rate := 7.0
@export_range(16.0, 256.0, 1.0) var teleport_threshold := 64.0
## Keep motion continuous when rendering faster than the fixed movement tick.
@export_range(0.0, 0.2, 0.01) var movement_grace_seconds := 0.06

var _top_left := Vector2.ZERO
var _last_center := Vector2.ZERO
var _last_view := Vector2.ZERO
var _look_ahead := Vector2.ZERO
var _movement_grace_left := 0.0
var _platform_reduced := false
var _rust: Object = null


func _ensure_rust() -> void:
	if _rust != null:
		return
	if ClassDB.class_exists("VvExplorationCameraV2"):
		_rust = ClassDB.class_call_static("VvExplorationCameraV2", "create")


func follow_exploration(center: Vector2, facing: Vector2, view_size: Vector2,
		map_size: Vector2, delta: float, reset: bool) -> Vector2:
	_ensure_rust()
	if _rust != null:
		var plan: Dictionary = _rust.call("follow", center, facing, view_size, map_size, delta, reset,
			look_ahead_pixels, follow_rate, look_ahead_rate, teleport_threshold, movement_grace_seconds,
			VfMotion.prefers_reduced_motion(), VfTheme.session_reduced_motion)
		position = plan["position"]
		return plan["top_left"]
	return _gd_follow_exploration(center, facing, view_size, map_size, delta, reset)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_follow_exploration(center: Vector2, facing: Vector2, view_size: Vector2,
		map_size: Vector2, delta: float, reset: bool) -> Vector2:
	var teleported := center.distance_squared_to(_last_center) > teleport_threshold * teleport_threshold
	var snap := reset or view_size != _last_view or teleported
	if reset or _last_view == Vector2.ZERO:
		_platform_reduced = VfMotion.prefers_reduced_motion()
	var reduced := _platform_reduced or VfTheme.session_reduced_motion
	var moving := center.distance_squared_to(_last_center) > 0.001
	var bounds := (map_size - view_size).max(Vector2.ZERO)
	if snap or reduced:
		_look_ahead = Vector2.ZERO
		_movement_grace_left = 0.0
		_top_left = (center - view_size * 0.5).clamp(Vector2.ZERO, bounds)
	else:
		_movement_grace_left = movement_grace_seconds if moving else maxf(0.0, _movement_grace_left - delta)
		var desired_offset := facing.normalized() * look_ahead_pixels if moving or _movement_grace_left > 0.0 else Vector2.ZERO
		_look_ahead = _look_ahead.lerp(desired_offset, 1.0 - exp(-look_ahead_rate * delta))
		var target := (center + _look_ahead - view_size * 0.5).clamp(Vector2.ZERO, bounds)
		_top_left = _top_left.lerp(target, 1.0 - exp(-follow_rate * delta))
		if _top_left.distance_squared_to(target) < 0.0625:
			_top_left = target
	_last_center = center
	_last_view = view_size
	position = (_top_left + view_size * 0.5).round()
	return _top_left

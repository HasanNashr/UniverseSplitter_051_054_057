extends CharacterBody2D
## Placeholder player: colored square, 8-way movement, clamped to the viewport.
##
## Port ke Rust (gdext): matematika gerak dipegang VvPlayer bila ekstensi
## dimuat; jika tidak, jalur jatuh ke implementasi GDScript asli (_gd_).

@export var speed := 300.0


func _physics_process(_delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = _velocity_for(direction, speed)
	move_and_slide()
	position = _clamped_position(position, get_viewport_rect().size, 28.0)


# --- Jembatan Rust / fallback GDScript ---------------------------------

func _velocity_for(direction: Vector2, move_speed: float) -> Vector2:
	if ClassDB.class_exists("VvPlayer"):
		return ClassDB.class_call_static("VvPlayer", "velocity_for", direction, move_speed)
	return _gd_velocity_for(direction, move_speed)


func _clamped_position(pos: Vector2, bounds: Vector2, margin: float) -> Vector2:
	if ClassDB.class_exists("VvPlayer"):
		return ClassDB.class_call_static("VvPlayer", "clamped_position", pos, bounds, margin)
	return _gd_clamped_position(pos, bounds, margin)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_velocity_for(direction: Vector2, move_speed: float) -> Vector2:
	return direction * move_speed


func _gd_clamped_position(pos: Vector2, bounds: Vector2, margin: float) -> Vector2:
	if bounds.x > margin * 2.0 and bounds.y > margin * 2.0:
		return pos.clamp(Vector2(margin, margin), bounds - Vector2(margin, margin))
	return pos

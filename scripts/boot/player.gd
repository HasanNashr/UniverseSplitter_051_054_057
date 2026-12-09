extends CharacterBody2D
## Placeholder player: colored square, 8-way movement, clamped to the viewport.

@export var speed := 300.0


func _physics_process(_delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * speed
	move_and_slide()
	var bounds := get_viewport_rect().size
	if bounds.x > 56.0 and bounds.y > 56.0:
		position = position.clamp(Vector2(28, 28), bounds - Vector2(28, 28))

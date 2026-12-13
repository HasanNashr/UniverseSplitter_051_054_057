extends Node2D
## Facing/velocity vector overlay for the player actor (Opsi Tantangan 4:
## representasi grafis vektor arah). Draws the normalized facing direction,
## longer and teal while sprinting. Purely visual: never affects movement,
## collision or the authoritative world state.

@export var walk_color := Color(0.98, 0.85, 0.35, 0.95)
@export var run_color := Color(0.35, 0.95, 0.9, 0.95)
@export var base_length := 16.0
@export var run_extra_length := 10.0
@export var head_radius := 2.5
@export var line_width := 2.0

var _direction := Vector2.DOWN
var _sprinting := false


## Called by WorldView with the presentation facing and sprint state.
func set_vector(direction: Vector2, sprinting: bool) -> void:
	var next := direction if direction.length_squared() > 0.0001 else Vector2.DOWN
	next = next.normalized()
	if next.is_equal_approx(_direction) and sprinting == _sprinting:
		return
	_direction = next
	_sprinting = sprinting
	queue_redraw()


func _draw() -> void:
	var color := run_color if _sprinting else walk_color
	var length := base_length + (run_extra_length if _sprinting else 0.0)
	var tip := _direction * length
	draw_line(Vector2.ZERO, tip, color, line_width)
	draw_circle(tip, head_radius, color)

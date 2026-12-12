class_name ResourceGauge
extends ProgressBar
## Vector Flow resource gauge.
##
## Extends ProgressBar so the existing HP binding keeps working, but draws the
## original indicators on top: segment notches, a diamond cap at the current
## value and a thin baseline. All parameters are exported and editable in the
## Inspector; the numeric value stays a normal ProgressBar value.

@export var segments := 5
@export var notch_color := Color(0.027451, 0.0901961, 0.145098, 0.9)
@export var cap_color := Color(0.945098, 0.913725, 0.847059, 1)
@export var baseline_color := Color(0.847059, 0.705882, 0.470588, 0.55)


func _ready() -> void:
	value_changed.connect(func(_value: float) -> void: queue_redraw())
	resized.connect(queue_redraw)


func _draw() -> void:
	var width := size.x
	var height := size.y
	if width <= 2.0:
		return
	draw_line(Vector2(0, height), Vector2(width, height), baseline_color, 1.0)
	if segments > 1:
		for i in range(1, segments):
			var x := roundf(width * float(i) / float(segments))
			draw_line(Vector2(x, 0), Vector2(x, height), notch_color, 1.0)
	var ratio := clampf(value / maxf(max_value, 0.0001), 0.0, 1.0)
	var cap_x := clampf(roundf(width * ratio), 4.0, width - 4.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(cap_x, height * 0.5 - 4),
		Vector2(cap_x + 4, height * 0.5),
		Vector2(cap_x, height * 0.5 + 4),
		Vector2(cap_x - 4, height * 0.5),
	]), cap_color)

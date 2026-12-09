class_name TimingStrip
extends Control
## Timing indicator for strike locks and enemy reactions.
##
## The legacy timer counts down (`u16`), so the cursor moves left to right as
## the remaining time shrinks. The coloured window is exactly the legacy
## `strike_ready`, parry or dodge range; it is drawn, never inferred by feel.

var max_value := 24
var value := 24
var window_lo := 6
var window_hi := 12
var window_color := VfTheme.GOLD
var secondary_lo := -1
var secondary_hi := -1
var secondary_color := VfTheme.DANGER
var label := ""


func _ready() -> void:
	custom_minimum_size = Vector2(0, 14)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func configure(max_v: int, window_min: int, window_max: int, color: Color) -> void:
	max_value = maxi(max_v, 1)
	window_lo = window_min
	window_hi = window_max
	window_color = color
	secondary_lo = -1
	secondary_hi = -1
	queue_redraw()


func set_secondary(window_min: int, window_max: int, color: Color) -> void:
	secondary_lo = window_min
	secondary_hi = window_max
	secondary_color = color
	queue_redraw()


func set_value(v: int) -> void:
	if value == v:
		return
	value = v
	queue_redraw()


func _x_for(timer: int) -> float:
	var ratio := 1.0 - clampf(float(timer) / float(max_value), 0.0, 1.0)
	return ratio * size.x


func _draw() -> void:
	var track := Rect2(0, size.y * 0.35, size.x, size.y * 0.3)
	draw_rect(track, Color("#05101a"))
	if secondary_lo >= 0:
		var sx0 := _x_for(secondary_hi)
		var sx1 := _x_for(secondary_lo)
		draw_rect(Rect2(sx0, track.position.y, sx1 - sx0, track.size.y), Color(secondary_color, 0.35))
	var x0 := _x_for(window_hi)
	var x1 := _x_for(window_lo)
	draw_rect(Rect2(x0, track.position.y - 1, x1 - x0, track.size.y + 2), Color(window_color, 0.55))
	var cursor := _x_for(value)
	draw_line(Vector2(cursor, 0), Vector2(cursor, size.y), VfTheme.IVORY, 2.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(cursor, size.y * 0.5 - 6),
		Vector2(cursor + 5, size.y * 0.5),
		Vector2(cursor, size.y * 0.5 + 6),
		Vector2(cursor - 5, size.y * 0.5),
	]), VfTheme.IVORY)
	draw_circle(Vector2(cursor, size.y * 0.5), 2.0, VfTheme.NAVY)
	if label != "":
		draw_string(ThemeDB.fallback_font, Vector2(2, size.y * 0.5 + 4), label,
			HORIZONTAL_ALIGNMENT_LEFT, size.x - 4, 10, Color(VfTheme.MUTED, 0.8))

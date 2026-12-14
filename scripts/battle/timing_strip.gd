class_name TimingStrip
extends Control
## Timing indicator for strike locks and enemy reactions.
##
## The legacy timer counts down (`u16`), so the cursor moves left to right as
## the remaining time shrinks. The coloured window is exactly the legacy
## `strike_ready`, parry or dodge range; it is drawn, never inferred by feel.
##
## Port ke Rust (gdext): VvTimingStrip menghitung geometri kursor/jendela;
## node ini tetap Control dan hanya menggambar. Bila ekstensi tidak dimuat,
## metode jatuh ke implementasi GDScript asli (_gd).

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
	if ClassDB.class_exists("VvTimingStrip"):
		max_value = ClassDB.class_call_static("VvTimingStrip", "configured_max", max_v)
	else:
		max_value = _gd_configured_max(max_v)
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
	if ClassDB.class_exists("VvTimingStrip"):
		return ClassDB.class_call_static("VvTimingStrip", "x_for", timer, max_value, size.x)
	return _gd_x_for(timer)


func _draw_metrics() -> Dictionary:
	if ClassDB.class_exists("VvTimingStrip"):
		return ClassDB.class_call_static("VvTimingStrip", "draw_metrics",
			size, max_value, value, window_lo, window_hi, secondary_lo, secondary_hi)
	return _gd_draw_metrics()


func _draw() -> void:
	var metrics: Dictionary = _draw_metrics()
	var track: Rect2 = metrics["track"]
	draw_rect(track, Color("#05101a"))
	if bool(metrics["has_secondary"]):
		draw_rect(metrics["secondary"], Color(secondary_color, 0.35))
	draw_rect(metrics["window"], Color(window_color, 0.55))
	draw_line(metrics["cursor_top"], metrics["cursor_bottom"], VfTheme.IVORY, 2.0)
	draw_colored_polygon(metrics["diamond"], VfTheme.IVORY)
	draw_circle(metrics["cursor_center"], 2.0, VfTheme.NAVY)
	if label != "":
		draw_string(ThemeDB.fallback_font, Vector2(2, size.y * 0.5 + 4), label,
			HORIZONTAL_ALIGNMENT_LEFT, size.x - 4, 10, Color(VfTheme.MUTED, 0.8))


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_configured_max(max_v: int) -> int:
	return maxi(max_v, 1)


func _gd_x_for(timer: int) -> float:
	var ratio := 1.0 - clampf(float(timer) / float(max_value), 0.0, 1.0)
	return ratio * size.x


func _gd_draw_metrics() -> Dictionary:
	var track := Rect2(0, size.y * 0.35, size.x, size.y * 0.3)
	var out := {
		"track": track,
		"has_secondary": secondary_lo >= 0,
		"secondary": Rect2(),
		"window": Rect2(),
		"cursor_x": 0.0,
		"cursor_top": Vector2.ZERO,
		"cursor_bottom": Vector2.ZERO,
		"diamond": PackedVector2Array(),
		"cursor_center": Vector2.ZERO,
	}
	if secondary_lo >= 0:
		var sx0 := _gd_x_for(secondary_hi)
		var sx1 := _gd_x_for(secondary_lo)
		out["secondary"] = Rect2(sx0, track.position.y, sx1 - sx0, track.size.y)
	var x0 := _gd_x_for(window_hi)
	var x1 := _gd_x_for(window_lo)
	out["window"] = Rect2(x0, track.position.y - 1, x1 - x0, track.size.y + 2)
	var cursor := _gd_x_for(value)
	out["cursor_x"] = cursor
	out["cursor_top"] = Vector2(cursor, 0)
	out["cursor_bottom"] = Vector2(cursor, size.y)
	out["diamond"] = PackedVector2Array([
		Vector2(cursor, size.y * 0.5 - 6),
		Vector2(cursor + 5, size.y * 0.5),
		Vector2(cursor, size.y * 0.5 + 6),
		Vector2(cursor - 5, size.y * 0.5),
	])
	out["cursor_center"] = Vector2(cursor, size.y * 0.5)
	return out

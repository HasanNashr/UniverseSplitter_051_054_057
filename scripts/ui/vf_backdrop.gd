class_name VfBackdrop
extends Control
## Decorative crystal-plane artwork drawn in code. It scales with its Control,
## never captures the pointer and carries no semantic weight (aria-hidden
## equivalent), exactly like the web scene's background shapes.
##
## Port ke Rust (gdext): tata letak (poligon, bingkai, serpihan, garis arah)
## dihitung VvVfBackdrop bila ekstensi dimuat; jika tidak, metode jatuh ke
## implementasi GDScript asli (_gd_). Anggota accent/unit tetap di sini.

var accent := VfTheme.TEAL
var unit := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_on_resized)


func _on_resized() -> void:
	queue_redraw()


func _draw() -> void:
	var s := size
	if s.x <= 0.0 or s.y <= 0.0:
		return
	var data := _layout()
	unit = float(data["unit"])
	draw_colored_polygon(data["plane"], data["plane_color"])
	draw_colored_polygon(data["mid"], data["mid_color"])
	draw_polyline(data["frame"], data["frame_color"], 1.0, true)
	for shard in data["shards"]:
		draw_colored_polygon(shard["points"], shard["color"])
	draw_line(data["line_from"], data["line_to"], data["line_color"], 1.0, true)


func _layout() -> Dictionary:
	if ClassDB.class_exists("VvVfBackdrop"):
		return ClassDB.class_call_static("VvVfBackdrop", "layout", size, accent, VfTheme.GOLD)
	return _gd_layout()


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_layout() -> Dictionary:
	var s := size
	var unit_value := minf(s.x, s.y)
	var faint := Color(accent, 0.06)
	var mid := Color(accent, 0.10)
	var gold := Color(VfTheme.GOLD, 0.08)
	var inset := 10.0
	var cut := minf(26.0, unit_value * 0.06)
	var frame := PackedVector2Array([
		Vector2(inset + cut, inset), Vector2(s.x - inset, inset),
		Vector2(s.x - inset, s.y - inset - cut), Vector2(s.x - inset - cut, s.y - inset),
		Vector2(inset, s.y - inset), Vector2(inset, inset + cut),
	])
	frame.append(frame[0])
	var shard := minf(64.0, unit_value * 0.16)
	var shards: Array = [
		{
			"points": _shard(Vector2(inset + shard * 0.7, s.y - inset - shard * 2.4), shard),
			"color": Color(accent, 0.16),
		},
		{
			"points": _shard(Vector2(s.x - inset - shard * 1.6, inset + shard * 0.8), shard * 0.62),
			"color": gold,
		},
		{
			"points": _shard(Vector2(s.x - inset - shard * 2.2, s.y - inset - shard * 1.1), shard * 0.4),
			"color": Color(accent, 0.12),
		},
	]
	return {
		"unit": unit_value,
		"plane": PackedVector2Array([
			Vector2(s.x * 0.52, 0), Vector2(s.x, 0), Vector2(s.x, s.y), Vector2(s.x * 0.18, s.y),
		]),
		"plane_color": faint,
		"mid": PackedVector2Array([Vector2(s.x * 0.8, 0), Vector2(s.x, 0), Vector2(s.x, s.y * 0.42)]),
		"mid_color": mid,
		"frame": frame,
		"frame_color": Color(VfTheme.GOLD, 0.35),
		"shards": shards,
		"line_from": Vector2(inset + shard * 1.1, s.y - inset - shard * 2.2),
		"line_to": Vector2(s.x * 0.46, s.y * 0.58),
		"line_color": Color(accent, 0.20),
	}


func _shard(at: Vector2, size_px: float) -> PackedVector2Array:
	var h := size_px
	var w := size_px * 0.48
	return PackedVector2Array([
		at + Vector2(0, -h * 0.5), at + Vector2(w * 0.5, -h * 0.1),
		at + Vector2(0, h * 0.5), at + Vector2(-w * 0.5, -h * 0.1),
	])

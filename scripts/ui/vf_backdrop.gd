class_name VfBackdrop
extends Control
## Decorative crystal-plane artwork drawn in code. It scales with its Control,
## never captures the pointer and carries no semantic weight (aria-hidden
## equivalent), exactly like the web scene's background shapes.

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
	unit = minf(s.x, s.y)
	var faint := Color(accent, 0.06)
	var mid := Color(accent, 0.10)
	var gold := Color(VfTheme.GOLD, 0.08)
	# Large diagonal plane behind the content.
	draw_colored_polygon(
		PackedVector2Array([Vector2(s.x * 0.52, 0), Vector2(s.x, 0), Vector2(s.x, s.y), Vector2(s.x * 0.18, s.y)]),
		faint
	)
	draw_colored_polygon(
		PackedVector2Array([Vector2(s.x * 0.8, 0), Vector2(s.x, 0), Vector2(s.x, s.y * 0.42)]),
		mid
	)
	# Gold hairline frame with cut corners.
	var inset := 10.0
	var cut := minf(26.0, unit * 0.06)
	var frame := PackedVector2Array([
		Vector2(inset + cut, inset), Vector2(s.x - inset, inset),
		Vector2(s.x - inset, s.y - inset - cut), Vector2(s.x - inset - cut, s.y - inset),
		Vector2(inset, s.y - inset), Vector2(inset, inset + cut),
	])
	draw_polyline(frame + PackedVector2Array([frame[0]]), Color(VfTheme.GOLD, 0.35), 1.0, true)
	# Crystal shards.
	var shard := minf(64.0, unit * 0.16)
	_shard(Vector2(inset + shard * 0.7, s.y - inset - shard * 2.4), shard, Color(accent, 0.16))
	_shard(Vector2(s.x - inset - shard * 1.6, inset + shard * 0.8), shard * 0.62, gold)
	_shard(Vector2(s.x - inset - shard * 2.2, s.y - inset - shard * 1.1), shard * 0.4, Color(accent, 0.12))
	# Direction line from the shard cluster toward the copy column.
	draw_line(
		Vector2(inset + shard * 1.1, s.y - inset - shard * 2.2),
		Vector2(s.x * 0.46, s.y * 0.58),
		Color(accent, 0.20), 1.0, true
	)


func _shard(at: Vector2, size_px: float, color: Color) -> void:
	var h := size_px
	var w := size_px * 0.48
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(0, -h * 0.5), at + Vector2(w * 0.5, -h * 0.1),
		at + Vector2(0, h * 0.5), at + Vector2(-w * 0.5, -h * 0.1),
	]), color)

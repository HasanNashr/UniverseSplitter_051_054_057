class_name VfWipe
extends Control
## Decorative crystal-plane wipe from the storyboard: a diagonal leading edge
## sweeps across the screen with diamond particles. It never receives input
## and is skipped entirely under reduced motion.

var progress := 0.0:
	set(value):
		progress = clampf(value, 0.0, 1.0)
		queue_redraw()
var direction := 1.0
var accent := VfTheme.TEAL


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var s := size
	if s.x <= 0.0 or s.y <= 0.0 or progress <= 0.0:
		return
	var travel := s.x * 1.35
	var edge := -s.x * 0.35 + travel * progress if direction > 0.0 else s.x * 1.35 - travel * progress
	var skew := s.y * 0.22
	var plane := Color(VfTheme.NAVY, 0.92)
	var glow := Color(accent, 0.18)
	var bright := Color(VfTheme.IVORY, 0.5)
	if direction > 0.0:
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, 0), Vector2(maxf(0.0, edge), 0),
			Vector2(maxf(0.0, edge - skew), s.y), Vector2(0, s.y),
		]), plane)
		draw_colored_polygon(PackedVector2Array([
			Vector2(maxf(0.0, edge - skew * 0.55), 0), Vector2(maxf(0.0, edge), 0),
			Vector2(maxf(0.0, edge - skew), s.y), Vector2(maxf(0.0, edge - skew * 1.55), s.y),
		]), glow)
		draw_line(Vector2(edge, 0), Vector2(edge - skew, s.y), bright, 2.0, true)
	else:
		draw_colored_polygon(PackedVector2Array([
			Vector2(minf(s.x, edge), 0), Vector2(s.x, 0),
			Vector2(s.x, s.y), Vector2(minf(s.x, edge - skew), s.y),
		]), plane)
		draw_colored_polygon(PackedVector2Array([
			Vector2(minf(s.x, edge), 0), Vector2(minf(s.x, edge + skew * 0.55), 0),
			Vector2(minf(s.x, edge - skew * 0.45), s.y), Vector2(minf(s.x, edge - skew), s.y),
		]), glow)
		draw_line(Vector2(edge, 0), Vector2(edge - skew, s.y), bright, 2.0, true)
	# Diamond trail behind the edge.
	for i in 5:
		var t := float(i) / 5.0
		var x := edge - direction * (30.0 + t * s.x * 0.22)
		if x < -20.0 or x > s.x + 20.0:
			continue
		var y := s.y * (0.18 + 0.16 * float(i))
		var d := 5.0 + 9.0 * (1.0 - t)
		draw_colored_polygon(PackedVector2Array([
			Vector2(x, y - d), Vector2(x + d * 0.6, y),
			Vector2(x, y + d), Vector2(x - d * 0.6, y),
		]), Color(accent, 0.5 * (1.0 - t) + 0.1))

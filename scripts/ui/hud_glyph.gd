extends Control
## Font-independent HUD icon. The bundled Web fonts have no ▲ ◀ ▼ ▶ or ◆
## glyphs (the browser renders .notdef boxes), so these shapes are drawn with
## primitives and look identical in the native and WebAssembly builds.

enum Shape { UP, LEFT, DOWN, RIGHT, DIAMOND }

@export var shape := Shape.UP:
	set(value):
		shape = value
		queue_redraw()
@export var color := Color(0.95, 0.91, 0.85):
	set(value):
		color = value
		queue_redraw()
## Fraction of the shorter side used by the icon.
@export_range(0.15, 0.5, 0.01) var extent_ratio := 0.32


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var extent := minf(size.x, size.y) * extent_ratio
	var center := size * 0.5
	if shape == Shape.DIAMOND:
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(0, -extent), center + Vector2(extent, 0),
			center + Vector2(0, extent), center + Vector2(-extent, 0),
		]), color)
		return
	var facing: Vector2 = [Vector2.UP, Vector2.LEFT, Vector2.DOWN, Vector2.RIGHT][shape]
	var wing := facing.orthogonal()
	draw_colored_polygon(PackedVector2Array([
		center + facing * extent,
		center - facing * extent * 0.72 + wing * extent * 0.82,
		center - facing * extent * 0.72 - wing * extent * 0.82,
	]), color)

extends Control
## Font-independent HUD icon. The bundled Web fonts have no ▲ ◀ ▼ ▶ or ◆
## glyphs (the browser renders .notdef boxes), so these shapes are drawn with
## primitives and look identical in the native and WebAssembly builds.
##
## Port ke Rust (gdext): geometri poligon dihitung VvHudGlyph bila ekstensi
## dimuat; jika tidak, metode jatuh ke implementasi GDScript asli (_gd_).
## Enum, @export dan warna tetap hidup di file ini.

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
	draw_colored_polygon(_polygon(), color)


func _polygon() -> PackedVector2Array:
	if ClassDB.class_exists("VvHudGlyph"):
		return ClassDB.class_call_static("VvHudGlyph", "polygon", size, shape, extent_ratio)
	return _gd_polygon()


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_polygon() -> PackedVector2Array:
	var extent := minf(size.x, size.y) * extent_ratio
	var center := size * 0.5
	if shape == Shape.DIAMOND:
		return PackedVector2Array([
			center + Vector2(0, -extent), center + Vector2(extent, 0),
			center + Vector2(0, extent), center + Vector2(-extent, 0),
		])
	var facing: Vector2 = [Vector2.UP, Vector2.LEFT, Vector2.DOWN, Vector2.RIGHT][shape]
	var wing := facing.orthogonal()
	return PackedVector2Array([
		center + facing * extent,
		center - facing * extent * 0.72 + wing * extent * 0.82,
		center - facing * extent * 0.72 - wing * extent * 0.82,
	])

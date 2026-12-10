extends Control
## Puzzle visuals only: coordinate arrows for the public terms, no answers.
const COLORS := [Color("#62e0d2"), Color("#f0cc83"), Color("#b5a5f7")]
var terms: Array = []
var selected: Array = []
var selection_mode := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func set_terms(values: Array, active: Array = [], selection := false) -> void:
	terms = values.duplicate()
	selected = active.duplicate()
	selection_mode = selection
	queue_redraw()

func _draw() -> void:
	if size.x < 30 or size.y < 30:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("#071925"))
	var unit := minf((size.x - 28.0) / 12.0, (size.y - 28.0) / 12.0)
	var center := size * 0.5
	var font := ThemeDB.fallback_font
	for i in range(-5, 6):
		var x := center.x + i * unit
		var y := center.y + i * unit
		var shade := Color("#315c70") if i == 0 else Color("#173a47")
		draw_line(Vector2(x, center.y - 5.0 * unit), Vector2(x, center.y + 5.0 * unit), shade, 1.0)
		draw_line(Vector2(center.x - 5.0 * unit, y), Vector2(center.x + 5.0 * unit, y), shade, 1.0)
		if i != 0 and i % 2 == 0:
			draw_string(font, Vector2(x - 5, center.y + 14), str(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, VfTheme.MUTED)
			draw_string(font, Vector2(center.x + 6, y - 3), str(-i), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, VfTheme.MUTED)
	draw_string(font, center + Vector2(5.2 * unit, 5), "X", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, VfTheme.IVORY)
	draw_string(font, center + Vector2(5, -5.15 * unit), "Y", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, VfTheme.IVORY)
	draw_circle(center, 3.0, VfTheme.IVORY)
	for i in terms.size():
		var term: Vector2i = terms[i]
		var endpoint := center + Vector2(term.x, -term.y) * unit
		var direction := center.direction_to(endpoint)
		if direction.length_squared() == 0.0:
			continue
		var color: Color = COLORS[i % COLORS.size()]
		if selection_mode and not selected.has(i):
			color = Color(color, 0.45)
		var left := direction.orthogonal()
		var head := minf(10.0, unit * 0.6)
		draw_line(center, endpoint - direction * head * 0.5, color, 3.0, true)
		draw_colored_polygon(PackedVector2Array([endpoint, endpoint - direction * head + left * head * 0.46, endpoint - direction * head - left * head * 0.46]), color)
		draw_string(font, endpoint + Vector2(6, -6), ["A", "B", "C"][i] if i < 3 else str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, color)

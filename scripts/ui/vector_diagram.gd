extends Control
## Puzzle visuals only: coordinate grid and colored arrows for the public
## terms. The expected result is never passed in, so it can never be drawn.
const COLORS := [Color("#62e0d2"), Color("#f0cc83"), Color("#b5a5f7"), Color("#e08ab0")]
const LETTERS: Array[String] = ["A", "B", "C", "D"]
const BACKGROUND := Color("#071925")
const GRID_LINE := Color("#16394a")
const AXIS_LINE := Color("#3f7186")

# --- Editable tuning (inspector) -----------------------------------------

@export_group("Grid")
## Smallest half-span of the coordinate grid, and the padding beyond data.
@export var min_reach := 3
@export var span_padding := 2
## Below this widget size the diagram draws nothing.
@export var min_draw_size := 30.0
## Margin kept around the grid inside the widget.
@export var grid_pad := 26.0
@export var label_size := 12
@export var tick_size := 11

@export_group("Arrows")
@export var term_head_max := 11.0
@export var extra_head_max := 9.0
## Minimum drawn angle before the harbor arc appears, and its max radius.
@export var angle_min_delta := 0.15
@export var angle_radius_max := 26.0

var terms: Array = []
var selected: Array = []
var selection_mode := false
var problem_kind := ""
var preview := Vector2i.ZERO
var has_preview := false
var answer := Vector2i.ZERO
var show_answer := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(queue_redraw)

func set_terms(values: Array, active: Array = [], selection := false) -> void:
	terms = values.duplicate()
	selected = active.duplicate()
	selection_mode = selection
	queue_redraw()

## Which puzzle the grid belongs to; only changes captions and decoration.
func set_problem(kind: String) -> void:
	problem_kind = kind
	queue_redraw()

## The player's own typed vector, never the expected result.
func set_answer(value: Vector2i, visible := false) -> void:
	answer = value
	show_answer = visible
	queue_redraw()

## Sum of the selected forest currents. The math model exposes this preview
## on purpose; it never exposes the pond target.
func set_preview(value: Vector2i, visible := false) -> void:
	preview = value
	has_preview = visible
	queue_redraw()

func _span() -> int:
	var reach := min_reach
	for term in terms:
		var value := _vec2i(term)
		reach = maxi(reach, maxi(absi(value.x), absi(value.y)))
	if has_preview:
		reach = maxi(reach, maxi(absi(preview.x), absi(preview.y)))
	return reach + span_padding


## Terms arrive as Vector2i from the legacy puzzles and as Vector2 from the
## authored Bab 4 resource; the grid only needs their rounded integer cell.
func _vec2i(term: Variant) -> Vector2i:
	if term is Vector2i:
		return term
	if term is Vector2:
		var value: Vector2 = term
		return Vector2i(roundi(value.x), roundi(value.y))
	return Vector2i.ZERO

func _draw() -> void:
	if size.x < min_draw_size or size.y < min_draw_size:
		return
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND)
	var font := ThemeDB.fallback_font
	var span := _span()
	var pad := grid_pad
	var unit := minf((size.x - pad * 2.0) / float(span * 2), (size.y - pad * 2.0) / float(span * 2))
	if unit <= 1.0:
		return
	var center := size * 0.5
	_draw_grid(font, center, unit, span)
	for i in terms.size():
		_draw_term(font, i, center, unit)
	if problem_kind == "harbor" and terms.size() >= 2:
		_draw_angle(font, center, unit)
	if has_preview:
		_draw_extra(font, center, preview, unit, VfTheme.GOLD, "jumlah pilihan (%d, %d)" % [preview.x, preview.y])
	if show_answer and absi(answer.x) <= span - 1 and absi(answer.y) <= span - 1:
		_draw_extra(font, center, answer, unit, VfTheme.IVORY, "jawabanmu (%d, %d)" % [answer.x, answer.y])
	_draw_captions(font, center, span * unit)

func _draw_grid(font: Font, center: Vector2, unit: float, span: int) -> void:
	var extent := span * unit
	for i in range(-span, span + 1):
		if i == 0:
			continue
		var offset := i * unit
		draw_line(Vector2(center.x + offset, center.y - extent), Vector2(center.x + offset, center.y + extent), GRID_LINE, 1.0)
		draw_line(Vector2(center.x - extent, center.y + offset), Vector2(center.x + extent, center.y + offset), GRID_LINE, 1.0)
	draw_line(Vector2(center.x - extent, center.y), Vector2(center.x + extent + 10.0, center.y), AXIS_LINE, 1.5)
	draw_line(Vector2(center.x, center.y + extent), Vector2(center.x, center.y - extent - 10.0), AXIS_LINE, 1.5)
	_arrow_head(Vector2(center.x + extent + 10.0, center.y), Vector2.RIGHT, AXIS_LINE, 8.0)
	_arrow_head(Vector2(center.x, center.y - extent - 10.0), Vector2.UP, AXIS_LINE, 8.0)
	draw_string(font, Vector2(center.x + extent + 13.0, center.y + 4.0), "X", HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, VfTheme.IVORY)
	draw_string(font, Vector2(center.x + 5.0, center.y - extent - 13.0), "Y", HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, VfTheme.IVORY)
	draw_string(font, center + Vector2(-13.0, 14.0), "0", HORIZONTAL_ALIGNMENT_LEFT, -1, tick_size, VfTheme.MUTED)
	for i in range(-span, span + 1):
		if i == 0:
			continue
		var x := center.x + i * unit
		var y := center.y + i * unit
		draw_line(Vector2(x, center.y - 3.0), Vector2(x, center.y + 3.0), AXIS_LINE, 1.0)
		draw_line(Vector2(center.x - 3.0, y), Vector2(center.x + 3.0, y), AXIS_LINE, 1.0)
		if i % 2 == 0:
			var text_size := font.get_string_size(str(i), HORIZONTAL_ALIGNMENT_LEFT, -1, tick_size)
			draw_string(font, Vector2(x - text_size.x * 0.5, center.y + 16.0), str(i), HORIZONTAL_ALIGNMENT_LEFT, -1, tick_size, VfTheme.MUTED)
			var y_text := str(-i)
			var y_size := font.get_string_size(y_text, HORIZONTAL_ALIGNMENT_LEFT, -1, tick_size)
			draw_string(font, Vector2(center.x - 8.0 - y_size.x, y + 4.0), y_text, HORIZONTAL_ALIGNMENT_LEFT, -1, tick_size, VfTheme.MUTED)

func _draw_term(font: Font, index: int, center: Vector2, unit: float) -> void:
	var term := _vec2i(terms[index])
	var endpoint := center + Vector2(term.x, -term.y) * unit
	if endpoint.is_equal_approx(center):
		return
	var active := not selection_mode or selected.has(index) or selected.is_empty()
	var color: Color = COLORS[index % COLORS.size()]
	if not active:
		color = Color(color, 0.32)
	var direction := center.direction_to(endpoint)
	var head := minf(term_head_max, unit * 0.8)
	if active:
		var guide := Color(color, 0.28)
		draw_dashed_line(endpoint, Vector2(endpoint.x, center.y), guide, 1.0, 4.0)
		draw_dashed_line(endpoint, Vector2(center.x, endpoint.y), guide, 1.0, 4.0)
		draw_circle(Vector2(endpoint.x, center.y), 2.5, Color(color, 0.75))
		draw_circle(Vector2(center.x, endpoint.y), 2.5, Color(color, 0.75))
	draw_line(center, endpoint - direction * head * 0.7, color, 3.0 if active else 2.0, true)
	_arrow_head(endpoint, direction, color, head)
	_label_near(font, endpoint, "%s (%d, %d)" % [_letter(index), term.x, term.y], color, label_size)

func _draw_extra(font: Font, center: Vector2, value: Vector2i, unit: float, color: Color, label: String) -> void:
	var endpoint := center + Vector2(value.x, -value.y) * unit
	if endpoint.is_equal_approx(center):
		return
	var direction := center.direction_to(endpoint)
	var head := minf(extra_head_max, unit * 0.7)
	draw_dashed_line(center, endpoint - direction * head * 0.6, color, 2.0, 5.0)
	_arrow_head(endpoint, direction, color, head)
	_label_near(font, endpoint, label, color, 11)

func _draw_angle(font: Font, center: Vector2, unit: float) -> void:
	var a := _vec2i(terms[0])
	var b := _vec2i(terms[1])
	if a == Vector2i.ZERO or b == Vector2i.ZERO:
		return
	var start := Vector2(a.x, -a.y).angle()
	var finish := Vector2(b.x, -b.y).angle()
	var delta := wrapf(finish - start, -PI, PI)
	if absf(delta) < angle_min_delta:
		return
	var from := start
	var to := start + delta
	if delta < 0.0:
		from = to
		to = start
	var radius := minf(angle_radius_max, unit * 2.0)
	draw_arc(center, radius, from, to, 20, Color(VfTheme.GOLD, 0.55), 1.0, true)
	var mid := (from + to) * 0.5
	draw_string(font, center + Vector2(cos(mid), sin(mid)) * (radius + 6.0), "sudut", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, VfTheme.GOLD)

func _draw_captions(font: Font, center: Vector2, extent: float) -> void:
	var top := ""
	match problem_kind:
		"vector_gate":
			top = "A + B + C = ?"
		"harbor":
			top = "A . B = ?"
		"forest":
			top = "Pilih dua arus"
		"basis":
			top = "B = [a b]  ·  pilih 2 vektor"
	# Keep clear of the Y axis label on short grids.
	if top != "" and center.y - extent - 13.0 > 24.0:
		draw_string(font, Vector2(8.0, 15.0), top, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, VfTheme.MUTED)
	var bottom := "putus-putus: komponen X/Y"
	if problem_kind == "forest":
		bottom = "putus-putus: jumlah pilihan"
	draw_string(font, Vector2(8.0, size.y - 6.0), bottom, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(VfTheme.MUTED, 0.7))

func _arrow_head(tip: Vector2, direction: Vector2, color: Color, head: float) -> void:
	var side := direction.orthogonal()
	draw_colored_polygon(PackedVector2Array([
		tip,
		tip - direction * head + side * head * 0.45,
		tip - direction * head - side * head * 0.45,
	]), color)

func _label_near(font: Font, anchor: Vector2, text: String, color: Color, font_size: int) -> void:
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var pos := anchor + Vector2(7.0, -7.0)
	if pos.x + text_size.x > size.x - 4.0:
		pos.x = anchor.x - text_size.x - 7.0
	if pos.y - text_size.y < 2.0:
		pos.y = anchor.y + text_size.y + 6.0
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func _letter(index: int) -> String:
	return LETTERS[index] if index < LETTERS.size() else str(index + 1)

extends Control
## Puzzle visuals only: coordinate grid and colored arrows for the public
## terms. The expected result is never passed in, so it can never be drawn.
##
## Port ke Rust (gdext): geometri murni (span, unit, kepala panah, busur sudut,
## rantai, caption, penempatan label) dihitung VvVectorDiagram bila ekstensi
## dimuat; jika tidak, metode jatuh ke implementasi GDScript asli (_gd_).
## Konstanta, @export dan seluruh draw call tetap di node ini.

const RustBridge = preload("res://core/rust_bridge.gd")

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
## Head-to-tail addition of every term plus the resultant. Enabled only after
## the puzzle is solved: before that the resultant would be the answer.
var chain := false
## "", "correct" or "wrong" - colours the player's answer arrow.
var answer_status := ""
## Short celebration pulse after a verdict, disabled by reduced motion.
var _pulse_left := 0.0
var _pulse := 0.0
## Occupied label rects for the current frame, so vector labels never stack on
## each other or on the axis captions.
var _label_rects: Array[Rect2] = []
## Labels are queued while arrows draw and placed afterwards, so no arrow can
## ever cover a label.
var _pending_labels: Array = []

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
func set_answer(value: Vector2i, visible := false, status := "") -> void:
	answer = value
	show_answer = visible
	if status != answer_status:
		answer_status = status
		if status != "":
			_kick_pulse()
	queue_redraw()


## After the puzzle is solved the grid may show the full head-to-tail walk.
func set_chain(value: bool) -> void:
	if chain == value:
		return
	chain = value
	if value:
		_kick_pulse()
	queue_redraw()


func _kick_pulse() -> void:
	if VfMotion.prefers_reduced_motion() or VfTheme.session_reduced_motion:
		return
	_pulse_left = 1.0
	set_process(true)


func _process(delta: float) -> void:
	if _pulse_left <= 0.0:
		set_process(false)
		return
	_pulse_left = maxf(0.0, _pulse_left - delta)
	_pulse = 1.0 - _pulse_left
	queue_redraw()

## Sum of the selected forest currents. The math model exposes this preview
## on purpose; it never exposes the pond target.
func set_preview(value: Vector2i, visible := false) -> void:
	preview = value
	has_preview = visible
	queue_redraw()

func _span() -> int:
	if ClassDB.class_exists("VvVectorDiagram"):
		return ClassDB.class_call_static("VvVectorDiagram", "span", RustBridge.plain(terms), has_preview, preview, min_reach, span_padding)
	return _gd_span()


## Terms arrive as Vector2i from the legacy puzzles and as Vector2 from the
## authored Bab 4 resource; the grid only needs their rounded integer cell.
func _vec2i(term: Variant) -> Vector2i:
	if ClassDB.class_exists("VvVectorDiagram"):
		return ClassDB.class_call_static("VvVectorDiagram", "term_cell", term)
	return _gd_vec2i(term)


func _unit(pad: float, span: int) -> float:
	if ClassDB.class_exists("VvVectorDiagram"):
		return ClassDB.class_call_static("VvVectorDiagram", "unit", size, pad, span)
	return _gd_unit(pad, span)

func _draw() -> void:
	if size.x < min_draw_size or size.y < min_draw_size:
		return
	_label_rects.clear()
	_pending_labels.clear()
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND)
	var font := ThemeDB.fallback_font
	var span := _span()
	var pad := grid_pad
	var unit := _unit(pad, span)
	if unit <= 1.0:
		return
	var center := size * 0.5
	_draw_grid(font, center, unit, span)
	for i in terms.size():
		_draw_term(font, i, center, unit)
	if problem_kind == "harbor" and terms.size() >= 2:
		_draw_angle(font, center, unit)
	if chain:
		_draw_chain(font, center, unit)
	if has_preview:
		_draw_extra(font, center, preview, unit, VfTheme.GOLD, "jumlah pilihan (%d, %d)" % [preview.x, preview.y])
	if show_answer and absi(answer.x) <= span - 1 and absi(answer.y) <= span - 1:
		var answer_color := VfTheme.IVORY
		if answer_status == "correct":
			answer_color = VfTheme.TEAL
		elif answer_status == "wrong":
			answer_color = VfTheme.DANGER
		_draw_extra(font, center, answer, unit, answer_color, "jawabanmu (%d, %d)" % [answer.x, answer.y], answer_status == "correct")
		if answer_status == "correct" and _pulse_left > 0.0:
			var tip := center + Vector2(answer.x, -answer.y) * unit
			draw_arc(tip, 5.0 + _pulse * 10.0, 0.0, TAU, 24, Color(answer_color, 0.65 * (1.0 - _pulse)), 1.5, true)
	_draw_captions(font, center, span * unit)
	for entry in _pending_labels:
		_label_near(font, entry[0], entry[1], entry[2], entry[3])
	_pending_labels.clear()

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
	_label_rects.append(Rect2(Vector2(center.x + extent + 13.0, center.y - 8.0), Vector2(label_size, label_size + 4.0)))
	_label_rects.append(Rect2(Vector2(center.x + 5.0, center.y - extent - 13.0 - label_size), Vector2(label_size, label_size + 4.0)))
	_label_rects.append(Rect2(center + Vector2(-13.0, 14.0 - tick_size), Vector2(tick_size, tick_size + 4.0)))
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
	# Reserve the shaft too: a label drawn over an arrow is unreadable even
	# when it is technically on top.
	for step in 6:
		var point := center.lerp(endpoint, float(step) / 5.0)
		_label_rects.append(Rect2(point - Vector2(3, 3), Vector2(6, 6)))
	_pending_labels.append([endpoint, "%s (%d, %d)" % [_letter(index), term.x, term.y], color, label_size])

func _draw_extra(font: Font, center: Vector2, value: Vector2i, unit: float, color: Color, label: String, solid := false) -> void:
	var endpoint := center + Vector2(value.x, -value.y) * unit
	if endpoint.is_equal_approx(center):
		return
	var direction := center.direction_to(endpoint)
	var head := minf(extra_head_max, unit * 0.7)
	if solid:
		draw_line(center, endpoint - direction * head * 0.6, color, 2.5, true)
	else:
		draw_dashed_line(center, endpoint - direction * head * 0.6, color, 2.0, 5.0)
	_arrow_head(endpoint, direction, color, head)
	_pending_labels.append([endpoint, label, color, 11])


## Head-to-tail walk over every term, then the resultant from the origin.
## Only used once the puzzle is solved, so it never gives the answer away.
func _draw_chain(font: Font, center: Vector2, unit: float) -> void:
	var data := _chain(center, unit)
	for segment in data["segments"]:
		var color: Color = COLORS[int(segment["index"]) % COLORS.size()]
		var from: Vector2 = segment["from"]
		var to: Vector2 = segment["to"]
		draw_dashed_line(from, to, Color(color, 0.8), 2.0, 5.0)
		_arrow_head(to, from.direction_to(to), Color(color, 0.95), 7.0)
	if not bool(data["visible"]):
		return
	var cursor: Vector2 = data["cursor"]
	var total: Vector2i = data["total"]
	draw_line(center, cursor, Color(VfTheme.GOLD, 0.9), 2.0, true)
	_arrow_head(cursor, center.direction_to(cursor), VfTheme.GOLD, 9.0)
	_pending_labels.append([cursor, "jumlah (%d, %d)" % [total.x, total.y], VfTheme.GOLD, 11])

func _draw_angle(font: Font, center: Vector2, unit: float) -> void:
	var data := _angle(_vec2i(terms[0]), _vec2i(terms[1]), unit)
	if not bool(data.get("visible", false)):
		return
	var radius: float = data["radius"]
	var from: float = data["from"]
	var to: float = data["to"]
	var mid: float = data["mid"]
	draw_arc(center, radius, from, to, 20, Color(VfTheme.GOLD, 0.55), 1.0, true)
	draw_string(font, center + Vector2(cos(mid), sin(mid)) * (radius + 6.0), "sudut %d derajat" % int(data["degrees"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, VfTheme.GOLD)

func _draw_captions(font: Font, center: Vector2, extent: float) -> void:
	var captions := _captions()
	var top: String = captions["top"]
	# Keep clear of the Y axis label on short grids.
	if top != "" and center.y - extent - 13.0 > 24.0:
		draw_string(font, Vector2(8.0, 15.0), top, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, VfTheme.MUTED)
	draw_string(font, Vector2(8.0, size.y - 6.0), captions["bottom"], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(VfTheme.MUTED, 0.7))

func _arrow_head(tip: Vector2, direction: Vector2, color: Color, head: float) -> void:
	draw_colored_polygon(_arrow_head_points(tip, direction, head), color)

## Places a label near its arrow tip, trying right/left and above/below and
## scoring each candidate against the labels already drawn this frame.
func _label_near(font: Font, anchor: Vector2, text: String, color: Color, font_size: int) -> void:
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var pos := _label_position(anchor, text_size)
	_label_rects.append(Rect2(Vector2(pos.x, pos.y - text_size.y), text_size))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func _letter(index: int) -> String:
	if ClassDB.class_exists("VvVectorDiagram"):
		return ClassDB.class_call_static("VvVectorDiagram", "letter", index)
	return _gd_letter(index)


## --- Delegasi ke Rust ---


func _angle(a: Vector2i, b: Vector2i, unit: float) -> Dictionary:
	if ClassDB.class_exists("VvVectorDiagram"):
		return ClassDB.class_call_static("VvVectorDiagram", "angle", a, b, angle_min_delta, angle_radius_max, unit)
	return _gd_angle(a, b, unit)


func _chain(center: Vector2, unit: float) -> Dictionary:
	if ClassDB.class_exists("VvVectorDiagram"):
		return ClassDB.class_call_static("VvVectorDiagram", "chain", RustBridge.plain(terms), center, unit)
	return _gd_chain(center, unit)


func _captions() -> Dictionary:
	if ClassDB.class_exists("VvVectorDiagram"):
		return ClassDB.class_call_static("VvVectorDiagram", "captions", problem_kind)
	return _gd_captions()


func _arrow_head_points(tip: Vector2, direction: Vector2, head: float) -> PackedVector2Array:
	if ClassDB.class_exists("VvVectorDiagram"):
		return ClassDB.class_call_static("VvVectorDiagram", "arrow_head", tip, direction, head)
	return _gd_arrow_head_points(tip, direction, head)


func _label_position(anchor: Vector2, text_size: Vector2) -> Vector2:
	if ClassDB.class_exists("VvVectorDiagram"):
		return ClassDB.class_call_static("VvVectorDiagram", "label_position", anchor, text_size, size, RustBridge.plain(_label_rects))
	return _gd_label_position(anchor, text_size)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_span() -> int:
	var reach := min_reach
	for term in terms:
		var value := _gd_vec2i(term)
		reach = maxi(reach, maxi(absi(value.x), absi(value.y)))
	if has_preview:
		reach = maxi(reach, maxi(absi(preview.x), absi(preview.y)))
	return reach + span_padding


func _gd_vec2i(term: Variant) -> Vector2i:
	if term is Vector2i:
		return term
	if term is Vector2:
		var value: Vector2 = term
		return Vector2i(roundi(value.x), roundi(value.y))
	return Vector2i.ZERO


func _gd_unit(pad: float, span: int) -> float:
	return minf((size.x - pad * 2.0) / float(span * 2), (size.y - pad * 2.0) / float(span * 2))


func _gd_arrow_head_points(tip: Vector2, direction: Vector2, head: float) -> PackedVector2Array:
	var side := direction.orthogonal()
	return PackedVector2Array([
		tip,
		tip - direction * head + side * head * 0.45,
		tip - direction * head - side * head * 0.45,
	])


func _gd_angle(a: Vector2i, b: Vector2i, unit: float) -> Dictionary:
	if a == Vector2i.ZERO or b == Vector2i.ZERO:
		return {"visible": false}
	var start := Vector2(a.x, -a.y).angle()
	var finish := Vector2(b.x, -b.y).angle()
	var delta := wrapf(finish - start, -PI, PI)
	if absf(delta) < angle_min_delta:
		return {"visible": false}
	var from := start
	var to := start + delta
	if delta < 0.0:
		from = to
		to = start
	var radius := minf(angle_radius_max, unit * 2.0)
	var mid := (from + to) * 0.5
	return {"visible": true, "from": from, "to": to, "radius": radius, "mid": mid, "degrees": roundi(rad_to_deg(absf(delta)))}


func _gd_chain(center: Vector2, unit: float) -> Dictionary:
	var cursor := center
	var segments: Array = []
	for i in terms.size():
		var term: Vector2i = terms[i]
		var next := cursor + Vector2(term.x, -term.y) * unit
		if next.is_equal_approx(cursor):
			continue
		segments.append({"from": cursor, "to": next, "index": i})
		cursor = next
	var total := Vector2i(roundi((cursor.x - center.x) / unit), roundi(-(cursor.y - center.y) / unit))
	return {"segments": segments, "cursor": cursor, "visible": not cursor.is_equal_approx(center), "total": total}


func _gd_captions() -> Dictionary:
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
	var bottom := "putus-putus: komponen X/Y"
	if problem_kind == "forest":
		bottom = "putus-putus: jumlah pilihan"
	return {"top": top, "bottom": bottom}


func _gd_label_position(anchor: Vector2, text_size: Vector2) -> Vector2:
	var candidates: Array[Vector2] = [
		anchor + Vector2(7.0, -7.0),
		anchor + Vector2(7.0, text_size.y + 3.0),
		anchor + Vector2(-text_size.x - 7.0, -7.0),
		anchor + Vector2(-text_size.x - 7.0, text_size.y + 3.0),
		anchor + Vector2(-text_size.x * 0.5, -text_size.y - 8.0),
		anchor + Vector2(-text_size.x * 0.5, text_size.y + 8.0),
	]
	var best := candidates[0]
	var best_cost := INF
	for index in candidates.size():
		var pos := candidates[index]
		pos.x = clampf(pos.x, 2.0, maxf(2.0, size.x - text_size.x - 2.0))
		pos.y = clampf(pos.y, text_size.y + 2.0, maxf(text_size.y + 2.0, size.y - 2.0))
		var rect := Rect2(Vector2(pos.x, pos.y - text_size.y), text_size)
		var cost := float(index) * 0.5
		for other in _label_rects:
			var padded := other.grow(2.0)
			if rect.intersects(padded):
				cost += 10.0 + rect.intersection(padded).get_area()
		if cost < best_cost:
			best_cost = cost
			best = pos
	return best


func _gd_letter(index: int) -> String:
	return LETTERS[index] if index < LETTERS.size() else str(index + 1)

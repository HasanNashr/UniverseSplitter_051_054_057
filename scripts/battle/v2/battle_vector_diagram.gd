extends Control
## Static diagram in mathematical coordinates (+Y up). Combat owns every
## operand and result. Angles and lengths here are annotations for the plot.

enum Mode { RESULTANT, SCALAR, DOT, PROJECTION }

const GOLD := Color("#f1c678")
const BLUE := Color("#96bafa")
const MINT := Color("#76e5cf")

var _segments: Array[Dictionary] = []
var _guide := PackedVector2Array()
var _angle := 0.0
var _angle_start := 0.0


func configure(mode: int, v: Dictionary) -> String:
	_segments.clear()
	_guide.clear()
	_angle = 0.0
	var result: Vector2 = v.result
	var field: Vector2 = v.field
	var skill: Vector2 = v.skill
	var scaled := skill * float(v.scalar)
	var axis: Vector2 = v.unit
	var projection: Vector2 = v.projection
	var caption := ""
	match mode:
		Mode.RESULTANT:
			_segment(Vector2.ZERO, field, GOLD, "F")
			_segment(field, result, BLUE, "kS")
			_segment(Vector2.ZERO, result, MINT, "R")
			caption = "F %s + kS %s\nR = %s\nJumlahkan komponen x dan y medan F serta vektor skill kS." % [_pair(field), _pair(scaled), _pair(result)]
		Mode.SCALAR:
			_segment(Vector2.ZERO, scaled, MINT, "kS", 5.0)
			_segment(Vector2.ZERO, skill, GOLD, "S", 2.0)
			caption = "k = %s · S %s\nkS = %s\nSkalar Boost k mengalikan setiap komponen S." % [_number(v.scalar), _pair(skill), _pair(scaled)]
		Mode.DOT:
			_segment(Vector2.ZERO, result, MINT, "R")
			_segment(Vector2.ZERO, axis, GOLD, "n")
			var angle_label := "Sudut tak terdefinisi"
			if result.length() >= 0.000001:
				_angle = axis.angle_to(result)
				_angle_start = axis.angle()
				angle_label = "Sudut %s°" % String.num(absf(rad_to_deg(_angle)), 1)
			caption = "R %s · n %s\n%s\nR · n = %s" % [
				_pair(result), _pair(axis), angle_label, _number(v.signed)]
			caption += "\nHasil kali titik dengan vektor satuan n memberi komponen bertanda."
			if float(v.signed) > 0.000001:
				caption += " Searah."
			elif float(v.signed) < -0.000001:
				caption += " Berlawanan arah."
			else:
				caption += " Komponen mendekati nol."
		Mode.PROJECTION:
			_segment(Vector2.ZERO, result, BLUE, "R")
			_segment(Vector2.ZERO, projection, MINT, "P", 5.0)
			_segment(Vector2.ZERO, axis, GOLD, "n", 2.0)
			_guide = PackedVector2Array([result, projection])
			caption = "Sumbu n %s\nProyeksi P = %s\nR · n = %s\nBonus arah +%d daya" % [
				_pair(axis), _pair(projection), _number(v.signed), v.bonus]
			caption += "\nP adalah bagian R sepanjang n. Bonus arah dibulatkan ke bawah dan dibatasi."
			caption += "\nDamage di atas mencakup daya skill, ATK, perlengkapan, JP, Boost dan bonus. Timing tepat serta Break memakai pengali tersendiri."
	queue_redraw()
	return caption


func _segment(from: Vector2, to: Vector2, color: Color, label: String, width := 2.5) -> void:
	_segments.append({"from": from, "to": to, "color": color, "label": label, "width": width})


func _draw() -> void:
	if _segments.is_empty():
		return
	var bounds := Rect2()
	for segment in _segments:
		bounds = bounds.expand(_screen(segment.from)).expand(_screen(segment.to))
	var extent := bounds.size.max(Vector2.ONE)
	var scale_factor := minf((size.x - 38.0) / extent.x, (size.y - 34.0) / extent.y)
	if scale_factor <= 0.0:
		return
	var origin := size * 0.5 - bounds.get_center() * scale_factor
	var axes := Color("#465d70")
	draw_line(Vector2(4, origin.y), Vector2(size.x - 4, origin.y), axes)
	draw_line(Vector2(origin.x, 4), Vector2(origin.x, size.y - 4), axes)
	if not _guide.is_empty():
		draw_dashed_line(origin + _screen(_guide[0]) * scale_factor,
			origin + _screen(_guide[1]) * scale_factor, BLUE, 1.5, 4.0)
	if not is_zero_approx(_angle):
		draw_arc(origin, minf(14.0, scale_factor * 0.75), -_angle_start,
			-_angle_start - _angle, 24, GOLD, 1.5, true)
	for segment in _segments:
		var start := origin + _screen(segment.from) * scale_factor
		var end := origin + _screen(segment.to) * scale_factor
		var delta := end - start
		if delta.length() < 1.0:
			draw_circle(start, 3.0, segment.color)
			continue
		var direction := delta.normalized()
		var head := minf(8.0, delta.length() * 0.45)
		var back := end - direction * head
		draw_line(start, end, segment.color, segment.width, true)
		draw_colored_polygon(PackedVector2Array([
			end, back + direction.orthogonal() * head * 0.5,
			back - direction.orthogonal() * head * 0.5]), segment.color)
	# Separate endpoint labels when two arrows share or nearly share a tip.
	var font := get_theme_default_font()
	var font_size := get_theme_default_font_size()
	var labels: Array[Rect2] = []
	for segment in _segments:
		var label: String = segment.label
		var end := origin + _screen(segment.to) * scale_factor
		var label_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		for offset in [Vector2(5, -label_size.y), Vector2(5, 4),
				Vector2(-label_size.x - 5, -label_size.y), Vector2(-label_size.x - 5, 4)]:
			var position: Vector2 = (end + offset).clamp(Vector2.ZERO, (size - label_size).max(Vector2.ZERO))
			var rect := Rect2(position, label_size)
			if labels.any(func(other: Rect2) -> bool: return other.intersects(rect)):
				continue
			draw_string(font, position + Vector2(0, font.get_ascent(font_size)), label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, segment.color)
			labels.append(rect)
			break


func _screen(v: Vector2) -> Vector2:
	return Vector2(v.x, -v.y)


func _pair(v: Vector2) -> String:
	return "(%s,%s)" % [_number(v.x), _number(v.y)]


func _number(value: float) -> String:
	return String.num(value, 3).trim_suffix(".0")

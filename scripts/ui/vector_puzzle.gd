extends Control
## Responsive, modal Vector Flow puzzle panel. Math decisions remain in StoryDirector.
signal closed
const Diagram = preload("res://scripts/ui/vector_diagram.gd")
const MathRules = preload("res://core/math_model/math_rules.gd")
const AnswerCheck = preload("res://core/math_model/answer_check.gd")
const BasisBridge = preload("res://core/math_model/basis_bridge.gd")
const TITLES := {"vector_gate": "Gerbang Vektor", "harbor": "Bagan Pelabuhan", "forest": "Arus Hutan", "basis": "Jembatan Vektor"}

# --- Editable tuning (inspector) -----------------------------------------

@export_group("Input")
## Maximum characters accepted in an answer field.
@export var input_max_length := 8

@export_group("Layout")
@export var panel_margin := 20.0
@export var panel_max_width := 860.0
@export var panel_max_height := 550.0
@export var panel_max_height_narrow := 760.0
## Below this width the answer panel uses the taller layout.
@export var panel_narrow_width := 650.0
@export var panel_min_size := 80.0
## Below this width the diagram and fields stack vertically.
@export var form_vertical_width := 630.0
@export var short_height := 440.0
@export var diagram_min_width := 210.0
@export var diagram_min_height := 242.0
@export var diagram_short_height := 152.0
@export var diagram_vertical_height := 220.0
@export var info_min_width := 210.0

var controller: Node
var kind: String
var grid: Control
var terms: Array = []
var form: BoxContainer
var legend: BoxContainer
var fields: BoxContainer
var heading: Label
var instruction: Label
var content: VBoxContainer
var panel: PanelContainer
var feedback: Label
var submit: Button
var report_button: Button
var x_input: LineEdit
var y_input: LineEdit
var choices: Array[Button] = []
var readout: Label
var solved := false
var _closing := false
var _submitted := false
var _hint_lines: Array[String] = []

func setup(world: Node, puzzle: String) -> void:
	controller = world
	kind = puzzle
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	theme = VfTheme.build_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color("#081725cb")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	panel = PanelContainer.new()
	panel.name = "VectorPuzzlePanel"
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	var style := VfTheme.panel_box(Color("#0a2333"))
	style.border_color = VfTheme.TEAL
	style.border_width_top = 3
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var box := VBoxContainer.new()
	content = box
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(VfWidgets.eyebrow("Eksplorasi  /  Geometri kristal"))
	heading = VfWidgets.heading(str(TITLES.get(kind, "Teka-teki")), 25)
	box.add_child(heading)
	instruction = VfWidgets.wrapped(_instruction(), 14, VfTheme.IVORY)
	box.add_child(instruction)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	form = BoxContainer.new()
	form.add_theme_constant_override("separation", 14)
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(form)
	grid = Diagram.new()
	grid.custom_minimum_size = Vector2(diagram_min_width, diagram_min_height)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_child(grid)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 9)
	info.custom_minimum_size = Vector2(info_min_width, 0)
	form.add_child(info)
	legend = BoxContainer.new()
	legend.add_theme_constant_override("separation", 6)
	info.add_child(legend)
	fields = BoxContainer.new()
	fields.add_theme_constant_override("separation", 8)
	info.add_child(fields)
	if kind == "vector_gate":
		terms = controller.director.vector_gate.terms()
	elif kind == "harbor":
		terms = controller.director.harbor_chart.terms()
	elif kind == "basis":
		terms = controller.director.basis_bridge.data.vectors()
	else:
		terms = controller.director.forest_current.currents()
	if kind == "basis":
		var basis_letters: Array[String] = ["A", "B", "C", "D"]
		for i in terms.size():
			var v: Vector2 = terms[i]
			var title := "%s   (%s, %s)" % [
				basis_letters[i], _number(v.x), _number(v.y),
			]
			var choice := VfWidgets.button(title, false, 42)
			choice.toggle_mode = true
			choice.pressed.connect(_toggle_basis.bind(i))
			legend.add_child(choice)
			choices.append(choice)
	else:
		for i in terms.size():
			var v: Vector2i = terms[i]
			var title := "%s   (%d, %d)" % [["A", "B", "C"][i], v.x, v.y]
			if kind == "forest":
				var b := VfWidgets.button(title, false, 42)
				b.toggle_mode = true
				b.pressed.connect(_toggle.bind(i))
				legend.add_child(b)
				choices.append(b)
			else:
				legend.add_child(VfWidgets.label(title, 16, Diagram.COLORS[i]))
	if kind == "vector_gate":
		x_input = _field(fields, "Komponen X")
		y_input = _field(fields, "Komponen Y")
	elif kind == "harbor":
		x_input = _field(fields, "Hasil perkalian titik")
	elif kind == "basis":
		x_input = _field(fields, "Koordinat c1")
		y_input = _field(fields, "Koordinat c2")
	readout = VfWidgets.wrapped("", 13, VfTheme.MUTED)
	info.add_child(readout)
	if x_input != null:
		x_input.text_changed.connect(_on_input_changed)
	if y_input != null:
		y_input.text_changed.connect(_on_input_changed)
	feedback = VfWidgets.wrapped("", 15, VfTheme.IVORY)
	feedback.custom_minimum_size.y = 44
	box.add_child(feedback)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	submit = VfWidgets.button("Coba arus" if kind == "forest" else "Kirim jawaban", true, 44)
	submit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	submit.pressed.connect(_submit)
	actions.add_child(submit)
	if kind == "harbor":
		report_button = VfWidgets.button("Lapor bagan", false, 44)
		report_button.pressed.connect(_report)
		actions.add_child(report_button)
	var dismiss := VfWidgets.button("Tutup (Esc)", false, 44)
	dismiss.pressed.connect(_close)
	actions.add_child(dismiss)
	box.add_child(actions)
	resized.connect(_layout)
	_layout()
	_refresh()
	if x_input != null and not solved:
		x_input.grab_focus.call_deferred()
	elif choices.size() > 0 and not solved:
		choices[0].grab_focus.call_deferred()
	else:
		dismiss.grab_focus.call_deferred()

func _instruction() -> String:
	match kind:
		"vector_gate": return "Jumlahkan tiga arah arus. Hitung perpindahan mendatar (X) dan tegak (Y) secara terpisah."
		"harbor": return "Kalikan komponen X dengan X, dan Y dengan Y. Jumlahkan kedua hasilnya."
		"basis": return "Pilih dua vektor yang membentuk basis (determinan bukan nol), lalu tulis koordinat target t pada basis itu: B c = t."
		_: return "Pilih tepat dua arus untuk mengarahkan aliran. Coba lagi gratis bila belum cocok."

func _field(parent: Control, title: String) -> LineEdit:
	var container := VBoxContainer.new()
	container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container.add_theme_constant_override("separation", 4)
	parent.add_child(container)
	container.add_child(VfWidgets.label(title, 14, VfTheme.MUTED))
	var field := LineEdit.new()
	field.placeholder_text = "Bilangan bulat"
	field.custom_minimum_size.y = 42
	field.max_length = input_max_length
	field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	field.text_submitted.connect(func(_value: String) -> void: _submit())
	container.add_child(field)
	return field

func _layout() -> void:
	var w := minf(size.x - panel_margin, panel_max_width)
	var h := minf(size.y - panel_margin, panel_max_height_narrow)
	if size.x >= panel_narrow_width:
		h = minf(size.y - panel_margin, panel_max_height)
	if w < panel_min_size or h < panel_min_size:
		return
	panel.offset_left = -w / 2.0
	panel.offset_right = w / 2.0
	panel.offset_top = -h / 2.0
	panel.offset_bottom = h / 2.0
	form.vertical = w < form_vertical_width
	var short := h < short_height
	legend.vertical = not short
	fields.vertical = not short
	content.add_theme_constant_override("separation", 5 if short else 10)
	heading.add_theme_font_size_override("font_size", 21 if short else 25)
	instruction.add_theme_font_size_override("font_size", 13 if short else 14)
	feedback.custom_minimum_size.y = 28 if short else 44
	var diagram_height := diagram_short_height if short else (diagram_vertical_height if form.vertical else diagram_min_height)
	grid.custom_minimum_size = Vector2(0 if form.vertical else diagram_min_width, diagram_height)
	if readout != null:
		readout.add_theme_font_size_override("font_size", 12 if short else 13)
	for child in legend.get_children():
		if child is Label:
			child.add_theme_font_size_override("font_size", 13 if short else 16)

func _refresh() -> void:
	var active: Array = []
	if kind == "forest":
		active = controller.director.forest_current.selected_indices()
		solved = controller.state.stage.fc >= 2
		for i in choices.size():
			choices[i].set_pressed_no_signal(active.has(i))
			choices[i].disabled = solved
	elif kind == "basis":
		var bridge = controller.director.basis_bridge
		active = controller.state.basis_pair
		solved = bridge.is_open()
		for i in choices.size():
			choices[i].set_pressed_no_signal(active.has(i))
			choices[i].disabled = solved
	elif kind == "vector_gate":
		solved = bool(controller.state.stage.vg)
	else:
		solved = bool(controller.state.stage.chart)
	grid.set_terms(terms, active, kind == "forest")
	grid.set_problem(kind)
	_sync_diagram_preview()
	_update_readout()
	_update_answer_arrow()
	submit.disabled = solved
	if x_input != null:
		x_input.editable = not solved
	if y_input != null:
		y_input.editable = not solved
	if solved:
		submit.text = "Selesai"
		feedback.text = "Tantangan selesai. Kamu dapat melanjutkan perjalanan."
		feedback.add_theme_color_override("font_color", VfTheme.TEAL)
	if report_button != null:
		# Hand the chart in only after it is solved and not yet reported; the
		# captain's rule (guard defeated) stays in the StoryDirector.
		report_button.visible = bool(controller.state.stage.chart) and not bool(controller.state.stage.report)


func _report() -> void:
	controller.submit_harbor_report()
	_show_feedback()
	_refresh()

func _toggle(index: int) -> void:
	controller.toggle_forest_current(index)
	_show_feedback()
	_refresh()


## Bab 4: keep at most two columns selected, then let StoryDirector validate
## the pair (dependent pairs report det = 0 and stay selected for inspection).
func _toggle_basis(index: int) -> void:
	var active: Array = []
	for i in choices.size():
		if choices[i].button_pressed:
			active.append(i)
	while active.size() > 2:
		var drop: int = active.pop_front()
		choices[drop].set_pressed_no_signal(false)
	if active.size() == 2:
		controller.select_basis_pair(active[0], active[1])
	else:
		controller.clear_basis_pair()
	_show_feedback()
	_refresh()

func _submit() -> void:
	if solved or _submitted:
		return
	if kind != "forest":
		if not x_input.text.strip_edges().is_valid_int() or (y_input != null and not y_input.text.strip_edges().is_valid_int()):
			feedback.text = "Masukkan bilangan bulat pada semua kolom."
			feedback.add_theme_color_override("font_color", VfTheme.GOLD)
			return
	_submitted = true
	var parsed := _parse_answer()
	var answer: Vector2i = parsed["value"]
	match kind:
		"vector_gate": controller.submit_vector_gate(answer)
		"harbor": controller.submit_harbor_chart(answer.x)
		"basis": controller.submit_basis_coordinates(Vector2(float(answer.x), float(answer.y)))
		"forest": controller.try_forest_current()
	# Hints are advisory only: acceptance still happens in StoryDirector.
	_hint_lines = _educative_hints(answer)
	_show_feedback()
	_refresh()
	_submitted = false

func _show_feedback() -> void:
	var messages: Array[String] = []
	for event in controller.director.last_events:
		if str(event.get("type", "")) == "toast":
			messages.append(str(event.get("text", "")))
	for line in _hint_lines:
		messages.append(line)
	_hint_lines.clear()
	feedback.text = "\n".join(messages)
	feedback.add_theme_color_override("font_color", VfTheme.GOLD)

## Extra coaching after a submission. It compares the typed values with the
## same pure math model the StoryDirector uses, but only ever returns words:
## the expected number is never rendered.
func _educative_hints(answer: Vector2i) -> Array[String]:
	var lines: Array[String] = []
	match kind:
		"vector_gate":
			var status := AnswerCheck.check_vector_sum(terms, answer)
			_mark_fields(str(status["x"]), str(status["y"]))
			if bool(controller.state.stage.vg):
				return lines
			var expected_vec := MathRules.add_terms(terms)
			if str(status["x"]) == AnswerCheck.STATUS_CORRECT and str(status["y"]) == AnswerCheck.STATUS_CORRECT:
				lines.append("X dan Y sudah cocok, tetapi gerbang belum terbuka: dekati papan Menara Prisma lalu kirim lagi.")
				return lines
			if str(status["x"]) == AnswerCheck.STATUS_WRONG:
				lines.append("X: %s. Jumlahkan komponen X semua panah; panah ke kiri bernilai negatif." % _direction_word(answer.x, expected_vec.x))
			if str(status["y"]) == AnswerCheck.STATUS_WRONG:
				lines.append("Y: %s. Jumlahkan komponen Y semua panah; panah ke bawah bernilai negatif." % _direction_word(answer.y, expected_vec.y))
		"harbor":
			if terms.size() < 2:
				_clear_field_marks()
				return lines
			if bool(controller.state.stage.chart):
				_mark_fields(AnswerCheck.STATUS_CORRECT, "")
				return lines
			var expected_scalar := MathRules.dot_i(terms[0], terms[1])
			if answer.x == expected_scalar:
				_mark_fields(AnswerCheck.STATUS_CORRECT, "")
				lines.append("Nilaimu sudah cocok, tetapi bagan belum diterima: temui Kapten Perahu lalu kirim lagi.")
			else:
				_mark_fields(AnswerCheck.STATUS_WRONG, "")
				lines.append("Hasil titik: %s. Hitung X.X + Y.Y dari kedua panah lalu bandingkan." % _direction_word(answer.x, expected_scalar))
		"basis":
			var bridge = controller.director.basis_bridge
			var pair: Array = controller.state.basis_pair
			if bridge.is_open():
				_mark_fields(AnswerCheck.STATUS_CORRECT, AnswerCheck.STATUS_CORRECT)
				return lines
			if pair.size() != 2:
				_clear_field_marks()
				lines.append("Pilih dulu dua vektor basis di kiri sebelum mengirim koordinat.")
				return lines
			var want: Variant = BasisBridge.coordinates_in_basis(
				bridge.vector(int(pair[0])), bridge.vector(int(pair[1])), bridge.target(), bridge.data.epsilon)
			if want == null:
				_clear_field_marks()
				lines.append("Pasangan itu dependen, jadi target tidak punya koordinat tunggal. Pilih basis lain.")
				return lines
			var expected: Vector2 = want
			var tolerance: float = float(bridge.data.coordinate_tolerance)
			var first_ok: bool = absf(float(answer.x) - expected.x) <= tolerance
			var second_ok: bool = absf(float(answer.y) - expected.y) <= tolerance
			_mark_fields(
				AnswerCheck.STATUS_CORRECT if first_ok else AnswerCheck.STATUS_WRONG,
				AnswerCheck.STATUS_CORRECT if second_ok else AnswerCheck.STATUS_WRONG)
			if first_ok and second_ok:
				lines.append("Koordinat sudah cocok, tetapi jembatan belum terbuka: dekati papan jembatan lalu kirim lagi.")
			elif not first_ok:
				lines.append("c1 belum tepat. Selesaikan B c = t; coba arah " + _direction_word(answer.x, int(expected.x)) + ".")
			else:
				lines.append("c2 belum tepat. Selesaikan B c = t; coba arah " + _direction_word(answer.y, int(expected.y)) + ".")
		"forest":
			_clear_field_marks()
			if int(controller.state.stage.fc) < 2:
				lines.append("Pilih dua arus, lalu bandingkan jumlah X/Y pilihan dengan patok arus. Coba pasangan lain bila belum cocok.")
	return lines

func _direction_word(value: int, expected: int) -> String:
	if value < expected:
		return "coba angka yang lebih besar"
	if value > expected:
		return "coba angka yang lebih kecil"
	return "periksa tanda + / -"

func _mark_fields(x_status: String, y_status: String) -> void:
	if x_input != null:
		_style_field(x_input, x_status)
	if y_input != null:
		_style_field(y_input, y_status)

func _style_field(field: LineEdit, status: String) -> void:
	var color := Color.TRANSPARENT
	if status == AnswerCheck.STATUS_WRONG:
		color = VfTheme.DANGER
	elif status == AnswerCheck.STATUS_CORRECT:
		color = VfTheme.TEAL
	if color.a == 0.0:
		field.remove_theme_stylebox_override("normal")
		field.remove_theme_stylebox_override("focus")
		return
	field.add_theme_stylebox_override("normal", VfTheme.button_box(Color("#0a1c2a"), color))
	field.add_theme_stylebox_override("focus", VfTheme.focus_box(color))

func _clear_field_marks() -> void:
	if x_input != null:
		_style_field(x_input, "")
	if y_input != null:
		_style_field(y_input, "")

func _parse_answer() -> Dictionary:
	if kind == "vector_gate" or kind == "basis":
		if x_input == null or y_input == null:
			return {"valid": false, "value": Vector2i.ZERO}
		var px := AnswerCheck.parse_int(x_input.text)
		var py := AnswerCheck.parse_int(y_input.text)
		return {"valid": bool(px["valid"]) and bool(py["valid"]), "value": Vector2i(int(px["value"]), int(py["value"]))}
	if x_input != null:
		var value := AnswerCheck.parse_int(x_input.text)
		return {"valid": bool(value["valid"]), "value": Vector2i(int(value["value"]), 0)}
	return {"valid": false, "value": Vector2i.ZERO}

func _on_input_changed() -> void:
	_clear_field_marks()
	_update_readout()
	_update_answer_arrow()

## Component readout: the typed X/Y for the forms, or the sum of the currents
## the player picked in the forest puzzle.
func _update_readout() -> void:
	if readout == null:
		return
	if kind == "forest":
		var active: Array = controller.director.forest_current.selected_indices()
		if active.size() == 2:
			var total := Vector2i.ZERO
			for index in active:
				total += terms[index]
			readout.text = "Pilihan %s + %s = (%d, %d)" % [_letter(active[0]), _letter(active[1]), total.x, total.y]
			readout.add_theme_color_override("font_color", VfTheme.IVORY)
		elif active.size() == 1:
			readout.text = "Pilihan %s. Pilih satu arus lagi untuk melihat jumlahnya." % _letter(active[0])
			readout.add_theme_color_override("font_color", VfTheme.MUTED)
		else:
			readout.text = "Pilih dua arus untuk melihat jumlah X dan Y."
			readout.add_theme_color_override("font_color", VfTheme.MUTED)
		return
	if kind == "basis":
		var status: Dictionary = controller.director.basis_bridge.pair_status()
		match str(status.get("reason", "none")):
			"basis":
				readout.text = "det(B) = %s  ->  kedua kolom membentuk basis." % _number(float(status.get("determinant", 0.0)))
				readout.add_theme_color_override("font_color", VfTheme.TEAL)
			"dependent":
				readout.text = "det(B) = 0  ->  kolom sejajar, pasangan ini bukan basis."
				readout.add_theme_color_override("font_color", VfTheme.GOLD)
			_:
				readout.text = "Pilih dua dari empat vektor A-D. Pasangan independent membentuk basis."
				readout.add_theme_color_override("font_color", VfTheme.MUTED)
		return
	var parsed := _parse_answer()
	if not bool(parsed["valid"]):
		readout.text = "Baca input: isi %s (bilangan bulat)." % ("X dan Y" if kind == "vector_gate" else "hasil titik")
		readout.add_theme_color_override("font_color", VfTheme.MUTED)
		return
	var value: Vector2i = parsed["value"]
	if kind == "vector_gate":
		readout.text = "Baca input: X = %d   Y = %d   ->   (%d, %d)" % [value.x, value.y, value.x, value.y]
	else:
		readout.text = "Baca input: hasil titik = %d" % value.x
	readout.add_theme_color_override("font_color", VfTheme.IVORY)

## Draw the typed vector as a dashed ivory arrow (vector gate only). It shows
## the player's own answer, never the expected one.
func _update_answer_arrow() -> void:
	if grid == null or kind != "vector_gate":
		return
	var parsed := _parse_answer()
	grid.set_answer(parsed["value"], bool(parsed["valid"]) and not solved)

func _sync_diagram_preview() -> void:
	if grid == null:
		return
	if kind != "forest":
		grid.set_preview(Vector2i.ZERO, false)
		return
	var data: Dictionary = controller.director.forest_current.diagram()
	var pond: Array = data.get("pond_tile", [])
	var tile: Array = data.get("preview_tile", [])
	var visible := pond.size() == 2 and tile.size() == 2 and not solved
	var delta := Vector2i.ZERO
	if visible:
		delta = Vector2i(int(tile[0]) - int(pond[0]), int(tile[1]) - int(pond[1]))
	grid.set_preview(delta, visible)

func _letter(index: int) -> String:
	return Diagram.LETTERS[index] if index < Diagram.LETTERS.size() else str(index + 1)


## Print an integer when the value is whole, otherwise two decimals (the basis
## vectors are authored as whole numbers, but designers may tweak them).
func _number(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(int(roundf(value)))
	return "%.2f" % value

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_F:
			get_viewport().set_input_as_handled()
			_close()
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()

func _close() -> void:
	if _closing:
		return
	_closing = true
	closed.emit()

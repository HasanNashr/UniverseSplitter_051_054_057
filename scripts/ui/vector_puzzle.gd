extends Control
## Responsive, modal Vector Flow puzzle panel. Math decisions remain in StoryDirector.
## Port ke Rust (gdext): keputusan teks/tata letak murni (instruksi, layout,
## parse jawaban, readout, pembantu format) dihitung VvVectorPuzzle bila
## ekstensi dimuat; jika tidak, metode jatuh ke implementasi GDScript asli
## (_gd_). Node, kontrol widget, controller dan audio tetap di file ini.
signal closed
const Diagram = preload("res://scripts/ui/vector_diagram.gd")
const MathRules = preload("res://core/math_model/math_rules.gd")
const AnswerCheck = preload("res://core/math_model/answer_check.gd")
const BasisBridge = preload("res://core/math_model/basis_bridge.gd")
const RustBridge = preload("res://core/rust_bridge.gd")
const TITLES := {"vector_gate": "Gerbang Vektor", "harbor": "Bagan Pelabuhan", "forest": "Arus Hutan", "basis": "Jembatan Vektor"}
const OPERATIONS := {"vector_gate": "A + B + C", "harbor": "A · B", "forest": "Pilih 2 arus"}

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
## Basis selection is kept locally: a single click must survive _refresh(),
## which only knows the authoritative pair once two vectors are chosen.
var _basis_selection: Array[int] = []
var readout: Label
var dismiss: Button
var _body_scroll: ScrollContainer
var solved := false
var _closing := false
var _submitted := false
## Verdict of the last submission ("correct"/"wrong"/""), shown by the diagram.
var _last_verdict := ""
var _hint_lines: Array[String] = []

func setup(world: Node, puzzle: String) -> void:
	controller = world
	kind = puzzle
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not _bind_authored():
		_build_fallback()
	heading.text = str(TITLES.get(kind, "Teka-teki"))
	instruction.text = _instruction()
	var operation := get_node_or_null("%Operation") as Label
	if operation != null:
		operation.text = str(OPERATIONS.get(kind, ""))
	submit.text = _submit_text()
	_populate_problem()
	if kind == "basis":
		_basis_selection.clear()
		for value in controller.state.basis_pair:
			_basis_selection.append(int(value))
	submit.pressed.connect(_submit)
	dismiss.pressed.connect(_close)
	if report_button != null:
		report_button.pressed.connect(_report)
	resized.connect(_layout)
	_layout()
	_refresh()
	var body_scroll := get_node_or_null("VectorPuzzlePanel/PuzzleContent/BodyScroll") as ScrollContainer
	if body_scroll != null and form.vertical:
		body_scroll.grab_focus.call_deferred()
	elif x_input != null and not solved:
		x_input.grab_focus.call_deferred()
	elif choices.size() > 0 and not solved:
		choices[0].grab_focus.call_deferred()
	else:
		dismiss.grab_focus.call_deferred()


func _bind_authored() -> bool:
	panel = get_node_or_null("VectorPuzzlePanel") as PanelContainer
	if panel == null:
		return false
	content = get_node("%PuzzleContent") as VBoxContainer
	heading = get_node("%PuzzleTitle") as Label
	instruction = get_node("%Instruction") as Label
	form = get_node("%Form") as BoxContainer
	grid = get_node("%Diagram") as Control
	legend = get_node("%Legend") as BoxContainer
	fields = get_node("%Fields") as BoxContainer
	readout = get_node("%Readout") as Label
	feedback = get_node("%Feedback") as Label
	submit = get_node("%Submit") as Button
	dismiss = get_node("%Dismiss") as Button
	_body_scroll = get_node_or_null("VectorPuzzlePanel/PuzzleContent/BodyScroll") as ScrollContainer
	var report := get_node("%Report") as Button
	report.visible = kind == "harbor"
	if report.visible:
		report_button = report
	return true


func _build_fallback() -> void:
	theme = VfTheme.build_theme()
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
	heading = VfWidgets.heading("", 25)
	box.add_child(heading)
	instruction = VfWidgets.wrapped("", 14, VfTheme.IVORY)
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
	readout = VfWidgets.wrapped("", 13, VfTheme.MUTED)
	info.add_child(readout)
	feedback = VfWidgets.wrapped("", 15, VfTheme.IVORY)
	feedback.custom_minimum_size.y = 44
	box.add_child(feedback)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	submit = VfWidgets.button("", true, 44)
	submit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(submit)
	if kind == "harbor":
		report_button = VfWidgets.button("Lapor bagan", false, 44)
		actions.add_child(report_button)
	dismiss = VfWidgets.button("Tutup (Esc)", false, 44)
	actions.add_child(dismiss)
	box.add_child(actions)


func _populate_problem() -> void:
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
	var authored_x := fields.get_node_or_null("X") as VBoxContainer
	var authored_y := fields.get_node_or_null("Y") as VBoxContainer
	if authored_x != null:
		authored_x.visible = kind != "forest"
		authored_y.visible = kind == "vector_gate"
	if kind == "vector_gate":
		x_input = _field(fields, "Komponen X", authored_x)
		y_input = _field(fields, "Komponen Y", authored_y)
	elif kind == "harbor":
		x_input = _field(fields, "Hasil perkalian titik", authored_x)
	elif kind == "basis":
		x_input = _field(fields, "Koordinat c1")
		y_input = _field(fields, "Koordinat c2")
	if x_input != null:
		x_input.text_changed.connect(_on_input_changed)
	if y_input != null:
		y_input.text_changed.connect(_on_input_changed)

func _instruction() -> String:
	if ClassDB.class_exists("VvVectorPuzzle"):
		return ClassDB.class_call_static("VvVectorPuzzle", "instruction", kind)
	return _gd_instruction()

func _field(parent: Control, title: String, existing: VBoxContainer = null) -> LineEdit:
	if existing != null:
		(existing.get_node("Caption") as Label).text = title
		var authored := existing.get_node("Entry") as LineEdit
		authored.accessibility_name = title
		authored.max_length = input_max_length
		authored.text_submitted.connect(func(_value: String) -> void: _submit())
		return authored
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
	var data := _layout_data()
	if not bool(data.get("valid", false)):
		return
	var w: float = data["w"]
	var h: float = data["h"]
	panel.offset_left = -w / 2.0
	panel.offset_right = w / 2.0
	panel.offset_top = -h / 2.0
	panel.offset_bottom = h / 2.0
	form.vertical = bool(data["vertical"])
	legend.vertical = bool(data["legend_vertical"])
	fields.vertical = bool(data["fields_vertical"])
	content.add_theme_constant_override("separation", int(data["content_sep"]))
	heading.add_theme_font_size_override("font_size", int(data["heading_font"]))
	instruction.add_theme_font_size_override("font_size", int(data["instruction_font"]))
	feedback.custom_minimum_size.y = float(data["feedback_height"])
	grid.custom_minimum_size = Vector2(float(data["diagram_width"]), float(data["diagram_height"]))
	if readout != null:
		readout.add_theme_font_size_override("font_size", int(data["readout_font"]))
	for child in legend.get_children():
		if child is Label:
			child.add_theme_font_size_override("font_size", int(data["legend_font"]))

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
		active = _basis_selection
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
	grid.set_chain(solved and kind != "harbor")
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
	AudioService.cue("quest_complete")

func _toggle(index: int) -> void:
	var was_solved := solved
	controller.toggle_forest_current(index)
	_show_feedback()
	_reveal_feedback()
	_refresh()
	if solved and not was_solved:
		AudioService.cue("puzzle_correct")
	else:
		AudioService.cue("puzzle_input")


## Keeps the verdict/coaching line reachable on compact screens where the
## feedback sits at the bottom of the scrollable body.
func _reveal_feedback() -> void:
	if _body_scroll != null and feedback != null:
		_body_scroll.ensure_control_visible.call_deferred(feedback)


## Bab 4: keep at most two columns selected, then let StoryDirector validate
## the pair (dependent pairs report det = 0 and stay selected for inspection).
func _toggle_basis(index: int) -> void:
	if index in _basis_selection:
		_basis_selection.erase(index)
	else:
		_basis_selection.append(index)
	while _basis_selection.size() > 2:
		_basis_selection.pop_front()
	for i in choices.size():
		choices[i].set_pressed_no_signal(_basis_selection.has(i))
	if _basis_selection.size() == 2:
		controller.select_basis_pair(_basis_selection[0], _basis_selection[1])
	else:
		controller.clear_basis_pair()
	_show_basis_status()
	_refresh()


## Immediate feedback for the pair selection. A dependent pair stays on screen
## so the player can change one vector instead of losing the selection.
func _show_basis_status() -> void:
	var status: Dictionary = controller.director.basis_bridge.pair_status()
	match str(status.get("reason", "none")):
		"dependent":
			feedback.text = "Pasangan ini sejajar (determinan 0), jadi bukan basis. Ganti salah satu vektor."
			feedback.add_theme_color_override("font_color", VfTheme.GOLD)
		"basis":
			feedback.text = "Basis valid (determinan %.1f). Isi koordinat c1 dan c2 lalu kirim." % float(status.get("determinant", 0.0))
			feedback.add_theme_color_override("font_color", VfTheme.IVORY)
		_:
			feedback.text = ""

func _submit() -> void:
	if solved or _submitted:
		return
	if kind != "forest":
		if not x_input.text.strip_edges().is_valid_int() or (y_input != null and not y_input.text.strip_edges().is_valid_int()):
			feedback.text = "Masukkan bilangan bulat pada semua kolom."
			feedback.add_theme_color_override("font_color", VfTheme.GOLD)
			return
	_submitted = true
	var was_solved := solved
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
	_reveal_feedback()
	if solved and not was_solved:
		_last_verdict = "correct"
		AudioService.cue("puzzle_correct")
	elif not solved:
		_last_verdict = "wrong"
		AudioService.cue("puzzle_wrong")
	else:
		_last_verdict = ""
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
	if ClassDB.class_exists("VvVectorPuzzle"):
		return ClassDB.class_call_static("VvVectorPuzzle", "direction_word", value, expected)
	return _gd_direction_word(value, expected)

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
		return _parse_answer_text(x_input.text, y_input.text)
	if x_input != null:
		return _parse_answer_text(x_input.text, "")
	return {"valid": false, "value": Vector2i.ZERO}

func _on_input_changed(_new_text: String) -> void:
	_last_verdict = ""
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
		_apply_readout(_forest_readout(active))
		return
	if kind == "basis":
		var status: Dictionary = controller.director.basis_bridge.pair_status()
		_apply_readout(_basis_readout(str(status.get("reason", "none")), float(status.get("determinant", 0.0))))
		return
	var parsed := _parse_answer()
	_apply_readout(_input_readout(bool(parsed["valid"]), parsed["value"]))

func _apply_readout(line: Dictionary) -> void:
	readout.text = str(line["text"])
	readout.add_theme_color_override("font_color", _tone_color(str(line["tone"])))

func _tone_color(tone: String) -> Color:
	match tone:
		"ivory":
			return VfTheme.IVORY
		"teal":
			return VfTheme.TEAL
		"gold":
			return VfTheme.GOLD
		_:
			return VfTheme.MUTED

## Draw the typed vector as a dashed ivory arrow (vector gate only). It shows
## the player's own answer, never the expected one.
func _update_answer_arrow() -> void:
	if grid == null or kind != "vector_gate":
		return
	var parsed := _parse_answer()
	var show := bool(parsed["valid"]) and (not solved or _last_verdict == "correct")
	grid.set_answer(parsed["value"], show, _last_verdict)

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
	if ClassDB.class_exists("VvVectorPuzzle"):
		return ClassDB.class_call_static("VvVectorPuzzle", "letter", index)
	return _gd_letter(index)


## Print an integer when the value is whole, otherwise two decimals (the basis
## vectors are authored as whole numbers, but designers may tweak them).
func _number(value: float) -> String:
	if ClassDB.class_exists("VvVectorPuzzle"):
		return ClassDB.class_call_static("VvVectorPuzzle", "number", value)
	return _gd_number(value)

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
	if VfMotion.prefers_reduced_motion() or VfTheme.session_reduced_motion or not is_inside_tree():
		closed.emit()
		return
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(self, "modulate:a", 0.0, 0.12)
	tween.tween_callback(func() -> void: closed.emit())


## --- Delegasi ke Rust ---


func _submit_text() -> String:
	if ClassDB.class_exists("VvVectorPuzzle"):
		return ClassDB.class_call_static("VvVectorPuzzle", "submit_text", kind)
	return _gd_submit_text()


func _layout_data() -> Dictionary:
	if ClassDB.class_exists("VvVectorPuzzle"):
		return ClassDB.class_call_static(
			"VvVectorPuzzle", "layout", size, panel_margin, panel_max_width,
			panel_max_height, panel_max_height_narrow, panel_narrow_width,
			panel_min_size, form_vertical_width, short_height, diagram_min_width,
			diagram_min_height, diagram_short_height, diagram_vertical_height)
	return _gd_layout()


func _parse_answer_text(text_x: String, text_y: String) -> Dictionary:
	if ClassDB.class_exists("VvVectorPuzzle"):
		return ClassDB.class_call_static("VvVectorPuzzle", "parse_answer", kind, text_x, text_y)
	return _gd_parse_answer()


func _forest_readout(active: Array) -> Dictionary:
	if ClassDB.class_exists("VvVectorPuzzle"):
		return ClassDB.class_call_static("VvVectorPuzzle", "forest_readout", RustBridge.plain(active), RustBridge.plain(terms))
	return _gd_forest_readout(active)


func _basis_readout(reason: String, determinant: float) -> Dictionary:
	if ClassDB.class_exists("VvVectorPuzzle"):
		return ClassDB.class_call_static("VvVectorPuzzle", "basis_readout", reason, determinant)
	return _gd_basis_readout(reason, determinant)


func _input_readout(valid: bool, value: Vector2i) -> Dictionary:
	if ClassDB.class_exists("VvVectorPuzzle"):
		return ClassDB.class_call_static("VvVectorPuzzle", "input_readout", kind, valid, value)
	return _gd_input_readout(valid, value)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_instruction() -> String:
	match kind:
		"vector_gate": return "Jumlahkan tiga arah arus. Hitung perpindahan mendatar (X) dan tegak (Y) secara terpisah."
		"harbor": return "Kalikan komponen X dengan X, dan Y dengan Y. Jumlahkan kedua hasilnya."
		"basis": return "Pilih dua vektor yang membentuk basis (determinan bukan nol), lalu tulis koordinat target t pada basis itu: B c = t."
		_: return "Pilih tepat dua arus untuk mengarahkan aliran. Coba lagi gratis bila belum cocok."


func _gd_submit_text() -> String:
	return "Coba arus" if kind == "forest" else "Kirim jawaban"


func _gd_layout() -> Dictionary:
	var w := minf(size.x - panel_margin, panel_max_width)
	var h := minf(size.y - panel_margin, panel_max_height_narrow)
	if size.x >= panel_narrow_width:
		h = minf(size.y - panel_margin, panel_max_height)
	if w < panel_min_size or h < panel_min_size:
		return {"valid": false}
	var vertical := w < form_vertical_width
	var short := h < short_height
	var diagram_height := diagram_short_height if short else (diagram_vertical_height if vertical else diagram_min_height)
	return {
		"valid": true,
		"w": w,
		"h": h,
		"vertical": vertical,
		"short": short,
		"legend_vertical": not short,
		"fields_vertical": vertical or not short,
		"content_sep": 5 if short else 10,
		"heading_font": 21 if short else 25,
		"instruction_font": 13 if short else 14,
		"feedback_height": 28.0 if short else 44.0,
		"diagram_height": diagram_height,
		"diagram_width": 0.0 if vertical else diagram_min_width,
		"readout_font": 12 if short else 13,
		"legend_font": 13 if short else 16,
	}


func _gd_parse_answer() -> Dictionary:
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


func _gd_direction_word(value: int, expected: int) -> String:
	if value < expected:
		return "coba angka yang lebih besar"
	if value > expected:
		return "coba angka yang lebih kecil"
	return "periksa tanda + / -"


func _gd_number(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(int(roundf(value)))
	return "%.2f" % value


func _gd_letter(index: int) -> String:
	return Diagram.LETTERS[index] if index < Diagram.LETTERS.size() else str(index + 1)


func _gd_forest_readout(active: Array) -> Dictionary:
	if active.size() == 2:
		var total := Vector2i.ZERO
		for index in active:
			total += terms[index]
		return {"text": "Pilihan %s + %s = (%d, %d)" % [_gd_letter(active[0]), _gd_letter(active[1]), total.x, total.y], "tone": "ivory"}
	elif active.size() == 1:
		return {"text": "Pilihan %s. Pilih satu arus lagi untuk melihat jumlahnya." % _gd_letter(active[0]), "tone": "muted"}
	return {"text": "Pilih dua arus untuk melihat jumlah X dan Y.", "tone": "muted"}


func _gd_basis_readout(reason: String, determinant: float) -> Dictionary:
	match reason:
		"basis":
			return {"text": "det(B) = %s  ->  kedua kolom membentuk basis." % _gd_number(determinant), "tone": "teal"}
		"dependent":
			return {"text": "det(B) = 0  ->  kolom sejajar, pasangan ini bukan basis.", "tone": "gold"}
		_:
			return {"text": "Pilih dua dari empat vektor A-D. Pasangan independent membentuk basis.", "tone": "muted"}


func _gd_input_readout(valid: bool, value: Vector2i) -> Dictionary:
	if not valid:
		return {"text": "Baca input: isi %s (bilangan bulat)." % ("X dan Y" if kind == "vector_gate" else "hasil titik"), "tone": "muted"}
	if kind == "vector_gate":
		return {"text": "Baca input: X = %d   Y = %d   ->   (%d, %d)" % [value.x, value.y, value.x, value.y], "tone": "ivory"}
	return {"text": "Baca input: hasil titik = %d" % value.x, "tone": "ivory"}

extends Control
## Responsive, modal Vector Flow puzzle panel. Math decisions remain in StoryDirector.
signal closed
const Diagram = preload("res://scripts/ui/vector_diagram.gd")
const TITLES := {"vector_gate": "Gerbang Vektor", "harbor": "Bagan Pelabuhan", "forest": "Arus Hutan"}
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
var x_input: LineEdit
var y_input: LineEdit
var choices: Array[Button] = []
var solved := false
var _closing := false
var _submitted := false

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
	grid.custom_minimum_size = Vector2(210, 242)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_child(grid)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 9)
	info.custom_minimum_size = Vector2(210, 0)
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
	else:
		terms = controller.director.forest_current.currents()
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
	feedback = VfWidgets.wrapped("", 15, VfTheme.IVORY)
	feedback.custom_minimum_size.y = 44
	box.add_child(feedback)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	submit = VfWidgets.button("Coba arus" if kind == "forest" else "Kirim jawaban", true, 44)
	submit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	submit.pressed.connect(_submit)
	actions.add_child(submit)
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
	field.max_length = 8
	field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	field.text_submitted.connect(func(_value: String) -> void: _submit())
	container.add_child(field)
	return field

func _layout() -> void:
	var w := minf(size.x - 20.0, 860.0)
	var h := minf(size.y - 20.0, 550.0 if size.x >= 650 else 760.0)
	if w < 80 or h < 80:
		return
	panel.offset_left = -w / 2.0
	panel.offset_right = w / 2.0
	panel.offset_top = -h / 2.0
	panel.offset_bottom = h / 2.0
	form.vertical = w < 630.0
	var short := h < 440.0
	legend.vertical = not short
	fields.vertical = not short
	content.add_theme_constant_override("separation", 5 if short else 10)
	heading.add_theme_font_size_override("font_size", 21 if short else 25)
	instruction.add_theme_font_size_override("font_size", 13 if short else 14)
	feedback.custom_minimum_size.y = 28 if short else 44
	grid.custom_minimum_size = Vector2(0 if form.vertical else 210, 152 if short else (220 if form.vertical else 242))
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
	elif kind == "vector_gate":
		solved = bool(controller.state.stage.vg)
	else:
		solved = bool(controller.state.stage.chart)
	grid.set_terms(terms, active, kind == "forest")
	submit.disabled = solved
	if x_input != null:
		x_input.editable = not solved
	if y_input != null:
		y_input.editable = not solved
	if solved:
		submit.text = "Selesai"
		feedback.text = "Tantangan selesai. Kamu dapat melanjutkan perjalanan."
		feedback.add_theme_color_override("font_color", VfTheme.TEAL)

func _toggle(index: int) -> void:
	controller.toggle_forest_current(index)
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
	match kind:
		"vector_gate": controller.submit_vector_gate(Vector2i(int(x_input.text), int(y_input.text)))
		"harbor": controller.submit_harbor_chart(int(x_input.text))
		"forest": controller.try_forest_current()
	_show_feedback()
	_refresh()
	_submitted = false

func _show_feedback() -> void:
	var messages: Array[String] = []
	for event in controller.director.last_events:
		if str(event.get("type", "")) == "toast":
			messages.append(str(event.get("text", "")))
	feedback.text = "\n".join(messages)
	feedback.add_theme_color_override("font_color", VfTheme.GOLD)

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

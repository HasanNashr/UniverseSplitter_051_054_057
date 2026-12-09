class_name VfWidgets
extends RefCounted
## Small Control factories shared by every Vector Flow screen. Keeping the
## construction here means pages stay about content and the look stays in one
## place (mirrors the web scene built from one CSS token set).

const ICON_DIR := "res://assets/ui/icons/"


static func label(text: String, size: int = 15, color: Color = VfTheme.IVORY, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var node := Label.new()
	node.text = text
	node.horizontal_alignment = align
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func wrapped(text: String, size: int = 14, color: Color = VfTheme.MUTED, min_width: float = 0.0) -> Label:
	var node := label(text, size, color)
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.custom_minimum_size = Vector2(min_width, 0)
	return node


static func eyebrow(text: String) -> Label:
	var node := label(text.to_upper(), 11, VfTheme.TEAL)
	node.add_theme_constant_override("outline_size", 0)
	return node


static func heading(text: String, size: int = 28) -> Label:
	return label(text, size, VfTheme.IVORY)


static func muted(text: String, size: int = 13) -> Label:
	return label(text, size, VfTheme.MUTED)


## "◇ Regu" style section marker.
static func section(text: String, size: int = 15) -> Label:
	return label("◇ " + text.to_upper(), size, VfTheme.TEAL)


static func rule(color: Color = VfTheme.BORDER_SOFT, height: int = 1) -> ColorRect:
	var line := ColorRect.new()
	line.color = color
	line.custom_minimum_size = Vector2(0, height)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


static func spacer(min_height: float = 0.0, expand: bool = false) -> Control:
	var node := Control.new()
	node.custom_minimum_size = Vector2(0, min_height)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if expand:
		node.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return node


static func icon(name: String, size: int = 18, color: Color = Color.WHITE) -> TextureRect:
	var path := ICON_DIR + name + ".png"
	var node := TextureRect.new()
	node.texture = load(path) if ResourceLoader.exists(path) else null
	node.custom_minimum_size = Vector2(size, size)
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.modulate = color
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func button(text: String, primary: bool = false, min_height: float = 40.0) -> Button:
	var node := Button.new()
	node.text = text
	node.custom_minimum_size = Vector2(0, min_height)
	node.focus_mode = Control.FOCUS_ALL
	node.add_theme_font_size_override("font_size", 16 if primary else 15)
	if primary:
		node.add_theme_stylebox_override("normal", VfTheme.button_box(VfTheme.TEAL_WASH, VfTheme.TEAL))
		node.add_theme_stylebox_override("hover", VfTheme.button_box(Color("#37cdbc3d"), VfTheme.TEAL))
		node.add_theme_stylebox_override("pressed", VfTheme.button_box(Color("#37cdbc52"), Color.WHITE))
		node.add_theme_color_override("font_color", VfTheme.TEAL)
		node.add_theme_color_override("font_pressed_color", VfTheme.IVORY)
	return node


static func nav_button(text: String, icon_name: String = "") -> Button:
	var node := Button.new()
	node.text = text
	node.alignment = HORIZONTAL_ALIGNMENT_LEFT
	node.toggle_mode = true
	node.focus_mode = Control.FOCUS_ALL
	node.custom_minimum_size = Vector2(0, 40)
	node.add_theme_font_size_override("font_size", 14)
	node.add_theme_constant_override("icon_max_width", 18)
	if icon_name != "":
		var path := ICON_DIR + icon_name + ".png"
		if ResourceLoader.exists(path):
			node.icon = load(path)
	node.add_theme_stylebox_override("normal", VfTheme.button_box(Color("#0a1c2a66"), Color.TRANSPARENT))
	node.add_theme_stylebox_override("hover", VfTheme.button_box(Color("#10283bcc"), VfTheme.BORDER_SOFT))
	var active := VfTheme.button_box(Color("#37cdbc30"), VfTheme.TEAL)
	active.border_width_left = 3
	node.add_theme_stylebox_override("pressed", active)
	node.add_theme_stylebox_override("focus", VfTheme.focus_box())
	node.add_theme_color_override("font_color", Color("#c3d2cf"))
	node.add_theme_color_override("font_pressed_color", VfTheme.IVORY)
	return node


static func chip(text: String, pressed: bool = false) -> Button:
	var node := Button.new()
	node.text = text
	node.toggle_mode = true
	node.button_pressed = pressed
	node.custom_minimum_size = Vector2(0, 34)
	node.add_theme_font_size_override("font_size", 13)
	node.add_theme_stylebox_override("normal", VfTheme.button_box(Color("#0a1c2a66"), VfTheme.BORDER_SOFT))
	node.add_theme_stylebox_override("hover", VfTheme.button_box(Color("#10283bcc"), VfTheme.BORDER_GOLD))
	node.add_theme_stylebox_override("pressed", VfTheme.button_box(VfTheme.TEAL_WASH, VfTheme.TEAL))
	node.add_theme_stylebox_override("focus", VfTheme.focus_box())
	return node


static func hp_bar(value: int, max_value: int, color: Color = VfTheme.TEAL, height: int = 6) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = maxi(max_value, 1)
	bar.value = clampi(value, 0, maxi(max_value, 1))
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, height)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := StyleBoxFlat.new()
	back.bg_color = Color("#05101a")
	back.set_corner_radius_all(2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background", back)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


static func scroll_body() -> Array:
	## Returns [ScrollContainer, VBoxContainer]; only the detail region scrolls.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	scroll.add_child(column)
	return [scroll, column]


static func page_head(icon_name: String, title: String, subtitle: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(icon(icon_name, 22, VfTheme.TEAL))
	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 0)
	title_box.add_child(heading(title, 24))
	title_box.add_child(muted(subtitle, 13))
	row.add_child(title_box)
	box.add_child(row)
	box.add_child(rule(VfTheme.BORDER_GOLD))
	return box


static func card(fill: Color = Color("#0c2133cc")) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", VfTheme.panel_box(fill))
	return panel


static func stat_row(name_text: String, value_text: String, color: Color = VfTheme.IVORY) -> HBoxContainer:
	var row := HBoxContainer.new()
	var name_label := label(name_text, 13, VfTheme.MUTED)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var value_label := label(value_text, 14, color)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(name_label)
	row.add_child(value_label)
	return row


static func set_focus_ring(controls: Array) -> void:
	## Explicit up/down/left/right ring so focus order matches the visual grid
	## on every aspect ratio instead of depending on tree order.
	var count := controls.size()
	for i in count:
		var node: Control = controls[i]
		if node == null:
			continue
		node.focus_neighbor_top = node.get_path_to(controls[(i - 1 + count) % count])
		node.focus_neighbor_bottom = node.get_path_to(controls[(i + 1) % count])


## Four-frame crystal mark; freezes on frame one under reduced motion.
class CrystalIdle:
	extends TextureRect

	var _frames: Array[Texture2D] = []
	var _timer: Timer
	var _index := 0

	func _init(size: int = 28) -> void:
		for i in range(1, 5):
			var path := "res://assets/ui/icons/crystal-idle-%d.png" % i
			if ResourceLoader.exists(path):
				_frames.append(load(path))
		custom_minimum_size = Vector2(size, size)
		expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not _frames.is_empty():
			texture = _frames[0]

	func _ready() -> void:
		if _frames.size() < 2:
			return
		_timer = Timer.new()
		_timer.wait_time = 0.18
		_timer.autostart = true
		_timer.process_mode = Node.PROCESS_MODE_ALWAYS
		_timer.timeout.connect(_tick)
		add_child(_timer)

	func set_reduced(reduced: bool) -> void:
		if _timer == null:
			return
		if reduced:
			_timer.stop()
			_index = 0
			if not _frames.is_empty():
				texture = _frames[0]
		else:
			_timer.start()

	func _tick() -> void:
		if _frames.is_empty():
			return
		_index = (_index + 1) % _frames.size()
		texture = _frames[_index]

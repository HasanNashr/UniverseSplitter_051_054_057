class_name VfMenu
extends CanvasLayer
## Vector Flow menu scene: header, navigation rail, hub, page host and footer
## built once around a single Esc ladder:
##   hub --Esc--> close
##   page --Esc--> hub --Esc--> close
## Focus history is restored when returning a level, controls are never
## duplicated, and every transition is a cancellable one-shot tween.

signal closed

const PAGE_ORDER: Array[String] = ["journal", "map", "inventory", "gear", "jobs", "party", "settings", "save"]
const PAGE_LABELS := {
	"journal": "Jurnal",
	"map": "Peta",
	"inventory": "Inventori",
	"gear": "Perlengkapan",
	"jobs": "Skill & Job",
	"party": "Regu",
	"settings": "Setelan",
	"save": "Simpan",
}
const PAGE_ICONS := {
	"journal": "journal",
	"map": "map",
	"inventory": "inventory",
	"gear": "gear",
	"jobs": "jobs",
	"party": "status",
	"settings": "settings",
	"save": "save",
}

const LEVEL_HUB := 0
const LEVEL_PAGE := 1

var auto_open := true

var data: VfData
var motion: VfMotion
var audio_enabled := true

var _root: Control
var _shell: Control
var _wipe: VfWipe
var _header: HBoxContainer
var _header_margin: MarginContainer
var _body: GridContainer
var _rail: PanelContainer
var _rail_title: Label
var _nav_grid: GridContainer
var _nav_scroll: ScrollContainer
var _main: Control
var _hub: VfHub
var _page_host: Control
var _footer: HBoxContainer
var _footer_margin: MarginContainer
var _back_button: Button
var _hints: Label
var _status_label: Label
var _brand_title: Label
var _brand_sub: Label
var _meta_location: Label
var _meta_slot: Label
var _meta_supplies: Label
var _crystal: VfWidgets.CrystalIdle

var _nav_buttons: Array[Button] = []
var _pages: Dictionary = {}
var _focus_stack: Array[Control] = []

var _is_open := false
var _closing := false
var _level := LEVEL_HUB
var _current_page := ""

var _cue_counts: Dictionary = {}
var _status_token := 0
var _status_timer: Timer
var _page_tween: Tween
var _narrow_hint := false
var _last_close_order := ""
var _last_focus_action := ""
var _qa_callbacks: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	layer = 20
	data = VfData.shared()
	motion = VfMotion.new()
	motion.reduced = VfMotion.prefers_reduced_motion()
	_build()
	_ensure_ui_keys()
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	_root.resized.connect(_apply_layout)
	data.changed.connect(_refresh_meta)
	RpgSession.shared().changed.connect(func() -> void: _sync_live_rpg.call_deferred())
	_sync_live_rpg()
	_apply_layout.call_deferred()
	_qa_setup()
	if auto_open:
		open()


# --- Construction ------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.name = "VectorFlow"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.theme = VfTheme.build_theme()
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color("#02060b", 0.9)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)

	_shell = Control.new()
	_shell.name = "Shell"
	_shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_shell)

	var bg := TextureRect.new()
	bg.texture = _gradient_texture(
		[VfTheme.NAVY, Color("#0b1d2c"), VfTheme.SURFACE],
		Vector2(0.1, 0.0), Vector2(0.9, 1.0)
	)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shell.add_child(bg)

	var layout := VBoxContainer.new()
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.add_theme_constant_override("separation", 0)
	_shell.add_child(layout)

	_build_header(layout)
	_build_body(layout)
	_build_footer(layout)

	_wipe = VfWipe.new()
	_wipe.name = "Wipe"
	_wipe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wipe.visible = false
	_root.add_child(_wipe)


func _build_header(parent: VBoxContainer) -> void:
	_header_margin = MarginContainer.new()
	_header_margin.add_theme_constant_override("margin_left", 18)
	_header_margin.add_theme_constant_override("margin_right", 18)
	_header_margin.add_theme_constant_override("margin_top", 8)
	_header_margin.add_theme_constant_override("margin_bottom", 8)
	parent.add_child(_header_margin)

	_header = HBoxContainer.new()
	_header.add_theme_constant_override("separation", 12)
	_header.custom_minimum_size = Vector2(0, 40)
	_header_margin.add_child(_header)

	_crystal = VfWidgets.CrystalIdle.new(26)
	_header.add_child(_crystal)

	var brand := VBoxContainer.new()
	brand.add_theme_constant_override("separation", -2)
	_brand_title = VfWidgets.label("VECTOR VALLEY", 18, VfTheme.IVORY)
	_brand_title.add_theme_font_size_override("font_size", 18)
	brand.add_child(_brand_title)
	_brand_sub = VfWidgets.label("VECTOR FLOW", 10, VfTheme.TEAL)
	brand.add_child(_brand_sub)
	_header.add_child(brand)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header.add_child(spacer)

	_meta_location = VfWidgets.label("", 12, VfTheme.IVORY)
	_meta_slot = VfWidgets.label("Slot 1", 12, VfTheme.MUTED)
	_meta_supplies = VfWidgets.label("", 12, VfTheme.GOLD)
	for meta in [_meta_location, _meta_slot, _meta_supplies]:
		meta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_header.add_child(meta)

	_header_margin.add_child(VfWidgets.rule(VfTheme.BORDER_GOLD))


func _build_body(parent: VBoxContainer) -> void:
	_body = GridContainer.new()
	_body.name = "Body"
	_body.columns = 2
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(_body)

	_rail = PanelContainer.new()
	_rail.name = "Rail"
	_rail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rail.custom_minimum_size = Vector2(210, 0)
	var rail_style := StyleBoxFlat.new()
	rail_style.bg_color = Color("#081725a8")
	rail_style.border_color = VfTheme.BORDER_SOFT
	rail_style.border_width_right = 1
	rail_style.content_margin_left = 10
	rail_style.content_margin_right = 10
	rail_style.content_margin_top = 10
	rail_style.content_margin_bottom = 10
	_rail.add_theme_stylebox_override("panel", rail_style)
	_body.add_child(_rail)

	var rail_box := VBoxContainer.new()
	rail_box.add_theme_constant_override("separation", 6)
	_rail.add_child(rail_box)
	_rail_title = VfWidgets.section("Ekspedisi", 12)
	rail_box.add_child(_rail_title)

	var nav_scroll := ScrollContainer.new()
	nav_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nav_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rail_box.add_child(nav_scroll)
	_nav_scroll = nav_scroll
	_nav_grid = GridContainer.new()
	_nav_grid.columns = 1
	_nav_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nav_grid.add_theme_constant_override("h_separation", 3)
	_nav_grid.add_theme_constant_override("v_separation", 3)
	nav_scroll.add_child(_nav_grid)

	for page_name in PAGE_ORDER:
		var button := VfWidgets.nav_button(PAGE_LABELS[page_name], PAGE_ICONS[page_name])
		button.set_meta("page", page_name)
		button.set_meta("vf_action", "nav." + page_name)
		button.pressed.connect(_on_nav_pressed.bind(page_name))
		_nav_grid.add_child(button)
		_nav_buttons.append(button)
	VfWidgets.set_focus_ring(_nav_buttons)

	_main = Control.new()
	_main.name = "Main"
	_main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(_main)

	_hub = VfHub.new()
	_hub.name = "Hub"
	_hub.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_main.add_child(_hub)
	_hub.setup(data, self)

	_page_host = Control.new()
	_page_host.name = "PageHost"
	_page_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page_host.visible = false
	_main.add_child(_page_host)

	_pages["journal"] = VfPagesWorld.JournalPage.new()
	_pages["map"] = VfPagesWorld.MapPage.new()
	_pages["inventory"] = VfPagesData.InventoryPage.new()
	_pages["gear"] = VfPagesData.GearPage.new()
	_pages["jobs"] = VfPagesData.JobsPage.new()
	_pages["party"] = VfPagesWorld.PartyPage.new()
	_pages["settings"] = VfPagesSystem.SettingsPage.new()
	_pages["save"] = VfPagesSystem.SavePage.new()
	for page_name in PAGE_ORDER:
		var page: VfPage = _pages[page_name]
		page.name = "Page_" + page_name
		page.visible = false
		_page_host.add_child(page)
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		page.offset_left = 16
		page.offset_top = 14
		page.offset_right = -16
		page.offset_bottom = -10
		page.setup(data, self)


func _build_footer(parent: VBoxContainer) -> void:
	_footer_margin = MarginContainer.new()
	_footer_margin.add_theme_constant_override("margin_left", 18)
	_footer_margin.add_theme_constant_override("margin_right", 18)
	_footer_margin.add_theme_constant_override("margin_top", 5)
	_footer_margin.add_theme_constant_override("margin_bottom", 5)
	parent.add_child(_footer_margin)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 0)
	_footer_margin.add_child(stack)
	stack.add_child(VfWidgets.rule(VfTheme.BORDER_SOFT))

	_footer = HBoxContainer.new()
	_footer.add_theme_constant_override("separation", 12)
	_footer.custom_minimum_size = Vector2(0, 34)
	stack.add_child(_footer)

	_back_button = VfWidgets.button("Tutup (Esc)", false, 32)
	_back_button.add_theme_font_size_override("font_size", 13)
	_back_button.pressed.connect(_on_back_pressed)
	_footer.add_child(_back_button)

	_hints = VfWidgets.label("", 12, VfTheme.MUTED)
	_hints.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hints.clip_text = true
	_footer.add_child(_hints)

	_status_label = VfWidgets.label("", 12, VfTheme.TEAL, HORIZONTAL_ALIGNMENT_RIGHT)
	_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status_label.custom_minimum_size = Vector2(160, 0)
	_footer.add_child(_status_label)
	_status_timer = Timer.new()
	_status_timer.one_shot = true
	_status_timer.wait_time = 2.6
	_status_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_status_timer.timeout.connect(func() -> void: _status_label.text = "")
	add_child(_status_timer)


func _gradient_texture(colors: Array, from: Vector2, to: Vector2) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, colors[0])
	gradient.set_color(1, colors[colors.size() - 1])
	for i in range(1, colors.size() - 1):
		gradient.add_point(float(i) / float(colors.size() - 1), colors[i])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 256
	texture.fill = GradientTexture2D.FILL_LINEAR
	texture.fill_from = from
	texture.fill_to = to
	return texture


# --- Lifecycle ---------------------------------------------------------

func open() -> void:
	if _is_open:
		return
	_is_open = true
	_closing = false
	visible = true
	_level = LEVEL_HUB
	_current_page = ""
	_focus_stack.clear()
	_show_hub(false)
	_refresh_meta()
	_apply_layout()
	cue("open")
	_play_open()
	_nav_buttons[0].grab_focus()
	_publish()


func request_close() -> void:
	if not _is_open:
		return
	if _closing:
		motion.cancel()
		_finish_close()
		return
	cue("back")
	_play_close()
	_publish()


func _finish_close() -> void:
	_closing = false
	_is_open = false
	visible = false
	motion.cancel()
	_wipe.visible = false
	_publish()
	closed.emit()


func back() -> void:
	if not _is_open:
		return
	if _closing:
		_finish_close()
		return
	if _level == LEVEL_PAGE:
		back_to_hub()
	else:
		request_close()


func _on_back_pressed() -> void:
	back()


func _on_nav_pressed(page_name: String) -> void:
	_cancel_close()
	if page_name == _current_page:
		cue("confirm")
		var button := _nav_button(page_name)
		if button != null:
			button.set_pressed_no_signal(true)
		return
	goto_page(page_name)


func goto_page(page_name: String, options: Dictionary = {}) -> void:
	if _closing:
		return
	if not _pages.has(page_name):
		return
	_cancel_close()
	var silent := bool(options.get("silent", false))
	var previous := _current_page
	_current_page = page_name
	_level = LEVEL_PAGE
	_show_page(page_name)
	_hub.visible = false
	_page_host.visible = true
	for button in _nav_buttons:
		button.set_pressed_no_signal(str(button.get_meta("page")) == page_name)
	_back_button.text = "‹ Kembali (Esc)"
	_refresh_hints()
	_animate_page(_pages[page_name], _direction(previous, page_name))
	if not silent:
		cue("select")
	var owner := get_viewport().gui_get_focus_owner()
	if owner != null and _level == LEVEL_PAGE and _focus_stack.is_empty():
		_focus_stack.append(owner)
	_focus_first(_pages[page_name])
	_publish()


func back_to_hub() -> void:
	if _level != LEVEL_PAGE:
		return
	cue("back")
	_current_page = ""
	_level = LEVEL_HUB
	_show_hub(true)
	for button in _nav_buttons:
		button.set_pressed_no_signal(false)
	var target: Control = null
	if not _focus_stack.is_empty():
		target = _focus_stack.pop_back()
	if target == null or not is_instance_valid(target):
		target = _nav_buttons[0]
	target.grab_focus()
	_publish()


func _direction(previous: String, next: String) -> int:
	if previous == "":
		return 1
	var a := PAGE_ORDER.find(previous)
	var b := PAGE_ORDER.find(next)
	return 1 if b >= a else -1


func _show_hub(animate: bool) -> void:
	_page_host.visible = false
	_hub.visible = true
	_back_button.text = "Tutup (Esc)"
	_refresh_hints()
	if animate:
		_animate_page(_hub, -1)


func _refresh_hints() -> void:
	if _hints == null:
		return
	if _level == LEVEL_PAGE:
		_hints.text = "Enter konfirmasi · Esc kembali" if _narrow_hint else "WASD/arah pilih · Enter konfirmasi · Esc kembali · gamepad D-pad/A/B"
		_back_button.text = "‹ Kembali" if _narrow_hint else "‹ Kembali (Esc)"
	else:
		_hints.text = "Enter buka · Esc tutup" if _narrow_hint else "WASD/arah pilih · Enter buka · Esc tutup · gamepad D-pad/A/B"
		_back_button.text = "Tutup" if _narrow_hint else "Tutup (Esc)"


func _show_page(page_name: String) -> void:
	for name in _pages:
		(_pages[name] as Control).visible = name == page_name


func _nav_button(page_name: String) -> Button:
	for button in _nav_buttons:
		if str(button.get_meta("page")) == page_name:
			return button
	return null


func _focus_first(page: VfPage) -> void:
	var targets := page.focusables()
	if not targets.is_empty():
		(targets[0] as Control).grab_focus()


func _cancel_close() -> void:
	if not _closing:
		return
	_closing = false
	motion.begin()
	_wipe.visible = false
	for part in [_header, _body, _footer, _shell]:
		(part as Control).modulate.a = 1.0


# --- Motion ------------------------------------------------------------

func _play_open() -> void:
	var token := motion.begin()
	var started := Time.get_ticks_msec()
	var target := VfMotion.OPEN_MS
	var duration := motion.duration(target)
	_wipe.visible = not motion.reduced
	_wipe.direction = 1.0
	_wipe.progress = 0.0
	_wipe.modulate.a = 1.0
	_shell.modulate.a = 1.0
	var parts: Array = [_header, _body, _footer]
	for i in parts.size():
		var part: Control = parts[i]
		part.modulate.a = 0.0
		var tween := motion.tween_node(part)
		if not motion.reduced:
			tween.tween_interval(0.026 * float(i))
		tween.tween_property(part, "modulate:a", 1.0, duration / 1000.0)
	if not motion.reduced:
		var wipe_tween := motion.tween_node(_wipe)
		wipe_tween.tween_property(_wipe, "progress", 1.0, duration * 0.72 / 1000.0)
		wipe_tween.tween_property(_wipe, "modulate:a", 0.0, duration * 0.28 / 1000.0)
	var finish := motion.tween_node(_shell)
	finish.tween_interval(duration / 1000.0 + 0.03)
	finish.tween_callback(func() -> void:
		if not motion.is_current(token):
			return
		_wipe.visible = false
		motion.record("open", target, duration, Time.get_ticks_msec() - started)
		_publish()
	)


func _play_close() -> void:
	_closing = true
	var token := motion.begin()
	var started := Time.get_ticks_msec()
	var target := VfMotion.CLOSE_MS
	var duration := motion.duration(target)
	_last_close_order = "footer>body>header"
	_wipe.visible = not motion.reduced
	_wipe.direction = -1.0
	_wipe.modulate.a = 1.0
	_wipe.progress = 1.0
	if not motion.reduced:
		var wipe_tween := motion.tween_node(_wipe)
		wipe_tween.tween_property(_wipe, "progress", 0.0, duration / 1000.0)
	var order: Array = [_footer, _body, _header]
	for i in order.size():
		var part: Control = order[i]
		var tween := motion.tween_node(part)
		if not motion.reduced:
			tween.tween_interval(0.012 * float(i))
		tween.tween_property(part, "modulate:a", 0.0, maxf(0.05, duration / 1000.0 - 0.012 * float(i)))
	var finish := motion.tween_node(_shell)
	finish.tween_interval(duration / 1000.0)
	finish.tween_callback(func() -> void:
		if not motion.is_current(token):
			return
		motion.record("close", target, duration, Time.get_ticks_msec() - started)
		_finish_close()
	)


func _animate_page(target: Control, _direction_value: int) -> void:
	if target == null:
		return
	if _page_tween != null and _page_tween.is_valid():
		_page_tween.kill()
	var duration := motion.duration(VfMotion.PAGE_MS)
	target.pivot_offset = target.size / 2.0
	target.modulate.a = 0.0
	target.scale = Vector2(0.985, 0.985)
	_page_tween = target.create_tween()
	_page_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_page_tween.set_parallel(true)
	_page_tween.tween_property(target, "modulate:a", 1.0, duration / 1000.0)
	_page_tween.tween_property(target, "scale", Vector2.ONE, duration / 1000.0)
	motion.record("page", VfMotion.PAGE_MS, duration)


## One cue per semantic action; the stream is the AudioService click WAV.
func cue(kind: String) -> void:
	_cue_counts[kind] = int(_cue_counts.get(kind, 0)) + 1
	if audio_enabled:
		AudioService.click()


func apply_reduced_motion(value: bool) -> void:
	motion.reduced = value
	_hub.set_reduced(value)
	_publish()


func apply_text_scale(value: float) -> void:
	get_window().content_scale_factor = value
	_apply_layout.call_deferred()


func set_audio_enabled(value: bool) -> void:
	audio_enabled = value


func status(text: String) -> void:
	if _status_label == null or _status_timer == null:
		return
	_status_token += 1
	_status_label.text = text
	_status_timer.start()


# --- Layout ------------------------------------------------------------

func _apply_layout() -> void:
	if _root == null:
		return
	VfTheme.sync_window_scale(get_window())
	var s := _root.size
	if s.x <= 0.0 or s.y <= 0.0:
		s = get_viewport().get_visible_rect().size
	var short := s.y < 560.0
	var narrow := s.x < 720.0
	var compact := short or narrow
	_narrow_hint = narrow
	_refresh_hints()
	_body.columns = 1 if compact else 2
	if not compact:
		_nav_grid.columns = 1
	elif short and not narrow:
		_nav_grid.columns = 4
	else:
		_nav_grid.columns = 2
	_rail.custom_minimum_size = Vector2(0, 0) if compact else Vector2(210, 0)
	_rail.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if compact else Control.SIZE_EXPAND_FILL
	_rail_title.visible = not compact
	_brand_title.add_theme_font_size_override("font_size", 14 if short else 18)
	_brand_sub.visible = not short
	_meta_location.add_theme_font_size_override("font_size", 10 if short else 12)
	_meta_slot.add_theme_font_size_override("font_size", 10 if short else 12)
	_meta_slot.visible = not narrow
	_meta_supplies.add_theme_font_size_override("font_size", 10 if short else 12)
	_meta_supplies.visible = s.x >= 520.0
	_hints.add_theme_font_size_override("font_size", 10 if short else 12)
	_back_button.add_theme_font_size_override("font_size", 11 if short else 13)
	for page_name in _pages:
		(_pages[page_name] as VfPage).set_compact(compact)
	for button in _nav_buttons:
		button.add_theme_font_size_override("font_size", 11 if short else 14)
		button.custom_minimum_size = Vector2(0, 30 if short else 40)
	_status_label.custom_minimum_size = Vector2(0, 0) if narrow else Vector2(160, 0)
	if compact:
		var rows := int(ceil(float(_nav_buttons.size()) / float(maxi(1, _nav_grid.columns))))
		var button_height := 30 if short else 40
		_nav_scroll.custom_minimum_size = Vector2(0, rows * (button_height + 3))
		_nav_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		_nav_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	else:
		_nav_scroll.custom_minimum_size = Vector2(0, 0)
		_nav_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_nav_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var pad := 8 if short else 18
	header_margin(pad)
	footer_margin(8 if short else 18)
	if _wipe != null:
		_wipe.queue_redraw()


func header_margin(horizontal: int) -> void:
	for side in ["left", "right"]:
		_header_margin.add_theme_constant_override("margin_" + side, horizontal)
	_header_margin.add_theme_constant_override("margin_top", 4)
	_header_margin.add_theme_constant_override("margin_bottom", 4)


func footer_margin(horizontal: int) -> void:
	for side in ["left", "right"]:
		_footer_margin.add_theme_constant_override("margin_" + side, horizontal)
	_footer_margin.add_theme_constant_override("margin_top", 3)
	_footer_margin.add_theme_constant_override("margin_bottom", 3)


# --- Input -------------------------------------------------------------

func _ensure_ui_keys() -> void:
	var mapping := {"ui_up": KEY_W, "ui_down": KEY_S, "ui_left": KEY_A, "ui_right": KEY_D}
	for action in mapping:
		if not InputMap.has_action(action):
			continue
		var event := InputEventKey.new()
		event.physical_keycode = mapping[action]
		event.pressed = true
		if not InputMap.action_has_event(action, event):
			InputMap.action_add_event(action, event)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		back()


func _on_focus_changed(control: Control) -> void:
	_last_focus_action = str(control.get_meta("vf_action", "")) if control != null else ""
	_publish()


# --- QA bridge (debug Web preset only) ---------------------------------

func _qa_enabled() -> bool:
	return OS.has_feature("web") and OS.has_feature("qa_bridge")


func _qa_setup() -> void:
	if not _qa_enabled():
		return
	var callback := JavaScriptBridge.create_callback(_qa_command)
	_qa_callbacks.append(callback)
	var window := JavaScriptBridge.get_interface("window")
	window.__vvQaMenu = callback
	_publish()


func _qa_command(args: Array) -> void:
	var command := str(args[0]) if not args.is_empty() else ""
	if command.begins_with("page:"):
		goto_page(command.substr(5), {"silent": true})
	elif command == "back":
		back()
	elif command == "close":
		request_close()
	elif command == "hub":
		back_to_hub()
	elif command.begins_with("reduced:"):
		apply_reduced_motion(command == "reduced:1")
	elif command.begins_with("member:"):
		data.select_ally(int(command.substr(7)))
	_publish()


func _publish() -> void:
	if not _qa_enabled():
		return
	var state := {
		"open": _is_open,
		"level": _level,
		"page": _current_page,
		"focus": _last_focus_action,
		"motion": motion.summary(),
		"cues": _cue_counts.duplicate(),
		"close_order": _last_close_order,
		"ally": data.selected_ally,
		"coins": data.coins,
		"tonics": data.tonics,
		"viewport_w": int(get_viewport().get_visible_rect().size.x),
		"viewport_h": int(get_viewport().get_visible_rect().size.y),
	}
	JavaScriptBridge.eval("window.__vvMenuState = %s;" % JSON.stringify(state))


func _sync_live_rpg() -> void:
	if data == null:
		return
	var rpg := RpgSession.shared()
	data.hp.assign(rpg.party.hp)
	data.equipped.assign(rpg.party.equipped)
	data.talisman = rpg.party.talisman
	data.jp = rpg.party.jobs.jp.duplicate(true)
	data.learned = rpg.party.jobs.learned.duplicate(true)
	data.secondary.assign(rpg.party.secondary)
	data.coins = rpg.inventory.coins
	data.tonics = rpg.inventory.tonics
	data.changed.emit()


func _refresh_meta() -> void:
	if _meta_location == null:
		return
	var rpg := RpgSession.shared()
	_meta_location.text = "Lokasi · " + rpg.catalog.map_name(rpg.stage.map_id)
	_meta_slot.text = "Slot %d" % rpg.current_slot
	_meta_supplies.text = "%d koin · %d tonik" % [rpg.inventory.coins, rpg.inventory.tonics]

extends CanvasLayer
## HUD for the Phase 4 world proof: objective, clue, minimap, interaction
## prompt, dialogue box, toasts and controls hint.
##
## The HUD lives in the real viewport (anchored Controls) while the world is a
## fixed 240x160 SubViewport, so text stays crisp at every window size.
##
## Port ke Rust (gdext): tata letak responsif, panah objektif, teks cuaca,
## verb prompt dan kebijakan toast dihitung VvHud bila ekstensi dimuat; jika
## tidak, metode jatuh ke implementasi GDScript asli (_gd_). Node Control,
## warna dan @export tetap di sini.

const Minimap = preload("res://scripts/world/minimap.gd")
const WeatherChain = preload("res://core/math_model/weather_chain.gd")
const RustBridge = preload("res://core/rust_bridge.gd")

const COL_IVORY := Color("#f1e9d8")
const COL_GOLD := Color("#d8b478")
const COL_MUTED := Color("#9cb6b8")
const COL_TEAL := Color("#37cdbc")

# --- Editable tuning (inspector) -----------------------------------------

@export_group("HUD layout")
@export var margin_left := 10
@export var margin_right := 10
@export var margin_top := 8
@export var margin_bottom := 8
@export var column_separation := 6
@export var top_separation := 8
## Objective/clue text width, and the compact layout switch.
@export var objective_min_width := 300.0
@export var compact_breakpoint := 600.0
@export var compact_width_ratio := 0.49
## Toast banner placement and timing.
@export var toast_anchor_left := 0.25
@export var toast_anchor_right := 0.75
@export var toast_offset_top := 54.0
@export var toast_offset_bottom := 80.0
@export var toast_seconds := 2.4
@export var toast_fade_seconds := 0.4
## Distance under which the objective arrow says "di dekatmu".
@export var near_arrow_distance := 8.0
## Show the player's tile coordinates under the minimap (QA/navigation aid).
@export var show_coordinates := true

var root: Control
var objective_title: Label
var objective_label: Label
var direction_label: Label
var side_label: Label
var meta_label: Label
var clue_label: Label
var region_label: Label
## Bab 5: weather state of the Markov chain shown under the minimap.
var weather_label: Label
## Player tile coordinates (16 px tiles) under the minimap.
var coords_label: Label
var minimap: Control
var prompt_label: Label
var battle_panel: PanelContainer
var battle_label: Label
var dialogue_panel: PanelContainer
var speaker_label: Label
var text_label: Label
var hint_label: Label
var toast_label: Label
var help_label: Label

var _toast_time := 0.0
var _toast_total := 0.0
var _toast_queue: Array[String] = []
var _toast_base_top := 0.0
var _toast_base_bottom := 0.0


func build(defs: RefCounted, controller: Node) -> void:
	layer = 20
	root = Control.new()
	root.name = "HUDRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", margin_left)
	margin.add_theme_constant_override("margin_right", margin_right)
	margin.add_theme_constant_override("margin_top", margin_top)
	margin.add_theme_constant_override("margin_bottom", margin_bottom)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", column_separation)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", top_separation)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(top)

	# --- Objective panel (top-left) ---
	var objective_panel := PanelContainer.new()
	objective_panel.add_theme_stylebox_override("panel", _style(Color(0.03, 0.08, 0.09, 0.88), COL_GOLD))
	objective_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	objective_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(objective_panel)
	var ovbox := VBoxContainer.new()
	ovbox.add_theme_constant_override("separation", 2)
	objective_panel.add_child(ovbox)
	objective_title = _label("Kristal di Timur", 15, COL_GOLD)
	ovbox.add_child(objective_title)
	objective_label = _label("", 14, COL_IVORY)
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.custom_minimum_size = Vector2(objective_min_width, 0)
	ovbox.add_child(objective_label)
	direction_label = _label("", 12, COL_TEAL)
	ovbox.add_child(direction_label)
	side_label = _label("", 12, COL_TEAL)
	side_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side_label.custom_minimum_size = Vector2(objective_min_width, 0)
	ovbox.add_child(side_label)
	meta_label = _label("", 12, COL_GOLD)
	ovbox.add_child(meta_label)
	clue_label = _label("", 12, COL_MUTED)
	clue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	clue_label.custom_minimum_size = Vector2(objective_min_width, 0)
	ovbox.add_child(clue_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(spacer)

	# --- Minimap panel (top-right) ---
	var map_panel := PanelContainer.new()
	map_panel.add_theme_stylebox_override("panel", _style(Color(0.03, 0.08, 0.09, 0.88), COL_GOLD))
	map_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	map_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(map_panel)
	var mvbox := VBoxContainer.new()
	mvbox.add_theme_constant_override("separation", 2)
	map_panel.add_child(mvbox)
	region_label = _label("Kampung Vektor", 12, COL_GOLD)
	region_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mvbox.add_child(region_label)
	weather_label = _label("", 11, COL_MUTED)
	weather_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mvbox.add_child(weather_label)
	minimap = Minimap.new()
	minimap.setup(defs)
	mvbox.add_child(minimap)
	coords_label = _label("", 11, COL_MUTED)
	coords_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mvbox.add_child(coords_label)

	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(grow)

	# --- Prompt, dialogue, help (bottom) ---
	prompt_label = _label("", 14, COL_GOLD)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(prompt_label)

	battle_panel = PanelContainer.new()
	battle_panel.add_theme_stylebox_override("panel", _style(Color(0.12, 0.03, 0.04, 0.94), COL_GOLD, 2))
	battle_panel.visible = false
	column.add_child(battle_panel)
	battle_label = _label("", 15, COL_IVORY)
	battle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	battle_panel.add_child(battle_label)

	dialogue_panel = PanelContainer.new()
	dialogue_panel.add_theme_stylebox_override("panel", _style(Color(0.03, 0.07, 0.08, 0.94), COL_TEAL, 2))
	dialogue_panel.visible = false
	column.add_child(dialogue_panel)
	var dvbox := VBoxContainer.new()
	dvbox.add_theme_constant_override("separation", 2)
	dialogue_panel.add_child(dvbox)
	speaker_label = _label("", 15, COL_TEAL)
	dvbox.add_child(speaker_label)
	text_label = _label("", 15, COL_IVORY)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.custom_minimum_size = Vector2(0, 40)
	dvbox.add_child(text_label)
	hint_label = _label("E / Spasi - lanjut", 12, COL_MUTED)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dvbox.add_child(hint_label)

	help_label = _label("WASD gerak  ·  Shift lari  ·  E interaksi  ·  F teka-teki  ·  M menu", 12, COL_MUTED)
	column.add_child(help_label)

	toast_label = _label("", 16, COL_IVORY)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.anchor_left = toast_anchor_left
	toast_label.anchor_right = toast_anchor_right
	toast_label.offset_top = toast_offset_top
	toast_label.offset_bottom = toast_offset_bottom
	toast_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	toast_label.add_theme_constant_override("shadow_offset_x", 1)
	toast_label.add_theme_constant_override("shadow_offset_y", 1)
	_toast_base_top = toast_offset_top
	_toast_base_bottom = toast_offset_bottom
	root.add_child(toast_label)


func _style(bg: Color, border: Color, border_w := 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	return sb


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func show_toast(text: String, seconds := -1.0) -> void:
	if ClassDB.class_exists("VvHud"):
		var current_text := toast_label.text if toast_label != null else ""
		var plan: Dictionary = ClassDB.class_call_static("VvHud", "toast_plan", _toast_time, _toast_total,
			current_text, text, seconds, toast_seconds)
		_toast_time = float(plan["time"])
		_toast_total = float(plan["total"])
		match str(plan["action"]):
			"queue":
				_toast_queue.append(text)
			"begin":
				_begin_toast(text, seconds)
		return
	_gd_show_toast(text, seconds)


func _begin_toast(text: String, seconds: float) -> void:
	toast_label.text = text
	_toast_total = seconds if seconds >= 0.0 else toast_seconds
	_toast_time = _toast_total


func _next_toast() -> void:
	if _toast_queue.is_empty():
		return
	_begin_toast(_toast_queue.pop_front(), -1.0)


func pending_toasts() -> int:
	return _toast_queue.size()


func _process(delta: float) -> void:
	if toast_label == null:
		return
	if _toast_time <= 0.0:
		toast_label.modulate.a = 0.0
		if not _toast_queue.is_empty():
			_next_toast()
		return
	if ClassDB.class_exists("VvHud"):
		var fade: Dictionary = ClassDB.class_call_static("VvHud", "toast_fade", _toast_time, _toast_total,
			delta, toast_fade_seconds)
		_toast_time = float(fade["time"])
		toast_label.modulate.a = float(fade["alpha"])
		var rise := float(fade["rise"])
		toast_label.offset_top = _toast_base_top + rise
		toast_label.offset_bottom = _toast_base_bottom + rise
		if bool(fade["expired"]):
			_next_toast()
		return
	_gd_process_toast(delta)


# --- State sync ----------------------------------------------------------

func refresh(controller: Node) -> void:
	var state: RefCounted = controller.state
	var defs: RefCounted = controller.defs
	objective_title.text = defs.main_quest_title()
	objective_label.text = controller.objective_text()
	var target: Dictionary = controller.objective_target()
	if not target.is_empty() and str(target.get("label", "")) != "":
		var arrow := _arrow_toward(target, state, controller)
		var where: String = defs.map_name(int(target.get("map", state.map_index)))
		var target_map := int(target.get("map", -1))
		if target_map == int(state.map_index):
			var distance: float = controller.player_center().distance_to(Vector2(target.get("pos", Vector2.ZERO)))
			direction_label.text = _direction_text(str(target["label"]), distance, arrow)
		else:
			direction_label.text = _direction_text_map(str(target["label"]), where)
	else:
		direction_label.text = ""
	if state.clues.is_empty():
		clue_label.text = ""
		clue_label.hide()
	else:
		var last_key: String = state.clues.keys()[state.clues.size() - 1]
		clue_label.text = "Petunjuk: " + str(state.clues[last_key])
		clue_label.show()
	region_label.text = defs.map_name(state.map_index)
	if coords_label != null:
		coords_label.visible = show_coordinates
		if show_coordinates:
			var center: Vector2 = controller.player_center() if controller.has_method("player_center") else state.player_pos + Vector2(8, 8)
			coords_label.text = "Posisi: (%d, %d)" % [int(floor(center.x / 16.0)), int(floor(center.y / 16.0))]
	if weather_label != null:
		weather_label.text = _weather_text(controller)
	minimap.refresh(state, controller)
	var stage: RefCounted = state.stage
	meta_label.text = "%d koin · %d tonik" % [int(stage.coins), int(stage.tonics)]
	var side_text: String = controller.director.side_quest_objective()
	side_label.text = side_text if side_text != "" else ""
	side_label.visible = side_text != "" and int(stage.sq) > 0 and int(stage.sq) < 3

	if battle_panel != null:
		battle_panel.visible = controller.battle_active
		if controller.battle_active and controller.battle_controller != null:
			var bs: RefCounted = controller.battle_controller.state
			battle_label.text = "%s · HP musuh %d · fase %s\nA/B serang · P tangkis · panah pilih" % [
				bs.foe_name(), maxi(int(bs.enemy_hp), 0), CombatTypes.phase_name(bs.phase)
			]

	if dialogue_panel != null:
		dialogue_panel.visible = controller.dialogue_active
		if controller.dialogue_active:
			speaker_label.text = controller.dialogue_speaker
			text_label.text = str(controller.dialogue_pages[clampi(controller.dialogue_index, 0, controller.dialogue_pages.size() - 1)])
			hint_label.text = "E / Spasi - lanjut (%d/%d)" % [controller.dialogue_index + 1, controller.dialogue_pages.size()]

	if controller.battle_active:
		prompt_label.text = ""
	elif controller.dialogue_active:
		prompt_label.text = ""
	elif not controller.nearest.is_empty():
		var kind := str(controller.nearest.get("kind", ""))
		var verb := _prompt_verb(kind)
		prompt_label.text = "E - %s %s" % [verb, str(controller.nearest.get("name", ""))]
		if kind == "npc":
			var pa: Dictionary = (controller.nearest.get("data", {}) as Dictionary).get("path_action", {})
			if not pa.is_empty():
				prompt_label.text += "  ·  P - %s" % str(pa.get("name", ""))
	else:
		prompt_label.text = ""
	if not controller.battle_active and not controller.dialogue_active and controller.has_method("advanced_puzzle_name"):
		var advanced := str(controller.advanced_puzzle_name(controller.puzzle_kind()))
		if not advanced.is_empty():
			var prompt := "F - " + advanced
			if not prompt_label.text.is_empty():
				prompt_label.text += "  ·  "
			prompt_label.text += prompt


func apply_layout(view_size: Vector2) -> void:
	if ClassDB.class_exists("VvHud"):
		var state: Dictionary = ClassDB.class_call_static("VvHud", "layout_state", view_size,
			objective_min_width, compact_breakpoint, compact_width_ratio)
		var width := float(state["width"])
		for label in [objective_label, direction_label, side_label, meta_label, clue_label]:
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.custom_minimum_size.x = width
		region_label.add_theme_font_size_override("font_size", int(state["region_font"]))
		region_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if weather_label != null:
			weather_label.add_theme_font_size_override("font_size", int(state["weather_font"]))
		objective_label.add_theme_font_size_override("font_size", int(state["objective_font"]))
		help_label.visible = bool(state["help_visible"])
		minimap.set_compact(bool(state["compact"]))
		return
	_gd_apply_layout(view_size)


## Compass word toward the objective (see VvHud.arrow_toward).
func _arrow_toward(target: Dictionary, state: RefCounted, controller: Node) -> String:
	if ClassDB.class_exists("VvHud"):
		var pos: Vector2 = target.get("pos", Vector2.ZERO) as Vector2
		return ClassDB.class_call_static("VvHud", "arrow_toward", int(target.get("map", -1)),
			int(state.map_index), pos, controller.player_center(), near_arrow_distance)
	return _gd_arrow_toward(target, state, controller)


## Bab 5: current weather plus the next-step Markov odds, read from the same
## WeatherChain the director advances when the player crosses a region.
func _weather_text(controller: Node) -> String:
	var director = controller.director
	if director == null:
		return ""
	if ClassDB.class_exists("VvHud"):
		return ClassDB.class_call_static("VvHud", "weather_text",
			RustBridge.plain(director.weather_odds()), RustBridge.plain(WeatherChain.STATES), director.weather_label())
	return _gd_weather_text(director)


func _direction_text(label: String, distance: float, arrow: String) -> String:
	if ClassDB.class_exists("VvHud"):
		return ClassDB.class_call_static("VvHud", "direction_text", label, distance, arrow)
	return "%s · %d petak %s" % [label, maxi(1, roundi(distance / 16.0)), arrow.to_lower()]


func _direction_text_map(label: String, where: String) -> String:
	if ClassDB.class_exists("VvHud"):
		return ClassDB.class_call_static("VvHud", "direction_text_map", label, where)
	return "%s · %s" % [label, where]


func _prompt_verb(kind: String) -> String:
	if ClassDB.class_exists("VvHud"):
		return ClassDB.class_call_static("VvHud", "prompt_verb", kind)
	match kind:
		"sign":
			return "Baca papan"
		"chest":
			return "Buka"
	return "Bicara dengan"


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_show_toast(text: String, seconds := -1.0) -> void:
	if text == "":
		return
	# The same message while it is still visible just stays longer instead of
	# stacking copies in the queue.
	if _toast_time > 0.0 and text == toast_label.text:
		_toast_time = maxf(_toast_time, seconds if seconds >= 0.0 else toast_seconds)
		_toast_total = maxf(_toast_total, _toast_time)
		return
	if _toast_time > 0.0:
		_toast_queue.append(text)
		return
	_begin_toast(text, seconds)


func _gd_process_toast(delta: float) -> void:
	_toast_time = maxf(0.0, _toast_time - delta)
	var elapsed := _toast_total - _toast_time
	var alpha := minf(elapsed / toast_fade_seconds, _toast_time / toast_fade_seconds)
	alpha = clampf(alpha, 0.0, 1.0)
	toast_label.modulate.a = alpha
	# A short rise as the banner appears, settling as it fades.
	var rise := (1.0 - alpha) * 4.0
	toast_label.offset_top = _toast_base_top + rise
	toast_label.offset_bottom = _toast_base_bottom + rise
	if _toast_time <= 0.0:
		_next_toast()


func _gd_apply_layout(view_size: Vector2) -> void:
	var compact := view_size.x < compact_breakpoint
	var width := objective_min_width
	if compact:
		width = minf(objective_min_width, view_size.x * compact_width_ratio)
	for label in [objective_label, direction_label, side_label, meta_label, clue_label]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = width
	region_label.add_theme_font_size_override("font_size", 10 if compact else 12)
	region_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if weather_label != null:
		weather_label.add_theme_font_size_override("font_size", 9 if compact else 11)
	objective_label.add_theme_font_size_override("font_size", 13 if compact else 14)
	help_label.visible = not compact
	minimap.set_compact(compact)


func _gd_weather_text(director) -> String:
	var odds: Array = director.weather_odds()
	var names: Array[String] = WeatherChain.STATES
	var parts: Array[String] = []
	for i in mini(odds.size(), names.size()):
		parts.append("%s %d%%" % [names[i], roundi(float(odds[i]) * 100.0)])
	return "Cuaca: %s  ·  besok %s" % [director.weather_label(), " / ".join(parts)]


func _gd_arrow_toward(target: Dictionary, state: RefCounted, controller: Node) -> String:
	if int(target.get("map", -1)) != state.map_index:
		return ">>"
	var to: Vector2 = (target.get("pos", Vector2.ZERO) as Vector2) - controller.player_center()
	if to.length() < near_arrow_distance:
		return "di dekatmu"
	var angle := to.angle()
	var octant := int(round(angle / (PI / 4.0)))
	var arrows := ["Timur", "Tenggara", "Selatan", "Barat daya", "Barat", "Barat laut", "Utara", "Timur laut"]
	return arrows[posmod(octant, 8)]

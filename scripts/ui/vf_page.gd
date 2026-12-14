class_name VfPage
extends VBoxContainer
## Base for every Vector Flow page: a fixed head, a scrollable detail region
## and an action row that never leaves the screen (native layout rules).
## Pages are built once and repainted from VfData.changed (UI selection) and
## RpgSession.changed (gameplay state). Previews never mutate the session.
##
## Port ke Rust (gdext): VvVfPage memegang keputusan murni (metrik compact,
## visibilitas panggung, predikat fokusable, baris stat karakter); pembangunan
## dan penelusuran node tetap di sini. Bila ekstensi tidak dimuat, metode
## jatuh ke implementasi GDScript asli (_gd).

const RpgSessionScript = preload("res://core/rpg/rpg_session.gd")

var data: VfData
var menu: Node
var rpg: RpgSession

var _body_column: VBoxContainer
var _actions: HFlowContainer
var _head_title: Label
var _head_sub: Label
var _member_grids: Array[GridContainer] = []
var _character_stage: Control
var _character_art: TextureRect
var _character_backdrop: VfBackdrop
var _character_name: Label
var _character_stats: Label
var _stage_compact := false
## Character index currently shown in the stage (to animate only switches).
var _stage_index := -1
## Running diagonal-wipe tween, killed when the selection changes again.
var _stage_tween: Tween
## Optional editable layout scene. When set, the head/body/actions nodes are
## bound from it instead of being constructed in code.
var _scene: Node = null
var _rust: Object = null


func bind_layout(root: Node) -> void:
	_scene = root


func _part(path: String) -> Node:
	if _scene != null:
		return _scene.get_node_or_null(path)
	return get_node_or_null(path)


func place_member_bar(bar: Control) -> void:
	var slot := _part("MemberSlot")
	if slot != null:
		slot.add_child(bar)
	else:
		add_child(bar)


func setup(page_data: VfData, page_menu: Node) -> void:
	data = page_data
	menu = page_menu
	rpg = RpgSessionScript.shared()
	_ensure_rust()
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	build()
	data.changed.connect(refresh)
	data.changed.connect(_refresh_character_stage)
	resized.connect(_layout_character_stage)
	_refresh_character_stage()
	if not rpg.changed.is_connected(_on_rpg_changed):
		rpg.changed.connect(_on_rpg_changed)
	refresh()


func _ensure_rust() -> void:
	if _rust != null:
		return
	if ClassDB.class_exists("VvVfPage"):
		_rust = ClassDB.class_call_static("VvVfPage", "create")


## A gameplay mutation can arrive while a button is emitting; repaint one
## frame later so controls are never freed inside their own signal.
func _on_rpg_changed() -> void:
	refresh.call_deferred()
	_refresh_character_stage.call_deferred()


func build() -> void:
	pass


func refresh() -> void:
	pass


func page_title() -> String:
	return ""


func add_head(icon_name: String, title: String, subtitle: String) -> void:
	if _part("Head") != null:
		var icon := _part("Head/TitleRow/Icon") as TextureRect
		if icon != null:
			var icon_path := _icon_path(icon_name)
			if ResourceLoader.exists(icon_path):
				icon.texture = load(icon_path)
		_head_title = _part("Head/TitleRow/TitleBox/HeadTitle") as Label
		_head_sub = _part("Head/TitleRow/TitleBox/HeadSub") as Label
		if _head_title != null:
			_head_title.text = title
		if _head_sub != null:
			_head_sub.text = subtitle
		return
	var head := VfWidgets.page_head(icon_name, title, subtitle)
	add_child(head)
	_head_title = head.get_child(0).get_child(1).get_child(0) as Label
	_head_sub = head.get_child(0).get_child(1).get_child(1) as Label


## Short landscape keeps only the essentials; subtitle and oversized title go.
func set_compact(compact: bool) -> void:
	if _head_sub != null:
		_head_sub.visible = not compact
	if _head_title != null:
		_head_title.add_theme_font_size_override("font_size", _head_title_font_size(compact))
	add_theme_constant_override("separation", _separation(compact))
	for grid in _member_grids:
		grid.columns = _member_columns(compact)
	_stage_compact = compact
	_layout_character_stage()


## Returns the scrollable column; call once after the head.
func add_scroll_body() -> VBoxContainer:
	if _part("BodyArea/BodyScroll/BodyColumn") != null:
		_body_column = _part("BodyArea/BodyScroll/BodyColumn") as VBoxContainer
		var stage := _part("BodyArea/CharacterStage") as Control
		if stage != null:
			_bind_character_stage(stage)
		return _body_column
	var parts := VfWidgets.scroll_body()
	var scroll: ScrollContainer = parts[0]
	_body_column = parts[1]
	if _member_grids.is_empty():
		add_child(scroll)
	else:
		var split := HBoxContainer.new()
		split.add_theme_constant_override("separation", 15)
		split.size_flags_vertical = Control.SIZE_EXPAND_FILL
		split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.size_flags_stretch_ratio = 1.7
		split.add_child(scroll)
		_character_stage = _build_character_stage()
		split.add_child(_character_stage)
		add_child(split)
	return _body_column


func _build_character_stage() -> Control:
	var stage := Control.new()
	stage.name = "CharacterStage"
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.custom_minimum_size = Vector2(240, 0)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_character_backdrop = VfBackdrop.new()
	_character_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.add_child(_character_backdrop)
	_character_art = TextureRect.new()
	_character_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_character_art.offset_bottom = -82
	_character_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_character_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_character_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_character_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_character_art)
	var plate := PanelContainer.new()
	plate.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	plate.offset_left = 12
	plate.offset_right = -12
	plate.offset_top = -100
	plate.offset_bottom = -11
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := VfTheme.panel_box(Color("#071725ed"))
	style.border_color = VfTheme.GOLD
	style.border_width_top = 2
	plate.add_theme_stylebox_override("panel", style)
	stage.add_child(plate)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 3)
	plate.add_child(words)
	_character_name = VfWidgets.heading("", 24)
	words.add_child(_character_name)
	_character_stats = VfWidgets.wrapped("", 12, VfTheme.GOLD)
	words.add_child(_character_stats)
	return stage


func _bind_character_stage(stage: Control) -> void:
	_character_stage = stage
	_character_backdrop = stage.get_node_or_null("Backdrop") as VfBackdrop
	_character_art = stage.get_node_or_null("Art") as TextureRect
	_character_name = stage.get_node_or_null("Plate/Words/CharName") as Label
	_character_stats = stage.get_node_or_null("Plate/Words/CharStats") as Label


func _refresh_character_stage() -> void:
	if _character_stage == null or data == null or rpg == null:
		return
	if _character_art == null or _character_backdrop == null or _character_name == null or _character_stats == null:
		return
	var index := clampi(data.selected_ally, 0, maxi(0, data.ally_count() - 1))
	var switched := index != _stage_index
	var first := _stage_index < 0
	_stage_index = index
	_character_art.texture = character_art(index)
	_character_backdrop.accent = VfTheme.accent_for(index)
	_character_backdrop.queue_redraw()
	_character_name.text = data.ally_name(index).to_upper()
	var stats := rpg.party.effective_stats(index)
	_character_stats.text = character_stats_text(index, stats)
	_layout_character_stage()
	if switched and not first:
		_play_stage_switch()
	else:
		_set_stage_progress(1.0)


## Supporting line under the big stage name. Pages may trim it so the same
## value is not repeated across panels; default keeps the full line.
func character_stats_text(index: int, stats: Dictionary) -> String:
	if _rust != null:
		return str(_rust.call("character_stats_text", data.ally_role(index), int(rpg.party.hp[index]), stats))
	return _gd_character_stats_text(index, stats)


## Artwork shown in the character stage. Pages may override it (the party
## page uses the Vol.6 menu illustrations); the default is the hub artwork.
func character_art(index: int) -> Texture2D:
	return data.hero_art(index)


## Diagonal wipe of the artwork when the selected character changes. Fast and
## interruptible; reduced motion keeps the instant swap.
func _play_stage_switch() -> void:
	if _character_art == null or VfMotion.prefers_reduced_motion():
		_set_stage_progress(1.0)
		return
	var material := _character_art.material as ShaderMaterial
	if material == null:
		return
	if _stage_tween != null and _stage_tween.is_valid():
		_stage_tween.kill()
	_set_stage_progress(0.0)
	_stage_tween = create_tween()
	_stage_tween.tween_method(_set_stage_progress, 0.0, 1.0, 0.22)


func _set_stage_progress(value: float) -> void:
	if _character_art == null:
		return
	var material := _character_art.material as ShaderMaterial
	if material != null:
		material.set_shader_parameter("progress", value)


func _layout_character_stage() -> void:
	if _character_stage != null:
		_character_stage.visible = _stage_visible(_stage_compact, size.x, size.y)


func add_actions() -> HFlowContainer:
	var row := _part("Actions")
	if row != null:
		_actions = row as HFlowContainer
		return _actions
	_actions = HFlowContainer.new()
	_actions.add_theme_constant_override("h_separation", 10)
	_actions.add_theme_constant_override("v_separation", 6)
	_actions.custom_minimum_size = Vector2(0, 44)
	add_child(_actions)
	return _actions


func mark_focus(control: Control, action_id: String) -> Control:
	control.set_meta("vf_focus", true)
	control.set_meta("vf_action", action_id)
	return control


## Depth-first list of focusable, visible controls that opted in with
## mark_focus(). Used for initial focus, Esc focus restoration and tests.
func focusables() -> Array:
	var result: Array = []
	_collect_focus(self, result)
	return result


func _collect_focus(node: Node, result: Array) -> void:
	for child in node.get_children():
		if child is Control:
			var control := child as Control
			var disabled := control is BaseButton and (control as BaseButton).disabled
			if _focusable(control, disabled):
				result.append(control)
		_collect_focus(child, result)


## Shared character selector (Inventori/Perlengkapan/Skill & Job/Regu keep one
## selection). Buttons carry portrait + name and are the only member control.
func member_bar() -> GridContainer:
	var bar := GridContainer.new()
	bar.name = "MemberBar"
	bar.columns = 4
	bar.add_theme_constant_override("h_separation", 6)
	bar.add_theme_constant_override("v_separation", 4)
	_member_grids.append(bar)
	for i in data.ally_count():
		var chip := VfWidgets.chip("")
		chip.toggle_mode = true
		chip.custom_minimum_size = Vector2(120, 44)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.clip_text = true
		# Underline tab, not another bordered card: the selected member gets a
		# teal baseline and a bright name, the rest stay quiet.
		var quiet := StyleBoxFlat.new()
		quiet.bg_color = Color(0, 0, 0, 0)
		var selected := StyleBoxFlat.new()
		selected.bg_color = Color(0.215686, 0.803922, 0.737255, 0.06)
		selected.border_width_bottom = 2
		selected.border_color = VfTheme.TEAL
		chip.add_theme_stylebox_override("normal", quiet)
		chip.add_theme_stylebox_override("hover", quiet)
		chip.add_theme_stylebox_override("pressed", selected)
		chip.add_theme_stylebox_override("focus", quiet)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 8
		row.offset_right = -8
		row.add_theme_constant_override("separation", 6)
		var portrait: Control
		var path := data.portrait_path(i)
		if path != "":
			var tex := TextureRect.new()
			tex.texture = load(path)
			tex.custom_minimum_size = Vector2(20, 20)
			tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
			portrait = tex
		else:
			portrait = VfWidgets.icon("status", 18, VfTheme.accent_for(i))
		var name_label := VfWidgets.label(data.ally_name(i), 14, VfTheme.IVORY)
		row.add_child(portrait)
		row.add_child(name_label)
		chip.add_child(row)
		chip.button_pressed = i == data.selected_ally
		chip.set_meta("vf_member", i)
		chip.pressed.connect(func() -> void:
			if menu != null:
				menu.cue("select")
			data.select_ally(i)
		)
		mark_focus(chip, _member_action(i))
		bar.add_child(chip)
	return bar


func _sync_member_bar(bar: GridContainer) -> void:
	for child in bar.get_children():
		if child is Button and child.has_meta("vf_member"):
			var button := child as Button
			button.set_pressed_no_signal(int(button.get_meta("vf_member")) == data.selected_ally)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _icon_path(icon_name: String) -> String:
	if _rust != null:
		return str(_rust.call("icon_path", VfWidgets.ICON_DIR, icon_name))
	return VfWidgets.ICON_DIR + icon_name + ".png"


func _member_columns(compact: bool) -> int:
	if _rust != null:
		return int(_rust.call("member_columns", compact))
	return 2 if compact else 4


func _separation(compact: bool) -> int:
	if _rust != null:
		return int(_rust.call("separation", compact))
	return 6 if compact else 10


func _head_title_font_size(compact: bool) -> int:
	if _rust != null:
		return int(_rust.call("head_title_font_size", compact))
	return 19 if compact else 24


func _member_action(index: int) -> String:
	if _rust != null:
		return str(_rust.call("member_action", index))
	return "member.%d" % index


func _stage_visible(compact: bool, width: float, height: float) -> bool:
	if _rust != null:
		return bool(_rust.call("stage_visible", compact, width, height))
	return not compact and width >= 730.0 and height >= 370.0


func _focusable(control: Control, disabled: bool) -> bool:
	if _rust != null:
		return bool(_rust.call("is_focusable", int(control.focus_mode), control.is_visible_in_tree(), bool(control.get_meta("vf_focus", false)), disabled))
	return control.focus_mode != Control.FOCUS_NONE and control.is_visible_in_tree() and bool(control.get_meta("vf_focus", false)) and not disabled


func _gd_character_stats_text(index: int, stats: Dictionary) -> String:
	return "%s  |  HP %d/%d\nATK %d  /  DEF %d" % [data.ally_role(index), int(rpg.party.hp[index]), int(stats.get("max_hp", 1)), int(stats.get("atk", 0)), int(stats.get("def", 0))]

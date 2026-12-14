extends "res://scripts/world/hud.gd"
## Editor-authored exploration presentation with the existing HUD contract.

@export var compact_prompt_bottom := 126.0
@export var narrow_breakpoint := 340.0
@export var desktop_quest_width := 308.0
@export var compact_quest_title := "Tujuan utama"
@export var prompt_fade_seconds := 0.12

@onready var _quest := get_node_or_null("HUDRoot/Top/Quest") as PanelContainer
@onready var _top := get_node_or_null("HUDRoot/Top") as HBoxContainer
@onready var _prompt := get_node_or_null("HUDRoot/Prompt") as MarginContainer
@onready var _prompt_card := get_node_or_null("HUDRoot/Prompt/Card") as PanelContainer
@onready var _alternate := get_node_or_null("HUDRoot/Prompt/Card/Content/Alternate") as Label
@onready var _map_toggle := get_node_or_null("HUDRoot/Top/Map/Content/ToggleMap") as Button
var _authored := false
var _touch := false
var _narrow := false
var _region := -1
var _progress := Vector3i(-1, -1, -1)
var _target: Dictionary = {}
var _full_objective := ""
var _full_title := ""
var _target_place := ""
var _clue_hash := 0
var _prompt_tween: Tween


func build(defs: RefCounted, controller: Node) -> void:
	root = get_node_or_null("HUDRoot") as Control
	if root == null:
		super.build(defs, controller)
		return
	_authored = true
	region_label = $HUDRoot/Top/Quest/Text/Region
	objective_title = $HUDRoot/Top/Quest/Text/QuestTitle
	objective_label = $HUDRoot/Top/Quest/Text/Objective
	direction_label = $HUDRoot/Top/Quest/Text/Direction
	side_label = $HUDRoot/Top/Quest/Text/Side
	clue_label = $HUDRoot/Top/Quest/Text/Clue
	minimap = $HUDRoot/Top/Map/Content/Minimap
	weather_label = get_node_or_null("HUDRoot/Top/Map/Content/Weather") as Label
	coords_label = get_node_or_null("HUDRoot/Top/Map/Content/Coords") as Label
	prompt_label = $HUDRoot/Prompt/Card/Content/Action
	dialogue_panel = $HUDRoot/Dialogue/Card
	speaker_label = $HUDRoot/Dialogue/Card/Content/Speaker
	text_label = $HUDRoot/Dialogue/Card/Content/Text
	hint_label = $HUDRoot/Dialogue/Card/Content/Next
	toast_label = $HUDRoot/Toast
	minimap.setup(defs)
	_full_title = defs.main_quest_title()
	objective_title.text = _full_title
	_map_toggle.toggled.connect(_toggle_minimap)


func set_external_dialogue(enabled: bool) -> void:
	if dialogue_panel != null:
		dialogue_panel.modulate.a = 0.0 if enabled else 1.0


func apply_layout(view_size: Vector2) -> void:
	if not _authored:
		super.apply_layout(view_size)
		return
	var compact := view_size.x < compact_breakpoint
	_narrow = view_size.x < narrow_breakpoint
	_touch = DisplayServer.is_touchscreen_available() or DisplayServer.window_get_size().x < 600
	var padding := 8.0 if compact else 16.0
	_top.offset_left = padding
	_top.offset_right = -padding
	_top.offset_top = padding
	minimap.set_compact(compact, _narrow)
	_update_minimap_caption(_map_toggle.button_pressed)
	var map_budget := minimap.custom_minimum_size.x + 16.0
	_quest.custom_minimum_size.x = minf(desktop_quest_width, maxf(0, view_size.x - padding * 2.0 - map_budget - 16.0))
	region_label.add_theme_font_size_override("font_size", 16 if compact else 19)
	objective_label.max_lines_visible = 3 if _narrow else -1
	objective_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if _narrow else TextServer.OVERRUN_NO_TRIMMING
	_present_quest_text()
	side_label.max_lines_visible = 2 if _narrow else -1
	side_label.text_overrun_behavior = objective_label.text_overrun_behavior
	_prompt.offset_bottom = -compact_prompt_bottom if _touch else -24.0
	_prompt.offset_top = _prompt.offset_bottom - 84.0
	_prompt_card.custom_minimum_size.x = minf(448.0, maxf(0.0, view_size.x - 40.0))


func refresh(controller: Node) -> void:
	if not _authored:
		super.refresh(controller)
		return
	var state: RefCounted = controller.state
	if _region != int(state.map_index):
		_region = state.map_index
		region_label.text = controller.defs.map_name(_region)
	var progress := Vector3i(_region, state.flags, state.stage.sq)
	if progress != _progress:
		_progress = progress
		_refresh_quest(controller)
	var clue_hash: int = state.clues.hash()
	if clue_hash != _clue_hash:
		_clue_hash = clue_hash
		clue_label.text = ""
		if not state.clues.is_empty():
			var key: Variant = state.clues.keys().back()
			clue_label.text = "Petunjuk: " + str(state.clues[key])
	var center: Vector2 = controller.player_center()
	minimap.refresh(state, _target, center)
	if weather_label != null:
		weather_label.text = _weather_text(controller)
	if coords_label != null:
		coords_label.visible = show_coordinates
		if show_coordinates:
			coords_label.text = "Posisi: (%d, %d)" % [int(floor(center.x / 16.0)), int(floor(center.y / 16.0))]
	_refresh_dialogue(controller)
	_refresh_prompt(controller)


func _refresh_quest(controller: Node) -> void:
	_full_objective = controller.objective_text()
	_target = controller.objective_target()
	var target_region: int = _target.get("map", -1)
	_target_place = controller.defs.map_name(target_region) if target_region >= 0 else ""
	_present_quest_text()
	var side_stage: int = controller.state.stage.sq
	side_label.text = controller.director.side_quest_objective()
	side_label.visible = side_stage > 0 and side_stage < 3 and not side_label.text.is_empty()


func _present_quest_text() -> void:
	var target_label := str(_target.get("label", ""))
	var short_target := _narrow and not target_label.is_empty()
	objective_title.text = compact_quest_title if _narrow else _full_title
	objective_label.text = target_label + "\n" + _target_place if short_target else _full_objective
	objective_label.tooltip_text = _full_objective
	direction_label.text = "" if target_label.is_empty() else target_label + "  ·  " + _target_place
	direction_label.visible = not _narrow and not direction_label.text.is_empty()


func _refresh_dialogue(controller: Node) -> void:
	var active: bool = controller.dialogue_active and not controller.dialogue_pages.is_empty()
	dialogue_panel.visible = active
	if active:
		var index := clampi(controller.dialogue_index, 0, controller.dialogue_pages.size() - 1)
		speaker_label.text = controller.dialogue_speaker
		text_label.text = str(controller.dialogue_pages[index])
		hint_label.text = "%s  ·  Lanjut (%d/%d)" % ["A" if _touch else "E / Spasi", index + 1, controller.dialogue_pages.size()]


func _refresh_prompt(controller: Node) -> void:
	var context: Dictionary = controller.interaction_context()
	var action := str(context.get("action", ""))
	var key := str(context.get("key", ""))
	var object_name := str(context.get("name", ""))
	var available: bool = not action.is_empty() and not controller.dialogue_active and not controller.battle_active
	if not available:
		_prompt.hide()
		prompt_label.text = ""
		return
	if _touch and key == "E":
		key = "A"
	var caption := action if object_name.is_empty() else action + " · " + object_name
	prompt_label.text = caption if key.is_empty() else "[%s]  %s" % [key, caption]
	_alternate.text = str(context.get("alternate", ""))
	_alternate.visible = not _alternate.text.is_empty()
	if _prompt.visible:
		return
	_prompt.show()
	if _prompt_tween != null:
		_prompt_tween.kill()
	_prompt.modulate.a = 1.0
	if not _reduced_motion() and prompt_fade_seconds > 0.0:
		_prompt.modulate.a = 0.0
		_prompt_tween = create_tween()
		_prompt_tween.tween_property(_prompt, "modulate:a", 1.0, prompt_fade_seconds)


func _toggle_minimap(expanded: bool) -> void:
	minimap.visible = expanded
	_update_minimap_caption(expanded)
	_map_toggle.release_focus()


func _update_minimap_caption(expanded: bool) -> void:
	var label := "Peta" if _narrow else "Peta kecil"
	_map_toggle.text = label + ("  −" if expanded else "  +")


func _process(delta: float) -> void:
	if toast_label == null:
		return
	if not _authored:
		super._process(delta)
		return
	if _toast_time <= 0.0:
		return
	_toast_time = maxf(0.0, _toast_time - delta)
	if _reduced_motion():
		toast_label.modulate.a = float(_toast_time > 0.0)
	else:
		toast_label.modulate.a = clampf(_toast_time / maxf(toast_fade_seconds, 0.001), 0.0, 1.0)


func _reduced_motion() -> bool:
	return VfTheme.session_reduced_motion or VfMotion.prefers_reduced_motion()

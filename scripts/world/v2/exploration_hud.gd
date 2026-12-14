extends "res://scripts/world/hud.gd"
## Editor-authored exploration presentation with the existing HUD contract.
##
## Port ke Rust (gdext): metrik layout responsif, rencana teks quest/prompt/
## dialog, caption minimap, fade toast, dan teks koordinat memakai
## VvExplorationHud bila ekstensi dimuat; jika tidak, metode jatuh ke
## implementasi GDScript asli (_gd_). Node, sinyal, @export, dan konstanta
## tetap di file ini.

const RUST_CLASS := "VvExplorationHud"
const RustBridge = preload("res://core/rust_bridge.gd")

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
var _rust: Object = null


func build(defs: RefCounted, controller: Node) -> void:
	_ensure_rust()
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
	minimap.set_compact(compact, _narrow)
	var plan := _layout_plan(view_size)
	_touch = bool(plan["touch"])
	var padding := float(plan["padding"])
	_top.offset_left = padding
	_top.offset_right = -padding
	_top.offset_top = padding
	_update_minimap_caption(_map_toggle.button_pressed)
	_quest.custom_minimum_size.x = float(plan["quest_width"])
	region_label.add_theme_font_size_override("font_size", int(plan["region_font_size"]))
	objective_label.max_lines_visible = int(plan["objective_max_lines"])
	objective_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if bool(plan["trim"]) else TextServer.OVERRUN_NO_TRIMMING
	_present_quest_text()
	side_label.max_lines_visible = int(plan["side_max_lines"])
	side_label.text_overrun_behavior = objective_label.text_overrun_behavior
	_prompt.offset_bottom = float(plan["prompt_bottom"])
	_prompt.offset_top = float(plan["prompt_top"])
	_prompt_card.custom_minimum_size.x = float(plan["prompt_card_width"])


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
			coords_label.text = _coords_text(center)
	_refresh_dialogue(controller)
	_refresh_prompt(controller)


func _ensure_rust() -> void:
	if _rust != null:
		return
	if ClassDB.class_exists(RUST_CLASS):
		_rust = ClassDB.class_call_static(RUST_CLASS, "create")


func _layout_plan(view_size: Vector2) -> Dictionary:
	if _rust != null:
		return _rust.call("layout_plan", view_size, compact_breakpoint, narrow_breakpoint, desktop_quest_width,
			minimap.custom_minimum_size.x, DisplayServer.is_touchscreen_available(), DisplayServer.window_get_size(),
			compact_prompt_bottom)
	return _gd_layout_plan(view_size)


func _quest_text_plan() -> Dictionary:
	if _rust != null:
		return _rust.call("quest_text", _narrow, _full_title, compact_quest_title, _full_objective,
			str(_target.get("label", "")), _target_place)
	return _gd_quest_text_plan()


func _dialogue_plan(controller: Node) -> Dictionary:
	if _rust != null:
		return _rust.call("dialogue_plan", controller.dialogue_active, RustBridge.plain(controller.dialogue_pages),
			controller.dialogue_index, controller.dialogue_speaker, _touch)
	return _gd_dialogue_plan(controller)


func _prompt_plan(controller: Node) -> Dictionary:
	if _rust != null:
		return _rust.call("prompt_plan", controller.interaction_context(), _touch, controller.dialogue_active,
			controller.battle_active, _prompt.visible, _reduced_motion(), prompt_fade_seconds)
	return _gd_prompt_plan(controller)


func _minimap_caption(expanded: bool) -> String:
	if _rust != null:
		return str(_rust.call("minimap_caption", _narrow, expanded))
	return _gd_minimap_caption(expanded)


func _toast_plan(delta: float) -> Dictionary:
	if _rust != null:
		return _rust.call("toast_alpha", _toast_time, delta, toast_fade_seconds, _reduced_motion())
	return _gd_toast_plan(delta)


func _coords_text(center: Vector2) -> String:
	if _rust != null:
		return str(_rust.call("coords_text", center))
	return _gd_coords_text(center)


func _side_visible(stage: int, text: String) -> bool:
	if _rust != null:
		return bool(_rust.call("side_visible", stage, text))
	return stage > 0 and stage < 3 and not text.is_empty()


func _refresh_quest(controller: Node) -> void:
	_full_objective = controller.objective_text()
	_target = controller.objective_target()
	var target_region: int = _target.get("map", -1)
	_target_place = controller.defs.map_name(target_region) if target_region >= 0 else ""
	_present_quest_text()
	var side_stage: int = controller.state.stage.sq
	side_label.text = controller.director.side_quest_objective()
	side_label.visible = _side_visible(side_stage, side_label.text)


func _present_quest_text() -> void:
	var plan := _quest_text_plan()
	objective_title.text = str(plan["title"])
	objective_label.text = str(plan["objective"])
	objective_label.tooltip_text = str(plan["tooltip"])
	direction_label.text = str(plan["direction"])
	direction_label.visible = bool(plan["direction_visible"])


func _refresh_dialogue(controller: Node) -> void:
	var plan := _dialogue_plan(controller)
	dialogue_panel.visible = bool(plan["visible"])
	if not bool(plan["visible"]):
		return
	speaker_label.text = str(plan["speaker"])
	text_label.text = str(plan["text"])
	hint_label.text = str(plan["hint"])


func _refresh_prompt(controller: Node) -> void:
	var plan := _prompt_plan(controller)
	if not bool(plan["available"]):
		_prompt.hide()
		prompt_label.text = ""
		return
	prompt_label.text = str(plan["text"])
	_alternate.text = str(plan["alternate"])
	_alternate.visible = bool(plan["alternate_visible"])
	if not bool(plan["show"]):
		return
	_prompt.show()
	if _prompt_tween != null:
		_prompt_tween.kill()
	_prompt.modulate.a = float(plan["alpha"])
	if bool(plan["animate"]):
		_prompt.modulate.a = 0.0
		_prompt_tween = create_tween()
		_prompt_tween.tween_property(_prompt, "modulate:a", 1.0, prompt_fade_seconds)


func _toggle_minimap(expanded: bool) -> void:
	minimap.visible = expanded
	_update_minimap_caption(expanded)
	_map_toggle.release_focus()


func _update_minimap_caption(expanded: bool) -> void:
	_map_toggle.text = _minimap_caption(expanded)


func _process(delta: float) -> void:
	if toast_label == null:
		return
	if not _authored:
		super._process(delta)
		return
	if _toast_time <= 0.0:
		return
	var plan := _toast_plan(delta)
	_toast_time = float(plan["time_left"])
	toast_label.modulate.a = float(plan["alpha"])


func _reduced_motion() -> bool:
	return VfTheme.session_reduced_motion or VfMotion.prefers_reduced_motion()


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_layout_plan(view_size: Vector2) -> Dictionary:
	var compact := view_size.x < compact_breakpoint
	var narrow := view_size.x < narrow_breakpoint
	var touch := DisplayServer.is_touchscreen_available() or DisplayServer.window_get_size().x < 600
	var padding := 8.0 if compact else 16.0
	var map_budget := minimap.custom_minimum_size.x + 16.0
	var prompt_bottom := -compact_prompt_bottom if touch else -24.0
	return {
		"compact": compact,
		"narrow": narrow,
		"touch": touch,
		"padding": padding,
		"quest_width": minf(desktop_quest_width, maxf(0, view_size.x - padding * 2.0 - map_budget - 16.0)),
		"region_font_size": 16 if compact else 19,
		"objective_max_lines": 3 if narrow else -1,
		"trim": narrow,
		"side_max_lines": 2 if narrow else -1,
		"prompt_bottom": prompt_bottom,
		"prompt_top": prompt_bottom - 84.0,
		"prompt_card_width": minf(448.0, maxf(0.0, view_size.x - 40.0)),
	}


func _gd_quest_text_plan() -> Dictionary:
	var target_label := str(_target.get("label", ""))
	var short_target := _narrow and not target_label.is_empty()
	var direction := "" if target_label.is_empty() else target_label + "  ·  " + _target_place
	return {
		"title": compact_quest_title if _narrow else _full_title,
		"objective": target_label + "\n" + _target_place if short_target else _full_objective,
		"tooltip": _full_objective,
		"direction": direction,
		"direction_visible": not _narrow and not direction.is_empty(),
	}


func _gd_dialogue_plan(controller: Node) -> Dictionary:
	var active: bool = controller.dialogue_active and not controller.dialogue_pages.is_empty()
	if not active:
		return {"visible": false, "speaker": "", "text": "", "hint": ""}
	var index := clampi(controller.dialogue_index, 0, controller.dialogue_pages.size() - 1)
	return {
		"visible": true,
		"speaker": controller.dialogue_speaker,
		"text": str(controller.dialogue_pages[index]),
		"hint": "%s  ·  Lanjut (%d/%d)" % ["A" if _touch else "E / Spasi", index + 1, controller.dialogue_pages.size()],
	}


func _gd_prompt_plan(controller: Node) -> Dictionary:
	var context: Dictionary = controller.interaction_context()
	var action := str(context.get("action", ""))
	var key := str(context.get("key", ""))
	var object_name := str(context.get("name", ""))
	var alternate := str(context.get("alternate", ""))
	var available: bool = not action.is_empty() and not controller.dialogue_active and not controller.battle_active
	if not available:
		return {"available": false, "show": false, "text": "", "alternate": "", "alternate_visible": false, "animate": false, "alpha": 1.0}
	if _touch and key == "E":
		key = "A"
	var caption := action if object_name.is_empty() else action + " · " + object_name
	var show := not _prompt.visible
	return {
		"available": true,
		"show": show,
		"text": caption if key.is_empty() else "[%s]  %s" % [key, caption],
		"alternate": alternate,
		"alternate_visible": not alternate.is_empty(),
		"animate": show and not _reduced_motion() and prompt_fade_seconds > 0.0,
		"alpha": 1.0,
	}


func _gd_minimap_caption(expanded: bool) -> String:
	var label := "Peta" if _narrow else "Peta kecil"
	return label + ("  −" if expanded else "  +")


func _gd_toast_plan(delta: float) -> Dictionary:
	var time_left := maxf(0.0, _toast_time - delta)
	var alpha := float(time_left > 0.0) if _reduced_motion() else clampf(time_left / maxf(toast_fade_seconds, 0.001), 0.0, 1.0)
	return {"time_left": time_left, "alpha": alpha}


func _gd_coords_text(center: Vector2) -> String:
	return "Posisi: (%d, %d)" % [int(floor(center.x / 16.0)), int(floor(center.y / 16.0))]

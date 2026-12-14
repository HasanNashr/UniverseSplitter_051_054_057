class_name BattleCommandsV2
extends PanelContainer
## Presentation for player-menu decisions. The parent dispatches each accepted
## request through the existing battle command route.
##
## Port ke Rust (gdext): aturan ketersediaan skill, metrik deck, dan teks baris
## skill memakai VvBattleCommandsV2 bila ekstensi dimuat; jika tidak,
## implementasi GDScript asli (_gd_). Sinyal, @export, dan konstanta tetap di
## file ini.

const RustBridge = preload("res://core/rust_bridge.gd")

const RUST_CLASS := "VvBattleCommandsV2"

signal command_requested(command: String)
signal preview_changed(index: int)
## Emitted when the skill picker opens or closes so the host can resize the
## fixed command deck around the scrollable skill region.
signal picker_changed(open: bool)

var _state: BattleState
var _actor := -1
var _skills: Array = []
var _skill_buttons: Array[Button] = []
var _picker_open := false
var _selected := -1
var _compact := false
var _slim_landscape := false
var _last_resources := Vector3i(-1, -1, -1)
var _last_recipient := -2
var _focus_glint: Tween
var _focused_command: Button

@onready var _actor_label: Label = %Actor
@onready var _header: HBoxContainer = $Layout/Status
@onready var _rule: HSeparator = $Layout/Rule
@onready var _commands: GridContainer = %Commands
@onready var _quick: Button = %Quick
@onready var _skill_menu: Button = %Skills
@onready var _guard: Button = %Guard
@onready var _hint: Label = %CommandHint
@onready var _boost_controls: HBoxContainer = %BoostControls
@onready var _boost_label: Label = %Boost
@onready var _boost_down: Button = %BoostDown
@onready var _boost_up: Button = %BoostUp
@onready var _picker: VBoxContainer = %SkillPicker
@onready var _picker_title: Label = %PickerTitle
@onready var _skill_scroll: ScrollContainer = %SkillScroll
@onready var _skill_columns: BoxContainer = %SkillColumns
@onready var _rows: VBoxContainer = %SkillRows
@onready var _detail: Label = %SkillDetail
@onready var _preview_slot: VBoxContainer = %PreviewSlot
@onready var _back: Button = %Back
@onready var _confirm: Button = %Confirm


func _ready() -> void:
	_quick.pressed.connect(_request.bind("quick"))
	_guard.pressed.connect(_request.bind("guard"))
	_boost_down.pressed.connect(_request.bind("down"))
	_boost_up.pressed.connect(_request.bind("up"))
	_skill_menu.pressed.connect(_open_picker)
	_back.pressed.connect(_close_picker)
	_confirm.pressed.connect(confirm_selection)
	for button: Button in _commands.get_children():
		button.focus_entered.connect(_focus_command.bind(button))
		button.mouse_entered.connect(_show_hint.bind(button))


func refresh(state: BattleState) -> void:
	var actor := state.active_ally() if state != null and state.phase == CombatTypes.Phase.MENU and not state.ended else -1
	visible = actor >= 0
	if actor < 0:
		if _picker_open:
			_close_picker()
		_actor = -1
		return
	if state != _state or actor != _actor:
		_state = state
		_actor = actor
		_skills = state.skills_for(actor)
		_actor_label.text = state.allies[actor].name
		_skill_menu.disabled = _skills.is_empty()
		_last_resources = Vector3i(-1, -1, -1)
		_close_picker()
		_quick.grab_focus.call_deferred()
	var resources := Vector3i(state.ap, state.bp, state.boost)
	var recipient := state.injured_ally() if _picker_open else -2
	if resources != _last_resources:
		_last_resources = resources
		_apply_resource_readout(state)
		if _picker_open:
			_update_pick()
			preview_changed.emit(_selected)
	elif _picker_open and recipient != _last_recipient:
		_update_pick()
		preview_changed.emit(_selected)
	_last_recipient = recipient


func _apply_resource_readout(state: BattleState) -> void:
	if ClassDB.class_exists(RUST_CLASS):
		_boost_label.text = ClassDB.class_call_static(RUST_CLASS, "boost_text", state.boost)
		_picker_title.text = ClassDB.class_call_static(RUST_CLASS, "picker_title", state.ap)
		_boost_down.disabled = ClassDB.class_call_static(RUST_CLASS, "boost_down_disabled", state.boost)
		_boost_up.disabled = ClassDB.class_call_static(RUST_CLASS, "boost_up_disabled", state.boost, state.bp, BattleRules.MAX_BOOST)
		return
	_boost_label.text = "Boost ×%d" % state.boost
	_picker_title.text = "SKILL  ·  SISA AP %d" % state.ap
	_boost_down.disabled = state.boost <= 0
	_boost_up.disabled = state.boost >= mini(state.bp, BattleRules.MAX_BOOST)


func confirm_selection() -> void:
	if _picker_open and _accepts_input() and _skill_available(_selected):
		AudioService.click()
		command_requested.emit("skill:%d" % _selected)


func _unhandled_input(event: InputEvent) -> void:
	if _picker_open and is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		_close_picker()
		get_viewport().set_input_as_handled()


func _accepts_input() -> bool:
	return is_visible_in_tree() and _state != null and _state.phase == CombatTypes.Phase.MENU and not _state.ended


func _request(command: String) -> void:
	if _accepts_input():
		command_requested.emit(command)


func _show_hint(button: Button) -> void:
	_hint.text = button.tooltip_text


func _focus_command(button: Button) -> void:
	_show_hint(button)
	if _focus_glint != null and _focus_glint.is_valid():
		_focus_glint.kill()
	if is_instance_valid(_focused_command):
		_focused_command.modulate = Color.WHITE
	_focused_command = button
	if VfTheme.session_reduced_motion or VfMotion.prefers_reduced_motion():
		return
	button.modulate = Color(1.16, 1.12, 1.04)
	_focus_glint = create_tween()
	_focus_glint.tween_property(button, "modulate", Color.WHITE, 0.13)


func _open_picker() -> void:
	if not _accepts_input():
		return
	_picker_open = true
	_commands.hide()
	_boost_controls.hide()
	_hint.hide()
	_picker.show()
	_update_header()
	_skill_scroll.scroll_vertical = 0
	AudioService.click()
	for index in range(_skill_buttons.size(), _skills.size()):
		var button := Button.new()
		button.name = "Skill%d" % index
		button.theme_type_variation = &"VfChoice"
		button.add_theme_font_size_override("font_size", 14)
		button.add_theme_color_override("font_disabled_color", Color(0.52, 0.57, 0.6, 1))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.toggle_mode = true
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.custom_minimum_size.y = 29
		button.pressed.connect(_select.bind(index))
		button.focus_entered.connect(_select.bind(index))
		_rows.add_child(button)
		_skill_buttons.append(button)
	for index in _skill_buttons.size():
		_skill_buttons[index].visible = index < _skills.size()
	var available: Array = []
	for index in _skills.size():
		available.append(_skill_available(index))
	var initial := _initial_pick(_state.menu, available)
	_select(initial)
	picker_changed.emit(true)
	if initial < 0:
		_back.grab_focus.call_deferred()
	else:
		_skill_buttons[initial].grab_focus.call_deferred()


func _close_picker() -> void:
	var was_open := _picker_open
	var return_focus := _picker_open and visible
	_picker_open = false
	_selected = -1
	_picker.hide()
	_commands.show()
	_boost_controls.show()
	_hint.visible = not _slim_landscape
	_update_header()
	preview_changed.emit(-1)
	if return_focus:
		_skill_menu.grab_focus()
	if was_open:
		picker_changed.emit(false)
		AudioService.sfx("ui_click", -6.0, 0.9)


func _select(index: int) -> void:
	var changed := index != _selected
	_selected = index
	_update_pick()
	if changed:
		preview_changed.emit(index)


func _skill_available(index: int) -> bool:
	if index < 0 or index >= _skills.size():
		return false
	var skill: CombatData.Skill = _skills[index]
	if ClassDB.class_exists(RUST_CLASS):
		return ClassDB.class_call_static(RUST_CLASS, "skill_available", skill.cost,
			skill.kind == CombatTypes.SkillKind.HEAL, _state.ap, _state.injured_ally() >= 0)
	return _gd_skill_available(index)


## Read-only access for the parent's Web QA snapshot.
func skill_buttons() -> Array[Button]:
	return _skill_buttons


## Compact decks give the battlefield back the vertical space the actor line
## and the wrapped hint occupied; the party cards and turn order already name
## the active member.
func set_compact(value: bool) -> void:
	if value == _compact:
		return
	_compact = value
	var model := _compact_model(value)
	_actor_label.visible = bool(model["actor_label_visible"])
	_hint.max_lines_visible = int(model["hint_max_lines"])
	# Compact keeps the three primary commands in one row so the fixed deck
	# stays short; the wide layout lists them vertically like a classic
	# Octopath command column.
	_commands.columns = int(model["columns"])
	_apply_command_density()


func _compact_model(compact: bool) -> Dictionary:
	if ClassDB.class_exists(RUST_CLASS):
		return ClassDB.class_call_static(RUST_CLASS, "compact_model", compact)
	return _gd_compact_model(compact)


func set_slim_landscape(value: bool) -> void:
	if value != _slim_landscape:
		_slim_landscape = value
		_apply_command_density()


func _apply_command_density() -> void:
	var model := _density_model()
	for button: Button in [_quick, _skill_menu, _guard]:
		button.custom_minimum_size.y = float(model["button_height"])
		button.add_theme_font_size_override("font_size", int(model["font_size"]))
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER if bool(model["alignment_center"]) else HORIZONTAL_ALIGNMENT_LEFT
	_skill_scroll.custom_minimum_size.y = float(model["scroll_height"])
	_skill_columns.vertical = bool(model["columns_vertical"])
	_picker_title.visible = bool(model["picker_title_visible"])
	_hint.visible = bool(model["hint_visible"])
	_update_header()


func _density_model() -> Dictionary:
	if ClassDB.class_exists(RUST_CLASS):
		return ClassDB.class_call_static(RUST_CLASS, "command_density", _compact, _slim_landscape, _picker_open)
	return _gd_density_model()


func _update_header() -> void:
	var header_visible: bool
	if ClassDB.class_exists(RUST_CLASS):
		var model: Dictionary = ClassDB.class_call_static(RUST_CLASS, "header_model", _slim_landscape, _picker_open)
		header_visible = bool(model["header_visible"])
	else:
		header_visible = _gd_header_visible()
	_header.visible = header_visible
	_rule.visible = header_visible


func is_picker_open() -> bool:
	return _picker_open


## Container inside the skill scroll where the host mounts its preview card,
## so damage/timing information scrolls with the skill list.
func preview_slot() -> Control:
	return _preview_slot


func skill_scroll() -> ScrollContainer:
	return _skill_scroll


func reset_skill_scroll() -> void:
	_skill_scroll.scroll_vertical = 0


func _update_pick() -> void:
	for index in _skills.size():
		var skill: CombatData.Skill = _skills[index]
		var button := _skill_buttons[index]
		var available := _skill_available(index)
		var model := _pick_model(index, skill, available, _describe(skill))
		button.text = str(model["line"])
		button.accessibility_name = str(model["accessible_line"])
		button.tooltip_text = str(model["tooltip"])
		button.disabled = bool(model["disabled"])
		button.set_pressed_no_signal(bool(model["pressed"]))
	_confirm.disabled = not _skill_available(_selected)
	_detail.text = _detail_text()


func _pick_model(index: int, skill: CombatData.Skill, available: bool, described: String) -> Dictionary:
	if ClassDB.class_exists(RUST_CLASS):
		return ClassDB.class_call_static(RUST_CLASS, "pick_model", index, _selected, skill.name,
			skill.cost, available, _state.ap, described)
	return _gd_pick_model(index, skill, available, described)


func _detail_text() -> String:
	var described := _describe(_skills[_selected]) if _selected >= 0 else ""
	if ClassDB.class_exists(RUST_CLASS):
		return ClassDB.class_call_static(RUST_CLASS, "detail_text", _selected, described)
	return _gd_detail_text()


func _initial_pick(menu: int, available: Array) -> int:
	if ClassDB.class_exists(RUST_CLASS):
		return ClassDB.class_call_static(RUST_CLASS, "initial_pick", menu, RustBridge.plain(available))
	return _gd_initial_pick(menu, available)


func _describe(skill: CombatData.Skill) -> String:
	if ClassDB.class_exists(RUST_CLASS):
		var recipient := _state.injured_ally()
		var kind := "attack"
		match skill.kind:
			CombatTypes.SkillKind.HEAL:
				kind = "heal"
			CombatTypes.SkillKind.GUARD:
				kind = "guard"
			CombatTypes.SkillKind.HEAVY:
				kind = "heavy"
		var has_status := skill.status != CombatTypes.Status.NONE
		return ClassDB.class_call_static(RUST_CLASS, "describe", kind, skill.power,
			CombatTypes.status_label(skill.status) if has_status else "",
			has_status, _state.foe_name(),
			_state.allies[recipient].name if recipient >= 0 else "", recipient >= 0)
	return _gd_describe(skill)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_skill_available(index: int) -> bool:
	var skill: CombatData.Skill = _skills[index]
	return skill.cost <= _state.ap and (skill.kind != CombatTypes.SkillKind.HEAL or _state.injured_ally() >= 0)


func _gd_compact_model(compact: bool) -> Dictionary:
	return {
		"actor_label_visible": not compact,
		"hint_max_lines": 1 if compact else -1,
		"columns": 3 if compact else 1,
	}


func _gd_density_model() -> Dictionary:
	return {
		"button_height": 26.0 if _compact or _slim_landscape else 31.0,
		"font_size": 12 if _compact else 15,
		"alignment_center": _compact,
		"scroll_height": 54.0 if _slim_landscape else (40.0 if _compact else 96.0),
		"columns_vertical": _compact or _slim_landscape,
		"picker_title_visible": not _compact,
		"hint_visible": not _picker_open and not _slim_landscape,
	}


func _gd_header_visible() -> bool:
	return not (_slim_landscape and _picker_open)


func _gd_pick_model(index: int, skill: CombatData.Skill, available: bool, described: String) -> Dictionary:
	var line := "%s%s · %d AP" % ["› " if _selected == index else "  ", skill.name, skill.cost]
	var accessible_line := line
	if not available:
		accessible_line += " · AP kurang" if skill.cost > _state.ap else " · HP penuh"
	return {
		"line": line,
		"accessible_line": accessible_line,
		"tooltip": accessible_line + "\n" + described,
		"disabled": not available,
		"pressed": _selected == index,
	}


func _gd_detail_text() -> String:
	return _describe(_skills[_selected]) if _selected >= 0 else "Tidak ada skill yang bisa digunakan."


func _gd_initial_pick(menu: int, available: Array) -> int:
	if menu >= 0 and menu < available.size() and available[menu]:
		return menu
	for index in available.size():
		if available[index]:
			return index
	return -1


func _gd_describe(skill: CombatData.Skill) -> String:
	match skill.kind:
		CombatTypes.SkillKind.HEAL:
			var recipient := _state.injured_ally()
			var label: String = _state.allies[recipient].name if recipient >= 0 else "Tidak ada sasaran"
			return "Pemulihan %d HP dasar · %s" % [skill.power, label]
		CombatTypes.SkillKind.GUARD:
			return "Sasaran diri sendiri · Bersiap menangkis."
		_:
			var attack := "Serangan berat" if skill.kind == CombatTypes.SkillKind.HEAVY else "Serangan"
			var status := ""
			if skill.status != CombatTypes.Status.NONE:
				status = " · " + CombatTypes.status_label(skill.status)
			return "%s · %d daya dasar · %s%s" % [attack, skill.power, _state.foe_name(), status]

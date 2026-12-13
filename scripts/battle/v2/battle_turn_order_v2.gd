extends VBoxContainer
## Read-only turn order presentation. It was moved out of the bottom party
## strip so the upper battlefield carries the timeline while the party cards
## keep the bottom edge.

@export_range(280, 1000) var compact_breakpoint := 620
@export var turn_frame: StyleBox
@export var current_turn_frame: StyleBox
@export var enemy_icon: Texture2D
@export var foe_caption_color := Color(0.99, 0.8, 0.63)

@onready var _title: Label = %Title
@onready var _heading: HBoxContainer = $TimelineHeading
@onready var _resources: Label = %Resources
@onready var _timeline: HBoxContainer = %Timeline
var _portraits: Array[Texture2D] = []
var _compact := false
var _slim_landscape := false
var _seen_timeline: Array = []
var _seen_order: Array = []
var _last_turn := -99


func _ready() -> void:
	for panel in _timeline.get_children():
		_portraits.append((panel.get_node("Caption/Portrait") as TextureRect).texture)
	resized.connect(_apply_responsive)
	_apply_responsive()


func _apply_responsive() -> void:
	_compact = get_viewport_rect().size.x < compact_breakpoint
	_title.visible = not _compact
	# On wide stages the party status owns the resource readout; the slim
	# compact strip keeps it here.
	_resources.visible = _compact
	_update_density()


func set_slim_landscape(value: bool) -> void:
	if _slim_landscape != value:
		_slim_landscape = value
		_update_density()


func _update_density() -> void:
	_heading.visible = not _slim_landscape
	for panel in _timeline.get_children():
		(panel.get_node("Caption/Actor") as Label).visible = not _compact and not _slim_landscape


func refresh(state: BattleState) -> void:
	_resources.text = "AP %d  ·  BP %d  ·  BOOST ×%d" % [state.ap, state.bp, state.boost]
	_refresh_timeline(state)
	if state.turn != _last_turn:
		_last_turn = state.turn
		_pulse_current_turn()


## Brief glint on the current turn marker on each turn transition.
func _pulse_current_turn() -> void:
	if VfTheme.session_reduced_motion or VfMotion.prefers_reduced_motion():
		return
	for entry in _timeline.get_children():
		var panel := entry as Control
		if not panel.visible:
			continue
		var marker := panel.get_node_or_null("Caption/Marker") as Control
		if marker != null and marker.visible:
			marker.modulate = Color(1.8, 1.8, 0.8)
			create_tween().tween_property(marker, "modulate", Color.WHITE, 0.45)
			return


func _refresh_timeline(state: BattleState) -> void:
	var downed := 0
	for index in state.allies.size():
		if state.allies[index].downed:
			downed |= 1 << index
	var finished := state.phase == CombatTypes.Phase.WON or state.phase == CombatTypes.Phase.LOST
	var display := [state.turn, downed, _compact, finished, state.phase == CombatTypes.Phase.INTRO]
	if display == _seen_timeline and state.order == _seen_order:
		return
	_seen_timeline = display
	_seen_order.assign(state.order)
	var timeline_index := 0
	if not finished:
		for turn_index in range(state.turn, state.order.size()):
			var actor: int = state.order[turn_index]
			if actor != TurnScheduler.ENEMY and (state.allies[actor] as BattleState.AllyState).downed:
				continue
			if timeline_index >= _timeline.get_child_count():
				break
			var is_current := turn_index == state.turn and state.phase != CombatTypes.Phase.INTRO
			_show_turn(_timeline.get_child(timeline_index), state, actor, is_current)
			timeline_index += 1
	for index in range(timeline_index, _timeline.get_child_count()):
		(_timeline.get_child(index) as Control).hide()
	_timeline.visible = timeline_index > 0


func _show_turn(panel: PanelContainer, state: BattleState, actor: int, is_current: bool) -> void:
	var foe := actor == TurnScheduler.ENEMY
	var full_name: String = state.foe_name() if foe else state.allies[actor].name
	var marker := panel.get_node("Caption/Marker") as Label
	var portrait := panel.get_node("Caption/Portrait") as TextureRect
	var label := panel.get_node("Caption/Actor") as Label
	var frame := current_turn_frame if is_current else turn_frame
	panel.show()
	marker.visible = is_current
	portrait.texture = enemy_icon if foe else _portraits[actor]
	# The chip is narrow: a foe shows its first name word, the full name lives
	# in the tooltip and in the contextual foe panel.
	label.text = full_name.get_slice(" ", 0) if foe else full_name
	if foe and not label.has_theme_color_override("font_color"):
		label.add_theme_color_override("font_color", foe_caption_color)
	elif not foe and label.has_theme_color_override("font_color"):
		label.remove_theme_color_override("font_color")
	if panel.get_theme_stylebox("panel") != frame:
		panel.add_theme_stylebox_override("panel", frame)
	panel.tooltip_text = "%s · %s" % [full_name, "Giliran saat ini" if is_current else ("Lawan" if foe else "Regu")]

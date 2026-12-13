extends VBoxContainer
## Read-only presentation of the party cards. The turn order and shared
## resources moved to BattleTurnOrderV2 in the upper battlefield.

@export_range(280, 1000) var compact_breakpoint := 620
@export var card_frame: StyleBox
@export var active_card_frame: StyleBox
@export var target_card_frame: StyleBox
@export var downed_portrait_tint := Color(0.56, 0.59, 0.64)

@onready var _party: GridContainer = $Party
@onready var _resources: Label = $Resources
var _compact := false
var _seen_allies: Array[Vector4i] = []
var _last_active := -99
var _emphasis: Tween
var _emphasized_card: Control


func _ready() -> void:
	resized.connect(_apply_responsive)
	_apply_responsive()


func _apply_responsive() -> void:
	var compact := get_viewport_rect().size.x < compact_breakpoint
	if compact != _compact:
		_seen_allies.clear()
	_compact = compact
	# Wide stages show the party as a compact vertical column in the
	# upper-right; narrow stages keep the two-column bottom strip.
	_party.columns = 2 if _compact else 1
	# Resources live beside the party column on wide stages; on compact the
	# slim turn-order strip carries them instead of duplicating the line.
	_resources.visible = not _compact


func refresh(state: BattleState) -> void:
	_resources.text = "AP %d  ·  BP %d  ·  BOOST ×%d" % [state.ap, state.bp, state.boost]
	_refresh_party(state)


## One-shot emphasis when the acting character changes; the static "›" and
## frame already mark the same card.
func _emphasize(index: int) -> void:
	if index < 0 or index >= _party.get_child_count():
		return
	if _emphasis != null and _emphasis.is_valid():
		_emphasis.kill()
	if is_instance_valid(_emphasized_card):
		_emphasized_card.modulate = Color.WHITE
	if VfTheme.session_reduced_motion or VfMotion.prefers_reduced_motion():
		return
	var panel := _party.get_child(index) as Control
	_emphasized_card = panel
	panel.modulate = Color(1.45, 1.45, 1.45)
	_emphasis = create_tween()
	_emphasis.tween_property(panel, "modulate", Color.WHITE, 0.4)


func _refresh_party(state: BattleState) -> void:
	var active := state.active_ally()
	if active != _last_active:
		_last_active = active
		_emphasize(active)
	# During a foe action the engine returns the defending ally from active_ally().
	var defending := state.phase == CombatTypes.Phase.ENEMY_WINDUP or state.phase == CombatTypes.Phase.ENEMY_ANIM
	var previous_count := _seen_allies.size()
	_seen_allies.resize(_party.get_child_count())
	for index in _party.get_child_count():
		var panel := _party.get_child(index) as PanelContainer
		panel.visible = index < state.allies.size()
		if not panel.visible:
			continue
		var ally: BattleState.AllyState = state.allies[index]
		var flags := int(ally.downed) | (int(ally.guarding) << 1)
		if index == active:
			flags |= 8 if defending else 4
		var gear := int(state.equipment[index]) if index < state.equipment.size() else 0
		var display := Vector4i(ally.hp, ally.max_hp, flags, gear)
		if index < previous_count and display == _seen_allies[index]:
			continue
		_seen_allies[index] = display
		var portrait := panel.get_node("Line/Portrait") as TextureRect
		var name_label := panel.get_node("Line/Details/Heading/MemberName") as Label
		var condition := panel.get_node("Line/Details/Heading/Condition") as Label
		var hp := panel.get_node("Line/Details/Vitals/HpLabel") as Label
		var gauge := panel.get_node("Line/Details/Vitals/HpBar") as ProgressBar
		var gear_label := panel.get_node("Line/Details/Gear") as Label
		var frame := card_frame
		var status := "Jaga" if ally.guarding else ""
		var prefix := ""
		if ally.downed:
			status = "KO"
		elif index == active:
			frame = target_card_frame if defending else active_card_frame
			prefix = "› "
			if defending:
				status = "Bidik · Jaga" if ally.guarding else "Bidik"
			else:
				status = ("Jaga" if ally.guarding else "") if _compact else "Giliran"
		if panel.get_theme_stylebox("panel") != frame:
			panel.add_theme_stylebox_override("panel", frame)
		portrait.modulate = downed_portrait_tint if ally.downed else Color.WHITE
		name_label.text = prefix + ally.name
		condition.text = status
		hp.text = "%d/%d" % [ally.hp, ally.max_hp]
		gauge.max_value = maxi(1, ally.max_hp)
		gauge.value = ally.hp
		# Authoritative equipment name from the shared combat data. There is no
		# canonical attached-equipment artwork, so the battle UI states the gear
		# instead of inventing an overlay.
		var gear_name := ""
		if gear > 0 and state.data != null and gear < state.data.equipment.size():
			gear_name = str(state.data.equipment[gear].get("name", "Perlengkapan %d" % gear))
		gear_label.text = gear_name
		gear_label.visible = not gear_name.is_empty()
		gear_label.tooltip_text = gear_name
		panel.tooltip_text = "%s · HP %s%s" % [ally.name, hp.text, " · " + status if not status.is_empty() else ""]


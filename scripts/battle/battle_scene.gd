class_name BattleScene
extends Control
## Phase 6 battle screen: Vector Flow presentation over the pure combat core.
##
## Input paths:
## - keyboard/gamepad: one input mask per 60 Hz tick, edge-detected by
##   BattleState.step() exactly like the legacy engine;
## - mouse/touch: every button is a discrete press (BattleState.press()), so a
##   tap can never double-confirm an action.
##
## The screen is presentation only. All rules, HP, AP/BP/Boost, Break, status,
## timing windows and rewards live in core/combat.

signal battle_finished(result: Dictionary)

const TICK_SECONDS := 1.0 / 60.0
const MAX_TICKS_PER_FRAME := 5
const DEMO_KIND := 4
const DEMO_HP := 120

var controller: BattleController
var world_source: Node
var world_region := 0
var _presentation_closed := false
var state: BattleState
var auto_tick := true

var arena: BattleArena
var _accum := 0.0
var _last_actor := -2
var _last_skill_signature := ""

var _foe_label: Label
var _weak_label: Label
var _enemy_hp_bar: ProgressBar
var _enemy_hp_label: Label
var _break_row: HBoxContainer
var _break_pips: Array = []
var _break_word: Label
var _ap_label: Label
var _bp_label: Label
var _boost_label: Label
var _turn_label: Label
var _party_cards: Array = []
var _party_portraits: Array = []
var _hp_box: VBoxContainer
var _party_hp_bars: Array = []
var _party_hp_labels: Array = []
var _skills_flow: HFlowContainer
var _skill_buttons: Array = []
var _command_buttons: Array = []
var _message: Label
var _hint: Label
var _timing_panel: PanelContainer
var _timing_prompt: Label
var _timing_strip: TimingStrip
var _timing_button: Button
var _parry_button: Button
var _dodge_button: Button
var _overlay: Control
var _overlay_title: Label
var _overlay_body: Label
var _overlay_button: Button
var _command_panel: PanelContainer
var _margin: MarginContainer
var _column: VBoxContainer
var _actions_flow: HFlowContainer
var _party_grid: GridContainer
var _role_labels: Array = []
var _lower_deck: BoxContainer
var _resources_layout: BoxContainer
var _turn_order: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = VfTheme.build_theme()
	VfTheme.sync_window_scale(get_window())
	get_window().size_changed.connect(func() -> void: VfTheme.sync_window_scale(get_window()))
	_build()
	resized.connect(_apply_responsive)
	_apply_responsive()
	if world_source == null:
		start_demo()
	else:
		controller = world_source.battle_controller
		state = controller.state
		arena.region_index = world_region
		arena.bind(state)
		_refresh(true)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__vvReady = true;")


## Configure before the scene enters the tree; the field owns the combat clock.
func attach_world(source: Node, region: int) -> void:
	world_source = source
	world_region = region
	auto_tick = false


## Default encounter used by the standalone scene and the Web smoke build.
func start_demo() -> void:
	controller = BattleController.new()
	controller.start_enemy(DEMO_KIND, DEMO_HP, DEMO_HP)
	state = controller.state
	arena.bind(state)
	_accum = 0.0
	_last_actor = -2
	_last_skill_signature = ""
	_hide_overlay()
	_refresh(true)


## Start a specific encounter (used by the world/field integration later).
func start_encounter(enemy_kind: int, world_hp: int, world_max_hp: int, ally_hp: Array = []) -> void:
	controller = BattleController.new()
	controller.start_enemy(enemy_kind, world_hp, world_max_hp, ally_hp)
	state = controller.state
	arena.bind(state)
	_last_actor = -2
	_last_skill_signature = ""
	_hide_overlay()
	_refresh(true)


func _process(delta: float) -> void:
	if state == null:
		return
	if not auto_tick:
		if world_source != null:
			_after_step()
		return
	_accum += delta
	if _accum > TICK_SECONDS * MAX_TICKS_PER_FRAME:
		# No catch-up after a stalled tab: drop the backlog like the legacy engine.
		_accum = TICK_SECONDS
	var ticks := 0
	while _accum >= TICK_SECONDS and ticks < MAX_TICKS_PER_FRAME:
		_accum -= TICK_SECONDS
		controller.tick(_keyboard_mask())
		ticks += 1
	if ticks > 0:
		_after_step()


## Keyboard/gamepad action polling is authoritative, not focused button activation.
func _input(event: InputEvent) -> void:
	if state == null or state.ended:
		return
	if event is InputEventKey or event is InputEventJoypadButton:
		for action in ["ui_accept", "ui_up", "ui_down", "ui_left", "ui_right"]:
			if event.is_action(action):
				get_viewport().set_input_as_handled()
				return


func _keyboard_mask() -> int:
	var mask := 0
	if Input.is_action_pressed("ui_up") or Input.is_physical_key_pressed(KEY_W):
		mask |= CombatTypes.BTN_UP
	if Input.is_action_pressed("ui_down") or Input.is_physical_key_pressed(KEY_S):
		mask |= CombatTypes.BTN_DOWN
	if Input.is_action_pressed("ui_left") or Input.is_physical_key_pressed(KEY_A):
		mask |= CombatTypes.BTN_LEFT
	if Input.is_action_pressed("ui_right") or Input.is_physical_key_pressed(KEY_D):
		mask |= CombatTypes.BTN_RIGHT
	if Input.is_action_pressed("ui_accept") or Input.is_physical_key_pressed(KEY_SPACE):
		mask |= CombatTypes.BTN_A
	if Input.is_physical_key_pressed(KEY_B) or Input.is_physical_key_pressed(KEY_Q):
		mask |= CombatTypes.BTN_B
	if Input.is_physical_key_pressed(KEY_P) or Input.is_physical_key_pressed(KEY_G):
		mask |= CombatTypes.BTN_P
	return mask


## Every mouse/touch/button command funnels through here. One call = one press.
func activate_command(command: String) -> void:
	if state == null or state.ended:
		return
	if world_source != null:
		world_source.battle_ui_command(command)
		_after_step()
		return
	if command.begins_with("skill:"):
		var index := int(command.get_slice(":", 1))
		if state.phase == CombatTypes.Phase.MENU:
			state.menu = index
			state.press("a")
		_after_step()
		return
	match command:
		"confirm", "timing":
			state.press("a")
		"quick":
			state.press("b")
		"guard", "parry":
			state.press("p")
		"dodge":
			state.press("b")
		"left", "right", "up", "down":
			state.press(command)
		_:
			return
	_after_step()


func _after_step() -> void:
	_refresh()
	_publish_qa_state()
	if state.ended:
		_show_overlay()


## QA-only read-only bridge (same pattern as Title/Field): the "Web QA"
## export preset defines the qa_bridge feature, the release preset does not.
func _publish_qa_state() -> void:
	if not (OS.has_feature("web") and OS.has_feature("qa_bridge")):
		return
	var payload := {
		"phase": CombatTypes.phase_name(state.phase),
		"actor": state.active_ally(),
		"enemy_hp": maxi(state.enemy_hp, 0),
		"enemy_max": state.enemy_max,
		"ap": state.ap,
		"bp": state.bp,
		"boost": state.boost,
		"break_gauge": state.break_gauge,
		"broken": state.break_recovery,
		"timer": state.timer,
		"parry_window": state.parry_window(),
		"dodge_window": state.dodge_window(),
		"strike_ready": state.strike_ready(state.timer),
		"message": state.message,
		"outcome": state.outcome,
		"ended": state.ended,
		"reward": controller.last_reward,
		"ally_hp": _ally_hp(),
		"size": [size.x, size.y],
	}
	JavaScriptBridge.eval("window.__vvBattle = %s;" % JSON.stringify(payload))


func _ally_hp() -> Array:
	var out: Array = []
	for ally in state.allies:
		out.append(ally.hp)
	return out


# --- Layout -------------------------------------------------------------

func _build() -> void:
	var background := ColorRect.new()
	background.color = VfTheme.NAVY
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		_margin.add_theme_constant_override("margin_" + side, 22)
	for side in ["top", "bottom"]:
		_margin.add_theme_constant_override("margin_" + side, 16)
	add_child(_margin)

	var column := VBoxContainer.new()
	_column = column
	column.add_theme_constant_override("separation", 8)
	_margin.add_child(column)

	column.add_child(_build_header())
	arena = BattleArena.new()
	arena.size_flags_vertical = Control.SIZE_EXPAND_FILL
	arena.custom_minimum_size = Vector2(0, 96)
	column.add_child(arena)
	column.add_child(_build_resources())
	_lower_deck = BoxContainer.new()
	_lower_deck.add_theme_constant_override("separation", 8)
	column.add_child(_lower_deck)
	var command_deck := VBoxContainer.new()
	command_deck.add_theme_constant_override("separation", 4)
	command_deck.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	command_deck.size_flags_stretch_ratio = 1.12
	_lower_deck.add_child(command_deck)
	_command_panel = _build_commands()
	command_deck.add_child(_command_panel)
	_timing_panel = _build_timing()
	command_deck.add_child(_timing_panel)
	_message = VfWidgets.wrapped("", 14, VfTheme.IVORY)
	_message.custom_minimum_size = Vector2(0, 20)
	command_deck.add_child(_message)
	var party_display := _build_party_row()
	party_display.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lower_deck.add_child(party_display)
	_hint = VfWidgets.muted(
		"A/Enter: pilih · B: serang cepat · P: tangkis · Atas/Bawah: boost · Kiri/Kanan: skill · Klik/sentuh tombol",
		11
	)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_hint)

	_build_overlay()


func _build_header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)

	var foe_box := VBoxContainer.new()
	foe_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foe_box.add_theme_constant_override("separation", 2)
	foe_box.add_child(VfWidgets.eyebrow("Pertarungan"))
	_foe_label = VfWidgets.heading("Penjaga Prisma", 22)
	_foe_label.add_theme_color_override("font_color", VfTheme.GOLD)
	foe_box.add_child(_foe_label)
	var meta := HBoxContainer.new()
	meta.add_theme_constant_override("separation", 10)
	_weak_label = VfWidgets.muted("Lemah: ?", 12)
	meta.add_child(_weak_label)
	_break_row = HBoxContainer.new()
	_break_row.add_theme_constant_override("separation", 4)
	meta.add_child(_break_row)
	_break_word = VfWidgets.label("", 12, VfTheme.GOLD)
	meta.add_child(_break_word)
	foe_box.add_child(meta)
	row.add_child(foe_box)

	var hp_box := VBoxContainer.new()
	_hp_box = hp_box
	hp_box.custom_minimum_size = Vector2(210, 0)
	hp_box.size_flags_horizontal = Control.SIZE_SHRINK_END
	hp_box.add_theme_constant_override("separation", 4)
	_enemy_hp_label = VfWidgets.muted("HP 120/120", 12)
	_enemy_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hp_box.add_child(_enemy_hp_label)
	_enemy_hp_bar = VfWidgets.hp_bar(120, 120, VfTheme.GOLD, 9)
	hp_box.add_child(_enemy_hp_bar)
	row.add_child(hp_box)
	return row


func _build_party_row() -> Control:
	var row := GridContainer.new()
	_party_grid = row
	row.columns = 4
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 6)
	_party_cards.clear()
	_party_hp_bars.clear()
	_party_hp_labels.clear()
	_party_portraits.clear()
	var names := ["Vektor", "Lina", "Bram", "Sari"]
	var roles := ["Penebas", "Penyihir", "Penjaga", "Penyembuh"]
	for i in 4:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var card_style := VfTheme.panel_box(Color("#0c2133cc"))
		card_style.content_margin_left = 10
		card_style.content_margin_right = 10
		card_style.content_margin_top = 7
		card_style.content_margin_bottom = 7
		card.add_theme_stylebox_override("panel", card_style)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 3)
		card.add_child(box)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 6)
		var portrait_path := "res://assets/ui/portraits/%s.svg" % names[i].to_lower()
		if ResourceLoader.exists(portrait_path):
			var portrait := TextureRect.new()
			portrait.texture = load(portrait_path)
			portrait.custom_minimum_size = Vector2(30, 30)
			portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			head.add_child(portrait)
			_party_portraits.append(portrait)
		var name_box := VBoxContainer.new()
		name_box.add_theme_constant_override("separation", 0)
		var name_label := VfWidgets.label(names[i], 13, VfTheme.IVORY)
		name_label.add_theme_color_override("font_color", VfTheme.accent_for(i).lightened(0.25))
		name_box.add_child(name_label)
		var role_label := VfWidgets.muted(roles[i], 9)
		_role_labels.append(role_label)
		name_box.add_child(role_label)
		head.add_child(name_box)
		box.add_child(head)
		var bar := VfWidgets.hp_bar(90, 90, VfTheme.accent_for(i), 5)
		box.add_child(bar)
		var hp_label := VfWidgets.muted("90/90", 10)
		hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		box.add_child(hp_label)
		row.add_child(card)
		_party_cards.append(card)
		_party_hp_bars.append(bar)
		_party_hp_labels.append(hp_label)
	return row


func _build_resources() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_ap_label = _chip("AP 3", VfTheme.TEAL)
	_bp_label = _chip("BP 1", VfTheme.GOLD)
	_boost_label = _chip("Boost x0", VfTheme.IVORY)
	row.add_child(_ap_label)
	row.add_child(_bp_label)
	row.add_child(_boost_label)
	var resources := BoxContainer.new()
	_resources_layout = resources
	resources.add_theme_constant_override("separation", 8)
	row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	resources.add_child(row)
	_turn_label = VfWidgets.muted("", 12)
	_turn_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_turn_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resources.add_child(_turn_label)
	return resources


func _chip(text: String, color: Color) -> Label:
	var label := VfWidgets.label(text, 13, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(78, 0)
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#0a1c2a88")
	box.border_color = Color(color, 0.35)
	box.set_border_width_all(1)
	box.set_corner_radius_all(2)
	box.content_margin_left = 8
	box.content_margin_right = 8
	box.content_margin_top = 3
	box.content_margin_bottom = 3
	label.add_theme_stylebox_override("normal", box)
	return label


func _build_commands() -> PanelContainer:
	var panel := VfWidgets.card(Color("#0c2133e6"))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	_skills_flow = HFlowContainer.new()
	_skills_flow.add_theme_constant_override("h_separation", 6)
	_skills_flow.add_theme_constant_override("v_separation", 6)
	box.add_child(_skills_flow)
	var actions := HFlowContainer.new()
	_actions_flow = actions
	actions.add_theme_constant_override("h_separation", 6)
	actions.add_theme_constant_override("v_separation", 6)
	var quick := _command_button("Serang Cepat (B)", "battle_quick")
	quick.pressed.connect(func() -> void: activate_command("quick"))
	actions.add_child(quick)
	var guard := _command_button("Tangkis (P)", "battle_guard")
	guard.pressed.connect(func() -> void: activate_command("guard"))
	actions.add_child(guard)
	var boost_down := _command_button("Boost -", "battle_boost_down")
	boost_down.pressed.connect(func() -> void: activate_command("down"))
	actions.add_child(boost_down)
	var boost_up := _command_button("Boost +", "battle_boost_up")
	boost_up.pressed.connect(func() -> void: activate_command("up"))
	actions.add_child(boost_up)
	box.add_child(actions)
	return panel


func _action_button(text: String, action_id: String, primary := false) -> Button:
	var button := VfWidgets.button(text, primary, 40)
	button.set_meta("vf_action", action_id)
	button.focus_mode = Control.FOCUS_ALL
	return button


func _command_button(text: String, action_id: String) -> Button:
	var button := _action_button(text, action_id)
	_command_buttons.append(button)
	return button


func _build_timing() -> PanelContainer:
	var panel := VfWidgets.card(Color("#101f2fe6"))
	panel.visible = false
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	_timing_prompt = VfWidgets.label("", 14, VfTheme.IVORY)
	_timing_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_timing_prompt)
	_timing_strip = TimingStrip.new()
	box.add_child(_timing_strip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_timing_button = _action_button("TEKAN (A)", "battle_timing", true)
	_timing_button.pressed.connect(func() -> void: activate_command("timing"))
	row.add_child(_timing_button)
	_parry_button = _action_button("Parry (P)", "battle_parry")
	_parry_button.pressed.connect(func() -> void: activate_command("parry"))
	row.add_child(_parry_button)
	_dodge_button = _action_button("Elak (B)", "battle_dodge")
	_dodge_button.pressed.connect(func() -> void: activate_command("dodge"))
	row.add_child(_dodge_button)
	box.add_child(row)
	return panel


func _build_overlay() -> void:
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.visible = false
	add_child(_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.03, 0.06, 0.78)
	_overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var panel := VfWidgets.card(Color("#0c2133f5"))
	panel.custom_minimum_size = Vector2(360, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	_overlay_title = VfWidgets.heading("KEMENANGAN", 28)
	_overlay_title.add_theme_color_override("font_color", VfTheme.GOLD)
	_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_overlay_title)
	_overlay_body = VfWidgets.wrapped("", 15, VfTheme.IVORY)
	_overlay_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_overlay_body)
	_overlay_button = VfWidgets.button("Lanjut", true, 44)
	_overlay_button.set_meta("vf_action", "battle_continue")
	_overlay_button.pressed.connect(_on_overlay_continue)
	box.add_child(_overlay_button)


func _on_overlay_continue() -> void:
	AudioService.click()
	if _presentation_closed:
		return
	_presentation_closed = true
	var result := controller.last_result.duplicate(true)
	battle_finished.emit(result)
	if world_source == null:
		_presentation_closed = false
		start_demo()


# --- Refresh ------------------------------------------------------------

func _refresh(force := false) -> void:
	if state == null:
		return
	_foe_label.text = state.foe_name()
	_weak_label.text = "Lemah: " + BattleRules.weakness_text(state.weak, state.revealed)
	_enemy_hp_bar.max_value = maxi(state.enemy_max, 1)
	_enemy_hp_bar.value = maxi(state.enemy_hp, 0)
	_enemy_hp_label.text = "HP %d/%d" % [maxi(state.enemy_hp, 0), state.enemy_max]
	_update_break_pips()
	_ap_label.text = "AP %d" % state.ap
	_bp_label.text = "BP %d" % state.bp
	_boost_label.text = "Boost x%d" % state.boost
	_turn_label.text = _order_text()
	_update_party()
	_update_skills(force)
	_update_action_buttons()
	_message.text = state.message
	_update_timing()
	_hint.visible = size.y >= 480


func _update_break_pips() -> void:
	if _break_pips.is_empty():
		for i in BattleRules.BREAK_MAX:
			var pip := ColorRect.new()
			pip.custom_minimum_size = Vector2(14, 5)
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_break_row.add_child(pip)
			_break_pips.append(pip)
	for i in _break_pips.size():
		var pip: ColorRect = _break_pips[i]
		pip.color = VfTheme.GOLD if i < state.break_gauge else Color("#d8b47855")
	_break_word.text = "BREAK!" if state.break_recovery else ""


func _order_text() -> String:
	var names: Array[String] = []
	for entry in state.order.slice(state.turn):
		if int(entry) == TurnScheduler.ENEMY:
			names.append(state.foe_name())
		else:
			names.append(state.allies[int(entry)].name)
	return "Giliran: " + "  >  ".join(names.slice(0, 4))


func _update_party() -> void:
	var acting := state.active_ally()
	for i in mini(_party_cards.size(), state.allies.size()):
		var ally = state.allies[i]
		var bar: ProgressBar = _party_hp_bars[i]
		bar.max_value = maxi(ally.max_hp, 1)
		bar.value = ally.hp
		var label: Label = _party_hp_labels[i]
		label.text = "%d/%d%s" % [ally.hp, ally.max_hp, " · KO" if ally.downed else ""]
		var card: PanelContainer = _party_cards[i]
		var border := VfTheme.TEAL if i == acting else VfTheme.BORDER_SOFT
		var fill := Color("#123047dd") if i == acting else Color("#0c2133cc")
		var style := card.get_theme_stylebox("panel") as StyleBoxFlat
		if style != null:
			style.bg_color = fill
			style.border_color = border
			style.border_width_left = 3 if i == acting else 1
		card.modulate = Color(0.55, 0.55, 0.55, 1.0) if ally.downed else Color.WHITE


func _update_skills(force: bool) -> void:
	var actor := state.active_ally()
	var skills: Array = state.skills_for(actor) if actor >= 0 else []
	var signature_parts: Array[String] = [str(actor), str(state.phase)]
	for skill in skills:
		signature_parts.append("%s:%d:%d" % [skill.name, skill.cost, skill.kind])
	var signature := "|".join(signature_parts)
	if force or signature != _last_skill_signature:
		_last_skill_signature = signature
		for button in _skill_buttons:
			_skills_flow.remove_child(button)
			button.queue_free()
		_skill_buttons.clear()
		for i in skills.size():
			var skill = skills[i]
			var button := VfWidgets.button("%s · %d AP" % [skill.name, skill.cost], false, 30 if size.y < 500 else 38)
			button.set_meta("vf_action", "battle_skill_%d" % i)
			button.focus_mode = Control.FOCUS_ALL
			var index := i
			button.pressed.connect(func() -> void: activate_command("skill:%d" % index))
			_skills_flow.add_child(button)
			_skill_buttons.append(button)
	for i in _skill_buttons.size():
		var button: Button = _skill_buttons[i]
		button.disabled = i >= skills.size() or int(skills[i].cost) > state.ap
		var selected := i == state.menu
		button.button_pressed = selected
		if selected:
			button.add_theme_stylebox_override("normal", VfTheme.button_box(VfTheme.TEAL_WASH, VfTheme.TEAL))
		else:
			button.add_theme_stylebox_override("normal", VfTheme.button_box(Color("#0d2233"), VfTheme.BORDER_SOFT))


func _update_action_buttons() -> void:
	var can_act := state.phase == CombatTypes.Phase.MENU
	for button in _command_buttons:
		(button as Button).disabled = not can_act


func _update_timing() -> void:
	var timing_phase := state.phase == CombatTypes.Phase.PLAYER_PREP \
		or state.phase == CombatTypes.Phase.ENEMY_WINDUP
	_timing_panel.visible = timing_phase
	_command_panel.visible = not timing_phase
	if not timing_phase:
		return
	if state.phase == CombatTypes.Phase.PLAYER_PREP:
		_timing_strip.configure(BattleRules.STRIKE_TIME,
			BattleRules.ASSIST_STRIKE_MIN if state.timing_assist_enabled else BattleRules.STRIKE_WINDOW_MIN,
			BattleRules.ASSIST_STRIKE_MAX if state.timing_assist_enabled else BattleRules.STRIKE_WINDOW_MAX,
			VfTheme.GOLD)
		_timing_strip.set_value(state.timer)
		_timing_prompt.text = "Timing! Tekan A / Spasi saat indikator di jendela emas." if state.strike_timing == null \
			else ("Timing tepat!" if state.strike_timing == true else "Timing meleset - serangan normal.")
		_timing_button.visible = true
		_parry_button.visible = false
		_dodge_button.visible = false
	else:
		_timing_strip.configure(45, 0, state.parry_window(), VfTheme.DANGER)
		_timing_strip.set_secondary(0, state.dodge_window(), VfTheme.GOLD)
		_timing_strip.set_value(state.timer)
		var in_parry := state.timer <= state.parry_window()
		var in_dodge := state.timer <= state.dodge_window()
		match state.reaction:
			CombatTypes.Reaction.PARRY:
				_timing_prompt.text = "Parry siap!"
			CombatTypes.Reaction.DODGE:
				_timing_prompt.text = "Elak siap!"
			CombatTypes.Reaction.MISS:
				_timing_prompt.text = "Terlalu cepat!"
			_:
				if in_parry:
					_timing_prompt.text = "SEKARANG · P: Parry / B: Elak"
				elif in_dodge:
					_timing_prompt.text = "B: Elak sekarang · tunggu kilat untuk P"
				else:
					_timing_prompt.text = "Bersiap · B: Elak / P: Parry"
		_timing_button.visible = false
		_parry_button.visible = true
		_dodge_button.visible = true
		_parry_button.disabled = state.reaction != CombatTypes.Reaction.PENDING
		_dodge_button.disabled = state.reaction != CombatTypes.Reaction.PENDING


func _show_overlay() -> void:
	if _overlay.visible:
		return
	_overlay.visible = true
	if state.outcome == "won":
		var reward: Dictionary = controller.last_reward
		_overlay_title.text = "KEMENANGAN"
		_overlay_title.add_theme_color_override("font_color", VfTheme.GOLD)
		var lines: Array[String] = ["%s dikalahkan." % state.foe_name()]
		if not reward.is_empty():
			lines.append("+%d koin · +%d JP" % [int(reward.get("coins", 0)), int(reward.get("jp", 0))])
		_overlay_body.text = "\n".join(lines)
		_overlay_button.text = "Lanjut"
	else:
		_overlay_title.text = "PARTY PINGSAN"
		_overlay_title.add_theme_color_override("font_color", VfTheme.DANGER)
		_overlay_body.text = "Seluruh regu tumbang. HP dipulihkan di pintu masuk wilayah."
		_overlay_button.text = "Kembali ke wilayah" if world_source != null else "Pulih & Ulangi"
	_overlay_button.grab_focus()


func _hide_overlay() -> void:
	if _overlay != null:
		_overlay.visible = false


func _apply_responsive() -> void:
	if _margin == null:
		return
	var compact := size.x < 680 or size.y < 460
	var short := size.y < 500
	var margin := 12 if compact else 22
	_margin.add_theme_constant_override("margin_left", margin)
	_margin.add_theme_constant_override("margin_right", margin)
	_margin.add_theme_constant_override("margin_top", 8 if compact else 16)
	_margin.add_theme_constant_override("margin_bottom", 8 if compact else 16)
	if _column != null:
		_column.add_theme_constant_override("separation", 4 if short else 8)
	if _hint != null:
		_hint.visible = size.y >= 480
	if _foe_label != null:
		_foe_label.add_theme_font_size_override("font_size", 18 if compact else 22)
	if _hp_box != null:
		_hp_box.custom_minimum_size = Vector2(130, 0) if compact else Vector2(210, 0)
	if _lower_deck != null:
		_lower_deck.vertical = size.x < 680
	if _resources_layout != null:
		_resources_layout.vertical = size.x < 680
	if _party_grid != null:
		_party_grid.columns = 2
	if _turn_label != null:
		_turn_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_turn_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if arena != null:
		arena.custom_minimum_size = Vector2(0, 88 if short else 150)
	for portrait in _party_portraits:
		(portrait as TextureRect).visible = not compact
	for role_label in _role_labels:
		(role_label as Label).visible = not compact
	for hp_label in _party_hp_labels:
		(hp_label as Label).visible = not short
	for button in _command_buttons:
		(button as Button).custom_minimum_size = Vector2(0, 32 if short else 40)
	for button in _skill_buttons:
		(button as Button).custom_minimum_size = Vector2(0, 30 if short else 38)
	if _message != null:
		_message.add_theme_font_size_override("font_size", 12 if short else 14)
		_message.custom_minimum_size = Vector2(0, 14 if short else 20)
	if _command_panel != null:
		var box := VfTheme.panel_box(Color("#0c2133e6"))
		if short:
			box.content_margin_top = 6
			box.content_margin_bottom = 6
			box.content_margin_left = 10
			box.content_margin_right = 10
		_command_panel.add_theme_stylebox_override("panel", box)
	if _timing_panel != null:
		var tbox := VfTheme.panel_box(Color("#101f2fe6"))
		if short:
			tbox.content_margin_top = 6
			tbox.content_margin_bottom = 6
		_timing_panel.add_theme_stylebox_override("panel", tbox)

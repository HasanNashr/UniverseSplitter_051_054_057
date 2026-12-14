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
##
## The stable skeleton (layers, panels, labels, containers, static styling)
## lives in res://scenes/battle/BattleScene.tscn. This script binds it with
## get_node and keeps only runtime-driven parts in code: enemy/ally placement,
## animation, damage numbers, timing strip drawing, effects, break pips, skill
## buttons, responsive layout and every state-fed value.

signal battle_finished(result: Dictionary)

const PARTY_NAMES := ["Vektor", "Lina", "Bram", "Sari"]
const PARTY_ROLES := ["Penebas", "Penyihir", "Penjaga", "Penyembuh"]
const HINT_TEXT := "Enter: pilih · B: serang cepat · P: tangkis · Atas/Bawah: boost · Kiri/Kanan: skill · Klik/sentuh tombol"
const V2_SETTING := "vector_flow/use_battle_v2"
const V2_SCENE := "res://scenes/battle/v2/BattleInterfaceV2.tscn"

# --- Editable tuning (inspector) -----------------------------------------

@export_group("Battle clock")
## Fixed combat tick length in seconds and the per-frame catch-up cap.
@export var tick_seconds := 1.0 / 60.0
@export var max_ticks_per_frame := 5

@export_group("Demo encounter")
## Default encounter used by the standalone scene and the Web smoke build.
@export var demo_kind := 4
@export var demo_hp := 120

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
## Last battle phase that already spawned its one-shot combat effect.
var _last_vfx_phase := -1

var _foe_label: Label
var _weak_label: Label
var _enemy_hp_bar: ProgressBar
var _enemy_hp_label: Label
var _stance_label: Label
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
var _interface_v2: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = VfTheme.load_theme()
	_bind_ui()
	_wire_ui()
	if ProjectSettings.get_setting(V2_SETTING, false):
		_mount_interface_v2()
	_sync_battle_scale()
	get_window().size_changed.connect(_sync_battle_scale)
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


func _mount_interface_v2() -> void:
	var presentation := load(V2_SCENE) as PackedScene
	if presentation == null:
		return
	_interface_v2 = presentation.instantiate() as Control
	# The V2 interface owns its own margins and HUD geometry; it must cover the
	# whole battle root so the battlefield is full-bleed instead of inset by the
	# legacy Margin container.
	add_child(_interface_v2)
	_interface_v2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_interface_v2.command_requested.connect(activate_command)
	_interface_v2.continued.connect(_on_overlay_continue)
	var backdrop := arena.get_node_or_null("BattleBackground") as BattleBackground
	if backdrop != null:
		backdrop.registered_landscape = true
	_interface_v2.mount(arena, _timing_panel)
	arena.apply_reduced_motion(VfTheme.session_reduced_motion)
	for legacy in ["Header", "Resources", "LowerDeck", "Hint"]:
		_column.get_node(legacy).hide()
	if world_source != null:
		world_source.battle_uses_ui_commands = true


func _sync_battle_scale() -> void:
	if _presentation_closed:
		return
	if _interface_v2 == null:
		VfTheme.sync_window_scale(get_window())
	elif get_window().content_scale_mode != Window.CONTENT_SCALE_MODE_DISABLED:
		var factor := VfTheme.responsive_scale_factor() * VfTheme.session_text_scale
		if not is_equal_approx(get_window().content_scale_factor, factor):
			get_window().content_scale_factor = factor


## Configure before the scene enters the tree; the field owns the combat clock.
func attach_world(source: Node, region: int) -> void:
	world_source = source
	world_region = region
	auto_tick = false


## Default encounter used by the standalone scene and the Web smoke build.
func start_demo() -> void:
	controller = BattleController.new()
	controller.start_enemy(demo_kind, demo_hp, demo_hp)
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
	if _accum > tick_seconds * max_ticks_per_frame:
		# No catch-up after a stalled tab: drop the backlog like the legacy engine.
		_accum = tick_seconds
	var ticks := 0
	while _accum >= tick_seconds and ticks < max_ticks_per_frame:
		_accum -= tick_seconds
		controller.tick(0 if _interface_v2 != null else _keyboard_mask())
		ticks += 1
	if ticks > 0:
		_after_step()


## Keyboard/gamepad action polling is authoritative, not focused button activation.
func _input(event: InputEvent) -> void:
	if state == null or state.ended:
		return
	if _interface_v2 != null:
		_handle_v2_timing_input(event)
		return
	if event is InputEventKey or event is InputEventJoypadButton:
		for action in ["ui_accept", "ui_up", "ui_down", "ui_left", "ui_right"]:
			if event.is_action(action):
				get_viewport().set_input_as_handled()
				return


func _handle_v2_timing_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	var key_event := event as InputEventKey
	var is_key := key_event != null
	var key := 0
	if key_event != null:
		key = key_event.physical_keycode if key_event.physical_keycode != 0 else key_event.keycode
	var command := _timing_command(
		state.phase,
		event.is_action_pressed("ui_accept"),
		is_key,
		key in [KEY_B, KEY_Q, KEY_X, KEY_J],
		key in [KEY_P, KEY_G],
	)
	if not command.is_empty():
		get_viewport().set_input_as_handled()
		activate_command(command)


func _timing_command(phase: int, accept_pressed: bool, is_key: bool, dodge_key: bool, parry_key: bool) -> String:
	if ClassDB.class_exists("VvBattleScene"):
		return ClassDB.class_call_static(
			"VvBattleScene", "timing_command", phase, accept_pressed, is_key, dodge_key, parry_key
		)
	return _gd_timing_command(phase, accept_pressed, is_key, dodge_key, parry_key)


func _gd_timing_command(phase: int, accept_pressed: bool, is_key: bool, dodge_key: bool, parry_key: bool) -> String:
	if phase == CombatTypes.Phase.PLAYER_PREP and accept_pressed:
		return "timing"
	if phase == CombatTypes.Phase.ENEMY_WINDUP and is_key:
		if dodge_key:
			return "dodge"
		if parry_key:
			return "parry"
	return ""


func _keyboard_mask() -> int:
	if ClassDB.class_exists("VvBattleScene"):
		return ClassDB.class_call_static("VvBattleScene", "keyboard_mask")
	return _gd_keyboard_mask()


func _gd_keyboard_mask() -> int:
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
	_spawn_combat_vfx()
	_publish_qa_state()
	if state.ended:
		_show_overlay()


## One-shot Vol.3 effect when an action animation starts. The effect is chosen
## from the real SkillKind the engine resolved (no invented elements) and is
## skipped entirely under reduced motion. Presentation only: it never touches
## battle state.
func _spawn_combat_vfx() -> void:
	var phase := state.phase
	if phase == _last_vfx_phase:
		return
	_last_vfx_phase = phase
	if arena.effects_reduced():
		return
	var effect := ""
	var at := Vector2.ZERO
	if phase == CombatTypes.Phase.PLAYER_ANIM:
		effect = _effect_for(state.effect)
		at = arena.enemy_feet()
	elif phase == CombatTypes.Phase.ENEMY_ANIM:
		effect = _effect_for(state.effect)
		at = arena.hero_feet(state.active_ally())
	if effect == "":
		return
	var host := arena.get_node_or_null("CombatVfx") as Node2D
	var packed := load("res://scenes/vfx/VfxStrip.tscn") as PackedScene
	if host == null or packed == null:
		return
	var strip := packed.instantiate() as VfxStrip
	if strip == null:
		return
	strip.effect_id = StringName(effect)
	strip.position = at
	# Above the arena art and clearly larger than one logical pixel: the strips
	# are 64x64, so 2x reads at the battle's sprite scale.
	strip.z_index = 5
	strip.scale = Vector2(2, 2)
	host.add_child(strip)


## SkillKind -> supplied effect. Only the four kinds the engine actually has
## are mapped; elemental strips stay staged until the game has elements.
func _effect_for(kind: int) -> String:
	if ClassDB.class_exists("VvBattleScene"):
		return ClassDB.class_call_static("VvBattleScene", "effect_for", kind)
	return _gd_effect_for(kind)


func _gd_effect_for(kind: int) -> String:
	match kind:
		CombatTypes.SkillKind.HEAVY:
			return "vfx_impact"
		CombatTypes.SkillKind.HEAL:
			return "vfx_healing"
		CombatTypes.SkillKind.GUARD:
			return "vfx_shield"
		_:
			return "vfx_crystal_slash"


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


# --- Scene binding ------------------------------------------------------

## Resolve the editable skeleton from BattleScene.tscn. A node the scene does
## not provide (standalone BattleScene.new()) is built by its factory instead,
## so the script never depends on a particular .tscn being present.
func _bind_ui() -> void:
	var background := _ensure(self, "Background", _make_background)
	if background.get_index() != 0:
		move_child(background, 0)
	_margin = _ensure(self, "Margin", _make_margin) as MarginContainer
	_column = _ensure(_margin, "Column", _make_column) as VBoxContainer
	_bind_header()
	arena = _ensure(_column, "Arena", _make_arena) as BattleArena
	_bind_resources()
	_lower_deck = _ensure(_column, "LowerDeck", _make_lower_deck) as BoxContainer
	_bind_command_deck()
	_bind_party()
	_hint = _ensure(_column, "Hint", _make_hint) as Label
	_bind_overlay()


func _ensure(parent: Node, node_name: String, factory: Callable) -> Node:
	var existing := parent.get_node_or_null(node_name)
	if existing != null:
		return existing
	var created: Node = factory.call()
	created.name = node_name
	parent.add_child(created)
	return created


func _wire_ui() -> void:
	var commands := ["quick", "guard", "down", "up"]
	for i in mini(_command_buttons.size(), commands.size()):
		var command: String = commands[i]
		_connect_command(_command_buttons[i] as Button, command)
	_connect_command(_timing_button, "timing")
	_connect_command(_parry_button, "parry")
	_connect_command(_dodge_button, "dodge")
	_overlay_button.pressed.connect(_on_overlay_continue)


func _connect_command(button: Button, command: String) -> void:
	button.pressed.connect(func() -> void: activate_command(command))


# --- Scene factories (fallback when the .tscn does not provide a node) ---

func _make_background() -> ColorRect:
	var background := ColorRect.new()
	background.color = VfTheme.NAVY
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return background


func _make_margin() -> MarginContainer:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	return margin


func _make_column() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	return column


func _make_header() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	return row


func _make_foe_box() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 2)
	return box


func _make_eyebrow() -> Label:
	return VfWidgets.eyebrow("Pertarungan")


func _make_foe_name() -> Label:
	var label := VfWidgets.heading("Penjaga Prisma", 22)
	label.add_theme_color_override("font_color", VfTheme.GOLD)
	return label


func _make_meta() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	return row


func _make_weak() -> Label:
	return VfWidgets.muted("Lemah: ?", 12)


## Bab 5: shows x(1), x(2), ... of the Markov stance chain next to the foe.
func _make_stance() -> Label:
	var label := VfWidgets.label("", 12, VfTheme.TEAL)
	label.tooltip_text = "Peluang aksi lawan pada giliran berikutnya (rantai Markov)."
	return label


func _make_break_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	return row


func _make_break_word() -> Label:
	return VfWidgets.label("", 12, VfTheme.GOLD)


func _make_hp_box() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(210, 0)
	box.size_flags_horizontal = Control.SIZE_SHRINK_END
	box.add_theme_constant_override("separation", 4)
	return box


func _make_enemy_hp_label() -> Label:
	var label := VfWidgets.muted("HP 120/120", 12)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return label


func _make_enemy_hp_bar() -> ProgressBar:
	return VfWidgets.hp_bar(120, 120, VfTheme.GOLD, 9)


func _make_arena() -> BattleArena:
	var node := BattleArena.new()
	node.size_flags_vertical = Control.SIZE_EXPAND_FILL
	node.custom_minimum_size = Vector2(0, 96)
	return node


func _make_resources() -> BoxContainer:
	var box := BoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	return box


func _make_chips() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_theme_constant_override("separation", 8)
	return row


func _make_ap_chip() -> Label:
	return _chip("AP 3", VfTheme.TEAL)


func _make_bp_chip() -> Label:
	return _chip("BP 1", VfTheme.GOLD)


func _make_boost_chip() -> Label:
	return _chip("Boost x0", VfTheme.IVORY)


func _make_turn_label() -> Label:
	var label := VfWidgets.muted("", 12)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _make_lower_deck() -> BoxContainer:
	var deck := BoxContainer.new()
	deck.add_theme_constant_override("separation", 8)
	return deck


func _make_command_deck() -> VBoxContainer:
	var deck := VBoxContainer.new()
	deck.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck.size_flags_stretch_ratio = 1.12
	deck.add_theme_constant_override("separation", 4)
	return deck


func _make_command_panel() -> PanelContainer:
	return VfWidgets.card(Color("#0c2133e6"))


func _make_command_box() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	return box


func _make_action_flow() -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	return flow


func _make_timing_panel() -> PanelContainer:
	var panel := VfWidgets.card(Color("#101f2fe6"))
	panel.visible = false
	return panel


func _make_timing_box() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	return box


func _make_timing_strip() -> TimingStrip:
	return TimingStrip.new()


func _make_timing_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	return row


func _make_message() -> Label:
	var label := VfWidgets.wrapped("", 14, VfTheme.IVORY)
	label.custom_minimum_size = Vector2(0, 20)
	return label


func _make_party_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	return grid


func _make_party_card() -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := VfTheme.panel_box(Color("#0c2133cc"))
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	card.add_theme_stylebox_override("panel", style)
	return card


func _make_party_box() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	return box


func _make_party_head() -> HBoxContainer:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	return head


func _make_portrait() -> TextureRect:
	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(30, 30)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return portrait


func _make_name_box() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	return box


func _make_hint() -> Label:
	var label := VfWidgets.muted(HINT_TEXT, 11)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _make_overlay() -> Control:
	var overlay := Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	return overlay


func _make_dim() -> ColorRect:
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.03, 0.06, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return dim


func _make_center() -> CenterContainer:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return center


func _make_overlay_panel() -> PanelContainer:
	var panel := VfWidgets.card(Color("#0c2133f5"))
	panel.custom_minimum_size = Vector2(360, 0)
	return panel


func _make_overlay_box() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	return box


# --- Bound sections -----------------------------------------------------

func _bind_header() -> void:
	var header := _ensure(_column, "Header", _make_header) as HBoxContainer
	var foe_box := _ensure(header, "Foe", _make_foe_box) as VBoxContainer
	_ensure(foe_box, "Eyebrow", _make_eyebrow)
	_foe_label = _ensure(foe_box, "FoeName", _make_foe_name) as Label
	var meta := _ensure(foe_box, "Meta", _make_meta) as HBoxContainer
	_weak_label = _ensure(meta, "Weak", _make_weak) as Label
	_stance_label = _ensure(meta, "StanceOdds", _make_stance) as Label
	_break_row = _ensure(meta, "BreakRow", _make_break_row) as HBoxContainer
	_break_word = _ensure(meta, "BreakWord", _make_break_word) as Label
	_hp_box = _ensure(header, "Hp", _make_hp_box) as VBoxContainer
	_enemy_hp_label = _ensure(_hp_box, "EnemyHpLabel", _make_enemy_hp_label) as Label
	_enemy_hp_bar = _ensure(_hp_box, "EnemyHpBar", _make_enemy_hp_bar) as ProgressBar


func _bind_resources() -> void:
	_resources_layout = _ensure(_column, "Resources", _make_resources) as BoxContainer
	var chips := _ensure(_resources_layout, "Chips", _make_chips) as HBoxContainer
	_ap_label = _ensure(chips, "ApChip", _make_ap_chip) as Label
	_bp_label = _ensure(chips, "BpChip", _make_bp_chip) as Label
	_boost_label = _ensure(chips, "BoostChip", _make_boost_chip) as Label
	_turn_label = _ensure(_resources_layout, "TurnLabel", _make_turn_label) as Label


func _bind_command_deck() -> void:
	var deck := _ensure(_lower_deck, "CommandDeck", _make_command_deck) as VBoxContainer
	_command_panel = _ensure(deck, "CommandPanel", _make_command_panel) as PanelContainer
	var command_box := _ensure(_command_panel, "CommandBox", _make_command_box) as VBoxContainer
	_skills_flow = _ensure(command_box, "SkillsFlow", _make_action_flow) as HFlowContainer
	_actions_flow = _ensure(command_box, "ActionsFlow", _make_action_flow) as HFlowContainer
	_command_buttons.clear()
	_command_buttons.append(_ensure_button(_actions_flow, "QuickButton", "Serang Cepat (B)", false, 40.0, "battle_quick"))
	_command_buttons.append(_ensure_button(_actions_flow, "GuardButton", "Tangkis (P)", false, 40.0, "battle_guard"))
	_command_buttons.append(_ensure_button(_actions_flow, "BoostDownButton", "Boost -", false, 40.0, "battle_boost_down"))
	_command_buttons.append(_ensure_button(_actions_flow, "BoostUpButton", "Boost +", false, 40.0, "battle_boost_up"))
	_timing_panel = _ensure(deck, "TimingPanel", _make_timing_panel) as PanelContainer
	var timing_box := _ensure(_timing_panel, "TimingBox", _make_timing_box) as VBoxContainer
	_timing_prompt = _ensure_label(timing_box, "TimingPrompt", "", 14, VfTheme.IVORY, HORIZONTAL_ALIGNMENT_LEFT, true)
	_timing_strip = _ensure(timing_box, "TimingStrip", _make_timing_strip) as TimingStrip
	var timing_row := _ensure(timing_box, "TimingRow", _make_timing_row) as HBoxContainer
	_timing_button = _ensure_button(timing_row, "TimingButton", "TEKAN (A)", true, 40.0, "battle_timing")
	_parry_button = _ensure_button(timing_row, "ParryButton", "Parry (P)", false, 40.0, "battle_parry")
	_dodge_button = _ensure_button(timing_row, "DodgeButton", "Elak (B)", false, 40.0, "battle_dodge")
	_message = _ensure(deck, "Message", _make_message) as Label


func _bind_party() -> void:
	_party_grid = _ensure(_lower_deck, "Party", _make_party_grid) as GridContainer
	_party_cards.clear()
	_party_hp_bars.clear()
	_party_hp_labels.clear()
	_party_portraits.clear()
	_role_labels.clear()
	for i in 4:
		var index := i
		var member_name: String = PARTY_NAMES[index]
		var member_role: String = PARTY_ROLES[index]
		var card := _ensure(_party_grid, "Card%d" % index, _make_party_card) as PanelContainer
		_party_cards.append(card)
		var box := _ensure(card, "Box", _make_party_box) as VBoxContainer
		var head := _ensure(box, "Head", _make_party_head) as HBoxContainer
		var portrait := _ensure(head, "Portrait", _make_portrait) as TextureRect
		# Portraits are mixed SVG/PNG (Sari's is PNG since her revision 2), so
		# resolve the extension instead of assuming SVG.
		var portrait_path := ""
		for ext in ["svg", "png"]:
			var candidate := "res://assets/ui/portraits/%s.%s" % [member_name.to_lower(), ext]
			if ResourceLoader.exists(candidate):
				portrait_path = candidate
				break
		if portrait_path != "":
			portrait.texture = load(portrait_path)
		_party_portraits.append(portrait)
		var name_box := _ensure(head, "NameBox", _make_name_box) as VBoxContainer
		var name_label := _ensure_label(name_box, "MemberName", member_name, 13, VfTheme.IVORY)
		name_label.add_theme_color_override("font_color", VfTheme.accent_for(index).lightened(0.25))
		_role_labels.append(_ensure_label(name_box, "Role", member_role, 9, VfTheme.MUTED))
		var bar := _ensure(box, "HpBar", _make_party_bar.bind(index)) as ProgressBar
		_party_hp_bars.append(bar)
		_party_hp_labels.append(_ensure_label(box, "HpLabel", "90/90", 10, VfTheme.MUTED, HORIZONTAL_ALIGNMENT_RIGHT))


func _bind_overlay() -> void:
	_overlay = _ensure(self, "Overlay", _make_overlay) as Control
	_ensure(_overlay, "Dim", _make_dim)
	var center := _ensure(_overlay, "Center", _make_center) as CenterContainer
	var panel := _ensure(center, "Panel", _make_overlay_panel) as PanelContainer
	var box := _ensure(panel, "Box", _make_overlay_box) as VBoxContainer
	_overlay_title = _ensure_label(box, "OverlayTitle", "KEMENANGAN", 28, VfTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_overlay_body = _ensure_label(box, "OverlayBody", "", 15, VfTheme.IVORY, HORIZONTAL_ALIGNMENT_CENTER, true)
	_overlay_button = _ensure_button(box, "OverlayButton", "Lanjut", true, 44.0, "battle_continue")


# --- Small factories ----------------------------------------------------

func _ensure_label(parent: Node, node_name: String, text: String, font_size: int, color: Color,
		align: int = HORIZONTAL_ALIGNMENT_LEFT, wrap := false) -> Label:
	return _ensure(parent, node_name, _make_label.bind(text, font_size, color, align, wrap)) as Label


func _make_label(text: String, font_size: int, color: Color, align: int, wrap: bool) -> Label:
	var label := VfWidgets.label(text, font_size, color, align)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _ensure_button(parent: Node, node_name: String, text: String, primary := false,
		min_height := 40.0, action := "") -> Button:
	return _ensure(parent, node_name, _make_button.bind(text, primary, min_height, action)) as Button


func _make_button(text: String, primary: bool, min_height: float, action: String) -> Button:
	var button := VfWidgets.button(text, primary, min_height)
	if action != "":
		button.set_meta("vf_action", action)
	return button


func _make_party_bar(index: int) -> ProgressBar:
	return VfWidgets.hp_bar(90, 90, VfTheme.accent_for(index), 5)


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
	if _interface_v2 != null:
		_update_timing()
		_interface_v2.refresh(state)
		return
	_foe_label.text = state.foe_name()
	_weak_label.text = "Lemah: " + BattleRules.weakness_text(state.weak, state.revealed)
	_enemy_hp_bar.max_value = maxi(state.enemy_max, 1)
	_enemy_hp_bar.value = maxi(state.enemy_hp, 0)
	_enemy_hp_label.text = "HP %d/%d" % [maxi(state.enemy_hp, 0), state.enemy_max]
	_update_break_pips()
	_update_stance_label()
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


## Bab 5: show the next stance probabilities of the Markov chain. Hidden when
## the chain is off (standalone/legacy battles) so the legacy layout is intact.
func _update_stance_label() -> void:
	if _stance_label == null:
		return
	if not state.markov_enabled:
		_stance_label.visible = false
		_stance_label.text = ""
		return
	var odds: Dictionary = state.stance_odds()
	var attack := float(odds.get("attack", 1.0))
	var defend := float(odds.get("defend", 0.0))
	_stance_label.visible = true
	if ClassDB.class_exists("VvBattleScene"):
		_stance_label.text = ClassDB.class_call_static("VvBattleScene", "stance_text", attack, defend)
	else:
		_stance_label.text = _gd_stance_text(attack, defend)


func _gd_stance_text(attack: float, defend: float) -> String:
	return "Serang %.0f%% / Bertahan %.0f%%" % [
		attack * 100.0, defend * 100.0,
	]


func _order_text() -> String:
	if ClassDB.class_exists("VvBattleScene"):
		var ally_names: Array = []
		for ally in state.allies:
			ally_names.append(ally.name)
		return ClassDB.class_call_static(
			"VvBattleScene", "order_text", state.order, state.turn, state.foe_name(), ally_names
		)
	return _gd_order_text()


func _gd_order_text() -> String:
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
		label.text = _party_hp_text(ally.hp, ally.max_hp, ally.downed)
		var card: PanelContainer = _party_cards[i]
		var border := VfTheme.TEAL if i == acting else VfTheme.BORDER_SOFT
		var fill := Color("#123047dd") if i == acting else Color("#0c2133cc")
		var style := card.get_theme_stylebox("panel") as StyleBoxFlat
		if style != null:
			style.bg_color = fill
			style.border_color = border
			style.border_width_left = 3 if i == acting else 1
		card.modulate = Color(0.55, 0.55, 0.55, 1.0) if ally.downed else Color.WHITE


func _party_hp_text(hp: int, max_hp: int, downed: bool) -> String:
	if ClassDB.class_exists("VvBattleScene"):
		return ClassDB.class_call_static("VvBattleScene", "party_hp_text", hp, max_hp, downed)
	return _gd_party_hp_text(hp, max_hp, downed)


func _gd_party_hp_text(hp: int, max_hp: int, downed: bool) -> String:
	return "%d/%d%s" % [hp, max_hp, " · KO" if downed else ""]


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
	if _interface_v2 != null:
		_interface_v2.show_result(state, controller.last_reward, world_source != null)
		return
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
	if _interface_v2 != null:
		_interface_v2.hide_result()
	if _overlay != null:
		_overlay.visible = false


func _apply_responsive() -> void:
	if _margin == null:
		return
	if _interface_v2 != null:
		return
	var metrics: Dictionary = _responsive_metrics()
	var short: bool = metrics["short"]
	_margin.add_theme_constant_override("margin_left", metrics["margin"])
	_margin.add_theme_constant_override("margin_right", metrics["margin"])
	_margin.add_theme_constant_override("margin_top", metrics["margin_vertical"])
	_margin.add_theme_constant_override("margin_bottom", metrics["margin_vertical"])
	if _column != null:
		_column.add_theme_constant_override("separation", metrics["separation"])
	if _hint != null:
		_hint.visible = metrics["hint_visible"]
	if _foe_label != null:
		_foe_label.add_theme_font_size_override("font_size", metrics["foe_font"])
	if _hp_box != null:
		_hp_box.custom_minimum_size = Vector2(int(metrics["hp_width"]), 0)
	if _lower_deck != null:
		_lower_deck.vertical = metrics["lower_vertical"]
	if _resources_layout != null:
		_resources_layout.vertical = metrics["resources_vertical"]
	if _party_grid != null:
		_party_grid.columns = int(metrics["party_columns"])
	if _turn_label != null:
		_turn_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_turn_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if arena != null:
		arena.custom_minimum_size = Vector2(0, int(metrics["arena_height"]))
	for portrait in _party_portraits:
		(portrait as TextureRect).visible = metrics["portrait_visible"]
	for role_label in _role_labels:
		(role_label as Label).visible = metrics["role_visible"]
	for hp_label in _party_hp_labels:
		(hp_label as Label).visible = metrics["hp_label_visible"]
	for button in _command_buttons:
		(button as Button).custom_minimum_size = Vector2(0, int(metrics["command_button_height"]))
	for button in _skill_buttons:
		(button as Button).custom_minimum_size = Vector2(0, int(metrics["skill_button_height"]))
	if _message != null:
		_message.add_theme_font_size_override("font_size", metrics["message_font"])
		_message.custom_minimum_size = Vector2(0, int(metrics["message_height"]))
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


func _responsive_metrics() -> Dictionary:
	if ClassDB.class_exists("VvBattleScene"):
		return ClassDB.class_call_static("VvBattleScene", "responsive_metrics", size)
	return _gd_responsive_metrics()


func _gd_responsive_metrics() -> Dictionary:
	var compact := size.x < 680 or size.y < 460
	var short := size.y < 500
	return {
		"compact": compact,
		"short": short,
		"margin": 12 if compact else 22,
		"margin_vertical": 8 if compact else 16,
		"separation": 4 if short else 8,
		"hint_visible": size.y >= 480,
		"foe_font": 18 if compact else 22,
		"hp_width": 130 if compact else 210,
		"lower_vertical": size.x < 680,
		"resources_vertical": size.x < 680,
		"party_columns": 2,
		"arena_height": 88 if short else 150,
		"command_button_height": 32 if short else 40,
		"skill_button_height": 30 if short else 38,
		"message_font": 12 if short else 14,
		"message_height": 14 if short else 20,
		"portrait_visible": not compact,
		"role_visible": not compact,
		"hp_label_visible": not short,
		"panel_short": short,
	}

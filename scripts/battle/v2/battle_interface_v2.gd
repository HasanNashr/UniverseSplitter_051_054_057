extends Control
## Presentation adapter for the encounter already owned by BattleController.
##
## Port ke Rust (gdext): teks HUD, kartu hasil, dan aritmetika tata letak
## memakai VvBattleInterfaceV2 bila ekstensi dimuat; jika tidak, implementasi
## GDScript asli (_gd_). Sinyal, @export, @onready, dan API publik tetap di
## file ini.

const RustBridge = preload("res://core/rust_bridge.gd")

const RUST_CLASS := "VvBattleInterfaceV2"

signal command_requested(command: String)
signal continued

@export var stacked_width := 720.0
@export_group("Landscape HUD")
@export var hud_margin := 16.0
@export var actor_clearance := 18.0
@export var command_width := 224.0
@export var skill_width := 380.0
@export var skill_height := 290.0
@export var slim_landscape_height := 425.0
## Below this logical height the wide stage caps its foe detail lines so the
## panel cannot cover the party at large text scales.
@export var tight_height := 340.0

@onready var _arena_slot: Control = $Layout/ArenaSlot
@onready var _enemy_target: Button = $Layout/ArenaSlot/EnemyTarget
@onready var _ally_target: Label = $Layout/ArenaSlot/AllyTarget
@onready var _enemy: PanelContainer = $Layout/Enemy
@onready var _foe_name: Label = $Layout/Enemy/Details/FoeName
@onready var _hp: Label = $Layout/Enemy/Details/Vitals/Hp
@onready var _gauge: ProgressBar = $Layout/Enemy/Details/Vitals/Gauge
@onready var _intel: Label = $Layout/Enemy/Details/IntelRow/Intel
@onready var _break_badge: Label = $Layout/Enemy/Details/IntelRow/BreakBadge
@onready var _formation: Label = get_node_or_null("Layout/Enemy/Details/Formation")
@onready var _message: Label = $Layout/Message
@onready var _console_deck: Control = $Layout/ConsoleDeck
@onready var _commands: BattleCommandsV2 = $Layout/ConsoleDeck/Commands
@onready var _preview: Control = $Layout/ConsoleDeck/Preview
@onready var _timing_slot: Control = $Layout/TimingSlot
@onready var _turn_order: Control = $Layout/TurnOrder
@onready var _status: Control = $Layout/Status
@onready var _result: Control = $Result
@onready var _result_title: Label = $Result/Center/Card/Summary/Title
@onready var _result_detail: Label = $Result/Center/Card/Summary/Detail
@onready var _rewards: Label = $Result/Center/Card/Summary/Rewards
@onready var _continue_button: Button = $Result/Center/Card/Summary/Continue
@onready var _card: Control = $Result/Center/Card

var _arena: BattleArena
var _state: BattleState
var _selected_skill := -1
var _projected_ally := -1
var _target_tween: Tween
var _last_break := false
var _qa_snapshot_callback: JavaScriptObject
## Presentation-only battlefield camera. It transforms the arena slot (which
## also holds the target markers), never the HUD, and never touches combat
## geometry or BattleState.
var _camera_tween: Tween
var _camera_offset := Vector2.ZERO
var _camera_zoom := 1.0
var _last_phase := -1
var _last_enemy_hp_seen := -1
var _last_strike_timing: Variant = null
var _timing_tween: Tween
var _layout_pending := false


func _ready() -> void:
	# The preview is skill information: it scrolls with the skill rows instead
	# of taking fixed space away from the primary commands.
	_preview.reparent(_commands.preview_slot(), false)
	_commands.command_requested.connect(func(command: String) -> void: command_requested.emit(command))
	_commands.preview_changed.connect(_on_preview_changed)
	_commands.picker_changed.connect(_on_picker_changed)
	_continue_button.pressed.connect(func() -> void: continued.emit())
	_enemy_target.pressed.connect(_commands.confirm_selection)
	_arena_slot.resized.connect(_position_targets)
	_arena_slot.resized.connect(_queue_layout)
	_enemy.minimum_size_changed.connect(_queue_layout)
	_turn_order.minimum_size_changed.connect(_queue_layout)
	_status.minimum_size_changed.connect(_queue_layout)
	_commands.minimum_size_changed.connect(_queue_layout)
	_timing_slot.minimum_size_changed.connect(_queue_layout)
	resized.connect(_use_layout)
	_use_layout()
	if OS.has_feature("web") and OS.has_feature("qa_bridge"):
		_qa_snapshot_callback = JavaScriptBridge.create_callback(_qa_snapshot)
		JavaScriptBridge.get_interface("window").__vvBattleSnapshot = _qa_snapshot_callback


func _exit_tree() -> void:
	if _qa_snapshot_callback != null:
		JavaScriptBridge.get_interface("window").__vvBattleSnapshot = null


## Web QA only: publishes control rectangles so the browser harness can send
## real pointer input. Never installed without the qa_bridge feature.
func _qa_snapshot(_args: Array) -> void:
	if not (OS.has_feature("web") and OS.has_feature("qa_bridge")):
		return
	var controls := {
		"Quick": _commands.find_child("Quick", true, false),
		"Skills": _commands.find_child("Skills", true, false),
		"Guard": _commands.find_child("Guard", true, false),
		"Back": _commands.find_child("Back", true, false),
		"Confirm": _commands.find_child("Confirm", true, false),
		"EnemyTarget": _enemy_target,
		"Continue": _continue_button,
	}
	for index in _commands.skill_buttons().size():
		var skill_button: Button = _commands.skill_buttons()[index]
		if skill_button.visible:
			controls["Skill%d" % index] = skill_button
	var rects := {}
	for key in controls:
		var control := controls[key] as Control
		if control == null or not control.is_visible_in_tree():
			continue
		var rect := control.get_global_rect()
		rects[key] = [rect.position.x, rect.position.y, rect.end.x, rect.end.y]
	var vp := get_viewport().get_visible_rect().size
	var focus_owner: Control = get_viewport().gui_get_focus_owner()
	JavaScriptBridge.eval("window.__vvBattle = %s;" % JSON.stringify({
		"rects": rects,
		"vp": [vp.x, vp.y],
		"phase": CombatTypes.phase_name(_state.phase) if _state != null else "",
		"focus": str(focus_owner.name) if focus_owner != null else "",
		"result": _result.visible,
	}))


func mount(arena: BattleArena, timing_panel: PanelContainer) -> void:
	_arena = arena
	arena.reparent(_arena_slot, false)
	_arena_slot.move_child(arena, 0)
	arena.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Actor placement, ground plane, scale and the foe anchor are owned by the
	# per-background BattlefieldProfile assigned on the arena; only the shared
	# presentation styling is configured here.
	arena.integer_scale_snap = false
	arena.atmosphere_strength = 1.0
	arena.shadow_strength = 1.5
	arena.shadow_offset = 3.0
	arena.shadow_squash = 0.22
	arena.shadow_radius_scale = 1.0
	arena.hero_shadow_ratio = 0.44
	arena.enemy_shadow_ratio = 0.38
	timing_panel.reparent($Layout/TimingSlot, false)
	timing_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_queue_layout()
	_play_entrance()


func refresh(state: BattleState) -> void:
	if state != _state:
		_last_enemy_hp_seen = -1
		_queue_layout()
	_state = state
	var selecting := state.phase == CombatTypes.Phase.MENU and not state.ended
	_console_deck.visible = selecting
	_commands.refresh(state)
	_status.refresh(state)
	_turn_order.refresh(state)
	_foe_name.text = state.foe_name()
	if ClassDB.class_exists(RUST_CLASS):
		var hud: Dictionary = ClassDB.class_call_static(
			RUST_CLASS,
			"enemy_hud",
			state.enemy_hp,
			state.enemy_max,
			BattleRules.weakness_text(state.weak, state.revealed),
			state.burn,
			state.poison,
			state.break_recovery,
			state.break_gauge,
			BattleRules.BREAK_MAX,
			state.message,
			state.phase == CombatTypes.Phase.MENU)
		_hp.text = str(hud["hp_text"])
		_gauge.max_value = int(hud["gauge_max"])
		_gauge.value = int(hud["gauge_value"])
		_intel.text = str(hud["intel_text"])
		_break_badge.visible = bool(hud["break_visible"])
		_break_badge.text = str(hud["break_text"])
		_break_badge.modulate = hud["break_color"]
		_message.text = str(hud["message_text"])
		_message.visible = bool(hud["message_visible"])
	else:
		_gd_enemy_hud(state)
	_show_enemy_intent(state)
	var breaking := state.break_recovery
	if breaking and not _last_break:
		_flash_break()
	_last_break = breaking
	_cinematic_step(state)


func _show_enemy_intent(state: BattleState) -> void:
	if _formation != null:
		match state.enemy_formation():
			"brace":
				_formation.text = "Kuncup · Bakar memulihkan sumbu"
			"current":
				_formation.text = "Arus balik · Racun meredam arus"
			"vortex":
				_formation.text = "Fase 2 · Pusaran\nRacun atau Break meredam"
			_:
				_formation.text = ""
				if state.kind == 5 and not state.ended:
					var tuning: GameTuning = BattleRules.TUNING
					if tuning.vector_bonus_cap > 0:
						if state.phase_two:
							_formation.text = "Fase 2 · Pusaran teredam"
						else:
							_formation.text = "Fase 1 · Bangkit di 50%% HP (+%d)" % (state.enemy_max / 4)
		_formation.visible = not _formation.text.is_empty()
	if ((state.markov_enabled or state.kind == 5) and state.kind in [0, 1, 5]
			and state.phase == CombatTypes.Phase.ENEMY_WINDUP
			and state.target >= 0 and state.target < state.allies.size()):
		_message.text = "Menyerang %s · Siap elak atau parry" % state.allies[state.target].name


## Presentation sequencing driven by authoritative state changes only: no
## combat action is ever triggered from here.
func _cinematic_step(state: BattleState) -> void:
	if ClassDB.class_exists(RUST_CLASS):
		var plan: Dictionary = ClassDB.class_call_static(
			RUST_CLASS,
			"cinematic_camera",
			state.phase,
			_last_phase,
			CombatTypes.Phase.MENU,
			CombatTypes.Phase.PLAYER_PREP,
			CombatTypes.Phase.ENEMY_WINDUP,
			CombatTypes.Phase.WON,
			CombatTypes.Phase.LOST)
		if bool(plan["changed"]):
			_last_phase = state.phase
			if bool(plan["call"]):
				_camera_to(plan["offset"], float(plan["zoom"]), float(plan["duration"]))
		if _last_enemy_hp_seen >= 0 and state.enemy_hp < _last_enemy_hp_seen:
			_camera_impact()
		_last_enemy_hp_seen = state.enemy_hp
		if state.strike_timing != _last_strike_timing:
			_last_strike_timing = state.strike_timing
			if state.strike_timing != null:
				_flash_timing(state.strike_timing)
		return
	_gd_cinematic_step(state)


## Brief HUD/arena reveal, from the persistent battlefield rather than black.
func _play_entrance() -> void:
	if _reduced_motion():
		return
	_apply_camera_pose(Vector3(0, 0, 1.025))
	_camera_to(Vector2.ZERO, 1.0, 0.24)
	var reveal := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	for control: Control in [_enemy, _status, _turn_order]:
		control.modulate.a = 0.0
		reveal.tween_property(control, "modulate:a", 1.0, 0.18)


func _set_arena_pivot() -> void:
	var pivot := Vector2(0.5, 0.5)
	if _arena != null and _arena.profile != null:
		pivot = _arena.profile.camera_pivot
	_arena_slot.pivot_offset = _arena_slot.size * pivot


## Restrained camera: transform the arena slot only (its target markers move
## with it, so pointer/target mapping stays consistent). Never the HUD.
func _camera_to(offset: Vector2, zoom: float, duration := 0.28) -> void:
	_camera_offset = offset
	_camera_zoom = zoom
	_cancel_camera_tween()
	if _reduced_motion():
		_apply_camera_pose(Vector3(0, 0, 1))
		return
	var current := _camera_pose()
	var target := Vector3(offset.x, offset.y, zoom)
	if current.is_equal_approx(target):
		return
	_camera_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_camera_tween.tween_method(_apply_camera_pose, current, target, duration)


## Short overscan punch on a landed hit, then back to the framing.
func _camera_impact() -> void:
	if _reduced_motion():
		return
	_cancel_camera_tween()
	var initial := _camera_pose()
	if ClassDB.class_exists(RUST_CLASS):
		var poses: Dictionary = ClassDB.class_call_static(RUST_CLASS, "camera_impact_poses", initial, _camera_offset, _camera_zoom)
		_camera_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_camera_tween.tween_method(_apply_camera_pose, initial, poses["punch"], 0.07)
		_camera_tween.tween_method(_apply_camera_pose, poses["punch"], poses["settle"], 0.19)
		return
	_gd_camera_impact(initial)


func _cancel_camera_tween() -> void:
	if _camera_tween != null and _camera_tween.is_valid():
		_camera_tween.kill()


func _camera_pose() -> Vector3:
	return Vector3(_arena_slot.position.x, _arena_slot.position.y, _arena_slot.scale.x)


func _apply_camera_pose(pose: Vector3) -> void:
	_set_arena_pivot()
	if ClassDB.class_exists(RUST_CLASS):
		var model: Dictionary = ClassDB.class_call_static(RUST_CLASS, "camera_pose", pose, _arena_slot.size, _arena_slot.pivot_offset)
		_arena_slot.scale = model["scale"]
		_arena_slot.position = model["position"]
		return
	_gd_apply_camera_pose(pose)


func _reduced_motion() -> bool:
	return VfTheme.session_reduced_motion or VfMotion.prefers_reduced_motion()


## Colour-only feedback for the timing verdict; the prompt text carries it too.
func _flash_timing(success: bool) -> void:
	if _reduced_motion():
		return
	if _timing_tween != null and _timing_tween.is_valid():
		_timing_tween.kill()
	_timing_slot.modulate = Color(0.65, 1.0, 0.85) if success else Color(1.0, 0.62, 0.55)
	_timing_tween = create_tween()
	_timing_tween.tween_property(_timing_slot, "modulate", Color.WHITE, 0.4)


## Brief gold flash when Break starts; the intel text carries the state.
func _flash_break() -> void:
	if _reduced_motion():
		return
	_intel.modulate = Color(1.6, 1.25, 0.6)
	var tween := create_tween()
	tween.tween_property(_intel, "modulate", Color.WHITE, 0.6)


func show_result(state: BattleState, reward: Dictionary, in_world: bool) -> void:
	if _result.visible:
		return
	var won := state.outcome == "won"
	var model := _result_model(state, reward, in_world, won)
	_result_title.text = str(model["title"])
	_result_detail.text = str(model["detail"])
	_rewards.text = str(model["rewards_text"])
	_rewards.visible = bool(model["rewards_visible"])
	_continue_button.text = str(model["continue_text"])
	_result.show()
	_continue_button.grab_focus()
	if not _reduced_motion():
		_card.modulate.a = 0.0
		create_tween().tween_property(_card, "modulate:a", 1.0, 0.25)


func _result_model(state: BattleState, reward: Dictionary, in_world: bool, won: bool) -> Dictionary:
	if ClassDB.class_exists(RUST_CLASS):
		return ClassDB.class_call_static(RUST_CLASS, "result_model", won,
			int(reward.get("coins", 0)), int(reward.get("jp", 0)), reward.is_empty(),
			in_world, state.foe_name())
	return _gd_result_model(reward, in_world, won, state.foe_name())


func hide_result() -> void:
	_result.hide()


func _on_preview_changed(index: int) -> void:
	_selected_skill = index
	if index < 0:
		_commands.reset_skill_scroll()
	_update_preview()


## The picker swaps the command row for the scrollable skill region; the fixed
## deck is resized around it so Back/Use never scroll away.
func _on_picker_changed(_open: bool) -> void:
	_position_console()


func _update_preview() -> void:
	if ClassDB.class_exists(RUST_CLASS):
		_update_preview_rust()
		return
	_gd_update_preview()


func _update_preview_rust() -> void:
	var active := _state != null and _state.phase == CombatTypes.Phase.MENU and _selected_skill >= 0
	var kind := ""
	var cost := 0
	if active:
		_preview.render(_state.snapshot(_selected_skill), _state.allies)
		var skills := _state.skills_for(_state.active_ally())
		if _selected_skill < skills.size():
			cost = skills[_selected_skill].cost
			match skills[_selected_skill].kind:
				CombatTypes.SkillKind.ATTACK, CombatTypes.SkillKind.HEAVY:
					kind = "attack"
				CombatTypes.SkillKind.HEAL:
					kind = "heal"
				CombatTypes.SkillKind.GUARD:
					kind = "guard"
	else:
		_preview.hide()
	var plan: Dictionary = ClassDB.class_call_static(
		RUST_CLASS,
		"preview_targets",
		active,
		cost,
		kind,
		_state.ap if _state != null else 0,
		_state.enemy_hp if _state != null else 0,
		_state.injured_ally() if _state != null else -1,
		_state.active_ally() if _state != null else -1)
	var enemy_selected := bool(plan["enemy_selected"])
	_projected_ally = int(plan["projected_ally"])
	var was_targeting := _enemy_target.visible
	_enemy_target.visible = enemy_selected
	if was_targeting != enemy_selected:
		_pulse_target(enemy_selected)
	if enemy_selected:
		_enemy_target.tooltip_text = "Sasaran: " + _state.foe_name()
	_ally_target.visible = _projected_ally >= 0
	_position_targets()
	# Target emphasis: lean toward whoever the selected skill would affect.
	_camera_to(plan["camera_offset"], float(plan["camera_zoom"]), float(plan["camera_duration"]))


## Soft reticle pulse while an enemy target is offered; position stays owned
## by _position_targets.
func _pulse_target(active: bool) -> void:
	if _target_tween != null and _target_tween.is_valid():
		_target_tween.kill()
	_target_tween = null
	_enemy_target.modulate.a = 1.0
	if not active or _reduced_motion():
		return
	_target_tween = create_tween().set_loops()
	_target_tween.tween_property(_enemy_target, "modulate:a", 0.55, 0.55)
	_target_tween.tween_property(_enemy_target, "modulate:a", 1.0, 0.55)


func _position_targets() -> void:
	if _arena == null:
		return
	if ClassDB.class_exists(RUST_CLASS):
		if _enemy_target.visible:
			_enemy_target.position = ClassDB.class_call_static(
				RUST_CLASS,
				"enemy_target_position",
				_arena.profile != null,
				_arena.enemy_height(),
				_arena.enemy_feet(),
				size,
				stacked_width,
				_is_slim_landscape(),
				_arena.enemy_visual_bounds(),
				_enemy_target.size,
				_arena_slot.size)
		if _ally_target.visible:
			_ally_target.position = ClassDB.class_call_static(
				RUST_CLASS,
				"ally_target_position",
				_arena.hero_feet(_projected_ally),
				_arena.hero_height_at(_projected_ally),
				_ally_target.size)
		return
	_gd_position_targets()


func _use_layout() -> void:
	_position_console()
	var summary := $Result/Center/Card/Summary as Control
	summary.custom_minimum_size.x = _summary_width()


func _summary_width() -> float:
	if ClassDB.class_exists(RUST_CLASS):
		return ClassDB.class_call_static(RUST_CLASS, "summary_width", size.x)
	return maxf(0, minf(size.x - 40, 315))


## Minimum-size changes can arrive in bursts when the active turn changes.
func _queue_layout() -> void:
	if _layout_pending:
		return
	_layout_pending = true
	_position_console.call_deferred()


func _position_console() -> void:
	_layout_pending = false
	if _console_deck == null:
		return
	var slim_landscape := _is_slim_landscape()
	var narrow := _is_narrow(slim_landscape)
	_commands.set_compact(narrow)
	_commands.set_slim_landscape(slim_landscape)
	# A second command column reclaims one row at accessibility zoom without
	# reducing type size or hiding Boost. Reset on resize back to standard.
	var command_grid := _commands.find_child("Quick", true, false).get_parent() as GridContainer
	var tight := slim_landscape and size.y < tight_height
	command_grid.columns = 2 if tight else (3 if narrow else 1)
	_apply_detail_density(tight)
	# Match the plot to the scroll viewport at 150% rather than clipping an
	# 82px diagram inside its 54px window. Captions remain independently scrollable.
	var vector_diagram := _preview.find_child("VectorDiagram", true, false) as Control
	vector_diagram.custom_minimum_size.y = 50.0 if tight else 82.0
	# Stack weakness and Break in the narrow centre lane; retain the same
	# authored controls and restore their original parent on larger stages.
	var details := _enemy.get_node("Details")
	var intel_row := details.get_node("IntelRow")
	var badge_parent := details if tight else intel_row
	if _break_badge.get_parent() != badge_parent:
		_break_badge.reparent(badge_parent)
	_turn_order.set_slim_landscape(slim_landscape)
	_place_turn_order(narrow)
	if narrow:
		_place_compact()
	else:
		_place_wide(slim_landscape)


func _is_slim_landscape() -> bool:
	var view := _composition_size()
	if ClassDB.class_exists(RUST_CLASS):
		return ClassDB.class_call_static(RUST_CLASS, "is_slim_landscape", view.x, view.y, slim_landscape_height)
	return view.x >= 600.0 and view.x > view.y and view.y < slim_landscape_height


func _is_narrow(slim_landscape: bool) -> bool:
	var view := _composition_size()
	if ClassDB.class_exists(RUST_CLASS):
		return ClassDB.class_call_static(RUST_CLASS, "is_narrow", view, stacked_width, slim_landscape)
	return view.y > view.x or (view.x < stacked_width and not slim_landscape)


## Composition mode follows the real device viewport. Text scaling zooms the
## canvas (so `size` shrinks), but a landscape stage must keep its landscape
## composition: at 844x390 with 150% text the logical area is 562x260 and the
## portrait stack would clip the battlefield behind the command deck.
func _composition_size() -> Vector2:
	var window := get_window()
	if window == null:
		return size
	return Vector2(window.size)


func _place_wide(slim: bool) -> void:
	_arena_slot.offset_bottom = _arena_slot.offset_top
	var layout := _wide_layout(slim)
	_place_at(_status, layout["status_rect"])
	_place_at(_enemy, layout["enemy_rect"])
	_place_at(_console_deck, layout["console_rect"])
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_place_at(_message, layout["message_rect"])
	_place_at(_timing_slot, layout["timing_rect"])
	if slim and size.y < tight_height:
		# Keep turn portraits off the target name in the zoomed layout. The
		# formation leaves a footer band below its resting silhouettes.
		var strip_height := _turn_order.get_combined_minimum_size().y
		_place_at(_turn_order, Rect2(hud_margin, size.y - strip_height - 4.0,
			size.x - hud_margin * 2.0, strip_height))
		_message.position.x = size.x * 0.62
	_apply_detail_density(slim and size.y < tight_height)


## At 150% text, allow a compact two-line name/weakness readout in the
## dedicated centre lane. HP and Break retain their own untruncated rows.
func _apply_detail_density(tight: bool) -> void:
	var lines := 2 if tight else -1
	_foe_name.max_lines_visible = lines
	_intel.max_lines_visible = lines
	_foe_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if tight else TextServer.OVERRUN_NO_TRIMMING
	_intel.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if tight else TextServer.OVERRUN_NO_TRIMMING


func _wide_layout(slim: bool) -> Dictionary:
	var party := Rect2(size.x * 0.10, size.y * 0.58, size.x * 0.34, size.y * 0.25)
	var foe := Rect2(size.x * 0.60, size.y * 0.43, size.x * 0.21, size.y * 0.39)
	if _arena != null and _state != null:
		_arena.party_bounds = Rect2(Vector2.ZERO, Vector2.ONE)
		_arena.enemy_bounds = Rect2(Vector2.ZERO, Vector2.ONE)
		party = _arena.party_visual_bounds()
		foe = _arena.enemy_visual_bounds()
	if ClassDB.class_exists(RUST_CLASS):
		return ClassDB.class_call_static(RUST_CLASS, "wide_layout", {
			"size": size,
			"margin": hud_margin,
			"clearance": actor_clearance,
			"slim": slim,
			"tight": slim and size.y < tight_height,
			"command_width": command_width,
			"skill_width": skill_width,
			"skill_height": skill_height,
			"status_min": _status.get_combined_minimum_size(),
			"party": party,
			"foe": foe,
			"turn_order_top": _turn_order.offset_top,
			"turn_order_right": _turn_order.offset_right,
			"turn_order_min_y": _turn_order.get_combined_minimum_size().y,
			"enemy_min_y": _enemy.get_combined_minimum_size().y,
			"picker_open": _commands.is_picker_open(),
			"deck_min": _commands.get_combined_minimum_size(),
			"timing_min": _timing_slot.get_combined_minimum_size(),
		})
	return _gd_wide_layout(slim, party, foe)


func _place_at(control: Control, rect: Rect2) -> void:
	control.set_anchors_preset(Control.PRESET_TOP_LEFT)
	control.position = rect.position
	control.size = rect.size


func _place_compact() -> void:
	var layout := _compact_layout()
	_status.anchor_left = 0.0
	_status.anchor_right = 1.0
	_status.anchor_top = 1.0
	_status.anchor_bottom = 1.0
	_status.offset_left = 0.0
	_status.offset_right = 0.0
	_status.offset_top = layout["status_top"]
	_status.offset_bottom = 0.0
	_console_deck.anchor_left = 0.0
	_console_deck.anchor_right = 1.0
	_console_deck.anchor_top = 1.0
	_console_deck.anchor_bottom = 1.0
	_console_deck.offset_left = 16.0
	_console_deck.offset_right = -16.0
	_console_deck.offset_bottom = layout["console_bottom"]
	_enemy.anchor_left = 0.0
	_enemy.anchor_right = 1.0
	_enemy.offset_left = 16.0
	_enemy.offset_right = -16.0
	_enemy.offset_top = layout["enemy_top"]
	_enemy.offset_bottom = layout["enemy_bottom"]
	# Compact keeps one stable deck height so opening the picker never jumps
	# the battlefield; the skill region scrolls inside it.
	_console_deck.offset_top = layout["console_top"]
	_message.anchor_left = 0.0
	_message.anchor_top = 1.0
	_message.anchor_right = 1.0
	_message.anchor_bottom = 1.0
	_message.offset_left = 16.0
	_message.offset_right = -16.0
	_message.offset_bottom = layout["message_bottom"]
	_message.offset_top = layout["message_top"]
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_timing_slot.anchor_left = 0.0
	_timing_slot.anchor_right = 1.0
	_timing_slot.anchor_top = 1.0
	_timing_slot.anchor_bottom = 1.0
	_timing_slot.offset_left = 16.0
	_timing_slot.offset_right = -16.0
	_timing_slot.offset_top = layout["timing_top"]
	_timing_slot.offset_bottom = layout["timing_bottom"]
	# Compact: the battlefield ends where the fixed deck begins, so the party
	# and enemy sprites are never drawn behind the commands.
	if _arena != null:
		_arena.party_bounds = Rect2(0.0, 0.0, 1.0, 1.0)
		_arena.enemy_bounds = Rect2(0.0, 0.0, 1.0, 1.0)
	_arena_slot.offset_bottom = layout["arena_slot_bottom"]


func _compact_layout() -> Dictionary:
	if ClassDB.class_exists(RUST_CLASS):
		return ClassDB.class_call_static(RUST_CLASS, "compact_layout", {
			"status_min_y": _status.get_combined_minimum_size().y,
			"turn_order_top": _turn_order.offset_top,
			"turn_order_min_y": _turn_order.get_combined_minimum_size().y,
			"enemy_min_y": _enemy.get_combined_minimum_size().y,
			"commands_min_y": _commands.get_combined_minimum_size().y,
		})
	return _gd_compact_layout()


## Turn order lives in the upper battlefield: top-left on wide stages (the
## foe panel follows beneath it), a slim full-width strip on compact.
func _place_turn_order(narrow: bool) -> void:
	_turn_order.anchor_left = 0.0
	_turn_order.anchor_right = 1.0 if narrow else 0.0
	var offsets := _turn_order_offsets(narrow)
	_turn_order.offset_left = offsets["left"]
	_turn_order.offset_right = offsets["right"]
	_turn_order.offset_top = offsets["top"]
	_turn_order.offset_bottom = offsets["bottom"]


func _turn_order_offsets(narrow: bool) -> Dictionary:
	if ClassDB.class_exists(RUST_CLASS):
		return ClassDB.class_call_static(RUST_CLASS, "turn_order_offsets", narrow, hud_margin, size.x)
	return _gd_turn_order_offsets(narrow)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_enemy_hud(state: BattleState) -> void:
	_hp.text = "HP %d/%d" % [maxi(state.enemy_hp, 0), state.enemy_max]
	_gauge.max_value = maxi(state.enemy_max, 1)
	_gauge.value = maxi(state.enemy_hp, 0)
	var intel: Array[String] = ["Lemah: " + BattleRules.weakness_text(state.weak, state.revealed)]
	if state.enemy_hp <= 0:
		intel.append("Tumbang")
	if state.burn > 0:
		intel.append("Terbakar")
	if state.poison > 0:
		intel.append("Racun")
	_intel.text = "  ·  ".join(intel)
	_break_badge.visible = state.enemy_hp > 0
	if state.break_recovery:
		_break_badge.text = "BREAK!"
		_break_badge.modulate = Color(1.3, 1.1, 0.7)
	else:
		_break_badge.text = "BREAK %d/%d" % [state.break_gauge, BattleRules.BREAK_MAX]
		_break_badge.modulate = Color.WHITE
	_message.text = state.message
	# During ordinary command selection the deck already prompts, so the
	# message would float near the party sprites. It stays for every other
	# phase (action results, timing, enemy turns).
	_message.visible = state.phase != CombatTypes.Phase.MENU


func _gd_cinematic_step(state: BattleState) -> void:
	if state.phase != _last_phase:
		_last_phase = state.phase
		match state.phase:
			CombatTypes.Phase.MENU:
				_camera_to(Vector2.ZERO, 1.0, 0.3)
			CombatTypes.Phase.PLAYER_PREP:
				_camera_to(Vector2(6, 0), 1.025, 0.22)
			CombatTypes.Phase.ENEMY_WINDUP:
				_camera_to(Vector2(8, 0), 1.03, 0.25)
			CombatTypes.Phase.WON, CombatTypes.Phase.LOST:
				_camera_to(Vector2.ZERO, 1.0, 0.45)
	if _last_enemy_hp_seen >= 0 and state.enemy_hp < _last_enemy_hp_seen:
		_camera_impact()
	_last_enemy_hp_seen = state.enemy_hp
	if state.strike_timing != _last_strike_timing:
		_last_strike_timing = state.strike_timing
		if state.strike_timing != null:
			_flash_timing(state.strike_timing)


func _gd_camera_impact(initial: Vector3) -> void:
	var punch := Vector3(initial.x + 3.0, initial.y - 1.0, maxf(initial.z, 1.035))
	var settle := Vector3(_camera_offset.x, _camera_offset.y, _camera_zoom)
	_camera_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_camera_tween.tween_method(_apply_camera_pose, initial, punch, 0.07)
	_camera_tween.tween_method(_apply_camera_pose, punch, settle, 0.19)


func _gd_apply_camera_pose(pose: Vector3) -> void:
	_set_arena_pivot()
	var overscan := maxf(0.0, pose.z - 1.0)
	var pivot := _arena_slot.pivot_offset
	var backward := (_arena_slot.size - pivot) * overscan
	var forward := pivot * overscan
	_arena_slot.scale = Vector2.ONE * pose.z
	_arena_slot.position = Vector2(clampf(pose.x, -backward.x, forward.x), clampf(pose.y, -backward.y, forward.y))


func _gd_result_model(reward: Dictionary, in_world: bool, won: bool, foe_name: String) -> Dictionary:
	var lines: Array[String] = []
	if won and not reward.is_empty():
		lines.append("Koin   +%d" % int(reward.get("coins", 0)))
		lines.append("JP     +%d" % int(reward.get("jp", 0)))
	return {
		"title": "Kemenangan" if won else "Regu Tumbang",
		"detail": "%s dikalahkan." % foe_name if won else "Seluruh regu tumbang.",
		"rewards_text": "\n".join(lines),
		"rewards_visible": not lines.is_empty(),
		"continue_text": "Lanjut" if won else ("Kembali ke wilayah" if in_world else "Pulih & ulangi"),
	}


func _gd_update_preview() -> void:
	var enemy_selected := false
	_projected_ally = -1
	if _state != null and _state.phase == CombatTypes.Phase.MENU and _selected_skill >= 0:
		var snapshot := _state.snapshot(_selected_skill)
		_preview.render(snapshot, _state.allies)
		var skills := _state.skills_for(_state.active_ally())
		if _selected_skill < skills.size() and skills[_selected_skill].cost <= _state.ap:
			match skills[_selected_skill].kind:
				CombatTypes.SkillKind.ATTACK, CombatTypes.SkillKind.HEAVY:
					enemy_selected = _state.enemy_hp > 0
				CombatTypes.SkillKind.HEAL:
					_projected_ally = _state.injured_ally()
				CombatTypes.SkillKind.GUARD:
					_projected_ally = _state.active_ally()
	else:
		_preview.hide()
	var was_targeting := _enemy_target.visible
	_enemy_target.visible = enemy_selected
	if was_targeting != enemy_selected:
		_pulse_target(enemy_selected)
	if enemy_selected:
		_enemy_target.tooltip_text = "Sasaran: " + _state.foe_name()
	_ally_target.visible = _projected_ally >= 0
	_position_targets()
	# Target emphasis: lean toward whoever the selected skill would affect.
	if enemy_selected:
		_camera_to(Vector2(8, 0), 1.02, 0.2)
	elif _projected_ally >= 0:
		_camera_to(Vector2(-8, 0), 1.02, 0.2)
	else:
		_camera_to(Vector2.ZERO, 1.0, 0.2)


func _gd_position_targets() -> void:
	if _enemy_target.visible:
		# Landscape places the reticle beside the measured resting silhouette,
		# below the enemy readout. Preserve the compact fallback above its feet.
		var head := -_arena.enemy_height() * 0.98 if _arena.profile != null else 0.0
		var point := _arena.enemy_feet() + Vector2(0, head)
		if size.y < size.x and (size.x >= stacked_width or _is_slim_landscape()):
			var foe := _arena.enemy_visual_bounds()
			point = Vector2(foe.position.x - 16.0, foe.position.y + _enemy_target.size.y)
		_enemy_target.position = Vector2(
			clampf(point.x - _enemy_target.size.x / 2.0, 0, maxf(0, _arena_slot.size.x - _enemy_target.size.x)),
			clampf(point.y - _enemy_target.size.y, 0, maxf(0, _arena_slot.size.y - _enemy_target.size.y)))
	if _ally_target.visible:
		var point := _arena.hero_feet(_projected_ally) - Vector2(0, _arena.hero_height_at(_projected_ally) + 3)
		_ally_target.position = Vector2(maxf(0, point.x - _ally_target.size.x / 2.0), maxf(0, point.y))


func _gd_wide_layout(slim: bool, party: Rect2, foe: Rect2) -> Dictionary:
	var margin := hud_margin
	var edge := size.x - margin
	var status_width := clampf(size.x * 0.21, 136.0 if slim else 192.0, 246.0)
	status_width = maxf(status_width, _status.get_combined_minimum_size().x)
	var status_left := edge - status_width
	var status_rect := Rect2(status_left, margin, status_width, _status.get_combined_minimum_size().y)

	var timeline_end := _turn_order.offset_top + _turn_order.get_combined_minimum_size().y
	var foe_width := clampf(size.x * 0.25, 155.0 if slim else 218.0, 292.0)
	var foe_left := clampf(foe.get_center().x - foe_width * 0.5, margin, maxf(margin, status_left - 12.0 - foe_width))
	var enemy_height := maxf(48.0, _enemy.get_combined_minimum_size().y)
	var enemy_top := maxf(margin, foe.position.y - enemy_height - actor_clearance)
	var timeline_rect := Rect2(margin, margin, _turn_order.offset_right - margin, timeline_end - margin)
	var enemy_rect := Rect2(foe_left, enemy_top, foe_width, enemy_height)
	if enemy_rect.intersects(timeline_rect):
		enemy_rect.position.y = timeline_end + 8.0

	var deck_left := clampf(party.position.x - actor_clearance, margin, size.x * 0.18)
	var deck_limit := minf(foe.position.x - actor_clearance, size.x * (0.49 if slim else 0.54))
	var open := _commands.is_picker_open()
	var deck_min := _commands.get_combined_minimum_size()
	var bottom := party.position.y - actor_clearance
	var deck_room := maxf(deck_min.y, bottom - timeline_end - 12.0)
	var deck_height := clampf(skill_height if open else deck_min.y, deck_min.y, deck_room)
	if enemy_rect.end.y > bottom - deck_height and enemy_rect.position.y < bottom:
		deck_limit = minf(deck_limit, enemy_rect.position.x - 12.0)
	if deck_limit - deck_left < deck_min.x:
		deck_left = maxf(margin, deck_limit - deck_min.x)
	var deck_width := minf(skill_width if open else command_width, deck_limit - deck_left)
	var console_rect := Rect2(deck_left, bottom - deck_height, maxf(deck_min.x, deck_width), deck_height)

	var message_rect := Rect2(margin, size.y - 40.0, size.x * 0.35, 24.0)
	var timing_min := _timing_slot.get_combined_minimum_size()
	var timing_height := maxf(timing_min.y, 84.0)
	var timing_width := maxf(timing_min.x, minf(400.0, deck_limit - deck_left))
	var timing_rect := Rect2(deck_left, bottom - timing_height, timing_width, timing_height)
	if slim and size.y < tight_height:
		# Reserve disjoint lanes: commands/timing left, target intel centre,
		# party status right. The old width clamp lost to container minima.
		var lane_width := maxf(190.0, deck_min.x)
		console_rect = Rect2(margin, maxf(margin, bottom - deck_height), lane_width, deck_height)
		enemy_rect = Rect2(margin + lane_width + 8.0, margin,
			maxf(0.0, status_left - margin - lane_width - 16.0), enemy_height)
		timing_rect = Rect2(margin, maxf(margin, bottom - timing_height), lane_width, timing_height)
	return {
		"status_rect": status_rect,
		"enemy_rect": enemy_rect,
		"console_rect": console_rect,
		"message_rect": message_rect,
		"timing_rect": timing_rect,
	}


func _gd_compact_layout() -> Dictionary:
	var status_top := -(_status.get_combined_minimum_size().y + 8.0)
	var console_bottom := status_top - 8.0
	var enemy_top := _turn_order.offset_top + _turn_order.get_combined_minimum_size().y + 4.0
	var enemy_bottom := enemy_top + maxf(48.0, _enemy.get_combined_minimum_size().y)
	var available := maxf(96.0, console_bottom - 8.0 - (enemy_bottom + 28.0))
	var height := clampf(_commands.get_combined_minimum_size().y, 96.0, available)
	var console_top := console_bottom - height
	var message_bottom := console_top - 4.0
	return {
		"status_top": status_top,
		"console_bottom": console_bottom,
		"console_top": console_top,
		"enemy_top": enemy_top,
		"enemy_bottom": enemy_bottom,
		"message_top": message_bottom - 24.0,
		"message_bottom": message_bottom,
		"timing_top": console_top,
		"timing_bottom": console_bottom,
		"arena_slot_bottom": console_top - 4.0,
	}


func _gd_turn_order_offsets(narrow: bool) -> Dictionary:
	if narrow:
		return {"left": 16.0, "right": -16.0, "top": 0.0, "bottom": 0.0}
	return {"left": hud_margin, "right": minf(520.0, size.x * 0.62), "top": hud_margin, "bottom": hud_margin}

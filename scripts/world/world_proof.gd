extends Node
## Phase 4 world proof root: wires the legacy data layer, the fixed-step world
## controller, the layered 2D view (inside a 240x160 SubViewport) and the HUD.
##
## Also provides the browser QA bridge (`window.__vvCmd` / `window.__vvState`)
## used to drive the normal route deterministically in the Web build, plus
## quick save/load through the existing SaveService autoload.

const WorldDefs = preload("res://scripts/world/world_defs.gd")
const WorldState = preload("res://scripts/world/world_state.gd")
const WorldController = preload("res://scripts/world/world_controller.gd")
const WorldView = preload("res://scripts/world/world_view.gd")
const RegionLayout = preload("res://scripts/world/region_layout.gd")
const Hud = preload("res://scripts/world/hud.gd")
const PlayerMover = preload("res://scripts/world/player_mover.gd")
const RpgSessionScript = preload("res://core/rpg/rpg_session.gd")

const LOGICAL_SIZE := Vector2(240.0, 160.0)
const WORLD_RENDER_SCALE := 2
const FOOTSTEPS := preload("res://resources/world/footsteps.tres")

var defs: WorldDefs
var state: WorldState
var controller: WorldController
var view: WorldView
var hud: Hud

var display: TextureRect
var sub_viewport: SubViewport

var debug_log := false
var _publish_timer := 0.0
var _shot_requested := ""
var _ready_frames := 0
var _qa_ready := false
var _exit_on_route := false
var _route_reported := false
var _cmd_line_queue: Array[String] = []
var _native_shot_dir := ""
var _auto_shots := false
var _spawn_shot_done := false

## Port ke Rust (gdext): VvWorldProof memegang keputusan murni proof (ukuran
## logis viewport, deteksi touch, rencana cmdline, split perintah QA, key shot,
## format teks laporan, blok simpanan sesi). Node, scene, sinyal dan QA bridge
## tetap di sini; tanpa ekstensi metode jatuh ke implementasi GDScript asli
## (_gd).
var _rust: Object = null


func _ensure_rust() -> void:
	if _rust != null:
		return
	if ClassDB.class_exists("VvWorldProof"):
		_rust = ClassDB.class_call_static("VvWorldProof", "create")

var session: RpgSession
## Menu presentation root: the legacy hub is a CanvasLayer, V2 is a Control.
var menu_layer: Node
var menu_open := false
## Set from the chosen hub path instead of `menu_layer is VfMenuV2`: the type
## check would compile the whole V2 menu graph during world load.
var _menu_is_v2 := false
var _cheat_buffer := ""
var _cheat_layer: CanvasLayer
var _cheat_edit: LineEdit
var _cheat_feedback: Label
var touch_layer: CanvasLayer
var battle_layer: CanvasLayer
## Battle/cinematic scenes are loaded on first use: their scripts are heavy
## (battle alone compiles ~230 ms) and the world scene must stay inside the
## 500 ms load budget. The types stay loose on purpose so GDScript does not
## resolve the global classes at compile time.
var battle_scene: Control
var cinematic_layer: CanvasLayer
var cinematic: Node
var _footstep_time := 0.0
var _audio_position := Vector2.ZERO
var puzzle_layer: CanvasLayer
var _exploration_v2 := false
var _region_reveal: Control
var _exploration_dialogue: Control
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _fade_tween: Tween
const BATTLE_SCENE_PATH := "res://scenes/battle/BattleScene.tscn"
const CINEMATIC_SCENE_PATH := "res://scenes/cinematics/KristalTimur.tscn"
const VECTOR_PUZZLE_SCRIPT := "res://scripts/ui/vector_puzzle.gd"
const EXPLORATION_HUD := "res://scenes/world/v2/ExplorationHudV2.tscn"
const EXPLORATION_DIALOGUE := "res://scenes/ui/v2/ExplorationDialogue.tscn"
const REGION_REVEAL := "res://scenes/ui/v2/RegionEntranceV2.tscn"
const VECTOR_PUZZLE_V2 := "res://scenes/ui/v2/VectorPuzzleV2.tscn"
const ADVANCED_PUZZLE_ROOM := "res://scenes/ui/advanced/AdvancedPuzzleRoom.tscn"
const EXPLORATION_TOUCH := "res://scenes/world/v2/ExplorationTouchV2.tscn"
## Hidden teleport cheat: type CHEAT_CODE, then "map,x,y" (or "x,y") + Enter.
## Disable in a build with ProjectSetting vector_flow/cheats = false.
const CHEAT_CODE := "hasan123hasan123"
const CHEAT_SETTING := "vector_flow/cheats"


func _ready() -> void:
	_ensure_rust()
	# One authoritative RPG state shared with the Vector Flow menu pages.
	session = RpgSessionScript.shared()
	session.reset_new()
	session.slot_loaded.connect(_on_slot_loaded)
	defs = WorldDefs.new()
	# Authored region scenes supply entity placement; a region without one
	# keeps the legacy contract tables (bind-if-present).
	var region_layout := RegionLayout.new()
	region_layout.load_all()
	defs.set_region_layout(region_layout)
	state = WorldState.new(session.catalog, session.stage, session.party)
	controller = _part(self, "WorldController", WorldController.new()) as WorldController
	controller.setup(defs, state)
	controller.reset_world()
	# Any save from the menu captures the live world, not a snapshot taken
	# when the menu opened (position, chests, clues, visited, ticks).
	session.field_snapshot_source = Callable(controller, "save_payload")

	_build_display()
	_build_screen_fade()

	_exploration_v2 = bool(ProjectSettings.get_setting(App.EXPLORATION_V2_SETTING, false))
	_build_hud()
	view = _part(sub_viewport, "WorldView", WorldView.new()) as WorldView
	view.exploration_camera_v2 = _exploration_v2
	view.build(defs, controller)

	_build_touch_controls()

	_connect_signals()
	AudioService.play_field(state.map_index)
	_audio_position = state.player_pos
	get_viewport().size_changed.connect(_layout)
	_layout()
	_parse_cmdline()
	_qa_init()
	if App.pending_load:
		App.pending_load = false
		_load_pending_save()
	else:
		_present_region(state.map_index)


func _build_hud() -> void:
	if _exploration_v2:
		var candidate := _instantiate_presentation(EXPLORATION_HUD)
		hud = candidate as Hud
		if hud == null and candidate != null:
			candidate.free()
	if hud == null:
		_exploration_v2 = false
		hud = _part(self, "HUD", Hud.new()) as Hud
	else:
		var legacy_hud := get_node_or_null("HUD") as CanvasLayer
		if legacy_hud != null:
			legacy_hud.hide()
			legacy_hud.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(hud)
	hud.build(defs, controller)
	if not _exploration_v2:
		return
	_region_reveal = _instantiate_presentation(REGION_REVEAL) as Control
	if _region_reveal != null:
		hud.root.add_child(_region_reveal)
	_exploration_dialogue = _instantiate_presentation(EXPLORATION_DIALOGUE) as Control
	if _exploration_dialogue != null:
		hud.root.add_child(_exploration_dialogue)
		_exploration_dialogue.setup(controller)
		hud.set_external_dialogue(true)


func _instantiate_presentation(path: String) -> Node:
	if not ResourceLoader.exists(path):
		return null
	var scene := load(path) as PackedScene
	return scene.instantiate() if scene != null else null


func _present_region(index: int) -> void:
	if _region_reveal != null and not menu_open and battle_layer == null:
		_region_reveal.present(defs.map_name(index), VfTheme.session_reduced_motion or VfMotion.prefers_reduced_motion())


func _dismiss_region() -> void:
	if _region_reveal != null:
		_region_reveal.dismiss()


func _build_display() -> void:
	sub_viewport = _part(self, "WorldViewport", SubViewport.new()) as SubViewport
	sub_viewport.size = Vector2i(LOGICAL_SIZE) * WORLD_RENDER_SCALE
	sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub_viewport.gui_disable_input = true

	display = _part(self, "WorldDisplay", TextureRect.new()) as TextureRect
	display.texture = sub_viewport.get_texture()
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	display.stretch_mode = TextureRect.STRETCH_SCALE
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE


## Short black veil over region and battle changes: masks the one-frame rebuild
## without delaying gameplay. Reduced motion skips it entirely.
func _build_screen_fade() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.name = "ScreenFade"
	_fade_layer.layer = 60
	_slot("FadeSlot").add_child(_fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.name = "Fade"
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0, 0, 0, 0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_fade_rect)


func play_transition(strength := 0.55, seconds := 0.32) -> void:
	if _fade_rect == null:
		return
	if VfMotion.prefers_reduced_motion() or VfTheme.session_reduced_motion:
		return
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_rect.color = Color(0, 0, 0, strength)
	_fade_tween = create_tween()
	_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade_tween.tween_property(_fade_rect, "color:a", 0.0, seconds)


## Stable scene parts are bound when present; a bare WorldProof node (tests,
## tools) still builds the same subtree in code.
func _part(parent: Node, part_name: String, fallback: Node) -> Node:
	var node := parent.get_node_or_null(part_name)
	if node != null:
		fallback.free()
		return node
	fallback.name = part_name
	parent.add_child(fallback)
	return fallback


## Container for a layer that is still created on demand (menu, puzzle,
## battle, cinematic, touch), so the scene owns its place in the tree.
func _slot(slot_name: String) -> Node:
	var layers := _part(self, "Layers", Node.new())
	return _part(layers, slot_name, Node.new())


func _layout() -> void:
	if not _menu_is_v2 and (battle_layer == null or not controller.battle_uses_ui_commands):
		if not _exploration_v2:
			VfTheme.sync_window_scale(get_window())
		elif get_window().content_scale_mode != Window.CONTENT_SCALE_MODE_DISABLED:
			var factor := VfTheme.responsive_scale_factor() * VfTheme.session_text_scale
			if not is_equal_approx(get_window().content_scale_factor, factor):
				get_window().content_scale_factor = factor
	var vp := get_viewport().get_visible_rect().size
	var logical := _layout_logical(vp)
	sub_viewport.size = Vector2i(logical) * WORLD_RENDER_SCALE
	var rect := PlayerMover.fit_rect(vp, logical)
	display.position = rect.position.round()
	display.size = rect.size.round()
	if hud != null:
		hud.apply_layout(vp)
	if touch_layer == null and _touch_enabled():
		_build_touch_controls()
	_refresh_touch_visibility()


## Logical world size for the current viewport (portrait framing is
## visual-only; game rules and collision keep 16px tiles).
func _layout_logical(vp: Vector2) -> Vector2:
	_ensure_rust()
	if _rust != null:
		return _rust.call("layout_logical", vp, LOGICAL_SIZE)
	return _gd_layout_logical(vp)


func _gd_layout_logical(vp: Vector2) -> Vector2:
	var logical := LOGICAL_SIZE
	if vp.x < vp.y and vp.x > 0.0:
		logical = Vector2(160, clampf(roundf(160.0 * vp.y / vp.x), 160, 350))
	elif vp.y > 0.0:
		logical = Vector2(clampf(roundf(160.0 * vp.x / vp.y), 240, 360), 160)
	return logical


func _refresh_touch_visibility() -> void:
	if touch_layer == null:
		return
	var custom_dialogue := _exploration_dialogue != null and controller.dialogue_active
	touch_layer.visible = (_touch_enabled() and not menu_open and puzzle_layer == null
		and battle_layer == null and cinematic_layer == null and not custom_dialogue)


func _connect_signals() -> void:
	controller.toast.connect(func(text: String) -> void: hud.show_toast(text))
	controller.map_changed.connect(_on_map_changed)
	controller.coins_changed.connect(func(_coins: int) -> void: session.sync_supplies_from_stage())
	controller.clue_added.connect(func(_id: String, text: String) -> void:
		hud.show_toast("Petunjuk baru: " + text)
		AudioService.cue("quest_update")
		view.burst("quest", controller.player_center()))
	controller.portal_used.connect(func(from_map: int, to_map: int) -> void:
		AudioService.cue("portal")
		play_transition(0.5, 0.36)
		view.burst("portal", controller.player_center())
		if _region_reveal == null:
			hud.show_toast(_region_toast(from_map, to_map)))
	controller.save_requested.connect(save_world)
	controller.load_requested.connect(load_world)
	controller.battle_started.connect(_open_battle_scene)
	controller.battle_ended.connect(_battle_result_ready)
	controller.route_stage_changed.connect(_on_route_stage)
	controller.dialogue_opened.connect(_on_story_dialogue_opened)
	controller.dialogue_opened.connect(func(_speaker: String, _pages: Array, _id: String) -> void:
		AudioService.cue("npc_talk")
		_dismiss_region()
		_refresh_touch_visibility())
	controller.dialogue_closed.connect(func(_source: String) -> void:
		AudioService.cue("dialogue_advance")
		_refresh_touch_visibility())
	controller.dialogue_opened.connect(func(_s: String, _p: Array, _id: String) -> void:
		if _auto_shots:
			_request_shot(_dialogue_shot_key(_id))
)


func _request_shot(key: String) -> void:
	if _shot_requested == "":
		_shot_requested = key


func _region_toast(from_map: int, to_map: int) -> String:
	_ensure_rust()
	if _rust != null:
		return str(_rust.call("region_toast_text", defs.map_name(from_map), defs.map_name(to_map)))
	return "Portal: %s -> %s" % [defs.map_name(from_map), defs.map_name(to_map)]


func _dialogue_shot_key(id: String) -> String:
	_ensure_rust()
	if _rust != null:
		return str(_rust.call("dialogue_shot_key", id))
	var sid := id.get_slice(":", 1)
	if sid == "":
		sid = "open"
	return "03-dialogue-%s" % sid


func _on_map_changed(index: int) -> void:
	session.set_map(index)
	session.sync_supplies_from_stage()
	AudioService.play_field(index)
	_audio_position = state.player_pos
	if _region_reveal != null:
		_present_region(index)
	else:
		hud.show_toast(defs.map_name(index))
	if debug_log:
		print("[WORLD] map=%d %s" % [index, defs.map_name(index)])
	if _auto_shots:
		var key := _gd_shot_key_for_map(index)
		if _rust != null:
			key = str(_rust.call("shot_key_for_map", index, defs.map_name(index)))
		_request_shot(key)


func _gd_shot_key_for_map(index: int) -> String:
	return "04-map-%d-%s" % [index, defs.map_name(index).to_lower().replace(" ", "-")]


func _on_route_stage(stage: String) -> void:
	if debug_log:
		print("[ROUTE] stage=", stage, " state=", controller.get_state())
	if _auto_shots and stage == "talk_kakek":
		_request_shot("02-kakek-prompt")
	if stage == "arrived" or stage == "stuck":
		var st := controller.get_state()
		print(_route_log_line(stage, st))
		if _exit_on_route and not _route_reported:
			_route_reported = true
			get_tree().quit(0 if stage == "arrived" else 1)


func _route_log_line(stage: String, st: Dictionary) -> String:
	_ensure_rust()
	if _rust != null:
		return str(_rust.call("route_log_line", stage, st))
	return _gd_route_log_line(stage, st)


func _gd_route_log_line(stage: String, st: Dictionary) -> String:
	return "[ROUTE] %s map=%d (%s) pos=%.2f,%.2f tile=%d,%d flags=%d portal_uses=%d ticks=%d" % [
		stage, int(st["map"]), st["map_name"], float(st["x"]), float(st["y"]),
		int(st["tile_x"]), int(st["tile_y"]), int(st["flags"]), int(st["portal_uses"]), int(st["ticks"])]


# --- Process -------------------------------------------------------------

func _process(delta: float) -> void:
	_poll_commands()
	_footstep_time = maxf(0.0, _footstep_time - delta)
	if state != null:
		var stepped: bool = state.player_pos.distance_squared_to(_audio_position) > 0.01
		if stepped and not controller.battle_active and not controller.dialogue_active and not menu_open and _footstep_time <= 0.0:
			var tile := controller.tile_of(state.player_pos)
			var surface := FOOTSTEPS.find(defs.tile_at(state.map_index, tile.x, tile.y))
			var jitter := randf_range(-surface.pitch_jitter, surface.pitch_jitter)
			AudioService.sfx("footstep", surface.volume_db, surface.step_pitch(state.sprinting, jitter))
			_footstep_time = surface.step_interval(state.sprinting)
		_audio_position = state.player_pos
	if view != null:
		view.sync(delta)
	if hud != null:
		hud.refresh(controller)
	if _exploration_dialogue != null:
		_exploration_dialogue.refresh(controller)
	_publish_timer += delta
	if _publish_timer >= 0.25:
		_publish_timer = 0.0
		_publish_state()
	if _shot_requested != "":
		var key := _shot_requested
		_shot_requested = ""
		_capture_shot(key)
	if _auto_shots and not _spawn_shot_done and _ready_frames > 3:
		_spawn_shot_done = true
		_request_shot("00-kampung-spawn")
	if not _qa_ready and _ready_frames > 2:
		_qa_ready = true
		if OS.has_feature("web"):
			JavaScriptBridge.eval("window.__vvReady = true;")
	_ready_frames += 1
	if debug_log and Engine.get_process_frames() % 60 == 0:
		print("[WORLD] tick ", controller.get_state())


# --- Menu -----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if _cheat_handle(event):
		get_viewport().set_input_as_handled()
		return
	if battle_layer != null:
		return
	if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_F or event.physical_keycode == KEY_F):
		if puzzle_layer != null:
			_close_puzzle()
		else:
			_open_puzzle()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("menu"):
		if menu_open:
			close_menu()
		else:
			open_menu()
		get_viewport().set_input_as_handled()


# --- Cheat console -------------------------------------------------------
# Type CHEAT_CODE anywhere in the field to open a small teleport form.
# "map,x,y" jumps to that map and position; "x,y" stays on the current map.

func _cheat_handle(event: InputEvent) -> bool:
	if not bool(ProjectSettings.get_setting(CHEAT_SETTING, true)) or _cheat_layer != null:
		return false
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return false
	if puzzle_layer != null or menu_open or battle_layer != null or controller.dialogue_active:
		return false
	var text := char(key.unicode) if key.unicode > 0 else ""
	if text.is_empty():
		return false
	_cheat_buffer = (_cheat_buffer + text.to_lower()).right(CHEAT_CODE.length())
	if _cheat_buffer != CHEAT_CODE:
		return false
	_cheat_buffer = ""
	_open_cheat_console()
	return true


func _open_cheat_console() -> void:
	if _cheat_layer != null:
		return
	# The form owns the keyboard while it is open; pause the field so typing
	# coordinates cannot also walk the player.
	get_tree().paused = true
	_cheat_layer = CanvasLayer.new()
	_cheat_layer.name = "CheatConsole"
	_cheat_layer.layer = 60
	_cheat_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_slot("CheatSlot").add_child(_cheat_layer)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cheat_layer.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(390, 0)
	panel.add_theme_stylebox_override("panel", VfTheme.panel_box(Color("#0b1c29f2")))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	box.add_child(_cheat_label("CHEAT TELEPORT", 22, VfTheme.GOLD))
	box.add_child(_cheat_label("Format: map,x,y  (contoh 5,80,48)\natau x,y untuk peta sekarang.", 15, VfTheme.IVORY))
	_cheat_edit = LineEdit.new()
	_cheat_edit.placeholder_text = "5,80,48"
	_cheat_edit.custom_minimum_size = Vector2(0, 38)
	_cheat_edit.max_length = 32
	_cheat_edit.text_submitted.connect(_on_cheat_submitted)
	_cheat_edit.gui_input.connect(_on_cheat_field_input)
	box.add_child(_cheat_edit)
	_cheat_feedback = _cheat_label("", 14, VfTheme.DANGER)
	box.add_child(_cheat_feedback)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var go := Button.new()
	go.text = "Teleport"
	go.custom_minimum_size = Vector2(0, 36)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.pressed.connect(func() -> void: _on_cheat_submitted(_cheat_edit.text))
	row.add_child(go)
	var cancel := Button.new()
	cancel.text = "Batal (Esc)"
	cancel.custom_minimum_size = Vector2(0, 36)
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.pressed.connect(_close_cheat_console)
	row.add_child(cancel)
	_cheat_edit.grab_focus()


func _cheat_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _on_cheat_field_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_cheat_console()


func _on_cheat_submitted(text: String) -> void:
	if _cheat_edit == null:
		return
	var parts := text.strip_edges().split(",", false)
	var map := controller.state.map_index
	var point := Vector2.ZERO
	var valid := false
	if parts.size() == 3 and parts[0].is_valid_int() and parts[1].is_valid_float() and parts[2].is_valid_float():
		map = int(parts[0])
		point = Vector2(float(parts[1]), float(parts[2]))
		valid = true
	elif parts.size() == 2 and parts[0].is_valid_float() and parts[1].is_valid_float():
		point = Vector2(float(parts[0]), float(parts[1]))
		valid = true
	if not valid or map < 0 or map >= defs.maps.size():
		_cheat_feedback.text = "Koordinat tidak valid. Contoh: 5,80,48"
		return
	_close_cheat_console()
	controller.enter_map(map, point)
	hud.show_toast("Teleport ke %s (%d) di (%.0f, %.0f)." % [defs.map_name(map), map, point.x, point.y])


func _close_cheat_console() -> void:
	if _cheat_layer == null:
		return
	_cheat_layer.queue_free()
	_cheat_layer = null
	_cheat_edit = null
	_cheat_feedback = null
	get_tree().paused = false


func open_menu() -> void:
	if menu_open or battle_layer != null or controller.battle_active or controller.dialogue_active:
		return
	# The menu renders VfData; refresh its display snapshot from the live world.
	var vf := VfData.shared()
	vf.coins = state.stage.coins
	vf.tonics = state.stage.tonics
	vf.hp.assign(state.party.hp)
	vf.equipped.assign(state.party.equipped)
	vf.talisman = state.party.talisman
	vf.changed.emit()
	# Slot saves from the menu capture the same position/map as the world.
	session.position = state.player_pos
	session.set_map(state.map_index)
	session.sync_supplies_from_stage()
	session.field_snapshot = controller.save_payload()
	session.merchant_override = 1 if controller.is_near_merchant() else 0
	session.sync_context()
	menu_open = true
	_qa_flag("Menu", true)
	_dismiss_region()
	if touch_layer != null:
		touch_layer.hide()
	hud.hide()
	# The menu is a pause menu (PROCESS_MODE_WHEN_PAUSED): pause the world so
	# its input and simulation stop while it is open.
	get_tree().paused = true
	# Presentation is swappable (V2 prototype); the legacy hub is the fallback.
	var hub_path := _menu_hub_path()
	_menu_is_v2 = hub_path == "res://scenes/ui/v2/VectorFlowMenuV2.tscn"
	print("[MENU] open requested; use_v2=", ProjectSettings.get_setting("vector_flow/use_v2", false), " path=", hub_path)
	var hub_scene := load(hub_path) as PackedScene
	menu_layer = hub_scene.instantiate()
	print("[MENU] instantiated ", menu_layer)
	_slot("MenuSlot").add_child(menu_layer)
	print("[MENU] added; paused=", get_tree().paused)
	if menu_layer.has_signal("closed"):
		menu_layer.closed.connect(close_menu)


func _menu_hub_path() -> String:
	_ensure_rust()
	var legacy := "res://scenes/boot/MenuHub.tscn"
	var v2 := "res://scenes/ui/v2/VectorFlowMenuV2.tscn"
	var use_v2 := bool(ProjectSettings.get_setting("vector_flow/use_v2", false))
	if _rust != null:
		return str(_rust.call("menu_hub_path", use_v2, ResourceLoader.exists(v2), legacy, v2))
	return v2 if use_v2 and ResourceLoader.exists(v2) else legacy


func close_menu() -> void:
	var reset_v2_scale := _menu_is_v2
	menu_open = false
	_qa_flag("Menu", false)
	_menu_is_v2 = false
	if is_instance_valid(menu_layer):
		menu_layer.queue_free()
	menu_layer = null
	get_tree().paused = false
	if reset_v2_scale or _exploration_v2:
		_layout()
	hud.show()
	if touch_layer != null:
		touch_layer.visible = _touch_enabled()


# --- Touch controls -------------------------------------------------------

func _touch_enabled() -> bool:
	_ensure_rust()
	if _rust != null:
		return bool(_rust.call("touch_enabled", DisplayServer.is_touchscreen_available(), DisplayServer.window_get_size()))
	return _gd_touch_enabled()


func _gd_touch_enabled() -> bool:
	return DisplayServer.is_touchscreen_available() or DisplayServer.window_get_size().x < 600


## On-screen d-pad and action buttons for touch devices (Web mobile).
## Movement drives the InputMap actions; A/P call the controller's public
## press methods so field edges work exactly like the keyboard.
func _build_touch_controls(force := false) -> void:
	if touch_layer != null or (not force and not _touch_enabled()):
		return
	touch_layer = CanvasLayer.new()
	touch_layer.name = "TouchControls"
	touch_layer.layer = 19
	_slot("TouchSlot").add_child(touch_layer)
	if _exploration_v2:
		var deck := _instantiate_presentation(EXPLORATION_TOUCH)
		if deck != null:
			touch_layer.add_child(deck)
			_bind_exploration_touch(deck)
			return
	var root := Control.new()
	root.name = "TouchRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_layer.add_child(root)

	var dpad := [
		["UP", "move_up", 0], ["LEFT", "move_left", 1], ["DOWN", "move_down", 2], ["RIGHT", "move_right", 3],
	]
	for entry in dpad:
		var b := _touch_button(root, str(entry[0]), 56.0)
		b.add_theme_font_size_override("font_size", 12)
		# up/left on top row, down/right on bottom row
		var positions := [Vector2(64, -218), Vector2(8, -158), Vector2(64, -98), Vector2(120, -158)]
		var pos: Vector2 = positions[int(entry[2])]
		_place(b, 0.0, 1.0, pos.x, pos.y)
		b.button_down.connect(_press_action.bind(str(entry[1])))
		b.button_up.connect(_release_action.bind(str(entry[1])))

	var a := _touch_button(root, "A", 72.0)
	_place(a, 1.0, 1.0, -96.0, -170.0)
	a.button_down.connect(func() -> void:
		controller.press_interact()
		Input.action_press("interact"))
	a.button_up.connect(func() -> void: Input.action_release("interact"))

	var p := _touch_button(root, "P", 56.0)
	_place(p, 1.0, 1.0, -96.0, -86.0)
	p.button_down.connect(func() -> void: controller.press_path())

	var m := _touch_button(root, "M", 56.0)
	_place(m, 1.0, 1.0, -180.0, -86.0)
	m.button_down.connect(func() -> void:
		if menu_open:
			close_menu()
		else:
			open_menu())

	var f := _touch_button(root, "F", 56.0)
	_place(f, 1.0, 1.0, -164.0, -142.0)
	f.button_down.connect(func() -> void:
		if puzzle_layer != null:
			_close_puzzle()
		else:
			_open_puzzle())


func _bind_exploration_touch(deck: Node) -> void:
	for direction in ["Up", "Left", "Down", "Right"]:
		var button := deck.get_node(direction) as Button
		var action := "move_" + str(direction).to_lower()
		button.button_down.connect(_press_action.bind(action))
		button.button_up.connect(_release_action.bind(action))
	var interact := deck.get_node("Interact") as Button
	interact.pressed.connect(controller.press_interact)
	var path := deck.get_node("Path") as Button
	path.pressed.connect(controller.press_path)
	var menu := deck.get_node("Menu") as Button
	menu.pressed.connect(open_menu)
	var puzzle := deck.get_node("Puzzle") as Button
	puzzle.pressed.connect(_open_puzzle)


func _touch_button(parent: Control, text: String, size_px: float) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(size_px, size_px)
	b.modulate = Color(1, 1, 1, 0.90)
	b.add_theme_stylebox_override("normal", VfTheme.button_box(Color("#071925cc"), VfTheme.BORDER_GOLD))
	b.add_theme_stylebox_override("pressed", VfTheme.button_box(VfTheme.TEAL_WASH, VfTheme.TEAL))
	b.add_theme_font_size_override("font_size", 22)
	parent.add_child(b)
	return b


func _place(ctrl: Control, ax: float, ay: float, ox: float, oy: float) -> void:
	var size_px := ctrl.custom_minimum_size
	ctrl.anchor_left = ax
	ctrl.anchor_top = ay
	ctrl.anchor_right = ax
	ctrl.anchor_bottom = ay
	ctrl.offset_left = ox
	ctrl.offset_top = oy
	ctrl.offset_right = ox + size_px.x
	ctrl.offset_bottom = oy + size_px.y


func _press_action(action: String) -> void:
	Input.action_press(action)


func _release_action(action: String) -> void:
	Input.action_release(action)


# --- Actual story cinematic, once per save --------------------------------
func _on_story_dialogue_opened(speaker: String, _pages: Array, _id: String) -> void:
	if cinematic_layer != null or state.map_index != 0 or not speaker.to_lower().contains("kakek"):
		return
	if state.has_flag_name("FLAG_CUTSCENE_EAST") or state.has_flag_name("FLAG_QUEST"):
		return
	# The dialogue is already open in the real controller. The cinematic
	# pauses it, then restores the same dialogue; no quest state is skipped.
	if touch_layer != null: touch_layer.hide()
	hud.hide()
	cinematic_layer = CanvasLayer.new()
	cinematic_layer.name = "StoryCinematic"
	cinematic_layer.layer = 50
	_slot("CinematicSlot").add_child(cinematic_layer)
	cinematic = load(CINEMATIC_SCENE_PATH).instantiate()
	cinematic_layer.add_child(cinematic)
	cinematic.audio = AudioService.director
	cinematic.reduced_motion = VfMotion.prefers_reduced_motion() or (_exploration_v2 and VfTheme.session_reduced_motion)
	var ledger := CinematicLedger.new()
	ledger.host = state
	cinematic.finished.connect(_on_story_cinematic_finished)
	cinematic.play(EastCrystalScript.build(), ledger)


func _on_story_cinematic_finished(_did_skip: bool, _first_time: bool) -> void:
	if cinematic_layer != null: cinematic_layer.queue_free()
	cinematic_layer = null
	cinematic = null
	hud.show()
	AudioService.play_field(state.map_index)
	_refresh_touch_visibility()


# --- Integrated battle presentation (world owns the one simulation) -------
func _open_battle_scene(info: Dictionary) -> void:
	if battle_layer != null:
		return
	_dismiss_region()
	session.set_in_battle(true)
	AudioService.play_battle()
	session.journal.mark_enemy_seen(str(info.get("stable_id", "")))
	if touch_layer != null:
		touch_layer.hide()
	hud.hide()
	controller.set_process_unhandled_input(false)
	battle_layer = CanvasLayer.new()
	battle_layer.name = "IntegratedBattle"
	battle_layer.layer = 40
	_slot("BattleSlot").add_child(battle_layer)
	battle_scene = load(BATTLE_SCENE_PATH).instantiate() as Control
	battle_scene.attach_world(controller, state.map_index)
	battle_layer.add_child(battle_scene)
	battle_scene.battle_finished.connect(_close_battle_scene)


func _battle_result_ready(_result: Dictionary) -> void:
	session.set_in_battle(false)
	session.journal.sync_from_stage(session.stage)
	session.sync_supplies_from_stage()
	var outcome := str(_result.get("outcome", ""))
	if outcome == "won":
		AudioService.cue("victory")
	elif outcome == "lost":
		AudioService.cue("defeat")
	# Hold the world until the player dismisses the result overlay.
	if battle_layer != null:
		controller.set_physics_process(false)


func _close_battle_scene(_result: Dictionary) -> void:
	if battle_layer == null:
		return
	play_transition(0.45, 0.3)
	if str(_result.get("outcome", "")) == "won":
		view.burst("quest", controller.player_center())
	battle_layer.queue_free()
	battle_layer = null
	battle_scene = null
	_layout()
	for action in ["move_up", "move_down", "move_left", "move_right", "interact", "ui_accept"]:
		Input.action_release(action)
	controller.set_physics_process(true)
	controller.set_process_unhandled_input(true)
	hud.show()
	AudioService.play_field(state.map_index)
	if touch_layer != null:
		touch_layer.visible = _touch_enabled()


# --- Puzzle panel ---------------------------------------------------------

## Player-facing input for the three math puzzles (F near the puzzle).
func _open_puzzle() -> void:
	var kind := controller.puzzle_kind()
	if kind == "" or puzzle_layer != null or menu_open or battle_layer != null or controller.dialogue_active or controller.battle_active:
		return
	var advanced := not controller.advanced_puzzle_name(kind).is_empty()
	if advanced and controller.advanced_puzzle_locked(kind):
		hud.show_toast("Terkunci: selesaikan %s dulu." % controller.advanced_puzzle_name(controller.advanced_puzzle_prerequisite(kind)))
		return
	# The modal owns input and the world cannot move, battle or save underneath it.
	for action in ["move_up", "move_down", "move_left", "move_right", "interact"]:
		Input.action_release(action)
	get_tree().paused = true
	if touch_layer != null:
		touch_layer.hide()
	puzzle_layer = CanvasLayer.new()
	puzzle_layer.name = "PuzzleInput"
	puzzle_layer.layer = 30
	puzzle_layer.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	_slot("PuzzleSlot").add_child(puzzle_layer)
	var puzzle: Control
	if _exploration_v2 or advanced:
		_dismiss_region()
		hud.hide()
	if advanced:
		puzzle = _instantiate_presentation(ADVANCED_PUZZLE_ROOM) as Control
		if puzzle == null:
			_close_puzzle()
			return
	elif _exploration_v2:
		puzzle = _instantiate_presentation(VECTOR_PUZZLE_V2) as Control
	if puzzle == null:
		puzzle = (load(VECTOR_PUZZLE_SCRIPT) as GDScript).new()
	puzzle_layer.add_child(puzzle)
	if advanced:
		puzzle.solved.connect(_on_advanced_puzzle_solved)
		puzzle.setup(kind, controller.advanced_puzzle_completed(kind))
	else:
		puzzle.setup(controller, kind)
	puzzle.closed.connect(_close_puzzle)
	_qa_flag("Puzzle", true)
	AudioService.cue("menu_open")


func _on_advanced_puzzle_solved(kind: String) -> void:
	if controller.complete_advanced_puzzle(kind):
		session.field_snapshot = controller.save_payload()
		AudioService.cue("confirm")
		if kind == "guardian":
			hud.show_toast("Guardian Eigen dikalahkan. Menara 3/3 tuntas. Simpan progres dengan K atau menu Simpan.")
		elif controller.tower_puzzles_complete():
			hud.show_toast("Menara 3/3 selesai. Simpan progres dengan K atau menu Simpan.")
		elif controller.basement_puzzles_complete():
			hud.show_toast("Basement 4/4 selesai. Tangga keluar menara terbuka. Simpan progres dengan K atau menu Simpan.")
		elif kind == "altar":
			hud.show_toast("Altar ortonormal aktif. Akses L2 terbuka. Simpan progres dengan K atau menu Simpan.")
		else:
			hud.show_toast("Panel terverifikasi. Simpan progres dengan K atau menu Simpan.")


func _close_puzzle() -> void:
	if puzzle_layer == null:
		return
	AudioService.cue("menu_close")
	puzzle_layer.queue_free()
	puzzle_layer = null
	_qa_flag("Puzzle", false)
	get_tree().paused = false
	hud.show()
	if touch_layer != null:
		touch_layer.visible = _touch_enabled()


# --- Save / load ---------------------------------------------------------

## Full quick-save payload: the world snapshot plus the session bits the
## world payload does not carry (journal, slot bookkeeping, exact position).
func quick_save_payload() -> Dictionary:
	var session_block: Dictionary = _gd_session_save_block()
	_ensure_rust()
	if _rust != null:
		session_block = _rust.call("session_save_block", session.position, session.spotted_count,
			session.current_slot, session.revision, session.journal.to_dict())
	return {
		"world": controller.save_payload(),
		"session": session_block,
	}


func _gd_session_save_block() -> Dictionary:
	return {
		"position": [session.position.x, session.position.y],
		"spotted_count": session.spotted_count,
		"slot": session.current_slot,
		"revision": session.revision,
		"journal": session.journal.to_dict(),
	}


## Applies a quick-save payload. Old payloads that only contain "world" are
## still accepted (the session block is an additive extension).
func apply_quick_save(data: Dictionary) -> bool:
	if data.is_empty() or not (data.get("world") is Dictionary):
		return false
	if not controller.load_payload(data["world"]):
		return false
	var rpg: Dictionary = data.get("session", {})
	if not rpg.is_empty():
		if _rust != null:
			var block: Dictionary = _rust.call("read_session_block", data, session.spotted_count,
				session.current_slot, session.revision)
			session.journal.from_dict(block["journal"])
			if block["position"] is Vector2:
				session.position = block["position"]
			session.spotted_count = int(block["spotted_count"])
			session.current_slot = int(block["slot"])
			session.revision = int(block["revision"])
		else:
			_gd_apply_session_block(rpg)
	session.field_snapshot = controller.save_payload()
	session.sync_context()
	return true


func _gd_apply_session_block(rpg: Dictionary) -> void:
	session.journal.from_dict(rpg.get("journal", {}))
	var pos: Array = rpg.get("position", [])
	if pos.size() == 2:
		session.position = Vector2(float(pos[0]), float(pos[1]))
	session.spotted_count = int(rpg.get("spotted_count", session.spotted_count))
	session.current_slot = int(rpg.get("slot", session.current_slot))
	session.revision = int(rpg.get("revision", session.revision))


func save_world() -> void:
	var ss := get_node_or_null("/root/SaveService")
	if ss == null:
		hud.show_toast("SaveService tidak tersedia.")
		return
	var err: int = ss.save_game(quick_save_payload())
	if err == OK:
		hud.show_toast("Dunia tersimpan (K).")
	else:
		hud.show_toast("Gagal menyimpan: " + ss.last_error)


func load_world() -> void:
	var ss := get_node_or_null("/root/SaveService")
	if ss == null:
		hud.show_toast("SaveService tidak tersedia.")
		return
	var data: Dictionary = ss.load_game()
	if data.is_empty() or not data.has("world"):
		hud.show_toast("Belum ada simpanan dunia.")
		return
	if apply_quick_save(data):
		hud.show_toast("Dunia dimuat (L).")
	else:
		hud.show_toast("Simpanan dunia tidak valid.")


## Continue from the title: prefer the world quick-save, then the RPG slot.
func _load_pending_save() -> void:
	var slot := App.pending_slot
	App.pending_slot = -1
	if slot <= 0 and SaveService.has_save():
		load_world()
		return
	if slot <= 0:
		for row in session.slot_summaries():
			if bool(row.get("ok", false)):
				slot = int(row.get("slot", 1))
				break
	if slot > 0:
		var result := session.load_slot(slot)
		if not bool(result.get("ok", false)):
			hud.show_toast("Simpanan tidak dapat dimuat.")


func _on_slot_loaded(_slot: int) -> void:
	var copy := session.field_snapshot.duplicate(true)
	copy["map_index"] = clampi(int(session.stage.map_id), 0, maxi(0, defs.maps.size() - 1))
	copy["player_x"] = session.position.x
	copy["player_y"] = session.position.y
	copy["stage"] = session.stage.to_dict()
	copy["party"] = session.party.to_dict()
	if not copy.has("visited"):
		copy["visited"] = [copy["map_index"]]
	controller.load_payload(copy)
	session.sync_supplies_from_stage()
	hud.show_toast("Simpanan dimuat.")
	if menu_open:
		close_menu.call_deferred()


# --- QA bridge -----------------------------------------------------------

func _qa_init() -> void:
	if OS.has_feature("web") and OS.has_feature("qa_bridge"):
		JavaScriptBridge.eval("window.__vvReady = false;")
		JavaScriptBridge.eval("window.__vvCmd = function(c){ (window.__vvCmdQueue = window.__vvCmdQueue || []).push(String(c)); };")
		JavaScriptBridge.eval("window.__vvState = {};")
		JavaScriptBridge.eval("window.__vvMenu = false; window.__vvPuzzle = false;")
		JavaScriptBridge.eval("window.__vvShots = window.__vvShots || {}; window.__vvShotKeys = window.__vvShotKeys || [];")


## Modal flags for Web QA. The world pauses while a modal is open, so the
## periodic __vvState publisher cannot report them; these mirror the modal
## ownership at the moment it changes and are QA-build only.
func _qa_flag(key: String, value: bool) -> void:
	if OS.has_feature("web") and OS.has_feature("qa_bridge"):
		JavaScriptBridge.eval("window.__vv%s = %s;" % [key, "true" if value else "false"])


func _poll_commands() -> void:
	if OS.has_feature("web") and OS.has_feature("qa_bridge"):
		while true:
			var raw := str(JavaScriptBridge.eval(
				"window.__vvCmdQueue && window.__vvCmdQueue.length ? window.__vvCmdQueue.shift() : ''"))
			if raw == "" or raw == "<null>":
				break
			_cmd_line_queue.append(raw)
	while not _cmd_line_queue.is_empty():
		_run_command(_cmd_line_queue.pop_front())


func _split_command(cmd: String) -> Dictionary:
	_ensure_rust()
	if _rust != null:
		return _rust.call("split_command", cmd)
	var parts := cmd.split(":", true, 1)
	return {"head": parts[0], "arg": parts[1] if parts.size() > 1 else ""}


func _run_command(cmd: String) -> void:
	var parts := _split_command(cmd)
	var head := str(parts["head"])
	var arg := str(parts["arg"])
	match head:
		"shot":
			_shot_requested = arg if arg != "" else "manual"
		"hud":
			hud.visible = arg == "on"
		"log":
			debug_log = arg == "on"
		"save":
			save_world()
		"load":
			load_world()
		"vf2fixture":
			if OS.has_feature("web") and OS.has_feature("qa_bridge"):
				# Exercise the real controls from a reproducible action-ready state.
				var job := int(session.party.primary_job(0))
				session.party.jobs.jp[0][job] = 6
				session.party.hp[0] = maxi(1, session.party.max_hp(0) - 30)
				state.stage.coins = 100
				state.stage.tonics = 1
				session.sync_supplies_from_stage()
		"battleui":
			# Web QA only: choose the battle presentation before an encounter.
			if OS.has_feature("web") and OS.has_feature("qa_bridge"):
				ProjectSettings.set_setting("vector_flow/use_battle_v2", arg != "legacy")
		"encounter":
			# Web QA only: enter a representative encounter through the same
			# start_battle entry the world uses for real encounters.
			if OS.has_feature("web") and OS.has_feature("qa_bridge"):
				controller.start_battle({"kind": int(arg), "hp": 4, "stable_id": "browser-qa"})
		"touch":
			if arg == "on" and touch_layer == null:
				_build_touch_controls(true)
		"env":
			# Web/native QA: toggle the living-world presentation for A/B shots.
			if view != null and view.environment != null:
				view.environment.enabled = arg != "off"
				print("[ENV] ", view.environment.debug_summary())
		_:
			if not controller.run_command(cmd):
				print("[WORLD] unknown QA command: ", cmd)
	if debug_log:
		print("[QA] cmd=", cmd)


func _publish_state() -> void:
	if not (OS.has_feature("web") and OS.has_feature("qa_bridge")):
		return
	var st := controller.get_state()
	st = _merge_state(st)
	st["objective_hud"] = hud.objective_label.text
	st["clue_hud"] = hud.clue_label.text
	st["direction_hud"] = hud.direction_label.text
	st["region_hud"] = hud.region_label.text
	st["prompt_hud"] = hud.prompt_label.text
	st["dialogue_hud"] = hud.dialogue_panel.visible
	st["minimap_w"] = hud.minimap.size.x
	st["minimap_h"] = hud.minimap.size.y
	st["hud_root_w"] = hud.root.size.x
	st["hud_root_h"] = hud.root.size.y
	var result_node: Node = battle_scene.find_child("Result", true, false) if battle_scene != null else null
	st["battle_v2"] = battle_scene != null and battle_scene.find_child("BattleInterfaceV2", true, false) != null
	st["battle_result"] = result_node != null and (result_node as Control).visible
	JavaScriptBridge.eval("window.__vvState = %s;" % JSON.stringify(st))


func _merge_state(st: Dictionary) -> Dictionary:
	_ensure_rust()
	if _rust != null:
		return _rust.call("merge_state", st, get_viewport().get_visible_rect().size,
			display.position, display.size, Engine.get_frames_per_second(),
			debug_log, _exploration_v2, puzzle_layer != null, menu_open)
	return _gd_merge_state(st)


func _gd_merge_state(st: Dictionary) -> Dictionary:
	st["viewport_w"] = get_viewport().get_visible_rect().size.x
	st["viewport_h"] = get_viewport().get_visible_rect().size.y
	st["display_x"] = display.position.x
	st["display_y"] = display.position.y
	st["display_w"] = display.size.x
	st["display_h"] = display.size.y
	st["fps"] = Engine.get_frames_per_second()
	st["debug_log"] = debug_log
	st["exploration_v2"] = _exploration_v2
	st["puzzle_open"] = puzzle_layer != null
	st["menu_open"] = menu_open
	return st


func _capture_shot(key: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		if debug_log:
			print("[SHOT] empty image for ", key)
		return
	if debug_log:
		print("[SHOT] key=%s size=%s web=%s dir=%s" % [key, str(img.get_size()), str(OS.has_feature("web")), _native_shot_dir])
	if OS.has_feature("web") and OS.has_feature("qa_bridge"):
		var b64 := Marshalls.raw_to_base64(img.save_png_to_buffer())
		JavaScriptBridge.eval("window.__vvShots['%s'] = 'data:image/png;base64,%s'; window.__vvShotKeys.push('%s');" % [key, b64, key])
	elif _native_shot_dir != "":
		DirAccess.make_dir_recursive_absolute(_native_shot_dir)
		img.save_png(_native_shot_dir.path_join(key + ".png"))


# --- Command line (native proof runs) -------------------------------------

func _parse_cmdline() -> void:
	var args: Array = []
	for raw_arg in OS.get_cmdline_user_args():
		args.append(str(raw_arg))
	_ensure_rust()
	var plan: Dictionary = _gd_parse_cmdline(args) if _rust == null else _rust.call("parse_cmdline", args)
	if bool(plan.get("autoroute", false)):
		controller.start_normal_route()
	if bool(plan.get("debug_log", false)):
		debug_log = true
	if bool(plan.get("exit_on_route", false)):
		_exit_on_route = true
	for command in plan.get("commands", []):
		_cmd_line_queue.append(str(command))
	var shot_dir := str(plan.get("shot_dir", ""))
	if shot_dir != "":
		_native_shot_dir = shot_dir
	if bool(plan.get("auto_shots", false)):
		_auto_shots = true
	if bool(plan.get("no_encounters", false)):
		controller.encounters_enabled = false


func _gd_parse_cmdline(args: Array) -> Dictionary:
	var plan := {
		"autoroute": false, "debug_log": false, "exit_on_route": false,
		"auto_shots": false, "no_encounters": false, "shot_dir": "", "commands": [],
	}
	for arg in args:
		if arg == "--autoroute":
			plan["autoroute"] = true
		elif arg == "--log":
			plan["debug_log"] = true
		elif arg == "--exit-on-route":
			plan["exit_on_route"] = true
		elif arg.begins_with("--cmd="):
			plan["commands"].append(arg.substr(6))
		elif arg.begins_with("--shot-dir="):
			plan["shot_dir"] = arg.substr(11)
		elif arg == "--shots":
			plan["auto_shots"] = true
		elif arg == "--no-encounters":
			plan["no_encounters"] = true
	return plan

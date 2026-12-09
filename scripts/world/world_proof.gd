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
const Hud = preload("res://scripts/world/hud.gd")
const PlayerMover = preload("res://scripts/world/player_mover.gd")
const RpgSessionScript = preload("res://core/rpg/rpg_session.gd")

const LOGICAL_SIZE := Vector2(240.0, 160.0)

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

var session: RpgSession
var menu_layer: CanvasLayer
var menu_open := false
var touch_layer: CanvasLayer
var puzzle_layer: CanvasLayer
var puzzle_panel: PanelContainer
var puzzle_title: Label
var puzzle_input: LineEdit
var puzzle_forest_row: HBoxContainer
var puzzle_kind := ""

const PUZZLE_TITLES := {
	"vector_gate": "Gerbang Vektor · masukkan jumlah vektor (x,y)",
	"harbor": "Bagan Pelabuhan · masukkan hasil titik",
	"forest": "Arus Hutan · pilih arus lalu Coba",
}


func _ready() -> void:
	# One authoritative RPG state shared with the Vector Flow menu pages.
	session = RpgSessionScript.shared()
	defs = WorldDefs.new()
	state = WorldState.new(session.catalog, session.stage, session.party)
	controller = WorldController.new()
	controller.name = "WorldController"
	add_child(controller)
	controller.setup(defs, state)
	controller.reset_world()

	_build_display()

	view = WorldView.new()
	sub_viewport.add_child(view)
	view.build(defs, controller)

	hud = Hud.new()
	hud.name = "HUD"
	add_child(hud)
	hud.build(defs, controller)
	_build_touch_controls()

	_connect_signals()
	get_viewport().size_changed.connect(_layout)
	_layout()
	_parse_cmdline()
	_qa_init()
	if App.pending_load:
		App.pending_load = false
		_load_pending_save()


func _build_display() -> void:
	sub_viewport = SubViewport.new()
	sub_viewport.name = "WorldViewport"
	sub_viewport.size = Vector2i(int(LOGICAL_SIZE.x), int(LOGICAL_SIZE.y))
	sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub_viewport.gui_disable_input = true
	add_child(sub_viewport)

	display = TextureRect.new()
	display.name = "WorldDisplay"
	display.texture = sub_viewport.get_texture()
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	display.stretch_mode = TextureRect.STRETCH_SCALE
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(display)


func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	var rect := PlayerMover.fit_rect(vp, LOGICAL_SIZE)
	display.position = rect.position.round()
	display.size = rect.size.round()


func _connect_signals() -> void:
	controller.toast.connect(func(text: String) -> void: hud.show_toast(text))
	controller.map_changed.connect(_on_map_changed)
	controller.clue_added.connect(func(_id: String, text: String) -> void: hud.show_toast("Petunjuk baru: " + text))
	controller.portal_used.connect(func(from_map: int, to_map: int) -> void:
		hud.show_toast("Portal: %s -> %s" % [defs.map_name(from_map), defs.map_name(to_map)]))
	controller.save_requested.connect(save_world)
	controller.load_requested.connect(load_world)
	controller.route_stage_changed.connect(_on_route_stage)
	controller.dialogue_opened.connect(func(_s: String, _p: Array, _id: String) -> void:
		if _auto_shots:
			var sid := _id.get_slice(":", 1)
			if sid == "":
				sid = "open"
			_request_shot("03-dialogue-%s" % sid)
	)


func _request_shot(key: String) -> void:
	if _shot_requested == "":
		_shot_requested = key


func _on_map_changed(index: int) -> void:
	hud.show_toast(defs.map_name(index))
	if debug_log:
		print("[WORLD] map=%d %s" % [index, defs.map_name(index)])
	if _auto_shots:
		_request_shot("04-map-%d-%s" % [index, defs.map_name(index).to_lower().replace(" ", "-")])


func _on_route_stage(stage: String) -> void:
	if debug_log:
		print("[ROUTE] stage=", stage, " state=", controller.get_state())
	if _auto_shots and stage == "talk_kakek":
		_request_shot("02-kakek-prompt")
	if stage == "arrived" or stage == "stuck":
		var st := controller.get_state()
		print("[ROUTE] %s map=%d (%s) pos=%.2f,%.2f tile=%d,%d flags=%d portal_uses=%d ticks=%d" % [
			stage, int(st["map"]), st["map_name"], float(st["x"]), float(st["y"]),
			int(st["tile_x"]), int(st["tile_y"]), int(st["flags"]), int(st["portal_uses"]), int(st["ticks"])])
		if _exit_on_route and not _route_reported:
			_route_reported = true
			get_tree().quit(0 if stage == "arrived" else 1)


# --- Process -------------------------------------------------------------

func _process(delta: float) -> void:
	_poll_commands()
	if view != null:
		view.sync(delta)
	if hud != null:
		hud.refresh(controller)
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


func open_menu() -> void:
	if menu_open or controller.battle_active or controller.dialogue_active:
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
	menu_open = true
	# The menu is a pause menu (PROCESS_MODE_WHEN_PAUSED): pause the world so
	# its input and simulation stop while it is open.
	get_tree().paused = true
	var hub_scene := load("res://scenes/boot/MenuHub.tscn") as PackedScene
	menu_layer = hub_scene.instantiate()
	add_child(menu_layer)
	menu_layer.closed.connect(close_menu)


func close_menu() -> void:
	menu_open = false
	if is_instance_valid(menu_layer):
		menu_layer.queue_free()
	menu_layer = null
	get_tree().paused = false


# --- Touch controls -------------------------------------------------------

func _touch_enabled() -> bool:
	return DisplayServer.is_touchscreen_available() or get_viewport().get_visible_rect().size.x < 600.0


## On-screen d-pad and action buttons for touch devices (Web mobile).
## Movement drives the InputMap actions; A/P call the controller's public
## press methods so field edges work exactly like the keyboard.
func _build_touch_controls(force := false) -> void:
	if not force and not _touch_enabled():
		return
	touch_layer = CanvasLayer.new()
	touch_layer.name = "TouchControls"
	touch_layer.layer = 15
	add_child(touch_layer)
	var root := Control.new()
	root.name = "TouchRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_layer.add_child(root)

	var dpad := [
		["▲", "move_up", 0], ["◀", "move_left", 1], ["▼", "move_down", 2], ["▶", "move_right", 3],
	]
	for entry in dpad:
		var b := _touch_button(root, str(entry[0]), 56.0)
		# up/left on top row, down/right on bottom row
		var col := int(entry[2]) % 2
		var row := 0 if int(entry[2]) < 2 else 1
		_place(b, 0.0, 1.0, 20.0 + col * 60.0, -176.0 + row * 60.0)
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

	var m := _touch_button(root, "☰", 56.0)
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


func _touch_button(parent: Control, text: String, size_px: float) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(size_px, size_px)
	b.modulate = Color(1, 1, 1, 0.82)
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


# --- Puzzle panel ---------------------------------------------------------

## Player-facing input for the three math puzzles (F near the puzzle).
func _open_puzzle() -> void:
	var kind := controller.puzzle_kind()
	if kind == "" or puzzle_layer != null or menu_open or controller.dialogue_active:
		return
	puzzle_kind = kind
	controller.set_physics_process(false)
	puzzle_layer = CanvasLayer.new()
	puzzle_layer.name = "PuzzleInput"
	puzzle_layer.layer = 18
	add_child(puzzle_layer)
	var root := Control.new()
	root.name = "PuzzleRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	puzzle_layer.add_child(root)
	puzzle_panel = PanelContainer.new()
	puzzle_panel.anchor_left = 0.5
	puzzle_panel.anchor_top = 0.5
	puzzle_panel.anchor_right = 0.5
	puzzle_panel.anchor_bottom = 0.5
	puzzle_panel.offset_left = -300.0
	puzzle_panel.offset_top = -110.0
	puzzle_panel.offset_right = 300.0
	puzzle_panel.offset_bottom = 110.0
	root.add_child(puzzle_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	puzzle_panel.add_child(box)
	puzzle_title = Label.new()
	puzzle_title.text = str(PUZZLE_TITLES.get(kind, "Teka-teki"))
	puzzle_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(puzzle_title)
	puzzle_input = LineEdit.new()
	puzzle_input.placeholder_text = "x,y" if kind == "vector_gate" else "angka"
	puzzle_input.visible = kind != "forest"
	puzzle_input.text_submitted.connect(func(_t: String) -> void: _submit_puzzle())
	box.add_child(puzzle_input)
	puzzle_forest_row = HBoxContainer.new()
	puzzle_forest_row.visible = kind == "forest"
	box.add_child(puzzle_forest_row)
	if kind == "forest":
		for i in 3:
			var b := Button.new()
			b.text = "Arus %d" % (i + 1)
			b.pressed.connect(_toggle_current.bind(i))
			puzzle_forest_row.add_child(b)
		var try_btn := Button.new()
		try_btn.text = "Coba"
		try_btn.pressed.connect(func() -> void: controller.try_forest_current())
		puzzle_forest_row.add_child(try_btn)
	var actions := HBoxContainer.new()
	box.add_child(actions)
	var submit := Button.new()
	submit.text = "Kirim"
	submit.visible = kind != "forest"
	submit.pressed.connect(_submit_puzzle)
	actions.add_child(submit)
	var close := Button.new()
	close.text = "Tutup (F)"
	close.pressed.connect(_close_puzzle)
	actions.add_child(close)
	if puzzle_input.visible:
		puzzle_input.grab_focus()


func _toggle_current(index: int) -> void:
	controller.toggle_forest_current(index)


func _submit_puzzle() -> void:
	match puzzle_kind:
		"vector_gate":
			var parts := puzzle_input.text.split(",")
			if parts.size() != 2:
				hud.show_toast("Format jawaban: x,y")
				return
			controller.submit_vector_gate(Vector2i(int(parts[0].strip_edges()), int(parts[1].strip_edges())))
		"harbor":
			controller.submit_harbor_chart(int(puzzle_input.text.strip_edges()))
	_close_puzzle()


func _close_puzzle() -> void:
	if puzzle_layer == null:
		return
	puzzle_layer.queue_free()
	puzzle_layer = null
	puzzle_kind = ""
	controller.set_physics_process(true)


# --- Save / load ---------------------------------------------------------

func save_world() -> void:
	var ss := get_node_or_null("/root/SaveService")
	if ss == null:
		hud.show_toast("SaveService tidak tersedia.")
		return
	var err: int = ss.save_game({"world": controller.save_payload()})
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
	if controller.load_payload(data["world"]):
		hud.show_toast("Dunia dimuat (L).")
	else:
		hud.show_toast("Simpanan dunia tidak valid.")


## Continue from the title: prefer the world quick-save, then the RPG slot.
func _load_pending_save() -> void:
	if SaveService.has_save():
		load_world()
		return
	var result: Dictionary = session.load_slot(1)
	if not bool(result.get("ok", false)):
		return
	state.map_index = clampi(int(session.stage.map_id), 0, maxi(0, defs.maps.size() - 1))
	state.player_pos = session.position
	state.mark_visited(state.map_index)
	state.stage.set_map(state.map_index)
	controller.director.sync_from_stage()
	controller.map_changed.emit(state.map_index)
	controller.coins_changed.emit(state.stage.coins)
	controller.objective_changed.emit(controller.objective_text())
	hud.show_toast("Simpanan dimuat.")


# --- QA bridge -----------------------------------------------------------

func _qa_init() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__vvReady = false;")
		JavaScriptBridge.eval("window.__vvCmd = function(c){ (window.__vvCmdQueue = window.__vvCmdQueue || []).push(String(c)); };")
		JavaScriptBridge.eval("window.__vvState = {};")
		JavaScriptBridge.eval("window.__vvShots = window.__vvShots || {}; window.__vvShotKeys = window.__vvShotKeys || [];")


func _poll_commands() -> void:
	if OS.has_feature("web"):
		while true:
			var raw := str(JavaScriptBridge.eval(
				"window.__vvCmdQueue && window.__vvCmdQueue.length ? window.__vvCmdQueue.shift() : ''"))
			if raw == "" or raw == "<null>":
				break
			_cmd_line_queue.append(raw)
	while not _cmd_line_queue.is_empty():
		_run_command(_cmd_line_queue.pop_front())


func _run_command(cmd: String) -> void:
	var parts := cmd.split(":", true, 1)
	var head := parts[0]
	var arg := parts[1] if parts.size() > 1 else ""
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
		"touch":
			if arg == "on" and touch_layer == null:
				_build_touch_controls(true)
		_:
			if not controller.run_command(cmd):
				print("[WORLD] unknown QA command: ", cmd)
	if debug_log:
		print("[QA] cmd=", cmd)


func _publish_state() -> void:
	if not OS.has_feature("web"):
		return
	var st := controller.get_state()
	st["viewport_w"] = get_viewport().get_visible_rect().size.x
	st["viewport_h"] = get_viewport().get_visible_rect().size.y
	st["display_x"] = display.position.x
	st["display_y"] = display.position.y
	st["display_w"] = display.size.x
	st["display_h"] = display.size.y
	st["fps"] = Engine.get_frames_per_second()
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
	st["debug_log"] = debug_log
	JavaScriptBridge.eval("window.__vvState = %s;" % JSON.stringify(st))


func _capture_shot(key: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		if debug_log:
			print("[SHOT] empty image for ", key)
		return
	if debug_log:
		print("[SHOT] key=%s size=%s web=%s dir=%s" % [key, str(img.get_size()), str(OS.has_feature("web")), _native_shot_dir])
	if OS.has_feature("web"):
		var b64 := Marshalls.raw_to_base64(img.save_png_to_buffer())
		JavaScriptBridge.eval("window.__vvShots['%s'] = 'data:image/png;base64,%s'; window.__vvShotKeys.push('%s');" % [key, b64, key])
	elif _native_shot_dir != "":
		DirAccess.make_dir_recursive_absolute(_native_shot_dir)
		img.save_png(_native_shot_dir.path_join(key + ".png"))


# --- Command line (native proof runs) -------------------------------------

func _parse_cmdline() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--autoroute":
			controller.start_normal_route()
		elif arg == "--log":
			debug_log = true
		elif arg == "--exit-on-route":
			_exit_on_route = true
		elif arg.begins_with("--cmd="):
			_cmd_line_queue.append(arg.substr(6))
		elif arg.begins_with("--shot-dir="):
			_native_shot_dir = arg.substr(11)
		elif arg == "--shots":
			_auto_shots = true
		elif arg == "--no-encounters":
			controller.encounters_enabled = false

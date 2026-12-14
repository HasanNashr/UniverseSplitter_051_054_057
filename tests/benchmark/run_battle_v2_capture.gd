extends Node
## Developer capture harness for Battle V2 presentation (not a test).
##
## Usage:
##   godot --path . --resolution 1280x720 res://tests/benchmark/BattleV2Capture.tscn \
##     -- --shot-dir=E:/path/shots --kind=3 --hp=50 [--large-text]
##
## It mounts the real BattleScene with Battle V2, starts one encounter directly
## and captures the command, skill, target and boosted command states. It never
## touches save files or the world.

const BATTLE := preload("res://scenes/battle/BattleScene.tscn")

var _shot_dir := ""
var _kind := 3
var _hp := 50
var _window := Vector2i.ZERO
var _region := 0
var _guides := false
var _representative := false
## QA-only per-background filter comparison ("nearest" or "linear"); empty
## keeps whatever the background script chose.
var _bg_filter := ""
## QA-only old-art override check: disables the landscape plate for this run.
var _bg_legacy := false
var _battle: BattleScene


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-dir="):
			_shot_dir = arg.trim_prefix("--shot-dir=")
		elif arg.begins_with("--kind="):
			_kind = int(arg.trim_prefix("--kind="))
		elif arg.begins_with("--hp="):
			_hp = int(arg.trim_prefix("--hp="))
		elif arg.begins_with("--window="):
			var parts := arg.trim_prefix("--window=").split("x")
			if parts.size() == 2:
				_window = Vector2i(int(parts[0]), int(parts[1]))
		elif arg.begins_with("--region="):
			_region = int(arg.trim_prefix("--region="))
		elif arg.begins_with("--text-scale="):
			VfTheme.session_text_scale = float(arg.trim_prefix("--text-scale="))
		elif arg == "--guides":
			_guides = true
		elif arg == "--representative":
			_representative = true
		elif arg.begins_with("--bg-filter="):
			_bg_filter = arg.trim_prefix("--bg-filter=")
		elif arg == "--bg-legacy":
			_bg_legacy = true
		elif arg == "--large-text":
			VfTheme.session_text_scale = 1.5
		elif arg == "--lighting9":
			ProjectSettings.set_setting(RegionEnvironment.LIGHTING_SETTING, true)
	if DisplayServer.get_name() == "headless":
		push_error("BattleV2Capture needs a rendering display (no headless).")
		get_tree().quit(2)
		return
	# The OS window manager may reserve a title bar, so --resolution alone can
	# land a few pixels short of the requested client size. An explicit
	# --window=WxH sets the real viewport size before anything is captured.
	if _window != Vector2i.ZERO:
		get_window().size = _window
		await get_tree().process_frame
		await get_tree().process_frame
	ProjectSettings.set_setting(BattleScene.V2_SETTING, true)
	_battle = BATTLE.instantiate() as BattleScene
	add_child(_battle)
	await get_tree().process_frame
	_battle.arena.region_index = _region
	_battle.start_encounter(_kind, _hp, _hp)
	if _bg_legacy:
		var legacy_backdrop := _battle.arena.get_node_or_null("BattleBackground") as BattleBackground
		if legacy_backdrop != null and legacy_backdrop._active_preset != null:
			legacy_backdrop._active_preset.landscape_plate_enabled = false
			legacy_backdrop._configure_landscape()
			var legacy_texture := legacy_backdrop.far.texture.resource_path if legacy_backdrop.far != null and legacy_backdrop.far.texture != null else "null"
			print("BG LEGACY OVERRIDE: landscape_plate_enabled=false far_texture=", legacy_texture)
	if not _bg_filter.is_empty():
		var backdrop := _battle.arena.get_node_or_null("BattleBackground") as BattleBackground
		if backdrop != null and backdrop.far != null:
			backdrop.far.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if _bg_filter == "nearest" else CanvasItem.TEXTURE_FILTER_LINEAR
			var far_texture := backdrop.far.texture.resource_path if backdrop.far.texture != null else "null"
			print("BG FILTER ", _bg_filter, " -> ", backdrop.far.texture_filter, " far_texture=", far_texture)
	for tick in 200:
		if _battle.state.phase == CombatTypes.Phase.MENU:
			break
		_battle.controller.tick(0)
	# Development-only ground-plane guides (horizon, feet band, HUD-safe rect,
	# final anchors) over the live battlefield.
	if _guides:
		var guide := BattlefieldDebugGuides.new()
		guide.arena = _battle.arena
		_battle.arena.add_child(guide)
	await get_tree().create_timer(0.45).timeout
	await _capture("command")
	var ui := _battle.find_child("BattleInterfaceV2", true, false) as Control
	var commands := _battle.find_child("Commands", true, false) as BattleCommandsV2
	if ui != null and commands != null:
		commands.find_child("Skills", true, false).emit_signal("pressed")
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().create_timer(0.3).timeout
		await _capture("skill-picker")
		if _representative:
			get_tree().quit(0)
			return
		var target := ui.find_child("EnemyTarget", true, false) as Button
		if target != null and target.visible:
			await _capture("target")
		commands.find_child("Back", true, false).emit_signal("pressed")
		await get_tree().process_frame
		commands.find_child("BoostUp", true, false).emit_signal("pressed")
		await get_tree().process_frame
		await get_tree().create_timer(0.25).timeout
		await _capture("boost")
		# Attack presentation: run one basic attack through the real command
		# path, land the timing input and capture the lunge frame.
		var quick := commands.find_child("Quick", true, false) as Button
		if quick != null:
			quick.emit_signal("pressed")
			await get_tree().process_frame
			var enemy_target := ui.find_child("EnemyTarget", true, false) as Button
			if enemy_target != null and enemy_target.visible:
				enemy_target.emit_signal("pressed")
				await get_tree().process_frame
			var enter := InputEventKey.new()
			enter.keycode = KEY_ENTER
			enter.pressed = true
			get_viewport().push_input(enter)
			await get_tree().process_frame
			var enter_up := enter.duplicate() as InputEventKey
			enter_up.pressed = false
			get_viewport().push_input(enter_up)
			for tick in 8:
				_battle.controller.tick(0)
			await get_tree().create_timer(0.12).timeout
			await _capture("attack")
	print("BATTLE V2 CAPTURE: kind=%d hp=%d dir=%s" % [_kind, _hp, _shot_dir])
	get_tree().quit(0)


func _capture(name: String) -> void:
	if _shot_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_shot_dir)
	var path := _shot_dir.path_join("%s-%d.png" % [name, _kind])
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("CAPTURE ", path, " -> ", error_string(err))

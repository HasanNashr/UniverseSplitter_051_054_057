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
##
## Port ke Rust (gdext): VvRunBattleV2Capture memegang parsing argumen; Node ini
## tetap memegang BattleScene, sinyal UI dan penyimpanan PNG. Bila ekstensi tidak
## dimuat, metode jatuh ke implementasi GDScript asli (_gd).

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
	_apply_args(OS.get_cmdline_user_args())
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
		if "--vector-modes" in OS.get_cmdline_user_args():
			commands.find_child("BoostUp", true, false).emit_signal("pressed")
			await get_tree().process_frame
		commands.find_child("Skills", true, false).emit_signal("pressed")
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().create_timer(0.3).timeout
		await _capture("skill-picker")
		if "--vector-modes" in OS.get_cmdline_user_args():
			var mode_button := ui.find_child("VectorMode", true, false) as Button
			var scroll := commands.find_child("SkillScroll", true, false) as ScrollContainer
			var diagram := ui.find_child("VectorDiagram", true, false) as Control
			if not mode_button.is_visible_in_tree():
				push_error("--vector-modes needs a vector-enabled encounter (use --kind=0).")
				get_tree().quit(2)
				return
			var comparison := ui.find_child("Comparison", true, false) as Control
			scroll.ensure_control_visible(comparison)
			await get_tree().process_frame
			await _capture("numeric-preview")
			for mode_name in ["resultan", "skalar", "dot", "proyeksi"]:
				mode_button.pressed.emit()
				for frame in 5:
					await get_tree().process_frame
				scroll.ensure_control_visible(diagram)
				await get_tree().process_frame
				print("VECTOR SCROLL ", mode_name, " offset=", scroll.scroll_vertical, " region=", scroll.get_global_rect(), " diagram=", diagram.get_global_rect())
				await _capture(mode_name)
			get_tree().quit(0)
			return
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
	var path := _shot_dir.path_join(_capture_file(name, _kind))
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("CAPTURE ", path, " -> ", error_string(err))


## --- Shim Rust (gdext) + implementasi GDScript asli ---


func _apply_args(args: PackedStringArray) -> void:
	var parsed := _parse_args_plan(args)
	_shot_dir = String(parsed["shot_dir"])
	_kind = int(parsed["kind"])
	_hp = int(parsed["hp"])
	_window = parsed["window"]
	_region = int(parsed["region"])
	if bool(parsed["text_scale_changed"]):
		VfTheme.session_text_scale = float(parsed["text_scale"])
	_guides = bool(parsed["guides"])
	_representative = bool(parsed["representative"])
	_bg_filter = String(parsed["bg_filter"])
	_bg_legacy = bool(parsed["bg_legacy"])
	if bool(parsed["lighting9"]):
		ProjectSettings.set_setting(RegionEnvironment.LIGHTING_SETTING, true)


func _parse_args_plan(args: PackedStringArray) -> Dictionary:
	if ClassDB.class_exists("VvRunBattleV2Capture"):
		return ClassDB.class_call_static("VvRunBattleV2Capture", "parse_args", _plain_args(args), VfTheme.session_text_scale)
	return _gd_parse_args(args)


func _capture_file(name: String, p_kind: int) -> String:
	if ClassDB.class_exists("VvRunBattleV2Capture"):
		return ClassDB.class_call_static("VvRunBattleV2Capture", "capture_file", name, p_kind)
	return _gd_capture_file(name, p_kind)


func _plain_args(args: PackedStringArray) -> Array:
	var plain: Array = []
	for arg in args:
		plain.append(arg)
	return plain


func _gd_parse_args(args: PackedStringArray) -> Dictionary:
	var out := {
		"shot_dir": "",
		"kind": 3,
		"hp": 50,
		"window": Vector2i.ZERO,
		"region": 0,
		"text_scale": VfTheme.session_text_scale,
		"text_scale_changed": false,
		"guides": false,
		"representative": false,
		"bg_filter": "",
		"bg_legacy": false,
		"lighting9": false,
	}
	for arg in args:
		if arg.begins_with("--shot-dir="):
			out["shot_dir"] = arg.trim_prefix("--shot-dir=")
		elif arg.begins_with("--kind="):
			out["kind"] = int(arg.trim_prefix("--kind="))
		elif arg.begins_with("--hp="):
			out["hp"] = int(arg.trim_prefix("--hp="))
		elif arg.begins_with("--window="):
			var parts := arg.trim_prefix("--window=").split("x")
			if parts.size() == 2:
				out["window"] = Vector2i(int(parts[0]), int(parts[1]))
		elif arg.begins_with("--region="):
			out["region"] = int(arg.trim_prefix("--region="))
		elif arg.begins_with("--text-scale="):
			out["text_scale"] = float(arg.trim_prefix("--text-scale="))
			out["text_scale_changed"] = true
		elif arg == "--guides":
			out["guides"] = true
		elif arg == "--representative":
			out["representative"] = true
		elif arg.begins_with("--bg-filter="):
			out["bg_filter"] = arg.trim_prefix("--bg-filter=")
		elif arg == "--bg-legacy":
			out["bg_legacy"] = true
		elif arg == "--large-text":
			out["text_scale"] = 1.5
			out["text_scale_changed"] = true
		elif arg == "--lighting9":
			out["lighting9"] = true
	return out


func _gd_capture_file(name: String, p_kind: int) -> String:
	return "%s-%d.png" % [name, p_kind]

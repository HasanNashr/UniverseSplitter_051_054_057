extends Node
## M7.3 QA-only battle preview capture (development tool, not a test).
##
##   godot --path . --resolution 1280x720 \
##     res://tests/benchmark/M7AnimationBattleCapture.tscn \
##     -- --m7-preview --shot-dir=E:/path/shots
##
## Requires --m7-preview (or VV_M7_PREVIEW=1) so BattleArena swaps in the
## candidate SpriteFrames; without it the capture shows the approved art.
## Mounts the real BattleScene with Battle V2, starts one encounter and
## captures: the battlefield idle, one real basic attack, Bram's defeat
## presentation (fixture HP drop through the real arena path) and
## presentation probes for the three remaining candidate states.
## It never touches save files, combat math or production defaults.
##
## Port ke Rust (gdext): VvRunM7AnimationBattleCapture memegang parsing
## argumen dan rencana probe; Node ini tetap memegang BattleScene, jalur
## command dan penyimpanan PNG. Bila ekstensi tidak dimuat, metode jatuh ke
## implementasi GDScript asli (_gd).

const BATTLE := preload("res://scenes/battle/BattleScene.tscn")

var _shot_dir := ""
var _battle: BattleScene


func _ready() -> void:
	_shot_dir = _shot_dir_from_args(OS.get_cmdline_user_args())
	if DisplayServer.get_name() == "headless":
		push_error("M7AnimationBattleCapture needs a rendering display.")
		get_tree().quit(2)
		return
	ProjectSettings.set_setting(BattleScene.V2_SETTING, true)
	_battle = BATTLE.instantiate() as BattleScene
	add_child(_battle)
	await get_tree().process_frame
	_battle.arena.region_index = 0
	_battle.start_encounter(0, 120, 120)
	_advance_to_menu()
	await get_tree().create_timer(0.45).timeout
	await _capture("battlefield-idle")
	var ui := _battle.find_child("BattleInterfaceV2", true, false) as Control
	var commands := _battle.find_child("Commands", true, false)
	var attacker := _battle.state.active_ally()
	print("M7 BATTLE: first actor index=", attacker)
	# Real basic attack through the command path (Quick -> target -> timing).
	var quick := commands.find_child("Quick", true, false) as Button
	if quick != null:
		quick.pressed.emit()
		await get_tree().process_frame
		var enemy_target := ui.find_child("EnemyTarget", true, false) as Button
		if enemy_target != null and enemy_target.visible:
			enemy_target.pressed.emit()
			await get_tree().process_frame
		_push_key(KEY_ENTER, true)
		await get_tree().process_frame
		_push_key(KEY_ENTER, false)
		for tick in 8:
			_battle.controller.tick(0)
		await get_tree().create_timer(0.12).timeout
		await _capture(_attack_shot(attacker))
	_advance_to_menu()
	await get_tree().create_timer(0.3).timeout
	# Bram defeat: fixture HP drop; the arena's real HP-delta path plays it and
	# holds the final pose (defeat is excluded from the return-to-idle rule).
	var bram := _battle.state.allies[2] as BattleState.AllyState
	bram.hp = 0
	bram.downed = true
	await get_tree().create_timer(0.25).timeout
	await get_tree().create_timer(0.5).timeout
	await _capture("bram-defeat-real-path")
	# Presentation probes: same arena call the combat phases use, forced here
	# because reaching each ally's turn deterministically is out of scope.
	for probe in _probe_plan():
		await _probe(int(probe["index"]), StringName(String(probe["animation"])), String(probe["shot"]))
	print("M7 BATTLE CAPTURE DONE: ", _shot_dir)
	get_tree().quit(0)


func _probe(index: int, animation: StringName, shot: String) -> void:
	_battle.arena.call("_play_hero", index, animation)
	await get_tree().create_timer(0.12).timeout
	await _capture(shot)


func _advance_to_menu() -> void:
	var state := _battle.controller.state as BattleState
	for tick in 200:
		if state.phase == CombatTypes.Phase.MENU:
			return
		_battle.controller.tick(0)


func _push_key(keycode: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = pressed
	get_viewport().push_input(event)


func _capture(name: String) -> void:
	if _shot_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_shot_dir)
	var err := get_viewport().get_texture().get_image().save_png(_shot_dir.path_join(name + ".png"))
	print("CAPTURE ", name, " -> ", error_string(err))


## --- Shim Rust (gdext) + implementasi GDScript asli ---


func _shot_dir_from_args(args: PackedStringArray) -> String:
	if ClassDB.class_exists("VvRunM7AnimationBattleCapture"):
		return ClassDB.class_call_static("VvRunM7AnimationBattleCapture", "shot_dir", _plain_args(args))
	return _gd_shot_dir_from_args(args)


func _attack_shot(attacker: int) -> String:
	if ClassDB.class_exists("VvRunM7AnimationBattleCapture"):
		return ClassDB.class_call_static("VvRunM7AnimationBattleCapture", "attack_shot", attacker)
	return _gd_attack_shot(attacker)


func _probe_plan() -> Array:
	if ClassDB.class_exists("VvRunM7AnimationBattleCapture"):
		return ClassDB.class_call_static("VvRunM7AnimationBattleCapture", "probe_plan")
	return _gd_probe_plan()


func _plain_args(args: PackedStringArray) -> Array:
	var plain: Array = []
	for arg in args:
		plain.append(arg)
	return plain


func _gd_shot_dir_from_args(args: PackedStringArray) -> String:
	var dir := ""
	for arg in args:
		if arg.begins_with("--shot-dir="):
			dir = arg.trim_prefix("--shot-dir=")
	return dir


func _gd_attack_shot(attacker: int) -> String:
	return "real-attack-ally%d" % attacker


func _gd_probe_plan() -> Array:
	return [
		{"index": 3, "animation": "cast", "shot": "sari-cast-probe"},
		{"index": 0, "animation": "attack", "shot": "vektor-attack-probe"},
		{"index": 1, "animation": "attack", "shot": "lina-attack-probe"},
	]

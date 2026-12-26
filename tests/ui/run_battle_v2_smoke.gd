extends Node
## Small UI integration check with the same battle controller used in exploration.
##
## Port ke Rust (gdext): _fits memakai VvRunBattleV2Smoke bila ekstensi dimuat;
## jika tidak, fallback implementasi GDScript asli (_gd_).

const BATTLE := preload("res://scenes/battle/BattleScene.tscn")
const WORLD := preload("res://scenes/world/WorldPhase9.tscn")

var failures := 0
var _shot_dir := ""


func _ready() -> void:
	if OS.get_environment("VV_QA_SAVE_ROOT").is_empty():
		push_error("Set VV_QA_SAVE_ROOT to a disposable native directory.")
		get_tree().quit(2)
		return
	_check(not bool(ProjectSettings.get_setting(BattleScene.V2_SETTING, false)), "V2 defaults off")
	var legacy := BATTLE.instantiate() as BattleScene
	add_child(legacy)
	_check(legacy.find_child("BattleInterfaceV2", true, false) == null, "legacy fallback mounts")
	legacy.queue_free()
	await get_tree().process_frame

	ProjectSettings.set_setting(BattleScene.V2_SETTING, true)
	for arg in OS.get_cmdline_user_args():
		if arg == "--large-text":
			VfTheme.session_text_scale = 1.5
		elif arg.begins_with("--shot-dir="):
			_shot_dir = arg.trim_prefix("--shot-dir=")
		elif arg == "--lighting9":
			ProjectSettings.set_setting(RegionEnvironment.LIGHTING_SETTING, true)
		elif arg == "--reduced-motion":
			VfTheme.session_reduced_motion = true
		elif arg.begins_with("--window="):
			var parts := arg.trim_prefix("--window=").split("x")
			if parts.size() == 2:
				get_window().size = Vector2i(int(parts[0]), int(parts[1]))
		elif arg == "--compact-landscape":
			get_window().size = Vector2i(844, 390)
	# The headless display server reports a 64x64 dummy window, which makes
	# every geometry assertion meaningless. Give it a real viewport instead;
	# the layout, pointer and containment checks then run exactly as they do
	# on a display.
	if DisplayServer.get_name() == "headless" and get_window().size.x < 320:
		get_window().size = Vector2i(1280, 720)
	var world := WORLD.instantiate()
	add_child(world)
	await get_tree().process_frame
	world.controller.start_battle({"kind": 0, "hp": 4, "stable_id": "battle-v2-smoke"})
	world.controller.set_physics_process(false)
	var battle := world.battle_scene as BattleScene
	var ui := battle.find_child("BattleInterfaceV2", true, false) as Control
	_check(ui != null and battle.state == world.controller.battle_controller.state
		and world.controller.battle_uses_ui_commands, "world mounts V2 with the same BattleState")
	if "--lighting9" in OS.get_cmdline_user_args():
		_check((battle.arena.get("_regional_light") != null) == RegionEnvironment.lighting_enabled(),
			"battle regional lighting follows the preview and legacy art gate")
	if ui == null:
		get_tree().quit(1)
		return
	_advance_to_menu(world.controller)
	await get_tree().process_frame
	await get_tree().process_frame
	# Let the entrance presentation settle so captures show the final framing.
	await get_tree().create_timer(0.35).timeout
	var state := battle.state
	_check(state.phase == CombatTypes.Phase.MENU, "real turn reached")
	var viewport_rect := Rect2(Vector2.ZERO, ui.get_viewport().get_visible_rect().size)
	var enemy_panel := ui.find_child("Enemy", true, false) as Control
	var enemy_hp := ui.find_child("Hp", true, false) as Label
	_check(_fits(enemy_panel.get_global_rect(), viewport_rect), "enemy panel fits inside the viewport")
	_check(enemy_hp.text.begins_with("HP ") and "/" in enemy_hp.text, "enemy HP stays numeric")
	var deck := ui.find_child("ConsoleDeck", true, false) as Control
	print("[SMOKE] command deck rect=", deck.get_global_rect())
	_check(_fits(deck.get_global_rect(), viewport_rect), "command deck fits viewport including its header")
	_check_layout_parity(ui)
	for command_name in ["Quick", "Skills", "Guard"]:
		var command_button := ui.find_child(command_name, true, false) as Button
		print("[SMOKE] ", command_name, " text='", command_button.text, "' vis=", command_button.is_visible_in_tree(), " disabled=", command_button.disabled, " rect=", command_button.get_global_rect())
		_check(command_button.is_visible_in_tree() and _fits(command_button.get_global_rect(), deck.get_global_rect()),
			command_name + " is reachable inside the fixed command deck")
	# Landscape composition: every actor's feet follow the profile's ground
	# plane, the party stays left of the foe, and formation slots stay apart.
	# Below the landscape breakpoint the deferred compact composition runs, so
	# the ground-plane assertions apply only to the wide stage.
	var arena := battle.arena
	var landscape := viewport_rect.size.x > viewport_rect.size.y and arena.size.x >= 520
	var profile := arena.profile if arena != null else null
	_check(profile != null, "battlefield profile resolved for the region")
	if profile != null and arena.size.x >= 520:
		var low := profile.ground_depth.x * arena.size.y - 4.0
		var high := profile.ground_depth.y * arena.size.y + 4.0
		for i in 4:
			var feet := arena.hero_feet(i)
			_check(feet.y >= low and feet.y <= high, "ally %d feet on the ground plane" % i)
		var foe := arena.enemy_feet()
		_check(foe.y >= low and foe.y <= high, "foe feet on the ground plane")
		_check(arena.hero_feet(0).x < foe.x, "party stays left of the foe")
		for i in 4:
			for j in range(i + 1, 4):
				_check(arena.ally_marker(i).distance_to(arena.ally_marker(j)) > 24.0,
					"allies %d and %d keep separate slots" % [i, j])
	# Native pointer: a real mouse click on the command button must open the
	# picker, and the hovered control names who owns that point.
	var skills_button := ui.find_child("Skills", true, false) as Button
	var point := skills_button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	# Viewport-local coordinates. A real click arrives as window coordinates and
	# the root viewport converts them with the inverse of this transform (the
	# content_scale_factor at 150% text), so passing the canvas point directly
	# as window coordinates would test a different point than the button.
	get_viewport().push_input(motion, true)
	await get_tree().process_frame
	var hovered := get_viewport().gui_get_hovered_control()
	print("[SMOKE] hovered at Skills center: ", hovered.name if hovered != null else "<none>")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = point
	get_viewport().push_input(press, true)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	get_viewport().push_input(release, true)
	await get_tree().process_frame
	var pointer_skill := ui.find_child("Skill0", true, false) as Control
	_check(pointer_skill != null and pointer_skill.visible, "native pointer opens the skill picker")
	var explanation := ui.find_child("Preview", true, false).find_child("Explanation", true, false) as Label
	_check(explanation.is_visible_in_tree() and "Resultan R = (3,-1)" in explanation.text
		and "R · n = 3" in explanation.text and "Bonus arah +3 daya" in explanation.text,
		"API preview shows resultant, signed projection and damage bonus")
	var preview_card := ui.find_child("Preview", true, false)
	var first_use := preview_card.find_child("FirstUse", true, false) as Control
	var dismiss := preview_card.find_child("DismissHint", true, false) as Button
	_check(first_use.is_visible_in_tree(), "first vector preview offers a brief introduction")
	dismiss.pressed.emit()
	_check(not first_use.visible, "introduction can be dismissed")
	preview_card.render(state.snapshot(0), state.allies)
	_check(not first_use.visible, "refresh does not repeat the introduction")
	var mode_button := ui.find_child("VectorMode", true, false) as Button
	_check(mode_button.is_visible_in_tree() and mode_button.focus_mode == Control.FOCUS_ALL,
		"diagram selector is reachable by focus navigation")
	var preview_scroll := ui.find_child("SkillScroll", true, false) as ScrollContainer
	preview_scroll.ensure_control_visible(mode_button)
	await get_tree().process_frame
	_check(_fits(mode_button.get_global_rect(), preview_scroll.get_global_rect()), "diagram selector can be scrolled fully into view")
	var diagram := ui.find_child("VectorDiagram", true, false) as Control
	var vector_caption := ui.find_child("VectorCaption", true, false) as Label
	var preview_before := state.snapshot(0)
	for expected in ["R = (3,-1)", "kS = (2,0)", "18.4°", "P = (3,0)"]:
		mode_button.pressed.emit()
		for frame in 5:
			await get_tree().process_frame
		preview_scroll.ensure_control_visible(diagram)
		await get_tree().process_frame
		_check(diagram.is_visible_in_tree() and expected in vector_caption.text,
			"diagram displays " + expected)
		if ui._is_slim_landscape() and ui.size.y < ui.tight_height:
			_check(_fits(diagram.get_global_rect(), preview_scroll.get_global_rect()),
				"compact diagram fits scroll viewport: " + expected)
	_check("Bonus arah +3 daya" in vector_caption.text and "perlengkapan" in vector_caption.text
		and "pengali tersendiri" in vector_caption.text and "Kelemahan" in vector_caption.text,
		"projection lesson separates vector bonus, damage modifiers and Break")
	var original_boost := state.boost
	var original_bp := state.bp
	state.bp = 2
	state.boost = 2
	preview_card.render(state.snapshot(0), state.allies)
	_check("R · n = 5" in vector_caption.text and "Bonus arah +4 daya" in vector_caption.text,
		"projection magnitude remains 5 while gameplay bonus is capped at 4")
	state.boost = original_boost
	state.bp = original_bp
	preview_card.render(state.snapshot(0), state.allies)
	_check(state.snapshot(0) == preview_before, "cycling diagrams leaves combat snapshot unchanged")
	mode_button.pressed.emit()
	_check(not diagram.visible and explanation.visible, "cycle returns to numeric preview")
	if landscape:
		var arena_transform := arena.get_global_transform()
		var enemy_bounds := arena_transform * arena.enemy_visual_bounds()
		var party_bounds := arena_transform * arena.party_visual_bounds()
		_check(not deck.get_global_rect().intersects(enemy_bounds), "landscape skill picker keeps enemy visible")
		_check(not deck.get_global_rect().intersects(party_bounds), "landscape skill picker keeps party visible")
		_check(_fits(viewport_rect, arena.get_global_rect()), "battlefield covers the viewport during targeting")
	# Back/Use must stay outside the scrolling skill region at any scroll offset.
	var skill_scroll := ui.find_child("SkillScroll", true, false) as ScrollContainer
	var back_button := ui.find_child("Back", true, false) as Button
	var use_button := ui.find_child("Confirm", true, false) as Button
	var scroll_bar := skill_scroll.get_v_scroll_bar()
	var overflows := scroll_bar.max_value > skill_scroll.size.y
	if overflows:
		skill_scroll.scroll_vertical = int(scroll_bar.max_value)
		await get_tree().process_frame
	_check(not overflows or skill_scroll.scroll_vertical > 0,
		"skill information scrolls inside its own region")
	var damage_comparison := ui.find_child("Comparison", true, false) as Control
	skill_scroll.ensure_control_visible(damage_comparison)
	await get_tree().process_frame
	_check(_fits(damage_comparison.get_global_rect(), skill_scroll.get_global_rect()), "both numeric damage rows can be scrolled fully into view")
	await _capture("numeric-preview")
	print("[SMOKE] back=", back_button.get_global_rect(), " use=", use_button.get_global_rect(),
		" deck=", deck.get_global_rect(), " scroll_ancestor=", skill_scroll.is_ancestor_of(back_button))
	_check(not skill_scroll.is_ancestor_of(back_button) and not skill_scroll.is_ancestor_of(use_button)
		and _fits(back_button.get_global_rect(), deck.get_global_rect())
		and _fits(use_button.get_global_rect(), deck.get_global_rect()),
		"back and use stay fixed outside the skill scroll")
	skill_scroll.scroll_vertical = 0
	_press(ui, "Back")
	await _capture("command")
	var original_skill := state.menu
	_press(ui, "Skills")
	await get_tree().process_frame
	_check(not first_use.visible, "closing and reopening Skill does not repeat the introduction")
	var target := ui.find_child("EnemyTarget", true, false) as Button
	_check(target.visible and ui.find_child("Preview", true, false).visible
		and state.menu == original_skill, "skill preview marks the enemy without mutating selection")
	_check(not deck.get_global_rect().intersects(enemy_panel.get_global_rect()), "skill picker does not cover enemy intel")
	print("[LAYOUT] enemy=", enemy_panel.get_global_rect(), " status=", ui.get_node("Layout/Status").get_global_rect(), " intel=", ui.get_node("Layout/Enemy/Details/IntelRow/Intel").get_global_rect())
	_check(not enemy_panel.get_global_rect().intersects(ui.get_node("Layout/Status").get_global_rect()), "enemy intel does not overlap party status")
	_check(_fits(deck.get_global_rect(), viewport_rect), "skill deck fits viewport")
	_check_layout_parity(ui)
	if ui._is_slim_landscape() and ui.size.y < ui.tight_height:
		var name_label := ui.get_node("Layout/Enemy/Details/FoeName") as Label
		var intel_label := ui.get_node("Layout/Enemy/Details/IntelRow/Intel") as Label
		_check(name_label.get_line_count() <= name_label.max_lines_visible
			and intel_label.get_line_count() <= intel_label.max_lines_visible,
			"compact enemy name and weakness have no hidden lines")
		_check(not enemy_panel.get_global_rect().intersects(ui.get_node("Layout/TurnOrder").get_global_rect()),
			"turn portraits do not cover enemy name")
		_check(_fits(ui.get_node("Layout/TurnOrder").get_global_rect(), viewport_rect), "compact turn order fits viewport")
	await _capture("skill-preview")
	_press(ui, "Back")
	_check(state.phase == CombatTypes.Phase.MENU and not target.visible, "back cancels preview")
	_press(ui, "Skills")
	_press(ui, "EnemyTarget")
	_check(state.phase == CombatTypes.Phase.PLAYER_PREP, "target confirmation dispatches the real skill")
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	get_viewport().push_input(enter)
	_check(state.strike_timing != null, "fresh keyboard input reaches the timing window")
	await _capture("timing-input")
	var timing_panel := ui.get_node("Layout/TimingSlot") as Control
	_check(_fits(timing_panel.get_global_rect(), viewport_rect), "timing panel fits viewport including its instruction")
	_check_layout_parity(ui)
	for tick in 300:
		if state.ended:
			break
		world.controller._battle_tick(0)
	await get_tree().process_frame
	await get_tree().process_frame
	var result := ui.get_node("Result") as Control
	_check(state.ended and state.outcome == "won" and result.visible, "victory result mounts")
	var reward_label := ui.find_child("Rewards", true, false) as Label
	var reward := world.controller.battle_controller.last_reward as Dictionary
	_check(reward_label.visible and not reward.is_empty() \
		and "Koin   +%d" % reward.coins in reward_label.text \
		and "JP     +%d" % int(reward.get("jp", 0)) in reward_label.text,
		"result uses the existing reward ledger")
	await get_tree().create_timer(0.4).timeout
	await _capture("victory")
	_press(result, "Continue")
	await get_tree().process_frame
	_check(world.battle_layer == null and world.controller.is_physics_processing(), "results return to the field")
	var nodes_after_victory := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var mem_after_victory := int(Performance.get_monitor(Performance.MEMORY_STATIC))
	# --- Defeat presentation -------------------------------------------------
	var coins_before := int(world.state.stage.coins)
	world.controller.start_battle({"kind": 0, "hp": 4, "stable_id": "battle-v2-defeat"})
	await get_tree().process_frame
	await get_tree().process_frame
	var defeat := world.battle_scene as BattleScene
	_check(defeat != null, "defeat battle mounts")
	if defeat != null:
		_advance_to_menu(world.controller)
		var defeat_state := defeat.state
		# Fixture: pingsankan seluruh regu; begin_turn() adalah aturan asli
		# yang mendeteksi kekalahan.
		for ally_any in defeat_state.allies:
			var ally := ally_any as BattleState.AllyState
			ally.hp = 0
			ally.downed = true
		defeat_state.begin_turn()
		_check(defeat_state.phase == CombatTypes.Phase.LOST, "party defeat detected by the real rule")
		for tick in 400:
			if defeat_state.ended:
				break
			world.controller._battle_tick(0)
		await get_tree().process_frame
		await get_tree().process_frame
		var defeat_result := defeat.find_child("Result", true, false) as Control
		var defeat_title := defeat_result.get_node("Center/Card/Summary/Title") as Label
		var defeat_rewards := defeat_result.get_node("Center/Card/Summary/Rewards") as Label
		var defeat_continue := defeat_result.get_node("Center/Card/Summary/Continue") as Button
		_check(defeat_state.ended and defeat_state.outcome == "lost" and defeat_result.visible, "defeat result mounts")
		_check(defeat_title.text == "Regu Tumbang" and not defeat_rewards.visible, "defeat copy and no reward rows")
		_check(defeat_continue.text == "Kembali ke wilayah", "defeat offers the field recovery action")
		_check(int(world.state.stage.coins) == coins_before, "defeat pays no reward")
		_check(int(defeat_state.allies[0].hp) == int(defeat_state.allies[0].max_hp), "legacy respawn restores the party")
		await get_tree().create_timer(0.4).timeout
		await _capture("defeat")
		_press(defeat, "Continue")
		await get_tree().process_frame
		_check(world.battle_layer == null and world.controller.is_physics_processing(), "defeat returns to the field")
		var nodes_after_defeat := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		var mem_after_defeat := int(Performance.get_monitor(Performance.MEMORY_STATIC))
		print("[SMOKE] nodes %d -> %d, memori %.2f -> %.2f MiB" % [
			nodes_after_victory, nodes_after_defeat,
			mem_after_victory / 1048576.0, mem_after_defeat / 1048576.0])
		_check(nodes_after_defeat <= nodes_after_victory + 10 and mem_after_defeat <= mem_after_victory + 4194304,
			"repeated encounters do not accumulate")
	world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("BATTLE V2 SMOKE: %d failures" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _check_layout_parity(ui: Control) -> void:
	if not ClassDB.class_exists("VvBattleInterfaceV2"):
		return
	var arena := ui.get("_arena") as BattleArena
	var slim: bool = ui._is_slim_landscape()
	var native: Dictionary = ui._wide_layout(slim)
	var fallback: Dictionary = ui._gd_wide_layout(slim, arena.party_visual_bounds(), arena.enemy_visual_bounds())
	for key in native:
		var actual: Rect2 = native[key]
		var expected: Rect2 = fallback[key]
		_check(actual.position.distance_to(expected.position) < 0.01
			and actual.size.distance_to(expected.size) < 0.01, "Rust/GDScript layout parity: " + key)


func _advance_to_menu(controller: Node) -> void:
	var state := controller.battle_controller.state as BattleState
	for tick in 100:
		if state.phase == CombatTypes.Phase.MENU:
			break
		controller._battle_tick(0)


func _press(root: Node, control_name: String) -> void:
	var button := root.find_child(control_name, true, false) as Button
	if button != null and button.is_visible_in_tree() and not button.disabled:
		button.pressed.emit()
	else:
		_check(false, "button available: " + control_name)


func _capture(name: String) -> void:
	if _shot_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_shot_dir)
	_check(get_viewport().get_texture().get_image().save_png(_shot_dir.path_join(name + ".png")) == OK,
		"capture " + name)


func _check(passed: bool, description: String) -> void:
	if not passed:
		failures += 1
	print("%s %s" % ["PASS" if passed else "FAIL", description])


## Rect containment with a half-pixel tolerance for scaled layouts.
func _fits(rect: Rect2, bounds: Rect2) -> bool:
	if ClassDB.class_exists("VvRunBattleV2Smoke"):
		return ClassDB.class_call_static("VvRunBattleV2Smoke", "fits", rect, bounds)
	return _gd_fits(rect, bounds)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_fits(rect: Rect2, bounds: Rect2) -> bool:
	return bounds.grow(0.5).encloses(rect)

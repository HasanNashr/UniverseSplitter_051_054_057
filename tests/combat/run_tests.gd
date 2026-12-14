extends Node
## Phase 6 combat tests: pure rules, scheduler, resources, status, timing,
## reactions, rewards once, defeat recovery and the golden WASM replay.
## Run headless through the project:
##   godot --headless --path . res://tests/combat/CombatTestRunner.tscn
## The process exits with code 1 when any check fails.

const RustBridge = preload("res://core/rust_bridge.gd")

var checks := 0
var failures := 0
var data: CombatData


func _ready() -> void:
	print("== Vector Valley combat tests ==")
	data = CombatData.legacy()
	_test_data()
	_test_rules()
	_test_turn_order()
	_test_boost_and_break()
	_test_status()
	_test_timing_and_reactions()
	_test_target_round_robin()
	_test_confirmation_once()
	_test_defeat_recovery()
	_test_reward_once()
	_test_preview_contract()
	_test_golden_replay()
	await get_tree().process_frame
	_test_battle_scene()
	print("== %d checks, %d failures ==" % [checks, failures])
	get_tree().quit(1 if failures > 0 else 0)


func check(condition: bool, name: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		print("FAIL: ", name)


func eq(actual: Variant, expected: Variant, name: String) -> void:
	checks += 1
	if not _same(actual, expected):
		failures += 1
		print("FAIL: %s (expected %s, got %s)" % [name, str(expected), str(actual)])


func _same(a: Variant, b: Variant) -> bool:
	if ClassDB.class_exists("VvCombatRunTests"):
		return ClassDB.class_call_static("VvCombatRunTests", "same", a, b)
	return _gd_same(a, b)


func _gd_same(a: Variant, b: Variant) -> bool:
	if a is Array and b is Array:
		var aa: Array = a as Array
		var bb: Array = b as Array
		if aa.size() != bb.size():
			return false
		for i in aa.size():
			if not _gd_same(aa[i], bb[i]):
				return false
		return true
	return a == b


func _unique_count(values: Array) -> int:
	if ClassDB.class_exists("VvCombatRunTests"):
		return ClassDB.class_call_static("VvCombatRunTests", "unique_count", RustBridge.plain(values))
	return _gd_unique_count(values)


func _gd_unique_count(values: Array) -> int:
	var unique := {}
	for value in values:
		unique[value] = true
	return unique.size()


# --- Contract data ------------------------------------------------------

func _test_data() -> void:
	eq(data.allies.size(), 4, "four allies")
	eq(data.jobs.size(), 4, "four jobs")
	eq(data.skills.size(), 23, "23 deduplicated skills")
	eq(data.ally_def(0).name, "Vektor", "ally 0 Vektor")
	eq(data.ally_def(3).max_hp, 75, "Sari max HP 75")
	eq(data.ally_def(1).speed, 9.0, "Lina speed 9")
	eq(data.skills_for_ally(3).size(), 2, "Sari has two base skills")
	eq(data.skills_for_ally(3)[1].name, "ANGIN", "Sari second skill is ANGIN")
	eq(data.skills_for_ally(1)[0].status, CombatTypes.Status.BURN, "API applies Burn")
	eq(data.status_turns(CombatTypes.Status.BURN), 2, "Burn lasts 2 turns")
	eq(data.status_turns(CombatTypes.Status.POISON), 3, "Poison lasts 3 turns")
	eq(data.status_tick(CombatTypes.Status.BURN), 4, "Burn ticks 4")
	eq(data.status_tick(CombatTypes.Status.POISON), 3, "Poison ticks 3")
	eq(CombatTypes.status_from_contract("Burn"), CombatTypes.Status.BURN, "contract status parse")


func _test_rules() -> void:
	eq(BattleRules.boosted(16, 0), 16, "boost x1.0")
	eq(BattleRules.boosted(16, 1), 24, "boost x1.5")
	eq(BattleRules.boosted(16, 2), 32, "boost x2.0")
	eq(BattleRules.boosted(16, 3), 40, "boost x2.5")
	eq(BattleRules.boosted(27, 1), 40, "integer division truncates (40.5 -> 40)")
	eq(BattleRules.weakness_for(0), BattleRules.WEAK_ATTACK, "kind 0 weak attack")
	eq(BattleRules.weakness_for(1), BattleRules.WEAK_HEAVY, "kind 1 weak heavy")
	eq(BattleRules.weakness_for(2), BattleRules.WEAK_ATTACK | BattleRules.WEAK_HEAVY, "kind 2 weak both")
	eq(BattleRules.weakness_for(3), 0, "trainer no weakness")
	eq(BattleRules.weakness_for(4), BattleRules.WEAK_HEAVY, "kind 4 weak heavy")
	eq(BattleRules.foe_coin_reward(4), 5, "kind 4 reward 5")
	eq(BattleRules.foe_coin_reward(5), 15, "kind 5 reward 15")
	eq(BattleRules.foe_coin_reward(6), 20, "kind 6 reward 20")
	eq(BattleRules.foe_name(6), "Gema Karang", "foe name")
	eq(BattleRules.enemy_profile(4), [7.5, 11], "kind 4 profile default")
	eq(BattleRules.enemy_profile(6), [9.5, 18], "kind 6 profile")
	eq(BattleRules.weakness_text(BattleRules.WEAK_HEAVY, 0), "Berat ?", "weakness hidden")
	eq(BattleRules.weakness_text(BattleRules.WEAK_HEAVY, BattleRules.WEAK_HEAVY), "Berat v", "weakness revealed")
	eq(BattleRules.weakness_text(0, 0), "tidak ada", "no weakness text")
	eq(BattleRules.job_level(0), 1, "job level 1 at 0 JP")
	eq(BattleRules.job_level(7), 2, "job level 2 at 7 JP")
	eq(BattleRules.incoming_damage(11, 3, 0, false), 10, "incoming = atk - def/2")
	eq(BattleRules.incoming_damage(11, 3, 0, true), 5, "guard halves")
	eq(BattleRules.incoming_damage(11, 3, 2, false), 7, "tameng armor 3")
	eq(BattleRules.incoming_damage(1, 40, 0, false), 1, "incoming minimum 1")


func _fresh_battle() -> BattleState:
	return BattleReplay.make_battle(data)


func _to_menu(state: BattleState) -> void:
	for i in 60:
		if state.phase == CombatTypes.Phase.MENU:
			return
		state.step(0)


func _enemy_turn_now(state: BattleState) -> void:
	state.turn = state.order.find(TurnScheduler.ENEMY)
	state.begin_turn()


func _test_turn_order() -> void:
	var state := _fresh_battle()
	eq(state.order, [1, -1, 3, 0, 2], "tower order: Lina, enemy, Sari, Vektor, Bram")
	# Stable ties: equal speed keeps party order, enemy last.
	var allies: Array = []
	for i in 3:
		var ally := BattleState.AllyState.new()
		ally.speed = 5.0
		allies.append(ally)
	eq(TurnScheduler.build_order(allies, 5.0), [0, 1, 2, -1], "ties keep insertion order, enemy last")
	eq(TurnScheduler.build_order(allies, 6.0), [-1, 0, 1, 2], "faster enemy first")
	# Downed allies are skipped when the order is built.
	allies[1].downed = true
	eq(TurnScheduler.build_order(allies, 5.0), [0, 2, -1], "downed ally skipped")


# --- Resources, boost and break ----------------------------------------

func _test_boost_and_break() -> void:
	var state := _fresh_battle()
	_to_menu(state)
	eq(state.phase, CombatTypes.Phase.MENU, "menu reached")
	eq(state.active_ally(), 1, "Lina acts first")
	eq(state.ap, 3, "start AP 3")
	eq(state.bp, 1, "start BP 1")
	eq(state.menu, 0, "first affordable skill selected (API costs 2)")
	state.step(CombatTypes.BTN_UP)
	eq(state.boost, 1, "up boosts")
	state.step(0)
	state.step(CombatTypes.BTN_UP)
	eq(state.boost, 1, "boost capped by BP (1)")
	state.bp = 5
	state.step(0)
	state.step(CombatTypes.BTN_UP)
	state.step(0)
	state.step(CombatTypes.BTN_UP)
	state.step(0)
	state.step(CombatTypes.BTN_UP)
	eq(state.boost, BattleRules.MAX_BOOST, "boost capped at 3")
	state.step(CombatTypes.BTN_DOWN)
	eq(state.boost, 2, "down lowers boost")

	# Quick attack spends the boost and consumes BP by the boost level.
	state.bp = 4
	state.boost = 2
	var hp_before := state.enemy_hp
	state.step(CombatTypes.BTN_B)
	eq(state.bp, 2, "boost spent from BP")
	eq(state.boost, 0, "boost reset after use")
	check(state.enemy_hp < hp_before, "quick attack damages")

	# Break: 3 pressure on the enemy turn enters the Broken phase.
	state.phase = CombatTypes.Phase.MENU
	state.break_gauge = BattleRules.BREAK_MAX
	_enemy_turn_now(state)
	eq(state.phase, CombatTypes.Phase.BROKEN, "enemy turn breaks at 3 gauge")
	check(state.break_recovery, "break recovery flag set")
	eq(state.broken_bonus(16), 24, "broken takes +50%")
	var timer_before := state.timer
	state.step(0)
	eq(state.timer, timer_before - 1, "broken timer ticks down")


# --- Status effects -----------------------------------------------------

func _test_status() -> void:
	var state := _fresh_battle()
	_to_menu(state)
	state.ap = 5
	state.menu = 0 # API (Heavy, Burn)
	state.step(CombatTypes.BTN_A)
	eq(state.phase, CombatTypes.Phase.PLAYER_PREP, "API starts strike prep")
	for i in BattleRules.STRIKE_TIME:
		state.step(0)
	eq(state.burn, 2, "Burn applied with 2 turns")
	var hp_before := state.enemy_hp
	_enemy_turn_now(state)
	eq(state.burn, 1, "Burn turns down after enemy turn")
	eq(state.enemy_hp, hp_before - 4, "Burn ticks 4 at enemy turn")
	# Poison uses the same mechanic with 3 turns / 3 damage.
	state.phase = CombatTypes.Phase.MENU
	state.turn = state.order.find(1)
	state.menu = 2 # BISA (Attack, Poison)
	state.ap = 5
	state.step(CombatTypes.BTN_A)
	for i in BattleRules.STRIKE_TIME:
		state.step(0)
	eq(state.poison, 3, "Poison applied with 3 turns")
	hp_before = state.enemy_hp
	_enemy_turn_now(state)
	eq(state.poison, 2, "Poison turns down")
	eq(state.enemy_hp, hp_before - 3 - 4, "Poison + remaining Burn tick")


# --- Timing windows and reactions --------------------------------------

func _test_timing_and_reactions() -> void:
	var state := _fresh_battle()
	state.timing_assist_enabled = false
	check(not state.strike_ready(5), "strike window starts at 6")
	check(state.strike_ready(6), "strike 6 ready")
	check(state.strike_ready(12), "strike 12 ready")
	check(not state.strike_ready(13), "strike 13 late")
	eq(state.parry_window(), 5, "parry window 5")
	eq(state.dodge_window(), 10, "dodge window 10")
	state.timing_assist_enabled = true
	check(state.strike_ready(3) and state.strike_ready(18), "assist strike 3..18")
	eq(state.parry_window(), 13, "assist parry 13")
	eq(state.dodge_window(), 21, "assist dodge 21")

	# Parry: press P inside the window -> +1 AP and a counter hit.
	state = _fresh_battle()
	_enemy_turn_now(state)
	state.timer = 5
	var ap_before := state.ap
	var enemy_hp := state.enemy_hp
	state.step(CombatTypes.BTN_P)
	eq(state.reaction, CombatTypes.Reaction.PARRY, "P inside window parries")
	for i in 6:
		state.step(0)
	eq(state.ap, mini(ap_before + 1, BattleRules.MAX_AP), "parry grants +1 AP")
	check(state.enemy_hp < enemy_hp, "parry counters")
	eq(state.phase, CombatTypes.Phase.ENEMY_ANIM, "parry resolves into enemy anim")

	# Dodge: B inside the dodge window.
	state = _fresh_battle()
	_enemy_turn_now(state)
	state.timer = 8
	state.step(CombatTypes.BTN_B)
	eq(state.reaction, CombatTypes.Reaction.DODGE, "B inside dodge window dodges")

	# Too early: P outside the parry window is a miss and the ally takes damage.
	state = _fresh_battle()
	_enemy_turn_now(state)
	state.timer = 20
	state.step(CombatTypes.BTN_P)
	eq(state.reaction, CombatTypes.Reaction.MISS, "early P misses")
	var ally_hp: int = int(state.allies[state.target].hp)
	for i in 25:
		state.step(0)
	check(state.allies[state.target].hp < ally_hp, "miss takes enemy damage")


# --- Enemy AI targeting -------------------------------------------------

func _test_target_round_robin() -> void:
	var state := _fresh_battle()
	state.next_target = 0
	_enemy_turn_now(state)
	eq(state.target, 0, "first enemy target is Vektor")
	eq(state.next_target, 1, "next target rotates")
	_enemy_turn_now(state)
	eq(state.target, 1, "second target is Lina")
	state.allies[2].downed = true
	state.allies[2].hp = 0
	_enemy_turn_now(state)
	eq(state.target, 3, "downed ally skipped in rotation")


# --- One action per press ----------------------------------------------

func _test_confirmation_once() -> void:
	var state := _fresh_battle()
	_to_menu(state)
	var ap_before := state.ap
	state.step(CombatTypes.BTN_A)
	eq(state.ap, ap_before - 2, "A uses the skill once")
	var ap_after := state.ap
	state.step(CombatTypes.BTN_A) # still held: no new press
	eq(state.ap, ap_after, "held A does not use a second skill")
	state.step(0)
	state.step(CombatTypes.BTN_A)
	eq(state.ap, ap_after, "phase changed, extra A ignored during strike")

	# Quick attack B once per press.
	state = _fresh_battle()
	_to_menu(state)
	state.bp = 3
	var ap0 := state.ap
	state.step(CombatTypes.BTN_B)
	eq(state.ap, mini(ap0 + 1, BattleRules.MAX_AP), "B quick attack +1 AP")
	var ap1 := state.ap
	state.step(CombatTypes.BTN_B)
	eq(state.ap, ap1, "held B repeats nothing")


# --- Defeat and recovery ------------------------------------------------

func _test_defeat_recovery() -> void:
	var state := _fresh_battle()
	for ally in state.allies:
		ally.hp = 0
		ally.downed = true
	state.begin_turn()
	eq(state.phase, CombatTypes.Phase.LOST, "all downed -> lost")
	var frames := 0
	while not state.ended and frames < 100:
		state.step(0)
		frames += 1
	check(state.ended, "lost ends")
	eq(state.outcome, "lost", "outcome lost")
	eq(frames, 50, "defeat panel lasts 50 frames")
	for ally in state.allies:
		eq(ally.hp, ally.max_hp, "ally %d restored to full HP" % ally.index)
		check(not ally.downed, "ally %d revived" % ally.index)


# --- Rewards exactly once ----------------------------------------------

func _test_reward_once() -> void:
	var controller := BattleController.new(data)
	controller.start_enemy(BattleReplay.ENEMY_KIND, BattleReplay.ENEMY_WORLD_HP, BattleReplay.ENEMY_WORLD_HP)
	var trace := BattleReplay.load_trace()
	var rows: Array = trace.get("frames", []) as Array
	for row in rows:
		controller.tick(int(row[1]))
	eq(controller.state.outcome, "won", "controller replay wins")
	eq(controller.ledger.claims, 1, "one reward claim")
	eq(controller.ledger.coins_total, 5, "5 coins for kind 4")
	eq(controller.job_progress_jp(0, 0), 2, "Vektor primary job +2 JP")
	eq(controller.job_progress_jp(3, 3), 2, "Sari primary job +2 JP")
	# Claiming the same encounter again is refused; a different one is paid.
	var reward: Dictionary = controller.ledger.claimed.values()[0] as Dictionary
	var again := controller.ledger.claim(reward)
	eq(bool(again.get("ok", true)), false, "same encounter not paid twice")
	eq(controller.ledger.coins_total, 5, "coins unchanged on duplicate")
	var other := controller.ledger.claim({"encounter_id": "enemy:4:120#99", "coins": 5})
	eq(bool(other.get("ok", false)), true, "new encounter paid")
	eq(controller.ledger.coins_total, 10, "coins added for new encounter")


# --- Snapshot contract --------------------------------------------------

func _test_preview_contract() -> void:
	var state := _fresh_battle()
	var trace := BattleReplay.load_trace()
	var rows: Array = trace.get("frames", [])
	for i in 140:
		state.step(int(rows[i][1]))
	eq(state.phase, CombatTypes.Phase.MENU, "frame 139 menu")
	eq(state.active_ally(), 3, "Sari acting at frame 139")
	var snap := state.snapshot()
	for key in ["phase", "actor", "foe", "reward", "hp", "max_hp", "ap", "bp", "boost",
			"boost_fx", "break_gauge", "weak", "revealed", "broken", "burn", "poison",
			"skills", "preview", "selected", "order"]:
		check(snap.has(key), "snapshot has " + key)
	eq(snap["foe"], "Penjaga Prisma", "snapshot foe name")
	eq(snap["selected"], 1, "ANGIN selected")
	var preview: Dictionary = snap["preview"] as Dictionary
	eq(int(preview.get("normal", 0)), 24, "broken ANGIN preview 24")
	eq(int(preview.get("precise", 0)), 30, "broken ANGIN precise preview 30")
	eq(snap["order"], [3, 0, 2], "order view skips current actor")
	eq(snap["broken"], true, "snapshot broken flag")


# --- Golden replay ------------------------------------------------------

func _test_golden_replay() -> void:
	var trace := BattleReplay.load_trace()
	check(not trace.is_empty(), "battle.seed7 trace loads")
	eq(trace.get("trace_id", ""), "battle.seed7", "trace id")
	eq(trace.get("contract_version", ""), "legacy-v1", "trace contract version")
	var result := BattleReplay.run(trace, data)
	eq(result["frames"], 568, "568 recorded frames")
	eq(result["mismatches"], 0, "no frame mismatches vs WASM oracle")
	check(bool(result["ok"]), "golden replay ok")
	eq(result["outcome"], "won", "golden outcome won")
	eq(result["expected_outcome"], "ended", "oracle trace ended")
	eq(result["enemy_hp"], 0, "enemy HP 0 at the end")
	eq(result["ally_hp"], [77, 70, 120, 75], "final ally HP matches oracle")
	eq(int(result["reward"].get("coins", 0)), 5, "golden reward 5 coins")
	check(bool(result["reward_taken"]), "golden reward settled once")
	if not bool(result["ok"]):
		print("first mismatch: ", result["first_mismatch"])


# --- Battle scene -------------------------------------------------------

func _test_battle_scene() -> void:
	var packed := load("res://scenes/battle/BattleScene.tscn") as PackedScene
	check(packed != null, "battle scene loads")
	if packed == null:
		return
	var scene: Node = packed.instantiate()
	get_tree().root.add_child(scene)
	check(scene is BattleScene, "battle scene root is BattleScene")
	await get_tree().process_frame
	var action_ids: Array = []
	for control in scene.find_children("*", "Control", true, false):
		var id := str(control.get_meta("vf_action", ""))
		if id != "" and (control as Control).is_visible_in_tree():
			action_ids.append(id)
	eq(action_ids.size(), action_ids.duplicate().size(), "action ids collected")
	eq(_unique_count(action_ids), action_ids.size(), "no duplicate battle action ids")
	check(action_ids.has("battle_quick"), "quick attack control")
	check(action_ids.has("battle_guard"), "guard control")
	check(action_ids.has("battle_boost_up"), "boost up control")
	# Keyboard/mouse path: confirm through the public command API.
	scene.auto_tick = false
	scene.state.phase = CombatTypes.Phase.MENU
	scene.state.turn = scene.state.order.find(1)
	scene.state.ap = 5
	scene.state.menu = 1
	scene.activate_command("confirm")
	eq(scene.state.phase, CombatTypes.Phase.PLAYER_PREP, "confirm starts the strike phase")
	scene.activate_command("confirm")
	check(scene.state.strike_timing != null, "second confirm locks timing")
	scene.queue_free()

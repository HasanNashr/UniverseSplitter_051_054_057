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
	if "--m108-balance" in OS.get_cmdline_user_args():
		var report: Dictionary = preload("res://tests/combat/balance_probe.gd").new().run(data)
		print("M108_REPORT ", JSON.stringify(report))
		get_tree().quit()
		return
	if "--m107" in OS.get_cmdline_user_args():
		_test_m107_boss()
		_test_m105_enemy()
		_test_m104_synergy()
		_test_golden_replay()
		print("== M10.7 targeted combat %d checks, %d failures ==" % [checks, failures])
		get_tree().quit(1 if failures > 0 else 0)
		return
	if "--m105" in OS.get_cmdline_user_args():
		_test_m105_enemy()
		_test_m104_synergy()
		print("== M10.5 and M10.4 %d checks, %d failures ==" % [checks, failures])
		get_tree().quit(1 if failures > 0 else 0)
		return
	_test_m104_synergy()
	if "--m104" in OS.get_cmdline_user_args():
		print("== M10.4 %d checks, %d failures ==" % [checks, failures])
		get_tree().quit(1 if failures > 0 else 0)
		return
	_test_m108_mastery_tuning()
	_test_data()
	_test_rules()
	_test_vector_combat()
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


func _test_m104_synergy() -> void:
	var battle := BattleState.new(data)
	battle.start_enemy_encounter(0, 240, 240, false)
	_to_menu(battle)
	var backend := "rust" if ClassDB.class_exists("VvBattleState") else "gdscript"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--require-backend="):
			eq(backend, arg.get_slice("=", 1), "required M10.4 backend")
	var tebas := _m104_select(battle, 0, "skill:tebas")
	eq(tebas.vector.synergy_damage, 0, "TEBAS without poison")
	var bisa := _m104_select(battle, 1, "skill:bisa")
	_m104_strike(battle, bisa.normal)
	check(battle.poison > 0, "Lina applies poison before Vektor")
	var follow := _m104_select(battle, 0, "skill:tebas")
	eq(follow.vector.backend, backend, "follow-up evaluated on the required backend")
	eq(follow.vector.result, tebas.vector.result, "poison leaves the resultant unchanged")
	eq(follow.vector.projection, Vector2(3, 0), "TEBAS projection on Lumut")
	eq(follow.vector.synergy_damage, 2, "poison follow-up bonus")
	eq(follow.normal, 21, "free TEBAS deals 21 with poison")
	_m104_strike(battle, follow.normal)
	eq(battle.ap, 5, "TEBAS remains free")

	var angin := _m104_select(battle, 3, "skill:angin")
	eq(angin.vector.synergy_damage, 0, "ANGIN before actual Break")
	battle.break_gauge = 0
	var iron := _m104_select(battle, 2, "skill:hantam-besi")
	eq(iron.vector.synergy_pressure, 1, "Bram adds pressure off weakness")
	eq(iron.normal, 35, "Bram pressure stays separate from damage")
	_m104_strike(battle, iron.normal)
	eq(battle.break_gauge, BattleRules.BREAK_MAX, "Bram reaches full Break alone")
	eq(battle.strike_vector_pressure, 0, "pending pressure cleared after strike")
	_enemy_turn_now(battle)
	check(battle.break_recovery, "enemy enters Break after Bram's strike")
	angin = _m104_select(battle, 3, "skill:angin")
	eq(angin.vector.synergy_damage, 2, "ANGIN exploits Bram's Break")
	eq(angin.normal, 30, "ANGIN adds synergy before the existing Break multiplier")
	_m104_strike(battle, angin.normal)
	_m104_select(battle, 3, "skill:pulih")
	eq(battle.skills_for(3)[battle.menu].kind, CombatTypes.SkillKind.HEAL, "Sari retains healing")
	battle.break_recovery = false
	battle.break_gauge = 0
	battle.job_progress[2][2] = BattleRules.MAX_JOB_JP
	battle.job_learned[2][2] = 3
	var shield := _m104_select(battle, 2, "skill:hantaman-perisai")
	eq(shield.vector.result, Vector2(3, 0), "learned shield strike has its own direction")
	eq(shield.vector.synergy_pressure, 1, "learned shield strike preserves Bram's role")
	eq(shield.normal, 41, "learned shield strike includes Penjaga JP")

	battle.start_enemy_encounter(1, 240, 240, false)
	_to_menu(battle)
	iron = _m104_select(battle, 2, "skill:hantam-besi")
	eq(iron.vector.synergy_pressure, 0, "weakness already reaches the Break cap on Roh")
	check(not _m104_ids(battle, 0).has("skill:sayatan-resultan"), "mastery remains locked")
	battle.job_progress[0][0] = BattleRules.MAX_JOB_JP
	var mastery := _m104_select(battle, 0, "skill:sayatan-resultan")
	eq(mastery.vector.result, Vector2(1, 3), "mastery uses its own vector")
	eq(mastery.normal, 36, "mastery keeps the existing JP power bonus")
	check(not _m104_ids(battle, 0).has("skill:kabut-racun"), "secondary skill absent before equip and learn")
	battle.job_progress[0][0] = 0
	battle.secondary_jobs[0] = 1
	battle.job_progress[0][1] = BattleRules.MAX_JOB_JP
	battle.job_learned[0][1] = 3
	tebas = _m104_select(battle, 0, "skill:tebas")
	eq(tebas.normal, 17, "TEBAS still uses Penebas JP when Penyihir is equipped")
	var spell := _m104_select(battle, 0, "skill:kabut-racun")
	eq(spell.vector.result, Vector2(0, 3), "learned spell carries its own vector to secondary job")
	eq(spell.normal, 30, "learned spell uses secondary JP and actor ATK")
	_m104_strike(battle, spell.normal)
	check(battle.poison > 0, "learned spell still applies poison")
	print("M104 parity ", backend, " ", [bisa.normal, follow.normal, iron.normal, angin.normal, mastery.normal, spell.normal])


func _test_m105_enemy() -> void:
	var guard_seed := _m105_seed_for_first_guard()
	var moss := BattleState.new(data)
	moss.start_enemy_encounter(0, 240, 240, false)
	_to_menu(moss)
	moss.set_markov_stance(true, guard_seed)
	var plain_api := _m104_select(moss, 1, "skill:api")
	eq(plain_api.normal, 30, "API before Lumut braces")
	for index in 3:
		moss.stance_odds()
		moss.enemy_formation()
		moss.snapshot()
	eq(moss.stance_history.size(), 0, "intent reads do not roll or advance the chain")
	_enemy_turn_now(moss)
	eq(moss.phase, CombatTypes.Phase.ENEMY_ANIM, "DEFEND skips attack windup")
	eq(moss.enemy_formation(), "brace", "Lumut braces after the sampled defense")
	eq(moss.stance_history.size(), 1, "defense rolls exactly once")
	var api := _m104_select(moss, 1, "skill:api")
	eq(api.vector.result, plain_api.vector.result, "brace changes the axis without changing R")
	check(api.vector.unit.is_equal_approx(Vector2(1, 2).normalized()), "brace unit axis")
	check(absf(api.vector.signed - 1.0 / sqrt(5.0)) < 0.00001, "brace signed projection")
	eq(api.normal, 27, "brace reduces the vector contribution of API")
	var knife := _m104_select(moss, 1, "skill:bisa")
	check(knife.vector.signed > api.vector.signed, "BISA aligns better with brace")
	var iron := _m104_select(moss, 2, "skill:hantam-besi")
	eq(iron.vector.synergy_pressure, 1, "brace preserves Bram's extra Break pressure")
	eq(moss.skills_for(2)[moss.menu].cost, 3, "Bram still spends 3 AP")
	_m104_select(moss, 1, "skill:api")
	_m104_strike(moss, api.normal)
	check(moss.burn > 0 and moss.enemy_formation().is_empty(), "API applies Burn and opens brace")
	eq(_m104_select(moss, 1, "skill:api").normal, 30, "base axis restored by Burn")

	var lake := BattleState.new(data)
	lake.start_enemy_encounter(1, 240, 240, false)
	_to_menu(lake)
	lake.set_markov_stance(true, guard_seed)
	_enemy_turn_now(lake)
	eq(lake.enemy_formation(), "current", "Roh Danau sets its current after DEFEND")
	var spell := _m104_select(lake, 1, "skill:bisa")
	eq(spell.vector.result, Vector2(-1, 2), "current shifts the actual resultant")
	eq(spell.vector.projection, Vector2(0, 2), "projection follows the shifted field")
	eq(spell.normal, 23, "current reduces BISA contribution by one")
	_m104_strike(lake, spell.normal)
	check(lake.poison > 0 and lake.enemy_formation().is_empty(), "BISA cancels current while Poison lasts")
	eq(_m104_select(lake, 1, "skill:bisa").normal, 24, "base field restored by Poison")
	lake.poison = 0
	lake.break_gauge = BattleRules.BREAK_MAX
	_enemy_turn_now(lake)
	eq(lake.phase, CombatTypes.Phase.BROKEN, "Break takes priority over defense")
	eq(lake.stance_history.size(), 1, "Break does not consume a stance draw")
	eq(lake.enemy_formation(), "", "Break removes the formation")

	var outcomes: Array = []
	for copy in 2:
		var repeat := BattleState.new(data)
		repeat.start_enemy_encounter(0, 240, 240, false)
		repeat.set_markov_stance(true, guard_seed)
		var acts: Array = []
		for turn_index in 8:
			_enemy_turn_now(repeat)
			var expected := CombatTypes.Phase.ENEMY_ANIM if repeat.stance == 1 else CombatTypes.Phase.ENEMY_WINDUP
			eq(repeat.phase, expected, "sample agrees with committed action")
			acts.append([repeat.stance, repeat.phase, repeat.enemy_formation()])
		outcomes.append(acts)
	eq(outcomes[0], outcomes[1], "same seed reproduces decisions and intent")
	var response := BattleState.new(data)
	response.start_enemy_encounter(0, 240, 240, false)
	response.set_markov_stance(true, guard_seed)
	_enemy_turn_now(response)
	_enemy_turn_now(response)
	eq(response.phase, CombatTypes.Phase.ENEMY_WINDUP, "second sampled attack opens a reaction window")
	eq(response.target, 0, "guard did not consume the round-robin target")
	var ally_hp: int = response.allies[response.target].hp
	var enemy_hp := response.enemy_hp
	response.timer = response.parry_window()
	response.step(CombatTypes.BTN_P)
	for tick in response.parry_window():
		if response.phase != CombatTypes.Phase.ENEMY_WINDUP:
			break
		response.step(0)
	eq(response.allies[0].hp, ally_hp, "parry protects the announced target")
	check(response.enemy_hp < enemy_hp, "timed parry counterattacks")
	print("M105 parity ", [guard_seed, outcomes[0], api.normal, spell.normal])


func _m105_seed_for_first_guard() -> int:
	var rng := RandomNumberGenerator.new()
	for seed_value in 128:
		rng.seed = seed_value
		if rng.randf() >= 0.8:
			return seed_value
	return -1


func _test_m107_boss() -> void:
	var boss := BattleState.new(data)
	boss.start_enemy_encounter(5, 145, 145, false)
	_to_menu(boss)
	boss.set_markov_stance(true, 4)
	_enemy_turn_now(boss)
	eq(boss.enemy_formation(), "", "Markov defense alone leaves phase one axis intact")
	var api := _m104_select(boss, 1, "skill:api")
	eq(api.normal, 30, "phase one API")
	eq(api.vector.result, Vector2(3, 0), "phase one resultant")
	boss.enemy_hp = 73
	boss.step(CombatTypes.BTN_A)
	for tick in BattleRules.STRIKE_TIME:
		boss.step(0)
	check(boss.phase_two, "strike crosses half-HP threshold")
	eq(boss.enemy_hp, 79, "one recovery of 36 after 30 damage")
	eq(boss.enemy_atk, 20, "existing phase two attack increase")
	eq(boss.enemy_speed, 10.5, "existing phase two speed increase")
	eq(boss.break_gauge, 0, "awakening resets pressure")
	check(not boss.awaken_boss(), "awakening cannot happen again")
	eq(boss.enemy_formation(), "vortex", "phase two formation follows actual phase")
	api = _m104_select(boss, 1, "skill:api")
	eq(api.vector.result, Vector2(3, -1), "phase two resultant")
	eq(api.vector.unit, Vector2(0, 1), "phase two axis rotates")
	eq(api.vector.projection, Vector2(0, -1), "opposite projection remains signed")
	eq(api.vector.signed, -1.0, "opposite direction")
	eq(api.vector.bonus, 0, "negative projection grants zero bonus")
	eq(api.normal, 27, "API still deals ordinary damage")
	var poison_preview := _m104_select(boss, 1, "skill:bisa")
	eq(poison_preview.vector.result, Vector2(1, 1), "BISA aligns with vortex")
	eq(poison_preview.normal, 22, "BISA preview in phase two")
	_m104_strike(boss, poison_preview.normal)
	check(boss.poison > 0 and boss.enemy_formation().is_empty(), "Poison suppresses vortex")
	eq(_m104_select(boss, 0, "skill:tebas").normal, 21, "poison follow-up synergy")
	eq(_m104_select(boss, 1, "skill:api").normal, 30, "Poison restores phase one profile")

	# A separate phase-two fixture exercises Break without active Poison.
	boss.enemy_hp = 100
	boss.burn = 0
	boss.poison = 0
	boss.break_gauge = 0
	var heavy := _m104_select(boss, 0, "skill:hantam")
	eq(heavy.normal, 29, "aligned heavy strike is a second response")
	_m104_strike(boss, heavy.normal)
	eq(boss.break_gauge, BattleRules.BREAK_MAX, "heavy weakness fills gauge")
	var draws := boss.stance_history.size()
	_enemy_turn_now(boss)
	eq(boss.phase, CombatTypes.Phase.BROKEN, "Break skips boss turn")
	eq(boss.stance_history.size(), draws, "Break consumes no Markov draw")
	eq(boss.enemy_formation(), "", "Break suppresses vortex")
	var wind := _m104_select(boss, 3, "skill:angin")
	eq(wind.normal, 30, "Sari uses existing Break synergy")
	_m104_strike(boss, wind.normal)

	# A status tick and a parry can both start phase two.
	for by_status in [true, false]:
		var crossing := BattleState.new(data)
		crossing.start_enemy_encounter(5, 145, 145, false)
		crossing.enemy_hp = 73
		if by_status:
			crossing.burn = 2
			_enemy_turn_now(crossing)
			eq(crossing.enemy_hp, 105, "status crosses threshold and applies recovery")
		else:
			_enemy_turn_now(crossing)
			crossing.timer = crossing.parry_window()
			crossing.step(CombatTypes.BTN_P)
			for tick in crossing.parry_window():
				if crossing.phase != CombatTypes.Phase.ENEMY_WINDUP:
					break
				crossing.step(0)
			eq(crossing.enemy_hp, 98, "parry crosses threshold and applies recovery")
		check(crossing.phase_two, "phase two reached by alternate damage source")

	var lethal := BattleState.new(data)
	lethal.start_enemy_encounter(5, 145, 145, false)
	lethal.enemy_hp = 10
	_m104_select(lethal, 1, "skill:api")
	_m104_strike(lethal, 30)
	check(not lethal.phase_two and lethal.enemy_hp <= 0, "lethal strike skips recovery")

	# Complete encounter at authored 145 HP, with opening strike and real turns.
	var traces: Array = []
	for policy in ["poison", "heavy", "poison", "defeat"]:
		var controller := BattleController.new(data)
		var hp := [1, 1, 1, 1] if policy == "defeat" else []
		controller.start_enemy(5, 145, 145, hp)
		controller.state.set_markov_stance(true, 4)
		var result := _m107_run_encounter(controller, policy)
		var state := controller.state
		eq(state.outcome, "lost" if policy == "defeat" else "won", "complete boss " + policy)
		eq(controller.ledger.claims, 0 if policy == "defeat" else 1, "reward settled once")
		eq(controller.ledger.coins_total, 0 if policy == "defeat" else 15, "boss coin reward")
		eq(controller.job_progress_jp(0, 0), 0 if policy == "defeat" else 2, "existing primary JP progression")
		if policy == "defeat":
			check(not state.remove_enemy, "defeat preserves boss in world")
			for ally in state.allies:
				eq(ally.hp, ally.max_hp, "defeat recovery restores HP")
		else:
			check(state.phase_two and state.remove_enemy, "both phases completed")
		traces.append(result)
	eq(traces[0], traces[2], "same seed and decisions reproduce entire encounter")
	check(traces[0][1].any(func(action: Array) -> bool: return action[0] == 1 and action[1] == 2 and action[3]),
		"poison policy uses BISA in phase two")
	check(traces[1][1].any(func(action: Array) -> bool: return action[0] == 0 and action[1] == 1),
		"heavy policy uses HANTAM")
	check(traces[0] != traces[1], "two policies take distinct action sequences")
	print("M107 parity ", traces)


func _m107_run_encounter(controller: BattleController, policy: String) -> Array:
	var state := controller.state
	var actions: Array = []
	for frame in 12000:
		if state.ended:
			break
		if state.phase == CombatTypes.Phase.MENU:
			var actor := state.active_ally()
			var desired := _m107_skill(state, policy)
			actions.append([actor, desired, state.enemy_hp, state.phase_two])
			if desired < 0:
				controller.press("p" if policy == "defeat" else "b")
			else:
				for attempt in state.skills_for(actor).size():
					if state.menu == desired:
						break
					controller.press("right")
				controller.press("a")
		elif policy != "defeat" and state.phase == CombatTypes.Phase.ENEMY_WINDUP and state.reaction == CombatTypes.Reaction.PENDING and state.timer <= state.parry_window():
			controller.press("p")
		else:
			controller.tick(0)
	return [state.outcome, actions, state.stance_history.size(), controller.ledger.coins_total]


func _m107_skill(state: BattleState, policy: String) -> int:
	if policy == "defeat":
		return -1
	var actor := state.active_ally()
	if actor == 3 and not state.phase_two and state.ap < 3:
		# Build AP with quick attacks so the later turns can afford counterplay.
		return -1
	var id: String = ["skill:tebas", "skill:api", "skill:hantam-besi", "skill:angin"][actor]
	if policy == "poison" and actor == 1 and state.phase_two and state.poison == 0:
		id = "skill:bisa"
	if policy == "heavy" and actor == 0 and state.ap >= 2:
		id = "skill:hantam"
	for index in state.skills_for(actor).size():
		var skill: CombatData.Skill = state.skills_for(actor)[index]
		if skill.id == id and skill.cost <= state.ap:
			return index
	return -1


func _test_m108_mastery_tuning() -> void:
	var catalog := RpgCatalog.from_legacy()
	var costs := {"skill:sayatan-resultan": 2, "skill:ledakan-resonansi": 3,
		"skill:tumbukan-normal": 2, "skill:pulih-harmonik": 2}
	for id in costs:
		eq(data.skill(id).cost, costs[id], "authored mastery AP " + id)
		eq(int(catalog.skill_by_id(id).get("ap_cost", -1)), costs[id], "RPG catalog agrees with combat " + id)
	var expected := [33, 35, 34, 39]
	for actor in 4:
		var state := BattleState.new(data)
		state.start_enemy_encounter(6, 160, 160, false)
		_to_menu(state)
		state.job_progress[actor][actor] = BattleRules.MAX_JOB_JP
		var id: String = data.mastery_skill_ids[actor]
		_m104_select(state, actor, id)
		state.ap = costs[id]
		state.allies[2].hp = 1
		var preview: Dictionary = state.snapshot().preview
		if actor == 3:
			eq(preview.amount, expected[actor], "mastery healing preview")
			state.step(CombatTypes.BTN_A)
			eq(state.allies[2].hp, 1 + expected[actor], "mastery heals predicted HP")
		else:
			eq(preview.normal, expected[actor], "mastery damage preview")
			_m104_strike(state, expected[actor])
		eq(state.ap, 0, "mastery spends the authored AP cost")


func _m104_ids(battle: BattleState, actor: int) -> Array:
	return battle.skills_for(actor).map(func(skill: CombatData.Skill) -> String: return skill.id)


func _m104_select(battle: BattleState, actor: int, id: String) -> Dictionary:
	battle.phase = CombatTypes.Phase.MENU
	battle.turn = battle.order.find(actor)
	battle.ap = 5
	battle.menu = _m104_ids(battle, actor).find(id)
	check(battle.menu >= 0, id + " is available")
	return battle.snapshot().get("preview", {})


func _m104_strike(battle: BattleState, expected: int) -> void:
	var hp := battle.enemy_hp
	battle.step(CombatTypes.BTN_A)
	for tick in BattleRules.STRIKE_TIME:
		battle.step(0)
	eq(hp - battle.enemy_hp, expected, "actual strike matches preview")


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


func _test_vector_combat() -> void:
	var rust := ClassDB.class_exists("VvBattleRules")
	var backend := "rust" if rust else "gdscript"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--require-backend="):
			eq(backend, arg.get_slice("=", 1), "required backend")
	for row in [
		[Vector2(3, 4), Vector2.ZERO, Vector2(6, 8), 0, 5.0, 4, Vector2(3, 4)],
		[Vector2(1, 1), Vector2(-1, -1), Vector2.RIGHT, 0, 0.0, 0, Vector2.ZERO],
		[Vector2.LEFT, Vector2.ZERO, Vector2.RIGHT, 1, -1.5, 0, Vector2(-1.5, 0)],
		[Vector2.UP, Vector2.ZERO, Vector2.RIGHT, 2, 0.0, 0, Vector2.ZERO],
		[Vector2(1.9999998, 0), Vector2.ZERO, Vector2.RIGHT, 0, 2.0, 2, Vector2(2, 0)],
	]:
		var gd := BattleRules._gd_vector_effect(row[0], row[1], row[2], row[3], 4)
		var actual := gd
		if rust:
			actual = ClassDB.class_call_static("VvBattleRules", "vector_effect", row[0], row[1], row[2], row[3], 4)
		check(absf(actual.signed - row[4]) < 1e-6, "signed component")
		eq(actual.bonus, row[5], "bonus rounded and capped separately")
		check(actual.projection.is_equal_approx(row[6]), "projection")
		if rust:
			for key in ["unit", "projection", "result"]:
				check(actual[key].is_equal_approx(gd[key]), "parity " + key)
			check(is_equal_approx(actual.signed, gd.signed), "signed parity")
			eq(actual.scalar, gd.scalar, "scalar parity")
			eq(actual.bonus, gd.bonus, "bonus parity")
	for axis in [Vector2.ZERO, Vector2(1e-8, 0), Vector2(NAN, 0), Vector2(INF, 0)]:
		check(BattleRules._gd_vector_effect(Vector2.ONE, Vector2.ZERO, axis, 0, 4).is_empty(), "invalid axis")
		if rust:
			var rejected: Dictionary = ClassDB.class_call_static("VvBattleRules", "vector_effect", Vector2.ONE, Vector2.ZERO, axis, 0, 4)
			check(rejected.is_empty(), "Rust invalid axis")
	# Enemy kind, actor, menu slot, boost, bonus, normal damage.
	for row in [
		[0, 1, 0, 0, 3, 30], [0, 1, 0, 1, 4, 44], [0, 1, 2, 0, 1, 22],
		[1, 1, 2, 0, 3, 24], [1, 1, 0, 0, 1, 28],
		[0, 0, 0, 0, 3, 19], [1, 0, 1, 0, 3, 31],
	]:
		var state := BattleState.new(data)
		state.start_enemy_encounter(row[0], 100, 100, false)
		_to_menu(state)
		state.turn = state.order.find(row[1])
		state.menu = row[2]
		state.boost = row[3]
		var preview: Dictionary = state.snapshot().preview
		var effect: Dictionary = preview.get("vector", {})
		eq(effect.get("backend"), backend, "live snapshot backend")
		eq(effect.get("bonus"), row[4], "skill / enemy alignment")
		eq(preview.normal, row[5], "preview includes bonus once")
		state.step(CombatTypes.BTN_A)
		for tick in BattleRules.STRIKE_TIME:
			state.step(0)
		eq(100 - state.enemy_hp, row[5], "confirmed damage agrees")
		print("M10 ", backend, " ", row, " ", effect, " applied=", 100 - state.enemy_hp)
	var battle := BattleState.new(data)
	battle.start_enemy_encounter(0, 100, 100, false)
	_to_menu(battle)
	var tuning: GameTuning = BattleState.TUNING
	var cap: int = tuning.vector_bonus_cap
	tuning.vector_bonus_cap = 0
	var original: Dictionary = battle.snapshot(0).preview
	tuning.vector_bonus_cap = cap
	eq(original.normal, 27, "legacy override damage")
	check(not original.has("vector"), "legacy override preview: " + str(original))
	check(not battle.snapshot(1).preview.has("vector"), "heal unaffected")
	battle.break_recovery = true
	eq(battle.snapshot(0).preview.precise, 55, "30 -> 37 precise -> 55 broken")
	battle.step(CombatTypes.BTN_A)
	battle.strike_timing = true
	for tick in BattleRules.STRIKE_TIME:
		battle.step(0)
	eq(battle.enemy_hp, 45, "precise and Break applied after bonus")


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

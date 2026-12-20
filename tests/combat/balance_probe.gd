extends RefCounted
## Deterministic balance probe for the real combat controller. Authored enemy
## HP, opening strike, fixed seed and repeatable reaction policies.

const CASES := [
	["hutan", 0, 40, 0, false],
	["danau", 1, 45, 0, false],
	["gua", 2, 50, 4, false],
	["prisma", 4, 120, 8, false],
	["arus", 5, 145, 8, false],
	["arus_stress", 5, 145, 8, false, [28, 24, 40, 25]],
	["gema_mastery", 6, 160, 12, true],
]
const POLICIES := ["tactical", "burst", "quick"]
const SEEDS := [4, 19, 52]


func run(data: CombatData, compact := false) -> Dictionary:
	var rows: Array = []
	for scenario in CASES:
		if compact and scenario[0] not in ["hutan", "arus", "gema_mastery"]:
			continue
		for policy in POLICIES:
			if compact and policy == "quick":
				continue
			for seed_value in ([4] if compact else SEEDS):
				rows.append(_simulate(data, scenario, policy, seed_value))
	var skills := _skill_probes(data)
	return {"backend": "rust" if ClassDB.class_exists("VvBattleState") else "gdscript",
		"rows": rows, "skills": skills, "bram": _bram_probe(data)}


func _simulate(data: CombatData, scenario: Array, policy: String, seed_value: int) -> Dictionary:
	var controller := BattleController.new(data)
	controller.start_enemy(scenario[1], scenario[2], scenario[2], scenario[5] if scenario.size() > 5 else [])
	var state := controller.state
	state.set_markov_stance(true, seed_value)
	for actor in 4:
		state.job_progress[actor][actor] = scenario[3]
		if scenario[3] >= 4:
			state.equipment[actor] = 1 if actor in [0, 1] else 2
		if scenario[4]:
			state.job_learned[actor][actor] = 3
	var metrics := {
		"case": scenario[0], "policy": policy, "seed": seed_value, "turns": 0,
		"enemy_turns": 0, "breaks": 0, "broken_actions": 0, "ap_spent": 0,
		"ap_gained": 0, "ap_wasted": 0, "paid_damage": 0, "bp_spent": 0,
		"boosted_actions": 0, "quick": 0, "guards": 0, "parries": 0, "dodges": 0,
		"status_damage": 0, "status_applied": 0, "incoming": 0, "downed": 0,
		"damage": [0, 0, 0, 0], "healing": [0, 0, 0, 0], "actions": [0, 0, 0, 0],
		"uses": {}, "preview_errors": 0, "awaken": 0,
	}
	var selected_actor := -1
	var expected_damage := 0
	var paid := false
	var precise := false
	var enemy_actions := 0
	for frame in 14000:
		if state.ended:
			break
		var hp_before := state.enemy_hp
		var ap_before := state.ap
		var previous_phase := state.phase
		if state.phase == CombatTypes.Phase.MENU:
			selected_actor = state.active_ally()
			metrics.turns += 1
			metrics.actions[selected_actor] += 1
			metrics.broken_actions += int(state.break_recovery)
			var selection := _select(state, policy)
			var choice: int = selection[0]
			var boost: int = selection[1]
			for step in boost:
				controller.press("up")
			metrics.bp_spent += state.boost
			metrics.boosted_actions += int(state.boost > 0)
			if choice < 0:
				paid = false
				controller.press("b" if choice == -1 else "p")
			else:
				var available := state.skills_for(selected_actor)
				var skill: CombatData.Skill = available[choice]
				var preview: Dictionary = state.snapshot(choice).preview
				metrics.ap_spent += skill.cost
				metrics.uses[skill.id] = int(metrics.uses.get(skill.id, 0)) + 1
				paid = skill.cost > 0
				precise = (int(metrics.turns) + seed_value) % 2 == 0
				expected_damage = int(preview.get("precise" if precise else "normal", 0))
				for attempt in available.size():
					if state.menu == choice:
						break
					controller.press("right")
				controller.press("a")
		elif state.phase == CombatTypes.Phase.PLAYER_PREP and precise and state.strike_timing == null and state.strike_ready(state.timer):
			controller.press("a")
		elif state.phase == CombatTypes.Phase.ENEMY_WINDUP and state.reaction == CombatTypes.Reaction.PENDING:
			# Each policy receives the same opportunity: parry, dodge, miss.
			var response := (enemy_actions + (2 if scenario.size() > 5 else 0)) % 3
			if response == 1 and state.timer <= state.parry_window():
				controller.press("p")
			elif response == 2 and state.timer <= state.dodge_window():
				controller.press("b")
			else:
				controller.tick(0)
		else:
			controller.tick(0)
		metrics.ap_gained += maxi(0, state.ap - ap_before)
		var recovery := 0
		for event in state.events:
			if event.type == "awaken":
				metrics.awaken += 1
				recovery = state.enemy_max / 4
		var dealt := maxi(0, hp_before - state.enemy_hp + recovery)
		var attributed := false
		for event in state.events:
			match event.type:
				"strike":
					metrics.damage[selected_actor] += int(event.damage)
					if paid:
						metrics.paid_damage += int(event.damage)
					metrics.preview_errors += int(int(event.damage) != expected_damage)
					attributed = true
				"quick_attack":
					metrics.damage[selected_actor] += dealt
					metrics.quick += 1
					metrics.ap_wasted += int(ap_before == BattleRules.MAX_AP)
					attributed = true
				"guard":
					metrics.guards += 1
					metrics.ap_wasted += int(ap_before == BattleRules.MAX_AP)
				"heal":
					metrics.healing[selected_actor] += int(event.amount)
				"parry":
					metrics.damage[int(event.target)] += int(event.counter)
					metrics.parries += 1
					metrics.ap_wasted += int(ap_before == BattleRules.MAX_AP)
					attributed = true
				"dodge":
					metrics.dodges += 1
				"enemy_turn", "enemy_guard", "break":
					metrics.enemy_turns += 1
					metrics.breaks += int(event.type == "break")
					enemy_actions += int(event.type == "enemy_turn")
				"status_applied":
					metrics.status_applied += 1
				"enemy_hit":
					metrics.incoming += int(event.damage)
					metrics.downed += int(event.downed)
		if dealt > 0 and not attributed and previous_phase != CombatTypes.Phase.MENU:
			metrics.status_damage += dealt
	metrics.outcome = state.outcome
	metrics.hp_left = state.allies.reduce(func(total: int, ally: BattleState.AllyState) -> int: return total + ally.hp, 0)
	metrics.coins = controller.ledger.coins_total
	metrics.jp = controller.job_progress_jp(0, 0) - int(scenario[3])
	metrics.ap_end = state.ap
	return metrics


func _select(state: BattleState, policy: String) -> Array:
	var actor := state.active_ally()
	var skills := state.skills_for(actor)
	var boost := mini(state.bp, BattleRules.MAX_BOOST)
	if policy == "quick":
		return [-1, boost]
	# Tactical policy reserves boost for Break or a useful high-power hit.
	if policy == "tactical" and not state.break_recovery:
		boost = mini(boost, 1)
	var initial_boost := state.boost
	state.boost = boost
	var best := -1
	var tuning: GameTuning = BattleRules.TUNING
	var quick_damage := state.broken_bonus(BattleRules.boosted(tuning.quick_attack_power + state.attack_stat(actor) / 2, boost))
	var best_score := minf(float(quick_damage), float(state.enemy_hp))
	for index in skills.size():
		var skill: CombatData.Skill = skills[index]
		if skill.cost > state.ap:
			continue
		var preview: Variant = state.snapshot(index).preview
		if not preview is Dictionary:
			continue
		var score := -100.0
		if preview.kind == "damage":
			score = minf(float(preview.normal), float(state.enemy_hp))
			if policy == "tactical":
				score -= skill.cost * 4
				if state.break_gauge < BattleRules.BREAK_MAX and not state.break_recovery:
					score += 7 if state.weak & BattleRules.weakness_bit(skill.kind) else 0
					score += int(preview.get("vector", {}).get("synergy_pressure", 0)) * 7
				if state.enemy_hp > preview.normal:
					if skill.status == CombatTypes.Status.POISON and state.poison == 0:
						score += 7
						if state.enemy_formation() in ["current", "vortex"]:
							score += 8
					if skill.status == CombatTypes.Status.BURN and state.burn == 0:
						score += 5
		elif preview.kind == "heal" and int(preview.get("amount", 0)) > 0:
			var recipient: BattleState.AllyState = state.allies[int(preview.target)]
			if recipient.hp * 2 < recipient.max_hp:
				score = float(preview.amount) * 1.4 - skill.cost * 2
		if score > best_score:
			best = index
			best_score = score
	state.boost = initial_boost
	return [best, boost]


func _skill_probes(data: CombatData) -> Array:
	var rows: Array = []
	for kind in [0, 5, 6]:
		var state := BattleState.new(data)
		state.start_enemy_encounter(kind, 145, 145, false)
		for actor in 4:
			state.job_progress[actor][actor] = BattleRules.MAX_JOB_JP
			state.job_learned[actor][actor] = 3
			state.phase = CombatTypes.Phase.MENU
			state.turn = state.order.find(actor)
			state.allies[actor].hp = 1
			state.ap = BattleRules.MAX_AP
			for index in state.skills_for(actor).size():
				var skill: CombatData.Skill = state.skills_for(actor)[index]
				var preview: Variant = state.snapshot(index).preview
				if preview is Dictionary:
					rows.append({"kind":kind,"id":skill.id,"cost":skill.cost,"power":skill.power,
						"amount":preview.get("normal", preview.get("amount", 0)),
						"pressure":preview.get("vector", {}).get("synergy_pressure", 0)})
	return rows


func _bram_probe(data: CombatData) -> Array:
	var rows: Array = []
	for kind in [0, 1, 5]:
		for actor in [0, 2]:
			var state := BattleState.new(data)
			state.start_enemy_encounter(kind, 145, 145, false)
			state.phase = CombatTypes.Phase.MENU
			state.turn = state.order.find(actor)
			state.menu = 1 if actor == 0 else 2
			var skill: CombatData.Skill = state.skills_for(actor)[state.menu]
			var preview: Dictionary = state.snapshot().preview
			var before := state.enemy_hp
			var ap_before := state.ap
			state.step(CombatTypes.BTN_A)
			for tick in BattleRules.STRIKE_TIME:
				state.step(0)
			rows.append({"kind": kind, "id": skill.id, "damage": before - state.enemy_hp,
				"preview": preview.normal, "ap_spent": ap_before - state.ap, "gauge": state.break_gauge})
	return rows

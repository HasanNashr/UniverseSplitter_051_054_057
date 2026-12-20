class_name BattleState
extends RefCounted
## Deterministic battle state machine, ported from `GameEngine::update_battle`
## and its helpers in `game_wasm/src/lib.rs`.
##
## Pure: no Node, no clock, no input device. Callers feed one input bitmask per
## tick (`step(mask)`) exactly like the legacy engine's `set_input()` +
## `update()` pair, and read `snapshot()` which mirrors `get_battle_ui()`.
## Presentation consumes `events` and never mutates this object directly.
##
## Port ke Rust (gdext): instance ini memegang VvBattleState bila ekstensi
## dimuat. Field publik dicerminkan lewat _sync() sebelum tiap panggilan dan
## _pull() sesudahnya; metode jatuh ke implementasi GDScript asli (_gd) saat
## ekstensi tidak tersedia. AllyState tetap hidup di sini sebagai objek cermin.

const NO_JOB := 255
const ENEMY := TurnScheduler.ENEMY
const MarkovChain = preload("res://core/math_model/markov_chain.gd")
## Pacing and damage tuning, editable in res://core/tuning/game_tuning.tres.
const TUNING := preload("res://core/tuning/game_tuning.tres")
const RustBridge = preload("res://core/rust_bridge.gd")

static var _battle_serial := 0

class AllyState:
	extends RefCounted
	var index := 0
	var name := ""
	var role := ""
	var variant := 0
	var hp := 1
	var max_hp := 1
	var atk := 0
	var def := 0
	var speed := 0.0
	var guarding := false
	var downed := false

	func duplicate_ally() -> AllyState:
		var copy := AllyState.new()
		copy.index = index
		copy.name = name
		copy.role = role
		copy.variant = variant
		copy.hp = hp
		copy.max_hp = max_hp
		copy.atk = atk
		copy.def = def
		copy.speed = speed
		copy.guarding = guarding
		copy.downed = downed
		return copy


var data: CombatData

## Party
var allies: Array = [] ## AllyState
var talisman := 0
var equipment: Array[int] = [0, 0, 0, 0]
var secondary_jobs: Array[int] = [NO_JOB, NO_JOB, NO_JOB, NO_JOB]
var job_progress: Array = [[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]
var job_learned: Array = [[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]

## Enemy / battle fields (same names as the Rust `Battle` struct)
var enemy_hp := 0
var enemy_max := 0
var enemy_atk := 0
var enemy_speed := 0.0
var kind := 0
var foe_type := "enemy"
var foe_index := 0
var phase := CombatTypes.Phase.INTRO
var timer := 0
var menu := 0
var boost := 0
var boost_fx := 0
var ap := 0
var bp := 0
var order: Array = [] ## ally index or ENEMY
var turn := 0
var target := 0
var reaction := CombatTypes.Reaction.PENDING
var break_gauge := 0
var weak := 0
var revealed := 0
var next_target := 0
var break_recovery := false
var phase_two := false
var heal_target := 0
var effect := CombatTypes.SkillKind.ATTACK
var strike_status := CombatTypes.Status.NONE
var burn := 0
var poison := 0
var strike_damage := 0
var strike_vector_pressure := 0
var strike_timing: Variant = null ## null = belum menekan, true/false = timing
var remove_enemy := false
var message := ""

## Session outcome
var active := true
var ended := false
var outcome := "" ## "", "won", "lost"
var reward_pending: Dictionary = {}
var reward_taken := false
var encounter_id := ""

## Bab 5 - Markov stance chain. Disabled by default so the legacy combat
## baseline (golden replays and the existing tests) stays byte-identical; the
## world controller enables it for real field battles.
var markov_enabled := false
var stance := MarkovChain.ATTACK
var stance_vector := Vector2(1.0, 0.0)
var stance_history: Array[Dictionary] = []
var _rust_enemy_formation := ""
var _stance_rng := RandomNumberGenerator.new()

## Edge detection, mirroring GameEngine::prev_* booleans.
var _prev_a := false
var _prev_b := false
var _prev_p := false
var _prev_left := false
var _prev_right := false
var _prev_up := false
var _prev_down := false

## Presentation events produced by the last step()/setup call.
var events: Array[Dictionary] = []

var timing_assist_enabled := false

var _rust: Object = null


func _init(combat_data: CombatData = null) -> void:
	data = combat_data if combat_data != null else CombatData.legacy()
	if ClassDB.class_exists("VvBattleState"):
		_rust = ClassDB.class_call_static("VvBattleState", "create", data, TUNING)
	if _rust != null:
		_pull()
	else:
		_gd_reset_allies_full()


## --- Cermin Rust (gdext) --------------------------------------------------


func _sync() -> void:
	if _rust == null:
		return
	var ally_rows: Array = []
	for ally in allies:
		ally_rows.append({
			"index": ally.index,
			"name": ally.name,
			"role": ally.role,
			"variant": ally.variant,
			"hp": ally.hp,
			"max_hp": ally.max_hp,
			"atk": ally.atk,
			"def": ally.def,
			"speed": ally.speed,
			"guarding": ally.guarding,
			"downed": ally.downed,
		})
	_rust.call("sync", {
		"data": data,
		"allies": ally_rows,
		"talisman": talisman,
		"equipment": RustBridge.plain(equipment),
		"secondary_jobs": RustBridge.plain(secondary_jobs),
		"job_progress": job_progress,
		"job_learned": job_learned,
		"enemy_hp": enemy_hp,
		"enemy_max": enemy_max,
		"enemy_atk": enemy_atk,
		"enemy_speed": enemy_speed,
		"kind": kind,
		"foe_type": foe_type,
		"foe_index": foe_index,
		"phase": phase,
		"timer": timer,
		"menu": menu,
		"boost": boost,
		"boost_fx": boost_fx,
		"ap": ap,
		"bp": bp,
		"order": order,
		"turn": turn,
		"target": target,
		"reaction": reaction,
		"break_gauge": break_gauge,
		"weak": weak,
		"revealed": revealed,
		"next_target": next_target,
		"break_recovery": break_recovery,
		"phase_two": phase_two,
		"heal_target": heal_target,
		"effect": effect,
		"strike_status": strike_status,
		"burn": burn,
		"poison": poison,
		"strike_damage": strike_damage,
		"strike_vector_pressure": strike_vector_pressure,
		"strike_timing": strike_timing,
		"remove_enemy": remove_enemy,
		"message": message,
		"active": active,
		"ended": ended,
		"outcome": outcome,
		"reward_pending": reward_pending,
		"reward_taken": reward_taken,
		"encounter_id": encounter_id,
		"markov_enabled": markov_enabled,
		"stance": stance,
		"stance_vector": stance_vector,
		"stance_history": RustBridge.plain(stance_history),
		"timing_assist_enabled": timing_assist_enabled,
		"events": RustBridge.plain(events),
	})


func _pull() -> void:
	if _rust == null:
		return
	var fields: Dictionary = _rust.call("state_fields")
	allies = []
	for row in fields.get("allies", []):
		var ally := AllyState.new()
		ally.index = int(row.get("index", 0))
		ally.name = str(row.get("name", ""))
		ally.role = str(row.get("role", ""))
		ally.variant = int(row.get("variant", 0))
		ally.hp = int(row.get("hp", 1))
		ally.max_hp = int(row.get("max_hp", 1))
		ally.atk = int(row.get("atk", 0))
		ally.def = int(row.get("def", 0))
		ally.speed = float(row.get("speed", 0.0))
		ally.guarding = bool(row.get("guarding", false))
		ally.downed = bool(row.get("downed", false))
		allies.append(ally)
	talisman = int(fields.get("talisman", talisman))
	equipment.assign(fields.get("equipment", equipment))
	secondary_jobs.assign(fields.get("secondary_jobs", secondary_jobs))
	job_progress = fields.get("job_progress", job_progress)
	job_learned = fields.get("job_learned", job_learned)
	enemy_hp = int(fields.get("enemy_hp", enemy_hp))
	enemy_max = int(fields.get("enemy_max", enemy_max))
	enemy_atk = int(fields.get("enemy_atk", enemy_atk))
	enemy_speed = float(fields.get("enemy_speed", enemy_speed))
	kind = int(fields.get("kind", kind))
	foe_type = str(fields.get("foe_type", foe_type))
	foe_index = int(fields.get("foe_index", foe_index))
	phase = int(fields.get("phase", phase))
	timer = int(fields.get("timer", timer))
	menu = int(fields.get("menu", menu))
	boost = int(fields.get("boost", boost))
	boost_fx = int(fields.get("boost_fx", boost_fx))
	ap = int(fields.get("ap", ap))
	bp = int(fields.get("bp", bp))
	order = fields.get("order", order)
	turn = int(fields.get("turn", turn))
	target = int(fields.get("target", target))
	reaction = int(fields.get("reaction", reaction))
	break_gauge = int(fields.get("break_gauge", break_gauge))
	weak = int(fields.get("weak", weak))
	revealed = int(fields.get("revealed", revealed))
	next_target = int(fields.get("next_target", next_target))
	break_recovery = bool(fields.get("break_recovery", break_recovery))
	phase_two = bool(fields.get("phase_two", phase_two))
	heal_target = int(fields.get("heal_target", heal_target))
	effect = int(fields.get("effect", effect))
	strike_status = int(fields.get("strike_status", strike_status))
	burn = int(fields.get("burn", burn))
	poison = int(fields.get("poison", poison))
	strike_damage = int(fields.get("strike_damage", strike_damage))
	strike_vector_pressure = int(fields.get("strike_vector_pressure", strike_vector_pressure))
	strike_timing = fields.get("strike_timing", strike_timing)
	remove_enemy = bool(fields.get("remove_enemy", remove_enemy))
	message = str(fields.get("message", message))
	active = bool(fields.get("active", active))
	ended = bool(fields.get("ended", ended))
	outcome = str(fields.get("outcome", outcome))
	reward_pending = fields.get("reward_pending", reward_pending)
	reward_taken = bool(fields.get("reward_taken", reward_taken))
	encounter_id = str(fields.get("encounter_id", encounter_id))
	markov_enabled = bool(fields.get("markov_enabled", markov_enabled))
	stance = int(fields.get("stance", stance))
	stance_vector = fields.get("stance_vector", stance_vector)
	stance_history.assign(fields.get("stance_history", []))
	_rust_enemy_formation = str(fields.get("enemy_formation", ""))
	timing_assist_enabled = bool(fields.get("timing_assist_enabled", timing_assist_enabled))
	events.assign(fields.get("events", []))


## --- API publik (shim) ----------------------------------------------------


## Start an overworld enemy encounter exactly like `player_attack()` followed by
## `start_enemy_battle()`: the opening strike removes 15 HP but never kills.
func start_enemy_encounter(enemy_kind: int, world_hp: int, world_max_hp: int, opening_strike := true, ally_hp: Array = []) -> void:
	if _rust != null:
		_sync()
		_rust.call("start_enemy_encounter", enemy_kind, world_hp, world_max_hp, opening_strike, RustBridge.plain(ally_hp))
		_pull()
		return
	_gd_start_enemy_encounter(enemy_kind, world_hp, world_max_hp, opening_strike, ally_hp)


func start_trainer_encounter(trainer_index := 0, ally_hp: Array = []) -> void:
	if _rust != null:
		_sync()
		_rust.call("start_trainer_encounter", trainer_index, RustBridge.plain(ally_hp))
		_pull()
		return
	_gd_start_trainer_encounter(trainer_index, ally_hp)


## One discrete press from the UI (mouse/touch/gamepad action), bypassing edge
## detection: unlike step(), each call is a fresh press even if the previous
## call used the same button. Keyboard input keeps using step(mask) so held
## keys still behave exactly like the legacy engine.
func press(button: String) -> void:
	if _rust != null:
		_sync()
		_rust.call("press", button)
		_pull()
		return
	_gd_press(button)


## One legacy engine frame: edge-detect the mask, then update the battle.
func step(mask: int) -> void:
	if _rust != null:
		_sync()
		_rust.call("step", mask)
		_pull()
		return
	_gd_step(mask)


func begin_turn() -> void:
	if _rust != null:
		_sync()
		_rust.call("begin_turn")
		_pull()
		return
	_gd_begin_turn()


func next_turn() -> void:
	if _rust != null:
		_sync()
		_rust.call("next_turn")
		_pull()
		return
	_gd_next_turn()


## Turn the Markov stance chain on for this battle. `rng_seed` keeps a field
## encounter reproducible (0 = leave the generator alone).
func set_markov_stance(enabled: bool, rng_seed := 0) -> void:
	if _rust != null:
		_sync()
		_rust.call("set_markov_stance", enabled, rng_seed)
		_pull()
		return
	_gd_set_markov_stance(enabled, rng_seed)


## Probabilities of the next enemy stance WITHOUT committing the step, so the
## HUD can show the odds before the enemy acts (x(1), x(2), ...).
func stance_odds() -> Dictionary:
	if _rust != null:
		_sync()
		var out: Dictionary = _rust.call("stance_odds")
		_pull()
		return out
	return _gd_stance_odds()


## Consume the pending victory reward exactly once (ledger lives in the caller).
func take_reward() -> Dictionary:
	if _rust != null:
		_sync()
		var out: Dictionary = _rust.call("take_reward")
		_pull()
		return out
	return _gd_take_reward()


func attack_stat(ally: int) -> int:
	if _rust != null:
		_sync()
		var out: int = _rust.call("attack_stat", ally)
		_pull()
		return out
	return _gd_attack_stat(ally)


func defense_stat(ally: int) -> int:
	if _rust != null:
		_sync()
		var out: int = _rust.call("defense_stat", ally)
		_pull()
		return out
	return _gd_defense_stat(ally)


func injured_ally() -> int:
	if _rust != null:
		_sync()
		var out: int = _rust.call("injured_ally")
		_pull()
		return out
	return _gd_injured_ally()


func incoming_damage(target_index: int) -> int:
	if _rust != null:
		_sync()
		var out: int = _rust.call("incoming_damage", target_index)
		_pull()
		return out
	return _gd_incoming_damage(target_index)


func strike_ready(t: int) -> bool:
	if _rust != null:
		_sync()
		var out: bool = _rust.call("strike_ready", t)
		_pull()
		return out
	return _gd_strike_ready(t)


func parry_window() -> int:
	if _rust != null:
		_sync()
		var out: int = _rust.call("parry_window")
		_pull()
		return out
	return _gd_parry_window()


func dodge_window() -> int:
	if _rust != null:
		_sync()
		var out: int = _rust.call("dodge_window")
		_pull()
		return out
	return _gd_dodge_window()


func adjust_boost(delta: int) -> bool:
	if _rust != null:
		_sync()
		var out: bool = _rust.call("adjust_boost", delta)
		_pull()
		return out
	return _gd_adjust_boost(delta)


func spend_boost() -> int:
	if _rust != null:
		_sync()
		var out: int = _rust.call("spend_boost")
		_pull()
		return out
	return _gd_spend_boost()


func hit_weakness(skill_kind: int) -> bool:
	if _rust != null:
		_sync()
		var out: bool = _rust.call("hit_weakness", skill_kind)
		_pull()
		return out
	return _gd_hit_weakness(skill_kind)


func broken_bonus(damage: int) -> int:
	if _rust != null:
		_sync()
		var out: int = _rust.call("broken_bonus", damage)
		_pull()
		return out
	return _gd_broken_bonus(damage)


func awaken_boss() -> bool:
	if _rust != null:
		_sync()
		var out: bool = _rust.call("awaken_boss")
		_pull()
		return out
	return _gd_awaken_boss()


func phase_two_message() -> String:
	if _rust != null:
		_sync()
		var out: String = _rust.call("phase_two_message")
		_pull()
		return out
	return _gd_phase_two_message()


func skills_for(ally: int) -> Array:
	if _rust != null:
		_sync()
		var out: Array = _rust.call("skills_for", ally)
		_pull()
		return out
	return _gd_skills_for(ally)


func active_ally() -> int:
	if _rust != null:
		_sync()
		var out: int = _rust.call("active_ally")
		_pull()
		return out
	return _gd_active_ally()


func foe_name() -> String:
	if _rust != null:
		_sync()
		var out: String = _rust.call("foe_name")
		_pull()
		return out
	return _gd_foe_name()


## Mirrors `GameEngine::get_battle_ui()` (same keys, same values).
## A presentation may inspect another skill without selecting it in combat.
func snapshot(selected_skill := -1) -> Dictionary:
	if _rust != null:
		_sync()
		var out: Dictionary = _rust.call("snapshot", selected_skill)
		_pull()
		return out
	return _gd_snapshot(selected_skill)


## Subset compared by golden replays: the trace's sample_fields.
func replay_row() -> Array:
	if _rust != null:
		_sync()
		var out: Array = _rust.call("replay_row")
		_pull()
		return out
	return _gd_replay_row()


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_reset_allies_full() -> void:
	allies = []
	equipment = [0, 0, 0, 0]
	secondary_jobs = [NO_JOB, NO_JOB, NO_JOB, NO_JOB]
	job_progress = [[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]
	job_learned = [[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]
	talisman = 0
	for def in data.allies:
		var ally := AllyState.new()
		ally.index = def.index
		ally.name = def.name
		ally.role = def.role
		ally.variant = def.variant
		ally.max_hp = def.max_hp
		ally.hp = def.max_hp
		ally.atk = def.atk
		ally.def = def.def
		ally.speed = def.speed
		allies.append(ally)


func _gd_start_enemy_encounter(enemy_kind: int, world_hp: int, world_max_hp: int, opening_strike := true, ally_hp: Array = []) -> void:
	events.clear()
	kind = enemy_kind
	enemy_max = world_max_hp
	enemy_hp = (
		maxi(1, world_hp - TUNING.opening_strike_damage) if opening_strike else world_hp
	)
	var profile := BattleRules.enemy_profile(enemy_kind)
	enemy_speed = float(profile[0])
	enemy_atk = int(profile[1])
	foe_type = "enemy"
	foe_index = 0
	encounter_id = "enemy:%d:%d" % [enemy_kind, enemy_max]
	_gd_start_battle(CombatTypes.Phase.INTRO, "Musuh menghadang!", ally_hp)


func _gd_start_trainer_encounter(trainer_index := 0, ally_hp: Array = []) -> void:
	events.clear()
	kind = 3
	enemy_max = BattleRules.TRAINER_HP
	enemy_hp = BattleRules.TRAINER_HP
	enemy_atk = BattleRules.TRAINER_ATK
	enemy_speed = BattleRules.TRAINER_SPEED
	foe_type = "trainer"
	foe_index = trainer_index
	encounter_id = "trainer:%d" % trainer_index
	_gd_start_battle(CombatTypes.Phase.INTRO, "Pengawas menghadang!", ally_hp)


func _gd_start_battle(start_phase: int, start_message: String, ally_hp: Array) -> void:
	_battle_serial += 1
	encounter_id = "%s#%d" % [encounter_id, _battle_serial]
	if not ally_hp.is_empty():
		for i in mini(ally_hp.size(), allies.size()):
			var ally: AllyState = allies[i]
			ally.hp = clampi(int(ally_hp[i]), 0, ally.max_hp)
			ally.downed = ally.hp == 0
	active = true
	ended = false
	outcome = ""
	reward_pending = {}
	reward_taken = false
	phase = start_phase
	timer = TUNING.intro_timer
	menu = 0
	boost = 0
	boost_fx = 0
	ap = TUNING.battle_start_ap + (1 if talisman == 1 else 0)
	bp = TUNING.battle_start_bp + (1 if talisman == 3 else 0)
	order = TurnScheduler.build_order(allies, enemy_speed)
	turn = 0
	target = 0
	reaction = CombatTypes.Reaction.PENDING
	effect = CombatTypes.SkillKind.ATTACK
	strike_damage = 0
	strike_vector_pressure = 0
	strike_timing = null
	strike_status = CombatTypes.Status.NONE
	break_gauge = 0
	next_target = 0
	break_recovery = false
	phase_two = false
	heal_target = 0
	remove_enemy = false
	burn = 0
	poison = 0
	stance = MarkovChain.ATTACK
	stance_vector = Vector2(1.0, 0.0)
	stance_history.clear()
	weak = BattleRules.weakness_for(kind)
	revealed = 0
	message = start_message
	_prev_a = false
	_prev_b = false
	_prev_p = false
	_prev_left = false
	_prev_right = false
	_prev_up = false
	_prev_down = false


func _gd_press(button: String) -> void:
	events.clear()
	if not active:
		return
	match button:
		"a":
			_gd_update_battle(true, false, false, false, false, false, false)
		"b":
			_gd_update_battle(false, true, false, false, false, false, false)
		"p":
			_gd_update_battle(false, false, true, false, false, false, false)
		"left":
			_gd_update_battle(false, false, false, true, false, false, false)
		"right":
			_gd_update_battle(false, false, false, false, true, false, false)
		"up":
			_gd_update_battle(false, false, false, false, false, true, false)
		"down":
			_gd_update_battle(false, false, false, false, false, false, true)


func _gd_step(mask: int) -> void:
	events.clear()
	var a := (mask & CombatTypes.BTN_A) != 0
	var a_pressed := a and not _prev_a
	_prev_a = a
	var b := (mask & CombatTypes.BTN_B) != 0
	var b_pressed := b and not _prev_b
	_prev_b = b
	var p := (mask & CombatTypes.BTN_P) != 0
	var p_pressed := p and not _prev_p
	_prev_p = p
	var left := (mask & CombatTypes.BTN_LEFT) != 0
	var left_pressed := left and not _prev_left
	_prev_left = left
	var right := (mask & CombatTypes.BTN_RIGHT) != 0
	var right_pressed := right and not _prev_right
	_prev_right = right
	var up := (mask & CombatTypes.BTN_UP) != 0
	var up_pressed := up and not _prev_up
	_prev_up = up
	var down := (mask & CombatTypes.BTN_DOWN) != 0
	var down_pressed := down and not _prev_down
	_prev_down = down
	if not active:
		return
	_gd_update_battle(a_pressed, b_pressed, p_pressed, left_pressed, right_pressed, up_pressed, down_pressed)


func _gd_update_battle(a: bool, b_btn: bool, p: bool, left: bool, right: bool, up: bool, down: bool) -> void:
	match phase:
		CombatTypes.Phase.INTRO:
			if timer > 0:
				timer -= 1
			if timer == 0:
				_gd_begin_turn()
		CombatTypes.Phase.MENU:
			_gd_update_menu(a, b_btn, p, left, right, up, down)
		CombatTypes.Phase.PLAYER_PREP:
			if a and strike_timing == null:
				strike_timing = _gd_strike_ready(timer)
			timer = maxi(0, timer - 1)
			if timer == 0:
				_gd_resolve_strike()
		CombatTypes.Phase.PLAYER_ANIM:
			if timer > 0:
				timer -= 1
			if timer == 0:
				if enemy_hp <= 0:
					_gd_begin_won("Musuh kalah!")
				else:
					_gd_next_turn()
		CombatTypes.Phase.ENEMY_WINDUP:
			if reaction == CombatTypes.Reaction.PENDING and (p or b_btn):
				if p and timer <= _gd_parry_window():
					reaction = CombatTypes.Reaction.PARRY
				elif not p and timer <= _gd_dodge_window():
					reaction = CombatTypes.Reaction.DODGE
				else:
					reaction = CombatTypes.Reaction.MISS
			if timer > 0:
				timer -= 1
			if timer == 0:
				_gd_resolve_enemy_attack()
		CombatTypes.Phase.ENEMY_ANIM:
			if timer > 0:
				timer -= 1
			if timer == 0:
				if enemy_hp <= 0:
					_gd_begin_won("Musuh kalah oleh serangan balik!")
				elif _gd_party_downed():
					_gd_begin_lost()
				else:
					_gd_next_turn()
		CombatTypes.Phase.BROKEN:
			timer = maxi(0, timer - 1)
			if timer == 0:
				_gd_next_turn()
		CombatTypes.Phase.WON:
			if timer > 0:
				timer -= 1
			if timer == 0:
				_gd_finish_victory()
		CombatTypes.Phase.LOST:
			if timer > 0:
				timer -= 1
			if timer == 0:
				_gd_finish_defeat()


## Currently active formation. Reading intent does not consume a Markov draw.
func enemy_formation() -> String:
	if _rust != null:
		return _rust_enemy_formation
	var tuning: GameTuning = TUNING
	var profile: Variant = tuning.encounter_vectors.get(kind)
	return _gd_enemy_formation(profile) if profile is Dictionary else ""


func _gd_enemy_formation(profile: Dictionary) -> String:
	if break_recovery or ended:
		return ""
	var tuning: GameTuning = TUNING
	if tuning.vector_bonus_cap <= 0:
		return ""
	var phase_formation := phase_two and profile.has("phase_two_tactic")
	if not phase_formation and (not markov_enabled or stance != MarkovChain.DEFEND):
		return ""
	var disruption: String = profile.get("phase_two_disrupt_status" if phase_formation else "disrupt_status", "")
	if (disruption == "burn" and burn > 0) or (disruption == "poison" and poison > 0):
		return ""
	return profile.get("phase_two_tactic" if phase_formation else "guard_tactic", "")


func _gd_vector_profile(used_skill: CombatData.Skill, amount: int) -> Dictionary:
	# Keep live inspector changes consistent with Rust's Resource.get().
	var tuning: GameTuning = TUNING
	var profile: Variant = tuning.encounter_vectors.get(kind)
	var skill: Variant = tuning.skill_vectors.get(used_skill.id)
	if not profile is Dictionary or not skill is Vector2:
		return {}
	if not profile.get("field") is Vector2 or not profile.get("axis") is Vector2:
		return {}
	var formation := _gd_enemy_formation(profile)
	var field: Vector2 = profile.field
	var axis: Vector2 = profile.axis
	if not formation.is_empty():
		var prefix := "phase_two_" if phase_two and profile.has("phase_two_tactic") else "guard_"
		field = profile.get(prefix + "field", field)
		axis = profile.get(prefix + "axis", axis)
	var vector := BattleRules._gd_vector_effect(skill, field, axis, amount, tuning.vector_bonus_cap)
	if not vector.is_empty() and not formation.is_empty():
		vector["formation"] = formation
	var synergy: String = str(tuning.vector_synergies.get(used_skill.id, ""))
	if vector.is_empty() or synergy.is_empty():
		return vector
	var aligned: bool = vector.signed > 0.000001
	vector["synergy"] = synergy
	vector["synergy_damage"] = tuning.vector_synergy_damage if aligned and (
		(synergy == "poison" and poison > 0) or (synergy == "broken" and break_recovery)) else 0
	var normal_pressure := 2 if used_skill.kind == CombatTypes.SkillKind.HEAVY else 1
	if weak & BattleRules.weakness_bit(used_skill.kind):
		normal_pressure += 1
	var room := maxi(0, BattleRules.BREAK_MAX - break_gauge - normal_pressure)
	vector["synergy_pressure"] = mini(room, tuning.vector_synergy_pressure) if aligned and synergy == "pressure" else 0
	return vector


func _gd_update_menu(a: bool, b_btn: bool, p: bool, left: bool, right: bool, up: bool, down: bool) -> void:
	var actor := _gd_active_ally()
	if actor < 0:
		return
	var skills := _gd_skills_for(actor)
	var count := skills.size()
	if count == 0:
		return
	menu = mini(menu, count - 1)
	if left or right:
		menu = (menu + (1 if right else count - 1)) % count
		message = "Pilih aksi."
		events.append({"type": "menu_changed", "selected": menu})
	if up != down and _gd_adjust_boost(1 if up else -1):
		events.append({"type": "boost_changed", "boost": boost})

	if a:
		var skill = skills[menu]
		var recipient := _gd_injured_ally() if skill.kind == CombatTypes.SkillKind.HEAL else -1
		if skill.kind == CombatTypes.SkillKind.HEAL and recipient < 0:
			message = "Tidak memakai AP."
		elif ap < skill.cost:
			message = "AP tidak cukup!"
		else:
			ap -= skill.cost
			var used_boost := 0 if skill.kind == CombatTypes.SkillKind.GUARD else _gd_spend_boost()
			effect = skill.kind
			phase = CombatTypes.Phase.PLAYER_ANIM
			timer = TUNING.strike_anim_timer
			events.append({"type": "skill_used", "actor": actor, "skill": skill.name, "kind": skill.kind, "boost": used_boost})
			match skill.kind:
				CombatTypes.SkillKind.ATTACK, CombatTypes.SkillKind.HEAVY:
					strike_damage = BattleRules.boosted(skill.power + _gd_attack_stat(actor) / 2, used_boost)
					var vector := _gd_vector_profile(skill, used_boost)
					strike_damage += int(vector.get("bonus", 0)) + int(vector.get("synergy_damage", 0))
					strike_vector_pressure = int(vector.get("synergy_pressure", 0))
					strike_status = skill.status
					strike_timing = null
					phase = CombatTypes.Phase.PLAYER_PREP
					timer = BattleRules.STRIKE_TIME
				CombatTypes.SkillKind.HEAL:
					var heal := BattleRules.boosted(skill.power, used_boost)
					heal_target = recipient if recipient >= 0 else actor
					var ally: AllyState = allies[heal_target]
					var before := ally.hp
					ally.hp = mini(ally.hp + heal, ally.max_hp)
					message = "HP pulih!"
					events.append({"type": "heal", "target": heal_target, "amount": ally.hp - before})
				CombatTypes.SkillKind.GUARD:
					(allies[actor] as AllyState).guarding = true
					message = "Bersiap menangkis."
					events.append({"type": "guard", "target": actor})
			boost = 0
	elif b_btn:
		var atk := _gd_attack_stat(actor)
		ap = mini(ap + 1, BattleRules.MAX_AP)
		var used_boost := _gd_spend_boost()
		enemy_hp -= _gd_broken_bonus(BattleRules.boosted(TUNING.quick_attack_power + atk / 2, used_boost))
		break_gauge = mini(break_gauge + 1, BattleRules.BREAK_MAX)
		var was_weak := _gd_hit_weakness(CombatTypes.SkillKind.ATTACK)
		var awakened := _gd_awaken_boss()
		if awakened:
			message = _gd_phase_two_message()
		elif was_weak:
			message = "KELEMAHAN! Break bertambah."
		elif used_boost > 0:
			message = "Serangan Boost!"
		else:
			message = "Serangan cepat!"
		effect = CombatTypes.SkillKind.ATTACK
		phase = CombatTypes.Phase.PLAYER_ANIM
		timer = TUNING.quick_attack_timer
		events.append({"type": "quick_attack", "actor": actor, "damage": BattleRules.boosted(TUNING.quick_attack_power + atk / 2, used_boost), "weak": was_weak, "awakened": awakened})
	elif p:
		(allies[actor] as AllyState).guarding = true
		ap = mini(ap + 1, BattleRules.MAX_AP)
		message = "Bersiap menangkis."
		effect = CombatTypes.SkillKind.GUARD
		phase = CombatTypes.Phase.PLAYER_ANIM
		timer = TUNING.guard_timer
		events.append({"type": "guard", "target": actor})


func _gd_resolve_strike() -> void:
	var precise: bool = strike_timing == true
	var damage: int = strike_damage * 5 / 4 if precise else strike_damage
	var applied := _gd_broken_bonus(damage)
	enemy_hp -= applied
	var pressure := (2 if effect == CombatTypes.SkillKind.HEAVY else 1) + strike_vector_pressure
	strike_vector_pressure = 0
	break_gauge = mini(break_gauge + pressure, BattleRules.BREAK_MAX)
	var was_weak := _gd_hit_weakness(effect)
	var awakened := _gd_awaken_boss()
	if strike_status != CombatTypes.Status.NONE and enemy_hp > 0:
		match strike_status:
			CombatTypes.Status.BURN:
				burn = data.status_turns(CombatTypes.Status.BURN)
			CombatTypes.Status.POISON:
				poison = data.status_turns(CombatTypes.Status.POISON)
		events.append({"type": "status_applied", "status": strike_status})
	strike_status = CombatTypes.Status.NONE
	if awakened:
		message = _gd_phase_two_message()
	elif was_weak:
		message = "KELEMAHAN! Break bertambah."
	elif precise:
		message = "Tepat waktu · +25% daya!"
	elif boost_fx > 0:
		message = "Serangan Boost!"
	else:
		message = "Serangan kena!"
	phase = CombatTypes.Phase.PLAYER_ANIM
	timer = TUNING.strike_anim_timer
	events.append({"type": "strike", "damage": applied, "precise": precise, "weak": was_weak, "awakened": awakened})


func _gd_resolve_enemy_attack() -> void:
	var t := mini(target, allies.size() - 1)
	var ally: AllyState = allies[t]
	var guarding := ally.guarding
	var dmg := _gd_incoming_damage(t)
	if guarding:
		dmg = maxi(1, dmg / 2)
	ally.guarding = false
	match reaction:
		CombatTypes.Reaction.PARRY:
			ap = mini(ap + 1, BattleRules.MAX_AP)
			var counter := TUNING.parry_counter_power + _gd_attack_stat(t) / 2
			enemy_hp -= counter
			message = "Parry! Serangan balik · +1 AP"
			events.append({"type": "parry", "target": t, "counter": counter})
			if kind == 5 and _gd_boss_vectors_enabled() and _gd_awaken_boss():
				message = _gd_phase_two_message()
		CombatTypes.Reaction.DODGE:
			message = "Berhasil mengelak!"
			events.append({"type": "dodge", "target": t})
		_:
			var before := ally.hp
			ally.hp = maxi(ally.hp - dmg, 0)
			ally.downed = ally.hp == 0
			message = "Ditangkis sebagian!" if guarding else "Serangan musuh kena!"
			events.append({"type": "enemy_hit", "target": t, "damage": before - ally.hp, "downed": ally.downed})
	phase = CombatTypes.Phase.ENEMY_ANIM
	timer = TUNING.enemy_attack_anim_timer


func _gd_begin_turn() -> void:
	if _gd_party_downed():
		_gd_begin_lost()
		return
	while turn < order.size():
		var actor: int = order[turn]
		if actor != ENEMY and (allies[actor] as AllyState).downed:
			turn += 1
		else:
			break
	if turn >= order.size():
		bp = mini(bp + 1, BattleRules.MAX_BP)
		order = TurnScheduler.build_order(allies, enemy_speed)
		turn = 0
		while turn < order.size():
			var actor: int = order[turn]
			if actor != ENEMY and (allies[actor] as AllyState).downed:
				turn += 1
			else:
				break
	if turn >= order.size():
		return
	boost_fx = 0
	var current: int = order[turn]
	if current != ENEMY:
		var ally: AllyState = allies[current]
		ally.guarding = false
		phase = CombatTypes.Phase.MENU
		menu = 0
		var skills := _gd_skills_for(current)
		for i in skills.size():
			if skills[i].cost <= ap:
				menu = i
				break
		boost = 0
		message = "Pilih aksi."
		events.append({"type": "turn", "actor": current})
	else:
		_gd_enemy_turn()


func _gd_enemy_turn() -> void:
	var status_damage := _gd_tick_status(CombatTypes.Status.BURN, true) + _gd_tick_status(CombatTypes.Status.POISON, false)
	var awakened := false
	if status_damage > 0:
		enemy_hp = maxi(enemy_hp - status_damage, 0)
		awakened = _gd_awaken_boss()
		if enemy_hp == 0:
			remove_enemy = true
			_gd_begin_won("Musuh kalah karena efek status!")
			return
	if break_gauge == BattleRules.BREAK_MAX and not break_recovery:
		break_gauge = 0
		break_recovery = true
		phase = CombatTypes.Phase.BROKEN
		timer = TUNING.break_timer
		message = "Break! Musuh kehilangan giliran."
		events.append({"type": "break"})
		return
	# Bab 5: one Markov step decides Serang / Bertahan before the windup.
	if markov_enabled and _gd_roll_stance():
		break_recovery = false
		phase = CombatTypes.Phase.ENEMY_ANIM
		timer = TUNING.enemy_attack_anim_timer
		reaction = CombatTypes.Reaction.PENDING
		message = "Musuh memasang kuda-kuda (Bertahan)."
		events.append({"type": "enemy_guard", "stance": stance})
		return
	# Target: round-robin among living allies (`min_by_key` distance in order).
	var best := -1
	var best_key := 1 << 30
	for i in allies.size():
		var ally: AllyState = allies[i]
		if ally.downed:
			continue
		var key := (i + allies.size() - next_target) % allies.size()
		if key < best_key:
			best_key = key
			best = i
	target = best if best >= 0 else 0
	next_target = (target + 1) % allies.size()
	break_recovery = false
	phase = CombatTypes.Phase.ENEMY_WINDUP
	timer = TUNING.enemy_windup_timer
	reaction = CombatTypes.Reaction.PENDING
	if awakened:
		message = _gd_phase_two_message()
	elif status_damage > 0:
		message = "Efek status mengurangi HP musuh. Musuh menyerang!"
	else:
		message = "Musuh menyerang!"
	events.append({"type": "enemy_turn", "target": target, "status_damage": status_damage, "awakened": awakened})


func _gd_tick_status(status: int, is_burn: bool) -> int:
	var turns := burn if is_burn else poison
	if turns <= 0:
		return 0
	turns -= 1
	if is_burn:
		burn = turns
	else:
		poison = turns
	return data.status_tick(status)


func _gd_next_turn() -> void:
	turn += 1
	_gd_begin_turn()


# --- Bab 5: Markov stance chain -----------------------------------------


func _gd_set_markov_stance(enabled: bool, rng_seed := 0) -> void:
	markov_enabled = enabled
	stance = MarkovChain.ATTACK
	stance_vector = Vector2(1.0, 0.0)
	stance_history.clear()
	if enabled and rng_seed != 0:
		_stance_rng.seed = rng_seed


func _gd_stance_odds() -> Dictionary:
	if not markov_enabled:
		return {}
	var next := MarkovChain.advance(MarkovChain.ATTACK_DEFEND, stance_vector)
	return {"attack": next.x, "defend": next.y}


## Commit x(n+1) = P x(n) and sample the stance. Returns true when the enemy
## chose Bertahan (skip the attack this turn).
func _gd_roll_stance() -> bool:
	var odds := _gd_stance_odds()
	var next := MarkovChain.advance(MarkovChain.ATTACK_DEFEND, stance_vector)
	stance_vector = next
	stance = MarkovChain.sample([next.x, next.y], _stance_rng.randf())
	stance_history.append({
		"turn": stance_history.size() + 1,
		"stance": stance,
		"stance_name": MarkovChain.STANCE_NAMES[clampi(stance, 0, 1)],
		"odds_attack": float(odds.get("attack", next.x)),
		"odds_defend": float(odds.get("defend", next.y)),
	})
	events.append({"type": "stance", "stance": stance, "odds": odds})
	return stance == MarkovChain.DEFEND


func _gd_begin_won(text: String) -> void:
	remove_enemy = true
	phase = CombatTypes.Phase.WON
	timer = TUNING.victory_timer
	message = text
	events.append({"type": "won", "message": text})


func _gd_begin_lost() -> void:
	phase = CombatTypes.Phase.LOST
	timer = TUNING.defeat_timer
	message = "Party pingsan..."
	events.append({"type": "lost"})


func _gd_finish_victory() -> void:
	if remove_enemy and not reward_taken:
		reward_taken = true
		reward_pending = {
			"encounter_id": encounter_id,
			"coins": BattleRules.foe_coin_reward(kind),
			"jp_primary": 2,
			"jp_secondary": 1,
			"foe": BattleRules.foe_name(kind),
		}
	for ally_any in allies:
		var ally: AllyState = ally_any
		if ally.downed:
			ally.downed = false
			ally.hp = maxi(ally.max_hp / 4, 1)
	ended = true
	active = false
	outcome = "won"
	events.append({"type": "victory", "reward": reward_pending.duplicate()})


func _gd_finish_defeat() -> void:
	# Legacy `respawn()`: the whole party returns at full HP.
	for ally_any in allies:
		var ally: AllyState = ally_any
		ally.hp = ally.max_hp
		ally.downed = false
		ally.guarding = false
	ended = true
	active = false
	outcome = "lost"
	events.append({"type": "defeat"})


func _gd_take_reward() -> Dictionary:
	if reward_pending.is_empty():
		return {}
	var reward := reward_pending
	reward_pending = {}
	return reward


# --- Rules helpers ------------------------------------------------------


func _gd_attack_stat(ally: int) -> int:
	var entry: Dictionary = data.equipment[equipment[ally]] if equipment[ally] >= 0 and equipment[ally] < data.equipment.size() else {}
	return (allies[ally] as AllyState).atk + int(entry.get("atk_bonus", entry.get("atk", 0)))


func _gd_defense_stat(ally: int) -> int:
	var entry: Dictionary = data.equipment[equipment[ally]] if equipment[ally] >= 0 and equipment[ally] < data.equipment.size() else {}
	return (allies[ally] as AllyState).def + int(entry.get("def_bonus", entry.get("def", 0)))


func _gd_injured_ally() -> int:
	var best := -1
	for i in allies.size():
		var ally: AllyState = allies[i]
		if ally.downed or ally.hp >= ally.max_hp:
			continue
		if best < 0:
			best = i
			continue
		var a: AllyState = allies[best]
		# a.hp/a.max_hp > ally.hp/ally.max_hp  <=>  a.hp*ally.max_hp > ally.hp*a.max_hp
		if ally.hp * a.max_hp < a.hp * ally.max_hp:
			best = i
	return best


func _gd_incoming_damage(target_index: int) -> int:
	var armor := 3 if talisman == 2 else 0
	return maxi(1, enemy_atk - _gd_defense_stat(target_index) / 2 - armor)


func _gd_strike_ready(t: int) -> bool:
	if timing_assist_enabled:
		return t >= BattleRules.ASSIST_STRIKE_MIN and t <= BattleRules.ASSIST_STRIKE_MAX
	return t >= BattleRules.STRIKE_WINDOW_MIN and t <= BattleRules.STRIKE_WINDOW_MAX


func _gd_parry_window() -> int:
	return BattleRules.ASSIST_PARRY_WINDOW if timing_assist_enabled else BattleRules.PARRY_WINDOW


func _gd_dodge_window() -> int:
	return BattleRules.ASSIST_DODGE_WINDOW if timing_assist_enabled else BattleRules.DODGE_WINDOW


func _gd_adjust_boost(delta: int) -> bool:
	var cap := mini(BattleRules.MAX_BOOST, bp)
	var next := clampi(boost + delta, 0, cap)
	var changed := boost != next
	boost = next
	return changed


func _gd_spend_boost() -> int:
	boost_fx = boost
	boost = 0
	bp -= boost_fx
	return boost_fx


func _gd_hit_weakness(skill_kind: int) -> bool:
	var bit := BattleRules.weakness_bit(skill_kind)
	if bit == 0 or (weak & bit) == 0:
		return false
	revealed |= bit
	break_gauge = mini(break_gauge + 1, BattleRules.BREAK_MAX)
	return true


func _gd_broken_bonus(damage: int) -> int:
	return damage * 3 / 2 if break_recovery else damage


func _gd_awaken_boss() -> bool:
	# Arus Penjaga checks the same threshold on every damage source.
	# A finishing blow wins immediately, even in phase one.
	if kind == 5 and _gd_boss_vectors_enabled() and enemy_hp <= 0:
		return false
	if phase_two \
			or not (kind == 4 or kind == 5 or kind == 6) \
			or enemy_hp > enemy_max / 2:
		return false
	phase_two = true
	enemy_hp = mini(enemy_hp + enemy_max / 4, enemy_max)
	enemy_atk += TUNING.boss_awaken_atk_bonus
	enemy_speed += TUNING.boss_awaken_speed_bonus
	break_gauge = 0
	events.append({"type": "awaken", "hp": enemy_hp})
	return true


func _gd_boss_vectors_enabled() -> bool:
	var tuning: GameTuning = TUNING
	return tuning.vector_bonus_cap > 0


func _gd_phase_two_message() -> String:
	match kind:
		5:
			return "Arus Penjaga menguat! Fase kedua!"
		6:
			return "Gema Karang memecah! Fase kedua!"
	return "Penjaga Prisma memecah! Fase kedua!"


func _gd_party_downed() -> bool:
	for ally_any in allies:
		if not (ally_any as AllyState).downed:
			return false
	return true


# --- Skills -------------------------------------------------------------


func _gd_skills_for(ally: int) -> Array:
	var secondary: int = secondary_jobs[ally] if ally < secondary_jobs.size() else NO_JOB
	var skills: Array = []
	for base_skill in data.skills_for_ally(ally):
		skills.append(base_skill.duplicate_skill())
	var base := data.base_job(ally)
	if ally < job_progress.size():
		var progress: Array = job_progress[ally]
		for skill_any in skills:
			var skill = skill_any
			var owner := base
			var base_def := data.jobs[base]
			var owned_by_base := false
			for skill_id in base_def.skill_ids:
				var catalog := data.skill(skill_id)
				if catalog != null and catalog.name == skill.name:
					owned_by_base = true
					break
			if not owned_by_base and secondary != NO_JOB:
				owner = secondary
			if skill.power > 0:
				skill.power += BattleRules.job_level(int(progress[owner])) - 1
		if int(progress[base]) >= BattleRules.MAX_JOB_JP and base < data.mastery_skill_ids.size():
			var mastery := data.skill(data.mastery_skill_ids[base])
			if mastery != null:
				var copy := mastery.duplicate_skill()
				copy.power += BattleRules.job_level(int(progress[base])) - 1
				skills.append(copy)
		var jobs_to_scan: Array = [base]
		if secondary != NO_JOB:
			jobs_to_scan.append(secondary)
		for job_index in jobs_to_scan:
			var tree: Array = data.jobs[job_index].tree
			var mask := int(job_learned[ally][job_index]) if ally < job_learned.size() else 0
			for index in tree.size():
				if mask & (1 << index) == 0:
					continue
				var entry: Dictionary = tree[index]
				var catalog := data.skill(str(entry.get("skill_id", "")))
				if catalog == null:
					continue
				var already := false
				for skill_any in skills:
					if skill_any.name == catalog.name:
						already = true
						break
				if already:
					continue
				var learned := catalog.duplicate_skill()
				if learned.power > 0:
					learned.power += BattleRules.job_level(int(progress[job_index])) - 1
				skills.append(learned)
	return skills


# --- Read model ---------------------------------------------------------


func _gd_active_ally() -> int:
	match phase:
		CombatTypes.Phase.ENEMY_WINDUP, CombatTypes.Phase.ENEMY_ANIM:
			return target
		CombatTypes.Phase.MENU, CombatTypes.Phase.PLAYER_PREP, CombatTypes.Phase.PLAYER_ANIM:
			if turn < order.size() and order[turn] != ENEMY:
				return order[turn]
			return -1
	return -1


func _gd_foe_name() -> String:
	return BattleRules.foe_name(kind)


## Mirrors `GameEngine::get_battle_ui()` (same keys, same values).
## A presentation may inspect another skill without selecting it in combat.
func _gd_snapshot(selected_skill := -1) -> Dictionary:
	if not active and ended:
		return {}
	var actor := _gd_active_ally()
	var skills: Array = []
	var preview: Variant = null
	if phase == CombatTypes.Phase.MENU and actor >= 0:
		var available := _gd_skills_for(actor)
		var preview_index := selected_skill if selected_skill >= 0 else menu
		if preview_index >= 0 and preview_index < available.size():
			var skill = available[preview_index]
			match skill.kind:
				CombatTypes.SkillKind.ATTACK, CombatTypes.SkillKind.HEAVY:
					var dmg := BattleRules.boosted(skill.power + _gd_attack_stat(actor) / 2, boost)
					var vector := _gd_vector_profile(skill, boost)
					dmg += int(vector.get("bonus", 0)) + int(vector.get("synergy_damage", 0))
					preview = {
						"kind": "damage",
						"normal": _gd_broken_bonus(dmg),
						"precise": _gd_broken_bonus(dmg * 5 / 4),
					}
					if not vector.is_empty():
						preview["vector"] = vector
				CombatTypes.SkillKind.HEAL:
					var who := _gd_injured_ally()
					var amount := 0
					if who >= 0:
						var ally: AllyState = allies[who]
						amount = mini(BattleRules.boosted(skill.power, boost), ally.max_hp - ally.hp)
					preview = {"kind": "heal", "target": who, "amount": amount}
				CombatTypes.SkillKind.GUARD:
					var normal := _gd_incoming_damage(actor)
					preview = {"kind": "guard", "normal": normal, "guarded": maxi(1, normal / 2)}
		for skill_any in available:
			var skill = skill_any
			skills.append({
				"name": skill.name,
				"cost": skill.cost,
				"status": CombatTypes.status_label(skill.status) if skill.status != CombatTypes.Status.NONE else null,
			})
	var order_view: Array = []
	for i in range(turn, order.size()):
		var entry: int = order[i]
		if entry == ENEMY:
			order_view.append(-1)
		elif not (allies[entry] as AllyState).downed:
			order_view.append(entry)
	var reward: Variant = null
	if phase == CombatTypes.Phase.WON and remove_enemy:
		reward = {"coins": BattleRules.foe_coin_reward(kind), "jp": 2}
	return {
		"phase": CombatTypes.phase_name(phase),
		"actor": actor,
		"foe": _gd_foe_name(),
		"reward": reward,
		"hp": maxi(enemy_hp, 0),
		"max_hp": enemy_max,
		"ap": ap,
		"bp": bp,
		"boost": boost,
		"boost_fx": boost_fx,
		"break_gauge": break_gauge,
		"weak": weak,
		"revealed": revealed,
		"broken": break_recovery,
		"burn": burn,
		"poison": poison,
		"skills": skills,
		"preview": preview,
		"selected": selected_skill if selected_skill >= 0 else menu,
		"order": order_view,
	}


## Subset compared by golden replays: the trace's sample_fields.
func _gd_replay_row() -> Array:
	var snap := _gd_snapshot()
	var ally_hp: Array = []
	for ally_any in allies:
		ally_hp.append((ally_any as AllyState).hp)
	if snap.is_empty():
		return ["ended", -2, -1, -1, -1, -1, -1, ally_hp]
	return [
		snap["phase"], snap["actor"], snap["hp"], snap["ap"], snap["bp"],
		snap["boost"], snap["break_gauge"], ally_hp,
	]

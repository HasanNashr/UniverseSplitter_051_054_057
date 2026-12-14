class_name BattleController
extends RefCounted
## Session glue around the pure BattleState: owns the reward ledger, applies
## job JP exactly once and exposes a small result record for the battle scene.
##
## Port ke Rust (gdext): instance ini memegang VvBattleController bila ekstensi
## dimuat; jika tidak, metode jatuh ke implementasi GDScript asli (_gd). Field
## publik dicerminkan ke/dari instance Rust sebelum dan sesudah tiap panggilan.

const RustBridge = preload("res://core/rust_bridge.gd")

var state: BattleState
var ledger := RewardLedger.new()
var last_reward: Dictionary = {}
var last_result: Dictionary = {}
var battles_started := 0
var _rust: Object = null


func _init(combat_data: CombatData = null) -> void:
	state = BattleState.new(combat_data)
	if ClassDB.class_exists("VvBattleController"):
		_rust = ClassDB.class_call_static(
			"VvBattleController", "create", state, ledger, BattleRules.MAX_JOB_JP, BattleState.NO_JOB
		)


func _sync() -> void:
	if _rust == null:
		return
	_rust.call("set_objects", state, ledger)
	_rust.call("set_progress", last_reward, last_result, battles_started)


func _pull() -> void:
	if _rust == null:
		return
	last_reward = _rust.call("last_reward")
	last_result = _rust.call("last_result")
	battles_started = _rust.call("battles_started")


func start_enemy(enemy_kind: int, world_hp: int, world_max_hp: int, ally_hp: Array = []) -> void:
	if _rust != null:
		_sync()
		_rust.call("start_enemy", enemy_kind, world_hp, world_max_hp, RustBridge.plain(ally_hp))
		_pull()
		return
	_gd_start_enemy(enemy_kind, world_hp, world_max_hp, ally_hp)


func start_trainer(trainer_index := 0, ally_hp: Array = []) -> void:
	if _rust != null:
		_sync()
		_rust.call("start_trainer", trainer_index, RustBridge.plain(ally_hp))
		_pull()
		return
	_gd_start_trainer(trainer_index, ally_hp)


## Advance one frame and settle any pending reward through the ledger.
func tick(mask: int) -> Dictionary:
	if _rust != null:
		_sync()
		var result: Dictionary = _rust.call("tick", mask)
		_pull()
		return result
	return _gd_tick(mask)


## Discrete pointer command shares the same reward ledger as fixed ticks.
func press(button: String) -> Dictionary:
	if _rust != null:
		_sync()
		var result: Dictionary = _rust.call("press", button)
		_pull()
		return result
	return _gd_press(button)


func job_progress_jp(ally: int, job: int) -> int:
	if _rust != null:
		_sync()
		return _rust.call("job_progress_jp", ally, job)
	return _gd_job_progress_jp(ally, job)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_start_enemy(
	enemy_kind: int, world_hp: int, world_max_hp: int, ally_hp: Array = []
) -> void:
	state.start_enemy_encounter(enemy_kind, world_hp, world_max_hp, true, ally_hp)
	battles_started += 1
	last_reward = {}
	last_result = {}


func _gd_start_trainer(trainer_index := 0, ally_hp: Array = []) -> void:
	state.start_trainer_encounter(trainer_index, ally_hp)
	battles_started += 1
	last_reward = {}
	last_result = {}


func _gd_tick(mask: int) -> Dictionary:
	state.step(mask)
	return _gd_settle()


func _gd_press(button: String) -> Dictionary:
	state.press(button)
	return _gd_settle()


func _gd_settle() -> Dictionary:
	var reward := state.take_reward()
	if not reward.is_empty():
		var claim := ledger.claim(reward)
		if bool(claim.get("ok", false)):
			_gd_apply_job_rewards()
			last_reward = claim
			last_reward["jp"] = int(reward.get("jp_primary", 2))
	if state.ended and last_result.is_empty():
		last_result = {
			"outcome": state.outcome,
			"reward": last_reward.duplicate(),
			"ally_hp": _gd_ally_hp(),
			"enemy_hp": maxi(state.enemy_hp, 0),
		}
	return last_result


func _gd_apply_job_rewards() -> void:
	for ally in range(state.allies.size()):
		var base := state.data.base_job(ally)
		if ally < state.job_progress.size() and base < state.job_progress[ally].size():
			state.job_progress[ally][base] = mini(
				int(state.job_progress[ally][base]) + 2, BattleRules.MAX_JOB_JP
			)
		var secondary: int = state.secondary_jobs[ally] if ally < state.secondary_jobs.size() else BattleState.NO_JOB
		if secondary != BattleState.NO_JOB and secondary < state.job_progress[ally].size():
			state.job_progress[ally][secondary] = mini(
				int(state.job_progress[ally][secondary]) + 1, BattleRules.MAX_JOB_JP
			)


func _gd_ally_hp() -> Array:
	var out: Array = []
	for ally in state.allies:
		out.append(ally.hp)
	return out


func _gd_job_progress_jp(ally: int, job: int) -> int:
	if ally < 0 or ally >= state.job_progress.size():
		return 0
	if job < 0 or job >= state.job_progress[ally].size():
		return 0
	return int(state.job_progress[ally][job])

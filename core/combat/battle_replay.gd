class_name BattleReplay
extends RefCounted
## Golden replay of `data/legacy/v1/traces/battle.seed7.json` against the
## GDScript combat core.
##
## The trace stores one row per legacy engine frame:
##   [frame, input_mask, phase, actor, enemy_hp, ap, bp, boost, break_gauge, ally_hp]
## Replaying feeds `input_mask` into BattleState.step() and compares every
## sampled field after the update, exactly like tools/legacy_oracle.mjs does for
## the WASM oracle. Outcome, final HP and the single reward are checked at the
## end.
##
## Port ke Rust (gdext): load_trace dan replay memanggil VvBattleReplay lewat
## ClassDB bila ekstensi dimuat; make_battle tetap di sini karena membuat objek
## BattleState GDScript. Fallback GDScript asli berakhiran _gd.

const TRACE_PATH := "res://data/legacy/v1/traces/battle.seed7.json"
const ENEMY_KIND := 4
const ENEMY_WORLD_HP := 120


static func load_trace(path: String = TRACE_PATH) -> Dictionary:
	if ClassDB.class_exists("VvBattleReplay"):
		return ClassDB.class_call_static("VvBattleReplay", "load_trace", path)
	return _gd_load_trace(path)


## Build the battle exactly at the trace's start: tower enemy kind 4 at full
## world HP, opening strike applied, full party, no talisman/equipment.
static func make_battle(combat_data: CombatData = null) -> BattleState:
	var state := BattleState.new(combat_data)
	state.start_enemy_encounter(ENEMY_KIND, ENEMY_WORLD_HP, ENEMY_WORLD_HP)
	return state


static func run(trace: Dictionary, combat_data: CombatData = null) -> Dictionary:
	var state := make_battle(combat_data)
	return replay(trace, state)


static func replay(trace: Dictionary, state: BattleState) -> Dictionary:
	if ClassDB.class_exists("VvBattleReplay"):
		return ClassDB.class_call_static("VvBattleReplay", "replay", trace, state)
	return _gd_replay(trace, state)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


static func _gd_load_trace(path: String = TRACE_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed as Dictionary if parsed is Dictionary else {}


static func _gd_replay(trace: Dictionary, state: BattleState) -> Dictionary:
	var rows: Array = trace.get("frames", [])
	var mismatches: Array = []
	var first_mismatch: Dictionary = {}
	for raw in rows:
		var row: Array = raw
		var frame := int(row[0])
		var mask := int(row[1])
		state.step(mask)
		var actual := state.replay_row()
		var expected: Variant = _normalize(row.slice(2))
		actual = _normalize(actual)
		if actual != expected:
			var entry := {
				"frame": frame,
				"mask": mask,
				"expected": expected,
				"actual": actual,
			}
			mismatches.append(entry)
			if first_mismatch.is_empty():
				first_mismatch = entry
	var final_row: Array = rows[rows.size() - 1] if not rows.is_empty() else []
	return {
		"ok": mismatches.is_empty(),
		"frames": rows.size(),
		"mismatches": mismatches.size(),
		"first_mismatch": first_mismatch,
		"outcome": state.outcome,
		"expected_outcome": str(final_row[2]) if final_row.size() > 2 else "",
		"enemy_hp": maxi(state.enemy_hp, 0),
		"ally_hp": _ally_hp(state),
		"reward": state.reward_pending.duplicate(),
		"reward_taken": state.reward_taken,
	}


static func _normalize(value: Variant) -> Variant:
	# JSON numbers load as floats; the trace's integers compare exactly once
	# integral floats are folded back to int (no fractional value is expected).
	if value is float:
		var number: float = value
		if is_equal_approx(number, roundf(number)):
			return int(roundf(number))
		return number
	if value is Array:
		var out: Array = []
		for entry in value:
			out.append(_normalize(entry))
		return out
	if value is Dictionary:
		var out_dict: Dictionary = {}
		for key in value:
			out_dict[key] = _normalize(value[key])
		return out_dict
	return value


static func _ally_hp(state: BattleState) -> Array:
	var out: Array = []
	for ally in state.allies:
		out.append(ally.hp)
	return out

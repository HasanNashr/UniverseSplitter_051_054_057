class_name RewardLedger
extends RefCounted
## Idempotent reward bookkeeping for battle victories.
##
## The legacy engine pays a won encounter exactly once because the battle
## object is dropped when the victory timer ends. The Godot battle scene can
## receive duplicate confirmations (button + keyboard + touch) or be restarted
## by a presenter, so the ledger keeps the same guarantee by encounter id.
##
## Port ke Rust (gdext): instance ini memegang VvRewardLedger bila ekstensi
## dimuat; jika tidak, metode jatuh ke implementasi GDScript asli (_gd). Field
## publik (claimed, coins_total, claims) dicerminkan ke/dari instance Rust.

var claimed: Dictionary = {} ## encounter_id -> reward Dictionary
var coins_total := 0
var claims := 0
var _rust: Object = null


func _init() -> void:
	if ClassDB.class_exists("VvRewardLedger"):
		_rust = ClassDB.class_call_static("VvRewardLedger", "create")


func _sync() -> void:
	if _rust != null:
		_rust.call("set_state", claimed, coins_total, claims)


func _pull() -> void:
	if _rust != null:
		claimed = _rust.call("claimed")
		coins_total = _rust.call("coins_total")
		claims = _rust.call("claims")


func has_claimed(encounter_id: String) -> bool:
	if _rust != null:
		_sync()
		var result := bool(_rust.call("has_claimed", encounter_id))
		_pull()
		return result
	return _gd_has_claimed(encounter_id)


## Returns {"ok": true, ...} the first time an encounter id is seen and
## {"ok": false, "reason": "already_claimed"} afterwards.
func claim(reward: Dictionary) -> Dictionary:
	if _rust != null:
		_sync()
		var result: Dictionary = _rust.call("claim", reward)
		_pull()
		return result
	return _gd_claim(reward)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_has_claimed(encounter_id: String) -> bool:
	return encounter_id != "" and claimed.has(encounter_id)


func _gd_claim(reward: Dictionary) -> Dictionary:
	var encounter_id := str(reward.get("encounter_id", ""))
	if encounter_id != "" and claimed.has(encounter_id):
		return {"ok": false, "reason": "already_claimed", "encounter_id": encounter_id}
	if encounter_id != "":
		claimed[encounter_id] = reward.duplicate(true)
	coins_total += int(reward.get("coins", 0))
	claims += 1
	return {
		"ok": true,
		"encounter_id": encounter_id,
		"coins": int(reward.get("coins", 0)),
		"coins_total": coins_total,
	}

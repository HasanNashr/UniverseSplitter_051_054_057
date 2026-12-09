class_name RewardLedger
extends RefCounted
## Idempotent reward bookkeeping for battle victories.
##
## The legacy engine pays a won encounter exactly once because the battle
## object is dropped when the victory timer ends. The Godot battle scene can
## receive duplicate confirmations (button + keyboard + touch) or be restarted
## by a presenter, so the ledger keeps the same guarantee by encounter id.

var claimed: Dictionary = {} ## encounter_id -> reward Dictionary
var coins_total := 0
var claims := 0


func has_claimed(encounter_id: String) -> bool:
	return encounter_id != "" and claimed.has(encounter_id)


## Returns {"ok": true, ...} the first time an encounter id is seen and
## {"ok": false, "reason": "already_claimed"} afterwards.
func claim(reward: Dictionary) -> Dictionary:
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

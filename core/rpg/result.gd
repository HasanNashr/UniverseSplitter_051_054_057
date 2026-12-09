class_name RpgResult
extends RefCounted
## Uniform command result: {ok, reason, ...extra}. Rules never mutate on a
## failed result, and every disabled control can quote `reason` verbatim.


static func ok(fields: Dictionary = {}) -> Dictionary:
	var out := {"ok": true, "reason": ""}
	out.merge(fields, true)
	return out


static func fail(reason: String, fields: Dictionary = {}) -> Dictionary:
	var out := {"ok": false, "reason": reason}
	out.merge(fields, true)
	return out

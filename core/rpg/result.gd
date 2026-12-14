class_name RpgResult
extends RefCounted
## Uniform command result: {ok, reason, ...extra}. Rules never mutate on a
## failed result, and every disabled control can quote `reason` verbatim.
##
## Port ke Rust (gdext): VvResult membangun hasil; bila ekstensi tidak
## dimuat, implementasi GDScript asli (_gd) dipakai.

static func ok(fields: Dictionary = {}) -> Dictionary:
	if ClassDB.class_exists("VvResult"):
		return ClassDB.class_call_static("VvResult", "ok", fields)
	return _gd_ok(fields)


static func fail(reason: String, fields: Dictionary = {}) -> Dictionary:
	if ClassDB.class_exists("VvResult"):
		return ClassDB.class_call_static("VvResult", "fail", reason, fields)
	return _gd_fail(reason, fields)


static func _gd_ok(fields: Dictionary = {}) -> Dictionary:
	var out := {"ok": true, "reason": ""}
	out.merge(fields, true)
	return out


static func _gd_fail(reason: String, fields: Dictionary = {}) -> Dictionary:
	var out := {"ok": false, "reason": reason}
	out.merge(fields, true)
	return out

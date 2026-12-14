class_name CinematicLedger
extends RefCounted
## Records cinematic story steps exactly once (watched or skipped) and keeps a
## per-quest mark count so a replay can never double-advance a quest.
##
## Optional host adapter: when `host` exposes `has_flag_name(String)` and
## `set_flag_name(String)` (e.g. the Phase 4 WorldState or a future
## RpgStageState wrapper), the ledger reads and writes the real game flags
## instead of only its own dictionary. The local dictionary is still updated so
## the ledger works standalone and can be saved to user://.
##
## Port ke Rust (gdext): VvCinematicLedger memegang aturan tanda-sekali, hitung
## quest dan IO JSON; field GDScript (flags, quest_marks, host, last_error)
## tetap terlihat oleh pemanggil sehingga shim menyinkronkan sebelum tiap
## panggilan dan menarik hasil mutasi kembali. Bila ekstensi tidak dimuat,
## metode jatuh ke implementasi GDScript asli (_gd).

const DEFAULT_PATH := "user://vector_valley_cinematics.json"

var flags: Dictionary = {}
var quest_marks: Dictionary = {}
var host: Object = null
var last_error := ""

var _rust: Object = null


func _init() -> void:
	if ClassDB.class_exists("VvCinematicLedger"):
		_rust = ClassDB.class_call_static("VvCinematicLedger", "create")


## Push field GDScript yang terlihat sebelum tiap panggilan Rust.
func _sync() -> void:
	if _rust == null:
		return
	_rust.call("sync", flags, quest_marks)


## Tarik state hasil mutasi Rust kembali ke field GDScript.
func _pull() -> void:
	if _rust == null:
		return
	var out: Dictionary = _rust.call("state")
	flags = out["flags"]
	quest_marks = out["quest_marks"]
	last_error = str(out["last_error"])


func mark_once(flag_name: String, quest_id: String = "") -> bool:
	if _rust != null:
		_sync()
		var marked: bool = _rust.call("mark_once", flag_name, quest_id, host)
		_pull()
		return marked
	return _gd_mark_once(flag_name, quest_id)


func has_flag(flag_name: String) -> bool:
	if _rust != null:
		_sync()
		return bool(_rust.call("has_flag", flag_name, host))
	return _gd_has_flag(flag_name)


func quest_mark_count(quest_id: String) -> int:
	if _rust != null:
		_sync()
		return int(_rust.call("quest_mark_count", quest_id))
	return _gd_quest_mark_count(quest_id)


func reset() -> void:
	if _rust != null:
		_sync()
		_rust.call("reset")
		_pull()
		return
	_gd_reset()


func to_dict() -> Dictionary:
	if _rust != null:
		_sync()
		return _rust.call("to_dict")
	return _gd_to_dict()


func from_dict(data: Dictionary) -> bool:
	if _rust != null:
		_sync()
		var ok: bool = _rust.call("from_dict", data)
		_pull()
		return ok
	return _gd_from_dict(data)


func save_to(path: String = DEFAULT_PATH) -> Error:
	if _rust != null:
		_sync()
		var err: Variant = _rust.call("save_to", path)
		_pull()
		return int(err)
	return _gd_save_to(path)


func load_from(path: String = DEFAULT_PATH) -> bool:
	if _rust != null:
		_sync()
		var ok: bool = _rust.call("load_from", path)
		_pull()
		return ok
	return _gd_load_from(path)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_mark_once(flag_name: String, quest_id: String = "") -> bool:
	if flag_name == "":
		return false
	if _gd_has_flag(flag_name):
		return false
	flags[flag_name] = true
	if quest_id != "":
		quest_marks[quest_id] = int(quest_marks.get(quest_id, 0)) + 1
	if host != null and host.has_method("set_flag_name"):
		host.set_flag_name(flag_name)
	return true


func _gd_has_flag(flag_name: String) -> bool:
	if host != null and host.has_method("has_flag_name") and host.has_flag_name(flag_name):
		return true
	return bool(flags.get(flag_name, false))


func _gd_quest_mark_count(quest_id: String) -> int:
	return int(quest_marks.get(quest_id, 0))


func _gd_reset() -> void:
	flags.clear()
	quest_marks.clear()


func _gd_to_dict() -> Dictionary:
	return {
		"version": 1,
		"flags": flags.duplicate(true),
		"quest_marks": quest_marks.duplicate(true),
	}


func _gd_from_dict(data: Dictionary) -> bool:
	if int(data.get("version", 0)) != 1:
		last_error = "versi ledger tidak dikenal"
		return false
	var raw_flags: Variant = data.get("flags", {})
	var raw_marks: Variant = data.get("quest_marks", {})
	if raw_flags is Dictionary:
		flags = (raw_flags as Dictionary).duplicate(true)
	if raw_marks is Dictionary:
		quest_marks = (raw_marks as Dictionary).duplicate(true)
	last_error = ""
	return true


func _gd_save_to(path: String = DEFAULT_PATH) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		var err := FileAccess.get_open_error()
		last_error = error_string(err)
		return err
	file.store_string(JSON.stringify(_gd_to_dict(), "\t"))
	file.close()
	last_error = ""
	return OK


func _gd_load_from(path: String = DEFAULT_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		last_error = error_string(FileAccess.get_open_error())
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		last_error = "ledger bukan dictionary"
		return false
	return _gd_from_dict(parsed as Dictionary)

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

const DEFAULT_PATH := "user://vector_valley_cinematics.json"

var flags: Dictionary = {}
var quest_marks: Dictionary = {}
var host: Object = null
var last_error := ""


func mark_once(flag_name: String, quest_id: String = "") -> bool:
	if flag_name == "":
		return false
	if has_flag(flag_name):
		return false
	flags[flag_name] = true
	if quest_id != "":
		quest_marks[quest_id] = int(quest_marks.get(quest_id, 0)) + 1
	if host != null and host.has_method("set_flag_name"):
		host.set_flag_name(flag_name)
	return true


func has_flag(flag_name: String) -> bool:
	if host != null and host.has_method("has_flag_name") and host.has_flag_name(flag_name):
		return true
	return bool(flags.get(flag_name, false))


func quest_mark_count(quest_id: String) -> int:
	return int(quest_marks.get(quest_id, 0))


func reset() -> void:
	flags.clear()
	quest_marks.clear()


func to_dict() -> Dictionary:
	return {
		"version": 1,
		"flags": flags.duplicate(true),
		"quest_marks": quest_marks.duplicate(true),
	}


func from_dict(data: Dictionary) -> bool:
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


func save_to(path: String = DEFAULT_PATH) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		var err := FileAccess.get_open_error()
		last_error = error_string(err)
		return err
	file.store_string(JSON.stringify(to_dict(), "\t"))
	file.close()
	last_error = ""
	return OK


func load_from(path: String = DEFAULT_PATH) -> bool:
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
	return from_dict(parsed as Dictionary)

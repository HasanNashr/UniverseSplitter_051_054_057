extends Node
## SaveService: local save/load for the proof.
## Web: user:// maps to IndexedDB. Native: an app-data file.

const SAVE_PATH := "user://vector_valley_proof_save.json"
const SAVE_VERSION := 1

var last_error := ""


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func is_persistent() -> bool:
	return OS.is_userfs_persistent()


func save_game(data: Dictionary) -> Error:
	var payload := data.duplicate(true)
	payload["schema_version"] = SAVE_VERSION
	payload["saved_at"] = Time.get_datetime_string_from_system()
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		var err := FileAccess.get_open_error()
		last_error = error_string(err)
		return err
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	last_error = ""
	return OK


func load_game() -> Dictionary:
	last_error = ""
	if not has_save():
		return {}
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		last_error = error_string(FileAccess.get_open_error())
		return {}
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		last_error = "save tidak valid (bukan dictionary)"
		return {}
	var data: Dictionary = parsed
	if int(data.get("schema_version", 0)) != SAVE_VERSION:
		last_error = "schema save tidak dikenal"
		return {}
	return data


func clear_save() -> Error:
	if not has_save():
		return OK
	var dir := DirAccess.open("user://")
	if dir == null:
		return DirAccess.get_open_error()
	return dir.remove(SAVE_PATH.get_file())

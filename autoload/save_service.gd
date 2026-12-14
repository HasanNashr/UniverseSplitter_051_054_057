extends Node
## SaveService: local save/load for the proof.
## Web: user:// maps to IndexedDB. Native: an app-data file.
##
## Port ke Rust (gdext): VvSaveService memegang path, versi skema dan IO JSON;
## shim hanya menyinkronkan last_error. Bila ekstensi tidak dimuat, metode
## jatuh ke implementasi GDScript asli (_gd).

const SAVE_PATH := "user://vector_valley_proof_save.json"
const SAVE_VERSION := 1

var last_error := ""

var _rust: Object = null


func _ready() -> void:
	_ensure_rust()


func _ensure_rust() -> void:
	if _rust != null:
		return
	if ClassDB.class_exists("VvSaveService"):
		_rust = ClassDB.class_call_static("VvSaveService", "create", SAVE_PATH, SAVE_VERSION)


## Push field Node yang terlihat GDScript sebelum tiap panggilan Rust.
func _sync() -> void:
	if _rust == null:
		return
	_rust.call("sync", last_error)


func has_save() -> bool:
	if _rust != null:
		_sync()
		return bool(_rust.call("has_save"))
	return _gd_has_save()


func is_persistent() -> bool:
	if _rust != null:
		_sync()
		return bool(_rust.call("is_persistent"))
	return _gd_is_persistent()


func save_game(data: Dictionary) -> Error:
	if _rust != null:
		_sync()
		var out: Dictionary = _rust.call("save_game", data)
		last_error = str(out["last_error"])
		return int(out["error"])
	return _gd_save_game(data)


func load_game() -> Dictionary:
	if _rust != null:
		_sync()
		var out: Dictionary = _rust.call("load_game")
		last_error = str(out["last_error"])
		return out["data"]
	return _gd_load_game()


func clear_save() -> Error:
	if _rust != null:
		_sync()
		return int(_rust.call("clear_save"))
	return _gd_clear_save()


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func _gd_is_persistent() -> bool:
	return OS.is_userfs_persistent()


func _gd_save_game(data: Dictionary) -> Error:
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


func _gd_load_game() -> Dictionary:
	last_error = ""
	if not _gd_has_save():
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


func _gd_clear_save() -> Error:
	if not _gd_has_save():
		return OK
	var dir := DirAccess.open("user://")
	if dir == null:
		return DirAccess.get_open_error()
	return dir.remove(SAVE_PATH.get_file())

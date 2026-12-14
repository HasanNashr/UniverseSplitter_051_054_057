class_name RpgSaveStore
extends RefCounted
## Persistence for the Phase 8 RPG save. Two physically separate stores per
## profile, mirroring the legacy split:
##   slotN.json  server-shaped slot data (world/stage_state, position)
##   local.json  browser-local data (equipment, talisman, journal, bestiary)
## Writes are temp-file + rename and revision-checked. On Web `user://` is
## IndexedDB, so both stores stay browser-local.
##
## Port ke Rust (gdext): VvSaveStore memegang root/profile, sanitasi, path,
## pemeriksaan revisi dan parsing JSON. Backend tetap objek GDScript (File /
## Memory / test double) dan dikirim sebagai argumen; IO file tetap di sini.
## Bila ekstensi tidak dimuat, metode jatuh ke implementasi GDScript asli
## (_gd).

const DEFAULT_ROOT := "user://vector_valley"
const SLOT_MIN := 1
const SLOT_MAX := 3

var root := DEFAULT_ROOT
var profile := "lokal"
var backend: Variant

var _rust: Object = null


func _init(p_root: String = DEFAULT_ROOT, p_backend: Variant = null) -> void:
	root = p_root
	backend = p_backend if p_backend != null else FileBackend.new()
	if ClassDB.class_exists("VvSaveStore"):
		_rust = ClassDB.class_call_static("VvSaveStore", "create", root, profile)


func set_profile(p_profile: String) -> void:
	if _rust != null:
		_sync()
		profile = str(_rust.call("set_profile", p_profile))
		return
	profile = _gd_sanitize_profile(p_profile)


static func sanitize_profile(raw: String) -> String:
	if ClassDB.class_exists("VvSaveStore"):
		return ClassDB.class_call_static("VvSaveStore", "sanitize_profile", raw)
	return _gd_sanitize_profile(raw)


func profile_dir() -> String:
	if _rust != null:
		_sync()
		return str(_rust.call("profile_dir"))
	return _gd_profile_dir()


func slot_path(slot: int) -> String:
	if _rust != null:
		_sync()
		return str(_rust.call("slot_path", slot))
	return _gd_slot_path(slot)


func local_path() -> String:
	if _rust != null:
		_sync()
		return str(_rust.call("local_path"))
	return _gd_local_path()


# --- Slots -------------------------------------------------------------

func read_slot(slot: int) -> Dictionary:
	if _rust != null:
		_sync()
		return _rust.call("read_slot", slot, backend)
	return _gd_read_slot(slot)


func write_slot(slot: int, envelope: Dictionary, expected_revision: int = -1) -> Dictionary:
	if _rust != null:
		_sync()
		return _rust.call("write_slot", slot, envelope, expected_revision, backend)
	return _gd_write_slot(slot, envelope, expected_revision)


func clear_slot(slot: int) -> Dictionary:
	if _rust != null:
		_sync()
		return _rust.call("clear_slot", slot, backend)
	return _gd_clear_slot(slot)


## Lightweight rows for the Simpan page; a corrupt slot is reported, not hidden.
func slot_summaries() -> Array:
	if _rust != null:
		_sync()
		return _rust.call("slot_summaries", backend)
	return _gd_slot_summaries()


# --- Local profile store ----------------------------------------------

func read_local() -> Dictionary:
	if _rust != null:
		_sync()
		return _rust.call("read_local", backend)
	return _gd_read_local()


func write_local(envelope: Dictionary) -> Dictionary:
	if _rust != null:
		_sync()
		return _rust.call("write_local", envelope, backend)
	return _gd_write_local(envelope)


func clear_local() -> Dictionary:
	if _rust != null:
		_sync()
		return _rust.call("clear_local", backend)
	return _gd_clear_local()


# --- Sinkronisasi Rust ---------------------------------------------------

func _sync() -> void:
	if _rust == null:
		return
	_rust.call("sync", root, profile)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


static func _gd_sanitize_profile(raw: String) -> String:
	var clean := ""
	for i in raw.strip_edges().length():
		var c := raw.strip_edges()[i]
		if (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or (c >= "0" and c <= "9") or c in [".", "_", "-"]:
			clean += c
		else:
			clean += "_"
	return clean if clean != "" and clean not in [".", ".."] else "lokal"


func _gd_profile_dir() -> String:
	return root.path_join(profile)


func _gd_slot_path(slot: int) -> String:
	return _gd_profile_dir().path_join("slot%d.json" % slot)


func _gd_local_path() -> String:
	return _gd_profile_dir().path_join("local.json")


func _gd_read_slot(slot: int) -> Dictionary:
	if slot < SLOT_MIN or slot > SLOT_MAX:
		return RpgResult.fail("Slot simpan tidak valid (1-3).")
	var path := _gd_slot_path(slot)
	if not bool(backend.exists(path)):
		return RpgResult.fail("Slot %d kosong." % slot)
	var text: Variant = backend.read_text(path)
	if text == null:
		return RpgResult.fail("Slot %d tidak bisa dibaca." % slot)
	var parser := JSON.new()
	if parser.parse(str(text)) != OK or not (parser.data is Dictionary):
		return RpgResult.fail("Slot %d rusak: bukan JSON objek." % slot)
	return RpgResult.ok({"path": path, "envelope": parser.data})


func _gd_write_slot(slot: int, envelope: Dictionary, expected_revision: int = -1) -> Dictionary:
	if slot < SLOT_MIN or slot > SLOT_MAX:
		return RpgResult.fail("Slot simpan tidak valid (1-3).")
	var new_revision := int(envelope.get("revision", 0))
	var existing := _gd_read_slot(slot)
	if bool(existing["ok"]):
		var old_revision := int((existing["envelope"] as Dictionary).get("revision", 0))
		if expected_revision >= 0 and old_revision != expected_revision:
			return RpgResult.fail("Revisi simpanan berubah (diharapkan %d, ada %d)." % [expected_revision, old_revision])
		if new_revision <= old_revision:
			return RpgResult.fail("Slot %d sudah berisi revisi %d; muat dulu sebelum menimpa." % [slot, old_revision])
	elif expected_revision > 0:
		return RpgResult.fail("Slot %d tidak punya revisi %d." % [slot, expected_revision])
	var path := _gd_slot_path(slot)
	var error: String = backend.write_text(path, JSON.stringify(envelope, "\t"))
	if error != "":
		return RpgResult.fail(error)
	return RpgResult.ok({"path": path, "revision": new_revision})


func _gd_clear_slot(slot: int) -> Dictionary:
	if slot < SLOT_MIN or slot > SLOT_MAX:
		return RpgResult.fail("Slot simpan tidak valid (1-3).")
	var path := _gd_slot_path(slot)
	if not bool(backend.exists(path)):
		return RpgResult.ok({"removed": false})
	var error: String = backend.remove(path)
	if error != "":
		return RpgResult.fail(error)
	return RpgResult.ok({"removed": true})


func _gd_slot_summaries() -> Array:
	var rows: Array = []
	for slot in range(SLOT_MIN, SLOT_MAX + 1):
		var read := _gd_read_slot(slot)
		if not bool(read["ok"]):
			rows.append({"slot": slot, "exists": bool(backend.exists(_gd_slot_path(slot))), "ok": false, "reason": read["reason"]})
			continue
		var envelope: Dictionary = read["envelope"]
		var world: Dictionary = envelope.get("world", {})
		rows.append({
			"slot": slot,
			"exists": true,
			"ok": true,
			"revision": int(envelope.get("revision", 0)),
			"saved_at": str(envelope.get("saved_at", "?")),
			"map_id": int(world.get("map_id", 0)),
			"map_name": str(world.get("map_name", "")),
			"stage_state": str(world.get("stage_state", "")),
		})
	return rows


func _gd_read_local() -> Dictionary:
	var path := _gd_local_path()
	if not bool(backend.exists(path)):
		return RpgResult.fail("Data lokal profil belum ada.")
	var text: Variant = backend.read_text(path)
	if text == null:
		return RpgResult.fail("Data lokal profil tidak bisa dibaca.")
	var parser := JSON.new()
	if parser.parse(str(text)) != OK or not (parser.data is Dictionary):
		return RpgResult.fail("Data lokal profil rusak: bukan JSON objek.")
	return RpgResult.ok({"path": path, "envelope": parser.data})


func _gd_write_local(envelope: Dictionary) -> Dictionary:
	var path := _gd_local_path()
	var error: String = backend.write_text(path, JSON.stringify(envelope, "\t"))
	if error != "":
		return RpgResult.fail(error)
	return RpgResult.ok({"path": path})


func _gd_clear_local() -> Dictionary:
	var path := _gd_local_path()
	if not bool(backend.exists(path)):
		return RpgResult.ok({"removed": false})
	var error: String = backend.remove(path)
	if error != "":
		return RpgResult.fail(error)
	return RpgResult.ok({"removed": true})


# --- Backends ----------------------------------------------------------

class FileBackend:
	extends RefCounted

	func exists(path: String) -> bool:
		return FileAccess.file_exists(path)


	func read_text(path: String) -> Variant:
		var handle := FileAccess.open(path, FileAccess.READ)
		if handle == null:
			return null
		var text := handle.get_as_text()
		handle.close()
		return text


	## Temp file then rename, so a crash mid-write cannot truncate the save.
	func write_text(path: String, text: String) -> String:
		var directory := path.get_base_dir()
		var error := DirAccess.make_dir_recursive_absolute(directory)
		if error != OK and error != ERR_ALREADY_EXISTS:
			return "Tidak bisa membuat folder simpan: %s" % error_string(error)
		var temp := path + ".tmp"
		var handle := FileAccess.open(temp, FileAccess.WRITE)
		if handle == null:
			return "Tidak bisa menulis simpanan: %s" % error_string(FileAccess.get_open_error())
		handle.store_string(text)
		handle.close()
		var backup := path + ".bak"
		var had_original := exists(path)
		if had_original:
			if exists(backup):
				DirAccess.remove_absolute(backup)
			error = DirAccess.rename_absolute(path, backup)
			if error != OK:
				return "Tidak bisa membuat cadangan simpanan: %s" % error_string(error)
		error = DirAccess.rename_absolute(temp, path)
		if error != OK:
			if had_original and not exists(path):
				DirAccess.rename_absolute(backup, path)
			return "Tidak bisa memindahkan simpanan: %s" % error_string(error)
		return ""


	func remove(path: String) -> String:
		var error := DirAccess.remove_absolute(path)
		return "" if error == OK else "Tidak bisa menghapus: %s" % error_string(error)


class MemoryBackend:
	extends RefCounted

	var files: Dictionary = {}


	func exists(path: String) -> bool:
		return files.has(path)


	func read_text(path: String) -> Variant:
		return files.get(path)


	func write_text(path: String, text: String) -> String:
		files[path] = text
		return ""


	func remove(path: String) -> String:
		files.erase(path)
		return ""

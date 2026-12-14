class_name RpgSession
extends RefCounted
## Facade that binds the pure Phase 8 RPG state together and owns the
## two-store persistence boundary:
##   * stage_state (slot file) is the authoritative world payload and also
##     carries coins/tonics, exactly like the legacy server DTO;
##   * party/equipment/talisman/job progress/journal/bestiary (local file) are
##     browser-local, exactly like the legacy client's localStorage keys.
## Inventory and stage coins are synchronised only at the save/load edge.
##
## Port ke Rust (gdext): VvRpgSession memegang skalar sesi dan keputusan murni
## (jarak pedagang, rencana revisi simpan, pemeriksaan envelope muat, snapshot
## komposit). Komposisi objek, signal, Callable dan static shared tetap di
## shim. Bila ekstensi tidak dimuat, metode jatuh ke implementasi GDScript
## asli (_gd).

signal changed
signal slot_loaded(slot: int)

static var _shared: RpgSession = null

var catalog: RpgCatalog
var stage: RpgStageState
var party: RpgParty
var inventory: RpgInventory
var journal: RpgJournal
var store: RpgSaveStore

var profile_ref := "lokal"
var current_slot := 1
var revision := 0
var position := Vector2(32.0, 112.0)
var spotted_count := 0
var legacy_raw := ""
var field_snapshot: Dictionary = {}
## Live world hook: refreshed right before a save so the stored snapshot is
## never older than the run it describes. Bound to the world's save_payload;
## the Callable becomes invalid once that world is freed.
var field_snapshot_source: Callable = Callable()
var merchant_override := -1

var _in_battle := false
var _rust: Object = null


func _init(p_catalog: RpgCatalog = null, p_store: RpgSaveStore = null) -> void:
	catalog = p_catalog if p_catalog != null else RpgCatalog.from_legacy()
	store = p_store if p_store != null else RpgSaveStore.new()
	stage = RpgStageState.new(catalog)
	party = RpgParty.new(catalog)
	inventory = RpgInventory.new(catalog)
	journal = RpgJournal.new(catalog)
	if ClassDB.class_exists("VvRpgSession"):
		_rust = ClassDB.class_call_static("VvRpgSession", "create")
	profile_ref = store.profile
	journal.visit_map(stage.map_id)
	sync_context()


static func shared() -> RpgSession:
	if _shared == null:
		_shared = RpgSession.new()
	return _shared


## Dependency seam for QA/tools: install a session with an isolated store.
static func install_shared(session: RpgSession) -> void:
	_shared = session


static func reset_shared() -> void:
	_shared = null


func reset_new() -> void:
	stage.reset()
	party.reset()
	inventory.reset()
	journal.reset()
	if _rust != null:
		_sync()
		_rust.call("reset_scalars")
		_pull()
	else:
		_gd_reset_scalars()
	journal.visit_map(0)
	sync_context()
	notify()


func notify() -> void:
	changed.emit()


func set_in_battle(value: bool) -> void:
	if _rust != null:
		_sync()
		_rust.call("set_in_battle", value)
		_pull()
	else:
		_gd_set_in_battle(value)
	sync_context()


func in_battle() -> bool:
	if _rust != null:
		_sync()
		return bool(_rust.call("in_battle"))
	return _gd_in_battle()


func near_merchant() -> bool:
	if _rust != null:
		_sync()
		return bool(_rust.call("near_merchant", stage.map_id))
	return _gd_near_merchant()


func sync_context() -> void:
	party.in_battle = _in_battle
	inventory.in_battle = _in_battle
	inventory.near_merchant = near_merchant()


func set_map(index: int) -> void:
	stage.set_map(index)
	journal.visit_map(stage.map_id)
	sync_context()
	notify()


func set_profile(name: String) -> void:
	store.set_profile(name)
	profile_ref = store.profile
	revision = 0
	current_slot = 1


# --- Persistence -------------------------------------------------------

## Field rewards mutate stage; menus mutate inventory. Both are synchronized
## at the mutation boundary, so the player never loses earned currency.
func sync_supplies_from_stage() -> void:
	inventory.from_dict({"coins": stage.coins, "tonics": stage.tonics})
	sync_context()


func _sync_stage_supplies() -> void:
	stage.coins = inventory.coins
	stage.tonics = inventory.tonics


func save_slot(target_slot: int = -1, overwrite_confirmed := false) -> Dictionary:
	var slot := target_slot if target_slot > 0 else current_slot
	if slot < RpgSaveStore.SLOT_MIN or slot > RpgSaveStore.SLOT_MAX:
		return RpgResult.fail("Slot simpan tidak valid (1-3).")
	# Single sync point: the slot string is the only persisted coin/tonic truth.
	stage.coins = inventory.coins
	stage.tonics = inventory.tonics
	# The world owns position/chests/clues; refresh them at save time so a
	# snapshot captured when the menu opened cannot persist stale world data.
	if field_snapshot_source.is_valid():
		field_snapshot = field_snapshot_source.call()
		if field_snapshot.has("player_x") and field_snapshot.has("player_y"):
			position = Vector2(float(field_snapshot["player_x"]), float(field_snapshot["player_y"]))
	var existing := store.read_slot(slot)
	var exists := bool(existing.get("ok", false))
	var plan: Dictionary
	if _rust != null:
		_sync()
		plan = _rust.call(
			"save_plan",
			slot,
			overwrite_confirmed,
			exists,
			int((existing.get("envelope", {}) as Dictionary).get("revision", 0)),
			bool(store.backend.exists(store.slot_path(slot)))
		)
	else:
		plan = _gd_save_plan(slot, overwrite_confirmed, exists, existing)
	if not bool(plan.get("ok", false)):
		return plan
	var expected := int(plan.get("expected", -1))
	var next_revision := int(plan.get("next_revision", 1))
	var envelope := RpgSaveProfile.build_slot(profile_ref, slot, next_revision, stage, position, spotted_count, legacy_raw)
	# New saves embed complete per-slot progress. Older v2 files still load
	# their old profile-local data through the fallback below.
	envelope["party"] = party.to_dict()
	envelope["journal"] = journal.to_dict()
	if not field_snapshot.is_empty():
		envelope["field_snapshot"] = _field_envelope()
	var written := store.write_slot(slot, envelope, expected)
	if not bool(written["ok"]):
		return written
	current_slot = slot
	revision = next_revision
	var local := save_local()
	if not bool(local["ok"]):
		return RpgResult.fail("Slot tersimpan, tetapi data lokal gagal: " + str(local["reason"]), {"slot_saved": true, "revision": revision})
	notify()
	return RpgResult.ok({"slot": slot, "revision": revision, "local": bool(local["ok"])})


func _field_envelope() -> Dictionary:
	if _rust != null:
		_sync()
		return _rust.call("enrich_field_snapshot", stage.to_dict(), party.to_dict(), stage.map_id)
	var full := field_snapshot.duplicate(true)
	full["stage"] = stage.to_dict()
	full["party"] = party.to_dict()
	full["map_index"] = stage.map_id
	full["player_x"] = position.x
	full["player_y"] = position.y
	return full


func save_local() -> Dictionary:
	var envelope := RpgSaveProfile.build_local(profile_ref, party, journal)
	return store.write_local(envelope)


func load_slot(target_slot: int = -1) -> Dictionary:
	var slot := target_slot if target_slot > 0 else current_slot
	var read := store.read_slot(slot)
	if not bool(read["ok"]):
		return read
	var envelope: Dictionary = read["envelope"]
	var valid := RpgSaveProfile.validate_slot(envelope)
	if not bool(valid["ok"]):
		return valid
	var info: Dictionary
	if _rust != null:
		_sync()
		info = _rust.call("load_info", envelope)
		if not bool(info.get("ok", false)):
			return info
	else:
		if str(envelope.get("profile_ref", "")) != profile_ref:
			return RpgResult.fail("Simpanan milik profil lain (%s)." % str(envelope.get("profile_ref", "")))
		info = _gd_load_info(envelope)
	var world: Dictionary = info["world"]
	var temp := RpgStageState.new(catalog)
	temp.set_map(int(world.get("map_id", 0)))
	var decoded := temp.decode(str(world.get("stage_state", "")))
	if not bool(decoded["ok"]):
		return decoded
	var local_note := ""
	var local_read := store.read_local()
	if envelope.has("party") and envelope.has("journal"):
		party.reset()
		journal.reset()
		party.from_dict(envelope["party"])
		journal.from_dict(envelope["journal"])
	elif bool(local_read["ok"]):
		var local_envelope: Dictionary = local_read["envelope"]
		var local_valid := RpgSaveProfile.validate_local(local_envelope)
		if bool(local_valid["ok"]):
			party.from_dict(local_envelope.get("party", {}))
			journal.from_dict(local_envelope.get("journal", {}))
		else:
			local_note = "Data lokal diabaikan: " + str(local_valid["reason"])
	else:
		local_note = "Belum ada data lokal untuk profil ini."
	stage.from_dict(temp.to_dict())
	inventory.from_dict({"coins": stage.coins, "tonics": stage.tonics})
	journal.sync_from_stage(stage)
	journal.visit_map(stage.map_id)
	position = Vector2(float(info.get("pos_x", 32.0)), float(info.get("pos_y", 112.0)))
	spotted_count = int(info.get("spotted_count", 0))
	legacy_raw = str(info.get("legacy_raw", ""))
	current_slot = slot
	revision = int(info.get("revision", 0))
	field_snapshot = (info.get("field_snapshot", {}) as Dictionary).duplicate(true)
	sync_context()
	notify()
	slot_loaded.emit(slot)
	return RpgResult.ok({"slot": slot, "revision": revision, "local_note": local_note})


func load_local() -> Dictionary:
	var read := store.read_local()
	if not bool(read["ok"]):
		return read
	var envelope: Dictionary = read["envelope"]
	var valid := RpgSaveProfile.validate_local(envelope)
	if not bool(valid["ok"]):
		return valid
	if _rust != null:
		_sync()
		if not bool(_rust.call("local_profile_ok", envelope)):
			return RpgResult.fail("Data lokal milik profil lain.")
	elif not _gd_local_profile_ok(envelope):
		return RpgResult.fail("Data lokal milik profil lain.")
	party.from_dict(envelope.get("party", {}))
	journal.from_dict(envelope.get("journal", {}))
	notify()
	return RpgResult.ok({"saved_at": envelope.get("saved_at", "?")})


func clear_slot(target_slot: int = -1) -> Dictionary:
	var slot := target_slot if target_slot > 0 else current_slot
	return store.clear_slot(slot)


func slot_summaries() -> Array:
	return store.slot_summaries()


# --- Legacy import and progression ------------------------------------

func import_legacy(stage_text: String, map_id: int, job_text: String = "", in_battle: bool = false) -> Dictionary:
	var imported := RpgSaveProfile.import_legacy(catalog, stage_text, map_id, job_text, in_battle)
	if not bool(imported["ok"]):
		return imported
	var imported_stage: RpgStageState = imported["stage"]
	stage.from_dict(imported_stage.to_dict())
	inventory.from_dict({"coins": stage.coins, "tonics": stage.tonics})
	var imported_jobs: RpgJobProgress = imported["job_progress"]
	if bool(imported["job_result"].get("ok", false)):
		party.jobs.from_dict(imported_jobs.to_dict())
	legacy_raw = stage_text
	journal.sync_from_stage(stage)
	journal.visit_map(stage.map_id)
	sync_context()
	notify()
	return RpgResult.ok({
		"job_imported": bool(imported["job_result"].get("ok", false)),
		"job_reason": str(imported["job_result"].get("reason", "")),
		"legacy_raw": imported["legacy_raw"],
	})


# --- Gameplay commands (notify once on success) -----------------------

func use_tonic() -> Dictionary:
	var result := inventory.use_tonic(party)
	if bool(result.get("ok", false)):
		_sync_stage_supplies()
		notify()
	return result


func buy_tonic() -> Dictionary:
	var result := inventory.buy_tonic()
	if bool(result.get("ok", false)):
		_sync_stage_supplies()
		notify()
	return result


func equip(ally: int, item: int) -> Dictionary:
	var result := party.equip(ally, item)
	if bool(result.get("ok", false)):
		notify()
	return result


func set_talisman(index: int) -> Dictionary:
	var result := party.set_talisman(index)
	if bool(result.get("ok", false)):
		notify()
	return result


func set_secondary(ally: int, job: int) -> Dictionary:
	var result := party.set_secondary(ally, job)
	if bool(result.get("ok", false)):
		notify()
	return result


func learn_skill(ally: int, job: int, tree_index: int) -> Dictionary:
	var result := party.learn_skill(ally, job, tree_index)
	if bool(result.get("ok", false)):
		notify()
	return result


func grant_battle_jp() -> Array:
	var results := party.grant_battle_jp()
	notify()
	return results


func grant_reward(reward_id: String) -> Dictionary:
	var result := journal.grant_reward(reward_id, inventory)
	_sync_stage_supplies()
	notify()
	return result


func mark_enemy_defeated(stable_id: String) -> Dictionary:
	if not stage.set_enemy_cleared(stable_id, true):
		return RpgResult.fail("Musuh tidak dikenal.")
	journal.sync_from_stage(stage)
	notify()
	return RpgResult.ok({"enemy": stable_id})


# --- Composite snapshot ------------------------------------------------

## Read-only summary of a stored stage_state string for the save page.
func decode_stage_summary(text: String) -> Dictionary:
	var temp := RpgStageState.new(catalog)
	var result := temp.decode(text)
	if not bool(result.get("ok", false)):
		return {}
	return {
		"map_id": temp.map_id,
		"map_name": catalog.map_name(temp.map_id),
		"coins": temp.coins,
		"tonics": temp.tonics,
		"flags": temp.flags,
		"sq": temp.sq,
		"vg": temp.vg,
		"fc": temp.fc,
	}


func snapshot() -> Dictionary:
	if _rust != null:
		_sync()
		return _rust.call("snapshot", stage.to_dict(), party.to_dict(), inventory.to_dict(), journal.to_dict())
	return _gd_snapshot()


func apply_snapshot(data: Dictionary) -> void:
	if _rust != null:
		_sync()
		_rust.call("apply_snapshot", data)
		_pull()
	else:
		_gd_apply_snapshot_scalars(data)
	stage.from_dict(data.get("stage", {}))
	party.from_dict(data.get("party", {}))
	inventory.from_dict(data.get("inventory", {}))
	journal.from_dict(data.get("journal", {}))
	sync_context()
	notify()


# --- Sinkronisasi Rust ---------------------------------------------------

func _sync() -> void:
	if _rust == null:
		return
	_rust.call(
		"sync",
		profile_ref,
		current_slot,
		revision,
		position,
		spotted_count,
		legacy_raw,
		field_snapshot,
		merchant_override,
		_in_battle
	)


func _pull() -> void:
	if _rust == null:
		return
	var state: Dictionary = _rust.call("state")
	profile_ref = str(state.get("profile_ref", profile_ref))
	current_slot = int(state.get("current_slot", current_slot))
	revision = int(state.get("revision", revision))
	position = state.get("position", position)
	spotted_count = int(state.get("spotted_count", spotted_count))
	legacy_raw = str(state.get("legacy_raw", legacy_raw))
	field_snapshot = (state.get("field_snapshot", {}) as Dictionary).duplicate(true)
	merchant_override = int(state.get("merchant_override", merchant_override))
	_in_battle = bool(state.get("in_battle", _in_battle))


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_near_merchant() -> bool:
	if merchant_override >= 0:
		return merchant_override == 1
	return stage.map_id == 6


func _gd_load_info(envelope: Dictionary) -> Dictionary:
	var world: Dictionary = envelope.get("world", {})
	return {
		"ok": true,
		"world": world,
		"revision": int(envelope.get("revision", 0)),
		"legacy_raw": str((envelope.get("legacy_raw", {}) as Dictionary).get("stage_state", "")),
		"field_snapshot": (envelope.get("field_snapshot", {}) as Dictionary).duplicate(true),
		"pos_x": float(world.get("pos_x", 32.0)),
		"pos_y": float(world.get("pos_y", 112.0)),
		"spotted_count": int(world.get("spotted_count", 0)),
	}


func _gd_snapshot() -> Dictionary:
	return {
		"profile_ref": profile_ref,
		"slot": current_slot,
		"revision": revision,
		"stage": stage.to_dict(),
		"party": party.to_dict(),
		"inventory": inventory.to_dict(),
		"journal": journal.to_dict(),
	}


func _gd_set_in_battle(value: bool) -> void:
	_in_battle = value


func _gd_in_battle() -> bool:
	return _in_battle


func _gd_reset_scalars() -> void:
	revision = 0
	current_slot = 1
	position = Vector2(32.0, 112.0)
	spotted_count = 0
	legacy_raw = ""
	field_snapshot.clear()
	merchant_override = -1
	_in_battle = false


func _gd_save_plan(slot: int, overwrite_confirmed: bool, exists: bool, existing: Dictionary) -> Dictionary:
	if slot < RpgSaveStore.SLOT_MIN or slot > RpgSaveStore.SLOT_MAX:
		return RpgResult.fail("Slot simpan tidak valid (1-3).")
	if not exists and bool(store.backend.exists(store.slot_path(slot))):
		return RpgResult.fail("Slot ini rusak. Gunakan slot lain agar data lama tetap aman.")
	var expected := -1
	var next_revision := 1
	if exists:
		var found: int = int(existing["envelope"].get("revision", 0))
		if slot == current_slot and revision > 0:
			expected = revision
		elif overwrite_confirmed:
			expected = found
		else:
			return RpgResult.fail("Slot %d sudah berisi progres. Konfirmasi sebelum mengganti." % slot, {"needs_confirmation": true})
		next_revision = expected + 1
	return {"ok": true, "expected": expected, "next_revision": next_revision}


func _gd_local_profile_ok(envelope: Dictionary) -> bool:
	return str(envelope.get("profile_ref", "")) == profile_ref


func _gd_apply_snapshot_scalars(data: Dictionary) -> void:
	profile_ref = str(data.get("profile_ref", profile_ref))
	current_slot = int(data.get("slot", current_slot))
	revision = int(data.get("revision", revision))

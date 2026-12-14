class_name RpgSaveProfile
extends RefCounted
## Version 2 save envelope and the v1 legacy importer.
##
## Slot envelope (server-shaped, per profile+slot): world position and the
## stage_state string. Local envelope (browser-local, per profile): party,
## equipment, talisman, job progress, inventory and journal. Keeping them in
## separate files means a slot overwrite can never wipe gear or bestiary.
##
## Port ke Rust (gdext): VvSaveProfile menyusun dan memvalidasi envelope.
## Penyusunan tetap memakai objek hidup (stage/party/journal) dan jam mesin,
## jadi shim mengekstrak nilainya lebih dulu; import_legacy tetap di sini
## karena hasilnya harus instance shim RpgStageState/RpgJobProgress (decode
## keduanya sendiri sudah Rust). Bila ekstensi tidak dimuat, metode jatuh ke
## implementasi GDScript asli (_gd).

const VERSION := 2
const KIND_SLOT := "slot"
const KIND_LOCAL := "local"
const SECRET_KEYS := ["password", "passwd", "token", "session", "cookie", "secret", "hash"]


static func build_slot(
	profile_ref: String,
	slot: int,
	revision: int,
	stage: RpgStageState,
	position: Vector2 = Vector2(32.0, 112.0),
	spotted_count: int = 0,
	legacy_raw: String = ""
) -> Dictionary:
	if ClassDB.class_exists("VvSaveProfile"):
		return ClassDB.class_call_static(
			"VvSaveProfile",
			"build_slot",
			profile_ref,
			slot,
			revision,
			stage.map_id,
			stage.catalog.map_name(stage.map_id) if stage.catalog != null else "",
			stage.encode(),
			position.x,
			position.y,
			spotted_count,
			legacy_raw,
			Time.get_datetime_string_from_system()
		)
	return _gd_build_slot(profile_ref, slot, revision, stage, position, spotted_count, legacy_raw)


static func build_local(
	profile_ref: String,
	party: RpgParty,
	journal: RpgJournal,
	settings_ref: String = ""
) -> Dictionary:
	if ClassDB.class_exists("VvSaveProfile"):
		return ClassDB.class_call_static(
			"VvSaveProfile",
			"build_local",
			profile_ref,
			party.to_dict(),
			journal.to_dict(),
			settings_ref,
			Time.get_datetime_string_from_system()
		)
	return _gd_build_local(profile_ref, party, journal, settings_ref)


static func validate_slot(envelope: Dictionary) -> Dictionary:
	if ClassDB.class_exists("VvSaveProfile"):
		return ClassDB.class_call_static("VvSaveProfile", "validate_slot", envelope)
	return _gd_validate_slot(envelope)


static func validate_local(envelope: Dictionary) -> Dictionary:
	if ClassDB.class_exists("VvSaveProfile"):
		return ClassDB.class_call_static("VvSaveProfile", "validate_local", envelope)
	return _gd_validate_local(envelope)


static func _secret_key(envelope: Dictionary) -> String:
	if ClassDB.class_exists("VvSaveProfile"):
		return ClassDB.class_call_static("VvSaveProfile", "secret_key_of", envelope)
	return _gd_secret_key(envelope)


## v1 -> v2 adapter. Both legacy strings are preserved verbatim in
## `legacy_raw`; a bad job payload does not discard a good stage_state.
static func import_legacy(
	catalog: RpgCatalog,
	stage_text: String,
	map_id: int,
	job_text: String = "",
	in_battle: bool = false
) -> Dictionary:
	var stage := RpgStageState.new(catalog)
	stage.set_map(map_id)
	var stage_result := stage.decode(stage_text)
	var job_progress := RpgJobProgress.new(catalog)
	var job_result := job_progress.decode(job_text, in_battle)
	return {
		"ok": bool(stage_result.get("ok", false)),
		"stage": stage,
		"stage_result": stage_result,
		"job_progress": job_progress,
		"job_result": job_result,
		"legacy_raw": {"stage_state": stage_text, "job_progress": job_text},
	}


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


static func _gd_build_slot(
	profile_ref: String,
	slot: int,
	revision: int,
	stage: RpgStageState,
	position: Vector2 = Vector2(32.0, 112.0),
	spotted_count: int = 0,
	legacy_raw: String = ""
) -> Dictionary:
	var map_id := stage.map_id
	var envelope := {
		"version": VERSION,
		"kind": KIND_SLOT,
		"profile_ref": profile_ref,
		"slot": slot,
		"revision": maxi(0, revision),
		"saved_at": Time.get_datetime_string_from_system(),
		"world": {
			"map_id": map_id,
			"map_name": stage.catalog.map_name(map_id) if stage.catalog != null else "",
			"pos_x": position.x,
			"pos_y": position.y,
			"spotted_count": maxi(0, spotted_count),
			"stage_state": stage.encode(),
		},
	}
	if legacy_raw != "":
		envelope["legacy_raw"] = {"stage_state": legacy_raw}
	return envelope


static func _gd_build_local(
	profile_ref: String,
	party: RpgParty,
	journal: RpgJournal,
	settings_ref: String = ""
) -> Dictionary:
	return {
		"version": VERSION,
		"kind": KIND_LOCAL,
		"profile_ref": profile_ref,
		"saved_at": Time.get_datetime_string_from_system(),
		"party": party.to_dict(),
		"journal": journal.to_dict(),
		"settings_ref": settings_ref,
	}


static func _gd_validate_slot(envelope: Dictionary) -> Dictionary:
	var secret := _gd_secret_key(envelope)
	if secret != "":
		return RpgResult.fail("Simpanan tidak boleh memuat kredensial (%s)." % secret)
	if int(envelope.get("version", 0)) != VERSION:
		return RpgResult.fail("Versi simpanan tidak dikenal (butuh v%d)." % VERSION)
	if str(envelope.get("kind", "")) != KIND_SLOT:
		return RpgResult.fail("Jenis simpanan bukan slot.")
	if str(envelope.get("profile_ref", "")) == "":
		return RpgResult.fail("Profil simpanan kosong.")
	var slot := int(envelope.get("slot", 0))
	if slot < RpgSaveStore.SLOT_MIN or slot > RpgSaveStore.SLOT_MAX:
		return RpgResult.fail("Slot simpan tidak valid (1-3).")
	if int(envelope.get("revision", -1)) < 0:
		return RpgResult.fail("Revisi simpanan tidak valid.")
	var world: Variant = envelope.get("world")
	if not (world is Dictionary):
		return RpgResult.fail("Bagian world simpanan tidak ada.")
	if not ((world as Dictionary).get("stage_state") is String):
		return RpgResult.fail("stage_state simpanan tidak ada.")
	# Modern slot extensions are optional for older saves, but malformed
	# embedded payloads must be rejected before any live state is mutated.
	if envelope.has("party") != envelope.has("journal"):
		return RpgResult.fail("Data regu/jurnal slot tidak lengkap.")
	if envelope.has("party"):
		if not (envelope["party"] is Dictionary) or not (envelope["journal"] is Dictionary):
			return RpgResult.fail("Data regu/jurnal slot tidak valid.")
		var party: Dictionary = envelope["party"]
		for key in ["hp", "equipped", "secondary"]:
			if not (party.get(key) is Array):
				return RpgResult.fail("Data regu slot tidak valid.")
		if not (party.get("job_progress") is Dictionary):
			return RpgResult.fail("Data skill slot tidak valid.")
		var journal: Dictionary = envelope["journal"]
		if not (journal.get("discovered_maps") is Array):
			return RpgResult.fail("Peta jurnal slot tidak valid.")
		for key in ["bestiary_seen", "bestiary_defeated", "granted_rewards"]:
			if not (journal.get(key) is Dictionary):
				return RpgResult.fail("Jurnal slot tidak valid.")
	if envelope.has("field_snapshot"):
		if not (envelope["field_snapshot"] is Dictionary):
			return RpgResult.fail("Data eksplorasi slot tidak valid.")
		var snapshot: Dictionary = envelope["field_snapshot"]
		for key in ["chest_taken", "visited", "talked"]:
			if not (snapshot.get(key, []) is Array):
				return RpgResult.fail("Data eksplorasi slot tidak valid.")
	return RpgResult.ok()


static func _gd_validate_local(envelope: Dictionary) -> Dictionary:
	var secret := _gd_secret_key(envelope)
	if secret != "":
		return RpgResult.fail("Data lokal tidak boleh memuat kredensial (%s)." % secret)
	if int(envelope.get("version", 0)) != VERSION:
		return RpgResult.fail("Versi data lokal tidak dikenal (butuh v%d)." % VERSION)
	if str(envelope.get("kind", "")) != KIND_LOCAL:
		return RpgResult.fail("Jenis data lokal tidak dikenal.")
	if str(envelope.get("profile_ref", "")) == "":
		return RpgResult.fail("Profil data lokal kosong.")
	for key in ["party", "journal"]:
		if not (envelope.get(key) is Dictionary):
			return RpgResult.fail("Bagian %s data lokal tidak ada." % key)
	return RpgResult.ok()


static func _gd_secret_key(envelope: Dictionary) -> String:
	for key in envelope:
		if str(key).to_lower() in SECRET_KEYS:
			return str(key)
	return ""

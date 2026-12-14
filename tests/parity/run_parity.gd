extends SceneTree
## Phase 13 parity harness: Godot result vs the frozen legacy v1 contract.
##
## Run:
##   godot --headless --path . -s tests/parity/run_parity.gd
##
## Every check has a stable result ID (P13-...) that the parity matrix in
## docs/phase13-parity-report.md references. The harness also writes
## evidence/phase13/parity_results.json (deterministic: no timestamps, no
## absolute paths) so each matrix row can point at machine-readable evidence.
##
## Covered: contract integrity, the 6 stage_state golden cases, the 7
## job-progress golden cases, the seeded movement trace, the seeded battle
## trace, v1 -> v2 save compatibility, and the main-quest critical path
## across save/load checkpoints.
##
## Port ke Rust (gdext): helper normalisasi murni (_int_matrix, _job_v2_input)
## dijalankan VvRunParity bila ekstensi dimuat; harness, asersi, dan pembanding
## GDScript vs Rust tetap di file ini (itu oracle).

const CatalogScript = preload("res://core/rpg/catalog.gd")
const StageScript = preload("res://core/rpg/stage_state.gd")
const JobScript = preload("res://core/rpg/job_progress.gd")
const SaveProfileScript = preload("res://core/rpg/save_profile.gd")
const SaveStoreScript = preload("res://core/rpg/save_store.gd")
const SessionScript = preload("res://core/rpg/rpg_session.gd")
const PlayerMover = preload("res://scripts/world/player_mover.gd")
const WorldDefsScript = preload("res://scripts/world/world_defs.gd")
const BattleReplayScript = preload("res://core/combat/battle_replay.gd")
const CombatDataScript = preload("res://core/combat/combat_data.gd")

const LEGACY_DIR := "res://data/legacy/v1/"
const MANIFEST_PATH := LEGACY_DIR + "manifest.json"
const CODEC_PATH := LEGACY_DIR + "save_codec.json"
const QUESTS_PATH := LEGACY_DIR + "quests.json"
const GOLDEN_PATH := "res://tests/fixtures/legacy/golden.json"
const MOVEMENT_TRACE := LEGACY_DIR + "traces/movement.seed1.json"
const BATTLE_TRACE := LEGACY_DIR + "traces/battle.seed7.json"
const EVIDENCE_PATH := "res://evidence/phase13/parity_results.json"

const MOVEMENT_POSITION_TOLERANCE := 0.02
const MOVEMENT_STAMINA_TOLERANCE := 0.001

var _checks: Array = []
var _failed := 0


func _init() -> void:
	var catalog := CatalogScript.from_legacy()
	var codec: Dictionary = _load_json(CODEC_PATH) as Dictionary
	_test_contract(codec)
	_test_stage_golden(catalog, codec)
	_test_fresh_spawn(catalog, codec)
	_test_job_golden(catalog, codec)
	_test_movement_trace()
	_test_battle_trace()
	_test_save_compatibility(catalog, codec)
	_test_critical_path(catalog)
	_write_evidence()
	print("")
	print("PARITY TESTS: %d passed, %d failed" % [_checks.size() - _failed, _failed])
	quit(1 if _failed > 0 else 0)


# --- Harness ------------------------------------------------------------

func _check(id: String, condition: bool, detail: String, data: Dictionary = {}) -> void:
	var entry := {"id": id, "status": "pass" if condition else "fail", "detail": detail}
	if not data.is_empty():
		entry["data"] = data
	_checks.append(entry)
	if not condition:
		_failed += 1
		print("FAIL [%s] %s" % [id, detail])


func _load_json(path: String) -> Variant:
	var handle := FileAccess.open(path, FileAccess.READ)
	if handle == null:
		return null
	var parsed: Variant = JSON.parse_string(handle.get_as_text())
	handle.close()
	return parsed


func _write_evidence() -> void:
	DirAccess.make_dir_recursive_absolute(EVIDENCE_PATH.get_base_dir())
	var document := {
		"schema": "vector-valley.phase13.parity",
		"schema_version": "1.0.0",
		"generated_by": "tests/parity/run_parity.gd",
		"contract_version": "legacy-v1",
		"godot_expectation": "4.7.2",
		"summary": {
			"total": _checks.size(),
			"pass": _checks.size() - _failed,
			"fail": _failed,
		},
		"checks": _checks,
	}
	var handle := FileAccess.open(EVIDENCE_PATH, FileAccess.WRITE)
	if handle == null:
		push_error("phase13 parity: cannot write " + EVIDENCE_PATH)
		return
	handle.store_string(JSON.stringify(document, "\t") + "\n")
	handle.close()


# --- Contract integrity -------------------------------------------------

func _test_contract(codec: Dictionary) -> void:
	var manifest: Dictionary = _load_json(MANIFEST_PATH) as Dictionary
	var problems: Array[String] = []
	if str(manifest.get("contract_version", "")) != "legacy-v1":
		problems.append("contract_version != legacy-v1")
	var files: Array = manifest.get("generated_files", [])
	if files.is_empty():
		problems.append("manifest lists no generated files")
	var crlf_files := 0
	for entry in files:
		var relative := str(entry.get("path", ""))
		var expected := str(entry.get("sha256", ""))
		# The contract was generated from LF content; a CRLF working tree
		# (core.autocrlf=true) must not look like contract drift.
		var raw := FileAccess.get_file_as_bytes(LEGACY_DIR + relative)
		var normalized := raw.get_string_from_utf8().replace("\r\n", "\n").to_utf8_buffer()
		var actual := FileAccess.get_sha256(LEGACY_DIR + relative).to_lower()
		var hashing := HashingContext.new()
		hashing.start(HashingContext.HASH_SHA256)
		hashing.update(normalized)
		var normalized_hash := hashing.finish().hex_encode()
		if normalized_hash != expected:
			problems.append("%s sha256 %s != %s" % [relative, normalized_hash, expected])
		var declared_bytes := int(entry.get("bytes", -1))
		if normalized.size() != declared_bytes:
			problems.append("%s byte size %d != %d" % [relative, normalized.size(), declared_bytes])
		if actual != expected:
			crlf_files += 1
	var counts: Dictionary = manifest.get("record_counts", {}).get("save_codec_cases", {})
	var stage_cases: Array = codec.get("stage_state", {}).get("cases", [])
	var job_cases: Array = codec.get("job_progress", {}).get("cases", [])
	if stage_cases.size() != int(counts.get("stage_state", -1)):
		problems.append("manifest stage_state case count %d != %d" % [int(counts.get("stage_state", -1)), stage_cases.size()])
	if job_cases.size() != int(counts.get("job_progress", -1)):
		problems.append("manifest job_progress case count %d != %d" % [int(counts.get("job_progress", -1)), job_cases.size()])
	_check(
		"P13-CONTRACT-01",
		problems.is_empty(),
		"%d legacy contract files match the manifest (sha256 + byte size), case counts 6/7" % files.size(),
		{"files": files.size(), "crlf_normalized": crlf_files, "problems": problems}
	)


# --- stage_state golden -------------------------------------------------

func _stage_view(stage: RpgStageState) -> Dictionary:
	return {
		"flags": stage.flags,
		"coins": stage.coins,
		"tonics": stage.tonics,
		"chart": stage.chart,
		"report": stage.report,
		"sq": stage.sq,
		"vg": stage.vg,
		"fc": stage.fc,
		"enemy_count": stage.enemy_count(),
		"trainer_count": stage.trainer_count(),
		"cleared_enemy_ids": stage.cleared_enemy_ids(),
		"cleared_trainer_ids": stage.cleared_trainer_ids(),
		"gate2_open": stage.gate_open(2),
	}


func _test_stage_golden(catalog: RpgCatalog, codec: Dictionary) -> void:
	var cases: Array = codec.get("stage_state", {}).get("cases", [])
	for index in cases.size():
		var entry: Dictionary = cases[index]
		var id := "P13-SS-%02d" % (index + 1)
		var stage := StageScript.new(catalog)
		stage.set_map(int(entry.get("map", 0)))
		var result := stage.decode(str(entry.get("input", "")))
		var view := _stage_view(stage)
		var expected: Dictionary = entry.get("expected", {})
		var mismatches: Array = []
		if not bool(result.get("ok", false)):
			mismatches.append("decode failed: " + str(result.get("reason", "")))
		for key in expected:
			var want: Variant = expected[key]
			if not view.has(str(key)):
				mismatches.append("unknown expected field " + str(key))
			elif view[str(key)] != want:
				mismatches.append("%s expected %s got %s" % [str(key), str(want), str(view[str(key)])])
		var expected_encoded := str(entry.get("expected_encoded", ""))
		if stage.encode() != expected_encoded:
			mismatches.append("re-encode %s != %s" % [stage.encode(), expected_encoded])
		# Decoding the re-encoded string must be stable (no drift on reload).
		var again := StageScript.new(catalog)
		again.set_map(int(entry.get("map", 0)))
		again.decode(stage.encode())
		if again.encode() != expected_encoded:
			mismatches.append("decode(encode) is not stable")
		_check(
			id,
			mismatches.is_empty(),
			"%s: %d expected fields + expected_encoded match" % [str(entry.get("id", "")), expected.size()],
			{"case": str(entry.get("id", "")), "mismatches": mismatches}
		)


func _test_fresh_spawn(catalog: RpgCatalog, codec: Dictionary) -> void:
	var documented := str(codec.get("stage_state", {}).get("fresh_value_at_spawn", ""))
	var fresh := StageScript.new(catalog)
	var dto_defaults: Dictionary = codec.get("server_dto", {}).get("defaults", {})
	var session := SessionScript.new(catalog, _new_store())
	var golden: Dictionary = _load_json(GOLDEN_PATH) as Dictionary
	var golden_spawn: Array = (golden.get("maps", []) as Array)[0].get("spawn", []) if not (golden.get("maps", []) as Array).is_empty() else []
	var defs := WorldDefsScript.new()
	var ok := fresh.encode() == documented \
		and session.position == Vector2(float(dto_defaults.get("pos_x", -1)), float(dto_defaults.get("pos_y", -1))) \
		and session.position == Vector2(32.0, 112.0) \
		and defs.spawn(0) == Vector2(112.0, 96.0) \
		and golden_spawn == [112.0, 96.0]
	_check(
		"P13-SS-FRESH",
		ok,
		"fresh stage_state equals the documented spawn value; server DTO default (32,112) and map-0 spawn (112,96) are distinct and both match",
		{
			"fresh": fresh.encode(),
			"documented": documented,
			"dto_default": [float(dto_defaults.get("pos_x", -1)), float(dto_defaults.get("pos_y", -1))],
			"map0_spawn": [defs.spawn(0).x, defs.spawn(0).y],
			"golden_map0_spawn": golden_spawn,
		}
	)


# --- job progress golden ------------------------------------------------

## JSON numbers arrive as floats; compare matrices as ints.
func _int_matrix(rows: Variant) -> Array:
	if ClassDB.class_exists("VvRunParity"):
		return ClassDB.class_call_static("VvRunParity", "int_matrix", rows)
	return _gd_int_matrix(rows)


func _gd_int_matrix(rows: Variant) -> Array:
	var out: Array = []
	if not (rows is Array):
		return out
	for row in rows:
		var out_row: Array = []
		if row is Array:
			for cell in row:
				out_row.append(int(cell))
		out.append(out_row)
	return out


func _test_job_golden(catalog: RpgCatalog, codec: Dictionary) -> void:
	var cases: Array = codec.get("job_progress", {}).get("cases", [])
	for index in cases.size():
		var entry: Dictionary = cases[index]
		var id := "P13-JP-%02d" % (index + 1)
		var accepted := bool(entry.get("accepted", false))
		var input := str(entry.get("input", ""))
		var progress := JobScript.new(catalog)
		var result := progress.decode(input)
		var mismatches: Array = []
		if bool(result.get("ok", false)) != accepted:
			mismatches.append("accepted expected %s got %s (%s)" % [str(accepted), str(bool(result.get("ok", false))), str(result.get("reason", ""))])
		if accepted:
			var wanted: Variant = JSON.parse_string(input)
			var wanted_jp: Array = []
			var wanted_learned: Array = []
			if wanted is Array:
				wanted_jp = _int_matrix(wanted)
				for i in 4:
					wanted_learned.append([0, 0, 0, 0])
			elif wanted is Dictionary:
				wanted_jp = _int_matrix((wanted as Dictionary).get("jp", []))
				wanted_learned = _int_matrix((wanted as Dictionary).get("learned", []))
			if progress.jp != wanted_jp:
				mismatches.append("jp %s != %s" % [str(progress.jp), str(wanted_jp)])
			if progress.learned != wanted_learned:
				mismatches.append("learned %s != %s" % [str(progress.learned), str(wanted_learned)])
			var encoded := progress.encode()
			var again := JobScript.new(catalog)
			var roundtrip := again.decode(encoded)
			if not bool(roundtrip.get("ok", false)) or again.encode() != encoded:
				mismatches.append("v2 encode does not round-trip")
		else:
			var untouched := JobScript.new(catalog)
			if progress.encode() != untouched.encode():
				mismatches.append("rejected input mutated the state")
		_check(
			id,
			mismatches.is_empty(),
			"%s: accepted=%s as documented" % [str(entry.get("id", "")), str(accepted)],
			{"case": str(entry.get("id", "")), "mismatches": mismatches}
		)


# --- Movement trace -----------------------------------------------------

func _test_movement_trace() -> void:
	var trace: Dictionary = _load_json(MOVEMENT_TRACE) as Dictionary
	var defs := WorldDefsScript.new()
	var setup: Dictionary = trace.get("setup", {})
	var map := int(setup.get("map", 0))
	var pos := Vector2(float(setup.get("position", [0, 0])[0]), float(setup.get("position", [0, 0])[1]))
	var stamina := 100.0
	var sprinting := false
	var solid := func(px: float, py: float) -> bool:
		return defs.is_solid_tile(map, int(floor(px / 16.0)), int(floor(py / 16.0)))
	var max_dx := 0.0
	var max_dy := 0.0
	var max_ds := 0.0
	var bad_frames := 0
	var frames: Array = trace.get("frames", [])
	for frame in frames:
		var mask := int(frame[1])
		var dir := PlayerMover.dir_from_mask(mask)
		var st := PlayerMover.tick_stamina(stamina, (mask & PlayerMover.BTN_SPRINT) != 0 and dir != Vector2.ZERO, sprinting)
		stamina = float(st["stamina"])
		sprinting = bool(st["sprinting"])
		pos = PlayerMover.move_with_collision(pos, PlayerMover.velocity(dir, sprinting), solid)
		var dx := absf(pos.x - float(frame[2]) / 1000.0)
		var dy := absf(pos.y - float(frame[3]) / 1000.0)
		var ds := absf(stamina - float(frame[4]) / 1000.0)
		max_dx = maxf(max_dx, dx)
		max_dy = maxf(max_dy, dy)
		max_ds = maxf(max_ds, ds)
		if dx > MOVEMENT_POSITION_TOLERANCE or dy > MOVEMENT_POSITION_TOLERANCE:
			bad_frames += 1
	var final: Dictionary = trace.get("final", {})
	var ok: bool = not frames.is_empty() \
		and bad_frames == 0 \
		and max_ds <= MOVEMENT_STAMINA_TOLERANCE \
		and absf(pos.x - float(final.get("x", 0.0))) <= MOVEMENT_POSITION_TOLERANCE \
		and absf(pos.y - float(final.get("y", 0.0))) <= MOVEMENT_POSITION_TOLERANCE \
		and absf(stamina - float(final.get("stamina", 0.0))) <= MOVEMENT_STAMINA_TOLERANCE
	_check(
		"P13-MOV-01",
		ok,
		"movement.seed1: %d frames replayed, max dx=%.4f dy=%.4f ds=%.6f, bad frames=%d, final (%.3f,%.3f,%.3f)" % [
			frames.size(), max_dx, max_dy, max_ds, bad_frames, pos.x, pos.y, stamina,
		],
		{
			"frames": frames.size(),
			"max_dx": max_dx,
			"max_dy": max_dy,
			"max_ds": max_ds,
			"bad_frames": bad_frames,
			"final": [pos.x, pos.y, stamina],
			"oracle_final": [float(final.get("x", 0.0)), float(final.get("y", 0.0)), float(final.get("stamina", 0.0))],
		}
	)


# --- Battle trace -------------------------------------------------------

func _test_battle_trace() -> void:
	var trace: Dictionary = _load_json(BATTLE_TRACE) as Dictionary
	var data := CombatDataScript.legacy()
	var result := BattleReplayScript.run(trace, data)
	var ok: bool = bool(result.get("ok", false)) \
		and int(result.get("mismatches", -1)) == 0 \
		and int(result.get("frames", -1)) == 568 \
		and str(result.get("outcome", "")) == "won" \
		and str(result.get("expected_outcome", "")) == "ended" \
		and int(result.get("enemy_hp", -1)) == 0 \
		and result.get("ally_hp", []) == [77, 70, 120, 75] \
		and int((result.get("reward", {}) as Dictionary).get("coins", 0)) == 5 \
		and bool(result.get("reward_taken", false))
	_check(
		"P13-BTL-01",
		ok,
		"battle.seed7: %d frames, %d mismatches, outcome %s, enemy HP %d, ally HP %s, reward %s settled once" % [
			int(result.get("frames", 0)),
			int(result.get("mismatches", -1)),
			str(result.get("outcome", "")),
			int(result.get("enemy_hp", -1)),
			str(result.get("ally_hp", [])),
			str(result.get("reward", {})),
		],
		{
			"frames": int(result.get("frames", 0)),
			"mismatches": int(result.get("mismatches", -1)),
			"first_mismatch": result.get("first_mismatch", {}),
			"outcome": str(result.get("outcome", "")),
			"expected_outcome": str(result.get("expected_outcome", "")),
			"enemy_hp": int(result.get("enemy_hp", -1)),
			"ally_hp": result.get("ally_hp", []),
			"reward": result.get("reward", {}),
			"reward_taken": bool(result.get("reward_taken", false)),
		}
	)


# --- Save compatibility -------------------------------------------------

func _new_store(profile: String = "parity") -> RpgSaveStore:
	var backend := SaveStoreScript.MemoryBackend.new()
	var store := SaveStoreScript.new("user://phase13_parity", backend)
	store.set_profile(profile)
	return store


func _job_v2_input(codec: Dictionary) -> String:
	if ClassDB.class_exists("VvRunParity"):
		return ClassDB.class_call_static("VvRunParity", "job_v2_input", codec)
	return _gd_job_v2_input(codec)


func _gd_job_v2_input(codec: Dictionary) -> String:
	var cases: Array = codec.get("job_progress", {}).get("cases", [])
	for entry in cases:
		if str(entry.get("id", "")) == "v2-valid":
			return str(entry.get("input", ""))
	return ""


func _test_save_compatibility(catalog: RpgCatalog, codec: Dictionary) -> void:
	var stage_cases: Array = codec.get("stage_state", {}).get("cases", [])
	var source: Dictionary = stage_cases[1] if stage_cases.size() > 1 else {}
	var legacy_stage := str(source.get("input", ""))
	var legacy_map := int(source.get("map", 1))
	var expected_encoded := str(source.get("expected_encoded", ""))
	var job_v2 := _job_v2_input(codec)

	# P13-SAVE-01: v1 strings import into the v2 envelope, persist and reload
	# with the exact same stage_state, position and job progress.
	var store := _new_store()
	var session := SessionScript.new(catalog, store)
	var imported := session.import_legacy(legacy_stage, legacy_map, job_v2)
	session.position = Vector2(161.5, 4998.0)
	session.spotted_count = 2
	var saved := session.save_slot(1)
	var reloaded := SessionScript.new(catalog, store)
	var loaded := reloaded.load_slot(1)
	var problems: Array = []
	if not bool(imported.get("ok", false)):
		problems.append("import failed: " + str(imported.get("reason", "")))
	if not bool(imported.get("job_imported", false)):
		problems.append("job progress not imported: " + str(imported.get("job_reason", "")))
	if not bool(saved.get("ok", false)):
		problems.append("save failed: " + str(saved.get("reason", "")))
	if not bool(loaded.get("ok", false)):
		problems.append("load failed: " + str(loaded.get("reason", "")))
	else:
		if reloaded.stage.encode() != expected_encoded:
			problems.append("stage_state %s != %s" % [reloaded.stage.encode(), expected_encoded])
		if reloaded.position != Vector2(161.5, 4998.0):
			problems.append("position %s not restored" % str(reloaded.position))
		if reloaded.spotted_count != 2:
			problems.append("spotted_count not restored")
		if reloaded.legacy_raw != legacy_stage:
			problems.append("legacy_raw not preserved")
		# job_v2 is the raw legacy JSON; compare parsed contents.
		var got: Variant = JSON.parse_string(reloaded.party.jobs.encode())
		var want: Variant = JSON.parse_string(job_v2)
		if got != want:
			problems.append("job progress %s != %s" % [str(got), str(want)])
	_check("P13-SAVE-01", problems.is_empty(), "legacy v1 stage+jobs import, v2 slot save and reload restore the exact state", {"problems": problems})

	# P13-SAVE-02: the old raw string survives later saves and stale writes
	# are rejected by the revision guard.
	problems = []
	# inventory.coins is the authoritative source at the save edge.
	reloaded.inventory.coins = 77
	var resaved := reloaded.save_slot(1)
	if not bool(resaved.get("ok", false)):
		problems.append("second save failed: " + str(resaved.get("reason", "")))
	var stale_envelope := SaveProfileScript.build_slot("parity", 1, 1, reloaded.stage, reloaded.position)
	var stale_write := store.write_slot(1, stale_envelope, 0)
	if bool(stale_write.get("ok", true)):
		problems.append("stale expected_revision was accepted")
	var same_revision := SaveProfileScript.build_slot("parity", 1, int(resaved.get("revision", 1)), reloaded.stage, reloaded.position)
	var duplicate_write := store.write_slot(1, same_revision)
	if bool(duplicate_write.get("ok", true)):
		problems.append("non-increasing revision was accepted")
	var after := SessionScript.new(catalog, store)
	var after_load := after.load_slot(1)
	if not bool(after_load.get("ok", false)):
		problems.append("reload after resave failed")
	elif after.stage.coins != 77:
		problems.append("coins %d != 77" % after.stage.coins)
	elif after.legacy_raw != legacy_stage:
		problems.append("legacy_raw lost after resave")
	_check("P13-SAVE-02", problems.is_empty(), "legacy_raw survives resave; stale/duplicate revisions are rejected and new data loads", {"problems": problems})

	# P13-SAVE-03: slots and profiles are isolated.
	problems = []
	var slot_one_before: Variant = (store.backend as Variant).read_text(store.slot_path(1))
	var other_stage := StageScript.new(catalog)
	other_stage.coins = 3
	var slot_two := SaveProfileScript.build_slot("parity", 2, 1, other_stage)
	var wrote_two := store.write_slot(2, slot_two)
	var slot_one_after: Variant = (store.backend as Variant).read_text(store.slot_path(1))
	if not bool(wrote_two.get("ok", false)):
		problems.append("slot 2 write failed")
	if slot_one_before != slot_one_after:
		problems.append("writing slot 2 changed slot 1")
	store.set_profile("profil-lain")
	if bool(store.read_slot(1).get("ok", true)):
		problems.append("other profile can read slot 1")
	store.set_profile("parity")
	if not bool(store.read_slot(1).get("ok", false)):
		problems.append("original profile lost slot 1")
	_check("P13-SAVE-03", problems.is_empty(), "slot 1/2 and two profiles stay isolated", {"problems": problems})

	# P13-SAVE-04: corrupt, unknown-version and credential-bearing envelopes
	# are rejected without hiding or destroying valid data.
	problems = []
	(store.backend as Variant).write_text(store.slot_path(3), "{rusak")
	var corrupt := store.read_slot(3)
	if bool(corrupt.get("ok", true)):
		problems.append("corrupt slot accepted")
	var summaries := store.slot_summaries()
	var corrupt_row: Dictionary = summaries[2] if summaries.size() > 2 else {}
	if bool(corrupt_row.get("ok", true)) or not bool(corrupt_row.get("exists", false)):
		problems.append("corrupt slot not reported honestly")
	var valid_envelope := SaveProfileScript.build_slot("parity", 1, 99, other_stage)
	var unknown := valid_envelope.duplicate(true)
	unknown["version"] = 99
	if bool(SaveProfileScript.validate_slot(unknown).get("ok", true)):
		problems.append("unknown version accepted")
	var leaky := valid_envelope.duplicate(true)
	leaky["password"] = "tidak-boleh"
	if bool(SaveProfileScript.validate_slot(leaky).get("ok", true)):
		problems.append("credential key accepted")
	if bool(store.read_slot(1).get("ok", false)) == false:
		problems.append("valid slot 1 damaged by rejected envelopes")
	_check("P13-SAVE-04", problems.is_empty(), "corrupt slot is reported; unknown version and credential envelopes are rejected", {"problems": problems})

	# P13-SAVE-05: job-progress v1/v2 import and bad payload isolation.
	problems = []
	var fresh_stage := str(codec.get("stage_state", {}).get("fresh_value_at_spawn", ""))
	var v1_jobs := "[[1,0,0,0],[0,0,0,0],[0,0,0,0],[0,0,0,0]]"
	var v1_import := SaveProfileScript.import_legacy(catalog, fresh_stage, 0, v1_jobs)
	if not bool(v1_import.get("job_result", {}).get("ok", false)):
		problems.append("v1 job array rejected")
	else:
		var parsed: Dictionary = JSON.parse_string((v1_import.get("job_progress") as RpgJobProgress).encode())
		if int(parsed["jp"][0][0]) != 1 or int(parsed["learned"][0][0]) != 0:
			problems.append("v1 job array did not import as v2 with zero learned")
	var v2_import := SaveProfileScript.import_legacy(catalog, fresh_stage, 0, job_v2)
	if not bool(v2_import.get("job_result", {}).get("ok", false)):
		problems.append("v2 job payload rejected")
	else:
		var parsed_v2: Variant = JSON.parse_string((v2_import.get("job_progress") as RpgJobProgress).encode())
		var wanted_v2: Variant = JSON.parse_string(job_v2)
		if parsed_v2 != wanted_v2:
			problems.append("v2 job payload changed on import")
	var bad_import := SaveProfileScript.import_legacy(catalog, fresh_stage, 0, "{bukan json")
	if not bool(bad_import.get("ok", false)):
		problems.append("bad job payload discarded the good stage")
	if bool(bad_import.get("job_result", {}).get("ok", true)):
		problems.append("bad job payload accepted")
	if str((bad_import.get("legacy_raw", {}) as Dictionary).get("job_progress", "")) != "{bukan json":
		problems.append("bad job raw not preserved verbatim")
	if bool(JobScript.new(catalog).decode(job_v2, true).get("ok", true)):
		problems.append("job restore accepted during battle")
	_check("P13-SAVE-05", problems.is_empty(), "job v1/v2 import exact, bad payload preserved raw and rejected during battle", {"problems": problems})


# --- Critical path ------------------------------------------------------

func _test_critical_path(catalog: RpgCatalog) -> void:
	var quests: Dictionary = _load_json(QUESTS_PATH) as Dictionary
	var main: Dictionary = quests.get("main_quest", {})
	var stages: Array = main.get("stages", [])
	var defs := WorldDefsScript.new()
	var problems: Array = []
	# stages is priority order (ending first, default last); build the ladder
	# bottom-up so each rung has the cumulative flag mask.
	var ladder: Array = []
	var mask := 0
	for i in range(stages.size() - 1, -1, -1):
		var entry: Dictionary = stages[i]
		var flag_name: Variant = entry.get("flag")
		if flag_name != null:
			mask |= catalog.flag_bit(str(flag_name))
		ladder.append({"mask": mask, "text": str(entry.get("text", "")), "flag": flag_name})
	ladder.reverse()
	if ladder.size() != 4:
		problems.append("expected 4 main-quest rungs, got %d" % ladder.size())
	for rung in ladder:
		var text := defs.main_quest_text(int(rung["mask"]))
		if text != str(rung["text"]):
			problems.append("flags %d -> '%s' != '%s'" % [int(rung["mask"]), text, str(rung["text"])])
	# Save/load every rung: the objective and flags must survive a v2 round trip.
	var store := _new_store("kritikal")
	var session := SessionScript.new(catalog, store)
	for index in ladder.size():
		var rung: Dictionary = ladder[index]
		session.stage.flags = int(rung["mask"])
		session.stage.set_map(index % 8)
		session.position = Vector2(32.0 + index * 16.0, 112.0)
		var saved := session.save_slot(1)
		if not bool(saved.get("ok", false)):
			problems.append("rung %d save failed: %s" % [index, str(saved.get("reason", ""))])
			break
		var next := SessionScript.new(catalog, store)
		var loaded := next.load_slot(1)
		if not bool(loaded.get("ok", false)):
			problems.append("rung %d load failed: %s" % [index, str(loaded.get("reason", ""))])
			break
		if next.stage.flags != int(rung["mask"]):
			problems.append("rung %d flags %d != %d" % [index, next.stage.flags, int(rung["mask"])])
		if defs.main_quest_text(next.stage.flags) != str(rung["text"]):
			problems.append("rung %d objective changed after reload" % index)
		if next.position != Vector2(32.0 + index * 16.0, 112.0):
			problems.append("rung %d position changed after reload" % index)
		session = next
	_check(
		"P13-CRIT-01",
		problems.is_empty(),
		"main quest ladder (%d rungs) matches the legacy text and survives save/load at every checkpoint" % ladder.size(),
		{"rungs": ladder.size(), "problems": problems}
	)

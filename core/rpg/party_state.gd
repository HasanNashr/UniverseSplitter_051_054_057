class_name RpgParty
extends RefCounted
## Party, jobs, equipment and talisman state. Combat/progression rules are
## the only authority for mutation; previews never touch the stored values.
## effective atk = base atk + equipment atk (same for def), per progression.json.
##
## Port ke Rust (gdext): VvPartyState memegang hp/equipped/talisman/secondary
## dan aturan stats, equipment, talisman serta HP. Field GDScript tetap
## sumber data yang terlihat oleh pemanggil (dites langsung), jadi shim
## menyinkronkan sebelum tiap panggilan dan menarik hasil mutasi kembali.
## RpgJobProgress belum di-port, sehingga metode yang bergantung padanya
## (learn_skill, mastered_skills, skill_list, grant_battle_jp) tetap GDScript.

const NO_JOB := 255
const RustBridge = preload("res://core/rust_bridge.gd")

var catalog: RpgCatalog
var hp: Array[int] = []
var equipped: Array[int] = []
var talisman := 0
var secondary: Array[int] = []
var jobs: RpgJobProgress
var in_battle := false

var _rust: Object = null
var _synced_catalog: RpgCatalog = null


func _init(p_catalog: RpgCatalog = null) -> void:
	catalog = p_catalog
	jobs = RpgJobProgress.new(catalog)
	if ClassDB.class_exists("VvPartyState"):
		_rust = ClassDB.class_call_static("VvPartyState", "create")
	reset()


func reset() -> void:
	if _rust != null:
		_sync()
		_rust.call("reset")
		_pull()
		jobs.reset()
		return
	hp.clear()
	equipped.clear()
	secondary.clear()
	for i in _ally_count():
		var ally := catalog.ally(i) if catalog != null else {}
		var stats: Dictionary = ally.get("base_stats", {})
		hp.append(maxi(1, int(stats.get("max_hp", 1))))
		equipped.append(0)
		secondary.append(NO_JOB)
	talisman = 0
	jobs.reset()


# --- Stats -------------------------------------------------------------

func _ally_count() -> int:
	return catalog.ally_count() if catalog != null else 0


func max_hp(ally: int) -> int:
	if _rust != null:
		_sync()
		return _rust.call("max_hp", ally)
	return _gd_max_hp(ally)


func base_atk(ally: int) -> int:
	if _rust != null:
		_sync()
		return _rust.call("base_atk", ally)
	return _gd_base_atk(ally)


func base_def(ally: int) -> int:
	if _rust != null:
		_sync()
		return _rust.call("base_def", ally)
	return _gd_base_def(ally)


func base_speed(ally: int) -> float:
	if _rust != null:
		_sync()
		return _rust.call("base_speed", ally)
	return _gd_base_speed(ally)


func primary_job(ally: int) -> int:
	if _rust != null:
		_sync()
		return _rust.call("primary_job", ally)
	return _gd_primary_job(ally)


func effective_stats(ally: int) -> Dictionary:
	if _rust != null:
		_sync()
		return _rust.call("effective_stats", ally)
	return _gd_effective_stats(ally)


func _equipment_atk(index: int) -> int:
	if _rust != null:
		_sync()
		return _rust.call("equipment_atk", index)
	return _gd_equipment_atk(index)


func _equipment_def(index: int) -> int:
	if _rust != null:
		_sync()
		return _rust.call("equipment_def", index)
	return _gd_equipment_def(index)


func most_injured() -> int:
	if _rust != null:
		_sync()
		return _rust.call("most_injured")
	return _gd_most_injured()


func heal(ally: int, amount: int) -> Dictionary:
	if _rust != null:
		_sync()
		var out: Dictionary = _rust.call("heal", ally, amount)
		_pull()
		return out
	return _gd_heal(ally, amount)


func damage(ally: int, amount: int) -> void:
	if _rust != null:
		_sync()
		_rust.call("damage", ally, amount)
		_pull()
		return
	_gd_damage(ally, amount)


# --- Equipment ---------------------------------------------------------

func equipment_preview(ally: int, candidate: int) -> Dictionary:
	if _rust != null:
		_sync()
		return _rust.call("equipment_preview", ally, candidate)
	return _gd_equipment_preview(ally, candidate)


func equipment_reason(ally: int, candidate: int) -> String:
	if _rust != null:
		_sync()
		return _rust.call("equipment_reason", ally, candidate)
	return _gd_equipment_reason(ally, candidate)


func equip(ally: int, candidate: int) -> Dictionary:
	if _rust != null:
		_sync()
		var out: Dictionary = _rust.call("equip", ally, candidate)
		_pull()
		return out
	return _gd_equip(ally, candidate)


func talisman_preview(candidate: int) -> Dictionary:
	if _rust != null:
		_sync()
		return _rust.call("talisman_preview", candidate)
	return _gd_talisman_preview(candidate)


func talisman_reason(candidate: int) -> String:
	if _rust != null:
		_sync()
		return _rust.call("talisman_reason", candidate)
	return _gd_talisman_reason(candidate)


func set_talisman(candidate: int) -> Dictionary:
	if _rust != null:
		_sync()
		var out: Dictionary = _rust.call("set_talisman", candidate)
		_pull()
		return out
	return _gd_set_talisman(candidate)


# --- Jobs and skills ---------------------------------------------------

func secondary_options(ally: int) -> Array:
	if _rust != null:
		_sync()
		return _rust.call("secondary_options", ally)
	return _gd_secondary_options(ally)


func set_secondary(ally: int, job: int) -> Dictionary:
	if _rust != null:
		_sync()
		var out: Dictionary = _rust.call("set_secondary", ally, job)
		_pull()
		return out
	return _gd_set_secondary(ally, job)


func accessible_jobs(ally: int) -> Array:
	if _rust != null:
		_sync()
		return _rust.call("accessible_jobs", ally)
	return _gd_accessible_jobs(ally)


## Catatan port: jobs (RpgJobProgress) belum punya kelas Rust, jadi metode di
## bawah ini sengaja tetap memakai implementasi GDScript asli.
func learn_skill(ally: int, job: int, tree_index: int) -> Dictionary:
	if ally < 0 or ally >= hp.size():
		return RpgResult.fail("Anggota tidak dikenal.")
	if not accessible_jobs(ally).has(job):
		return RpgResult.fail("Job ini bukan job utama atau sekunder %s." % _ally_name(ally))
	return jobs.learn(ally, job, tree_index)


func mastered_skills(ally: int) -> Array[String]:
	var out: Array[String] = []
	if catalog == null:
		return out
	for job in catalog.job_count():
		if jobs.is_mastered(ally, job):
			var skill_id := catalog.mastery_skill_for(job)
			if skill_id != "" and not out.has(skill_id):
				out.append(skill_id)
	return out


## Every skill the ally can actually bring: primary job basics, every learned
## tree skill and mastery skills (derived, so a reward can never duplicate).
func skill_list(ally: int) -> Array[String]:
	var out: Array[String] = []
	if catalog == null:
		return out
	var primary := primary_job(ally)
	for stable_id in catalog.job(primary).get("skill_ids", []):
		_append_unique(out, str(stable_id))
	for job in catalog.job_count():
		if ally >= jobs.learned.size() or job >= (jobs.learned[ally] as Array).size():
			continue
		var mask := int(jobs.learned[ally][job])
		var tree := catalog.job_tree(job)
		for i in tree.size():
			if mask & (1 << i) != 0:
				_append_unique(out, str(tree[i].get("skill_id", "")))
	for stable_id in mastered_skills(ally):
		_append_unique(out, stable_id)
	return out


func _append_unique(list: Array[String], value: String) -> void:
	if value != "" and not list.has(value):
		list.append(value)


func grant_battle_jp() -> Array:
	var results: Array = []
	for ally in _ally_count():
		var secondary_job := int(secondary[ally])
		results.append(jobs.grant_battle_jp(ally, primary_job(ally), secondary_job))
	return results


func _ally_name(ally: int) -> String:
	if catalog == null:
		return "anggota"
	return str(catalog.ally(ally).get("name", "anggota"))


# --- Serialization -----------------------------------------------------

func to_dict() -> Dictionary:
	if _rust != null:
		_sync()
		return _rust.call("to_dict", jobs.to_dict())
	return _gd_to_dict()


func from_dict(data: Dictionary) -> void:
	if _rust != null:
		_sync()
		_rust.call("from_dict", data)
		_pull()
		jobs.from_dict(data.get("job_progress", {}))
		return
	_gd_from_dict(data)


# --- Sinkronisasi Rust ---------------------------------------------------

func _sync() -> void:
	if _rust == null:
		return
	_sync_catalog()
	_rust.call(
		"sync",
		RustBridge.plain(hp),
		RustBridge.plain(equipped),
		talisman,
		RustBridge.plain(secondary),
		in_battle
	)


func _sync_catalog() -> void:
	if catalog == _synced_catalog:
		return
	_synced_catalog = catalog
	if _rust == null:
		return
	var ally_rows: Array = []
	var equipment_rows: Array = []
	var talisman_rows: Array = []
	var job_names: Array = []
	if catalog != null:
		for i in catalog.ally_count():
			ally_rows.append(catalog.ally(i))
		for i in catalog.equipment_count():
			equipment_rows.append(catalog.equipment_entry(i))
		for i in catalog.talisman_count():
			talisman_rows.append(catalog.talisman_entry(i))
		for i in catalog.job_count():
			job_names.append(catalog.job_name(i))
	_rust.call("set_catalog", catalog != null, ally_rows, equipment_rows, talisman_rows, job_names)


func _pull() -> void:
	if _rust == null:
		return
	var state: Dictionary = _rust.call("state")
	_assign_int_array(hp, state.get("hp", []))
	_assign_int_array(equipped, state.get("equipped", []))
	talisman = int(state.get("talisman", talisman))
	_assign_int_array(secondary, state.get("secondary", []))


func _assign_int_array(target: Array[int], source: Variant) -> void:
	var rows: Array = RustBridge.plain(source as Array) if source is Array else []
	target.clear()
	for value in rows:
		target.append(int(value))


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_max_hp(ally: int) -> int:
	if catalog == null:
		return 1
	return maxi(1, int(catalog.ally(ally).get("base_stats", {}).get("max_hp", 1)))


func _gd_base_atk(ally: int) -> int:
	if catalog == null:
		return 0
	return int(catalog.ally(ally).get("base_stats", {}).get("atk", 0))


func _gd_base_def(ally: int) -> int:
	if catalog == null:
		return 0
	return int(catalog.ally(ally).get("base_stats", {}).get("def", 0))


func _gd_base_speed(ally: int) -> float:
	if catalog == null:
		return 0.0
	return float(catalog.ally(ally).get("base_stats", {}).get("speed", 0.0))


func _gd_primary_job(ally: int) -> int:
	if catalog == null:
		return 0
	return int(catalog.ally(ally).get("primary_job", 0))


func _gd_effective_stats(ally: int) -> Dictionary:
	var item := int(equipped[ally]) if ally >= 0 and ally < equipped.size() else 0
	return {
		"atk": base_atk(ally) + _equipment_atk(item),
		"def": base_def(ally) + _equipment_def(item),
		"max_hp": max_hp(ally),
		"speed": base_speed(ally),
	}


func _gd_equipment_atk(index: int) -> int:
	if catalog == null:
		return 0
	return int(catalog.equipment_entry(index).get("atk_bonus", 0))


func _gd_equipment_def(index: int) -> int:
	if catalog == null:
		return 0
	return int(catalog.equipment_entry(index).get("def_bonus", 0))


func _gd_most_injured() -> int:
	var best := -1
	for i in mini(hp.size(), _ally_count()):
		var maximum := max_hp(i)
		if hp[i] <= 0 or hp[i] >= maximum:
			continue
		if best < 0:
			best = i
			continue
		# Same cross-multiplication as the legacy engine: smallest hp/max_hp,
		# ties keep the first (lowest) ally index.
		if hp[i] * max_hp(best) < hp[best] * maximum:
			best = i
	return best


func _gd_heal(ally: int, amount: int) -> Dictionary:
	if ally < 0 or ally >= hp.size():
		return RpgResult.fail("Anggota tidak dikenal.")
	if amount <= 0:
		return RpgResult.fail("Jumlah pemulihan tidak valid.")
	var before := hp[ally]
	hp[ally] = mini(max_hp(ally), hp[ally] + amount)
	return RpgResult.ok({"ally": ally, "before": before, "after": hp[ally], "heal": hp[ally] - before})


func _gd_damage(ally: int, amount: int) -> void:
	if ally < 0 or ally >= hp.size():
		return
	hp[ally] = clampi(hp[ally] - maxi(0, amount), 0, max_hp(ally))


func _gd_equipment_preview(ally: int, candidate: int) -> Dictionary:
	if catalog == null or ally < 0 or ally >= equipped.size():
		return {}
	var current := int(equipped[ally])
	var target := candidate if candidate >= 0 and candidate < catalog.equipment_count() else current
	var now := effective_stats(ally)
	var preview := {
		"atk": base_atk(ally) + _equipment_atk(target),
		"def": base_def(ally) + _equipment_def(target),
		"max_hp": max_hp(ally),
		"speed": base_speed(ally),
	}
	return {
		"current": current,
		"candidate": target,
		"changed": target != current,
		"now": now,
		"preview": preview,
		"delta": {
			"atk": int(preview["atk"]) - int(now["atk"]),
			"def": int(preview["def"]) - int(now["def"]),
			"max_hp": int(preview["max_hp"]) - int(now["max_hp"]),
			"speed": float(preview["speed"]) - float(now["speed"]),
		},
		"item": catalog.equipment_entry(target).get("name", "Perlengkapan %d" % target),
		"reason": equipment_reason(ally, target),
	}


func _gd_equipment_reason(ally: int, candidate: int) -> String:
	if ally < 0 or ally >= equipped.size():
		return "Anggota tidak dikenal."
	if in_battle:
		return "Perlengkapan hanya bisa diganti di luar pertarungan."
	if catalog == null or candidate < 0 or candidate >= catalog.equipment_count():
		return "Perlengkapan tidak dikenal."
	if candidate == int(equipped[ally]):
		return "Sudah terpasang."
	return ""


func _gd_equip(ally: int, candidate: int) -> Dictionary:
	var reason := equipment_reason(ally, candidate)
	if reason != "":
		return RpgResult.fail(reason)
	equipped[ally] = candidate
	return RpgResult.ok({"item": candidate, "stats": effective_stats(ally)})


func _gd_talisman_preview(candidate: int) -> Dictionary:
	if catalog == null:
		return {}
	var target := candidate if candidate >= 0 and candidate < catalog.talisman_count() else talisman
	var entry := catalog.talisman_entry(target)
	return {
		"current": talisman,
		"candidate": target,
		"changed": target != talisman,
		"name": str(entry.get("name", "-")),
		"effect": str(entry.get("effect", "")),
		"reason": talisman_reason(target),
	}


func _gd_talisman_reason(candidate: int) -> String:
	if in_battle:
		return "Talisman hanya bisa diganti di luar pertarungan."
	if catalog == null or candidate < 0 or candidate >= catalog.talisman_count():
		return "Talisman tidak dikenal."
	if candidate == talisman:
		return "Sudah terpasang."
	return ""


func _gd_set_talisman(candidate: int) -> Dictionary:
	var reason := talisman_reason(candidate)
	if reason != "":
		return RpgResult.fail(reason)
	talisman = candidate
	return RpgResult.ok({"talisman": candidate, "name": str(catalog.talisman_entry(candidate).get("name", "-"))})


func _gd_secondary_options(ally: int) -> Array:
	var primary := primary_job(ally)
	var options: Array = []
	for j in (catalog.job_count() if catalog != null else 0):
		options.append({
			"index": j,
			"name": catalog.job_name(j),
			"label": catalog.job_name(j) + (" (utama)" if j == primary else ""),
			"current": int(secondary[ally]) == j,
			"disabled": j == primary,
			"reason": "Job utama tidak bisa dipakai sebagai job sekunder." if j == primary else "",
		})
	options.append({
		"index": NO_JOB,
		"name": "Tidak ada",
		"label": "Tidak ada",
		"current": int(secondary[ally]) == NO_JOB,
		"disabled": false,
		"reason": "",
	})
	return options


func _gd_set_secondary(ally: int, job: int) -> Dictionary:
	if ally < 0 or ally >= secondary.size():
		return RpgResult.fail("Anggota tidak dikenal.")
	if job != NO_JOB and (catalog == null or job < 0 or job >= catalog.job_count()):
		return RpgResult.fail("Job tidak dikenal.")
	if job == primary_job(ally):
		return RpgResult.fail("Job utama tidak bisa dipakai sebagai job sekunder.")
	if job == int(secondary[ally]):
		return RpgResult.fail("Job sekunder tidak berubah.")
	secondary[ally] = job
	return RpgResult.ok({"job": job, "name": catalog.job_name(job) if job != NO_JOB else "Tidak ada"})


func _gd_accessible_jobs(ally: int) -> Array:
	var out: Array = [primary_job(ally)]
	if int(secondary[ally]) != NO_JOB:
		out.append(int(secondary[ally]))
	return out


func _gd_to_dict() -> Dictionary:
	return {
		"hp": hp.duplicate(),
		"equipped": equipped.duplicate(),
		"talisman": talisman,
		"secondary": secondary.duplicate(),
		"job_progress": jobs.to_dict(),
	}


func _gd_from_dict(data: Dictionary) -> void:
	var hp_rows: Array = data.get("hp", [])
	for i in mini(hp_rows.size(), hp.size()):
		hp[i] = clampi(int(hp_rows[i]), 0, max_hp(i))
	var equipped_rows: Array = data.get("equipped", [])
	for i in mini(equipped_rows.size(), equipped.size()):
		equipped[i] = clampi(int(equipped_rows[i]), 0, maxi(0, (catalog.equipment_count() if catalog != null else 1) - 1))
	talisman = clampi(int(data.get("talisman", 0)), 0, maxi(0, (catalog.talisman_count() if catalog != null else 1) - 1))
	var secondary_rows: Array = data.get("secondary", [])
	for i in mini(secondary_rows.size(), secondary.size()):
		secondary[i] = int(secondary_rows[i])
	jobs.from_dict(data.get("job_progress", {}))

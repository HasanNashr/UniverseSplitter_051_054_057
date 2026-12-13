class_name RpgParty
extends RefCounted
## Party, jobs, equipment and talisman state. Combat/progression rules are
## the only authority for mutation; previews never touch the stored values.
## effective atk = base atk + equipment atk (same for def), per progression.json.

const NO_JOB := 255

var catalog: RpgCatalog
var hp: Array[int] = []
var equipped: Array[int] = []
var talisman := 0
var secondary: Array[int] = []
var jobs: RpgJobProgress
var in_battle := false


func _init(p_catalog: RpgCatalog = null) -> void:
	catalog = p_catalog
	jobs = RpgJobProgress.new(catalog)
	reset()


func reset() -> void:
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
	if catalog == null:
		return 1
	return maxi(1, int(catalog.ally(ally).get("base_stats", {}).get("max_hp", 1)))


func base_atk(ally: int) -> int:
	if catalog == null:
		return 0
	return int(catalog.ally(ally).get("base_stats", {}).get("atk", 0))


func base_def(ally: int) -> int:
	if catalog == null:
		return 0
	return int(catalog.ally(ally).get("base_stats", {}).get("def", 0))


func base_speed(ally: int) -> float:
	if catalog == null:
		return 0.0
	return float(catalog.ally(ally).get("base_stats", {}).get("speed", 0.0))


func primary_job(ally: int) -> int:
	if catalog == null:
		return 0
	return int(catalog.ally(ally).get("primary_job", 0))


func effective_stats(ally: int) -> Dictionary:
	var item := int(equipped[ally]) if ally >= 0 and ally < equipped.size() else 0
	return {
		"atk": base_atk(ally) + _equipment_atk(item),
		"def": base_def(ally) + _equipment_def(item),
		"max_hp": max_hp(ally),
		"speed": base_speed(ally),
	}


func _equipment_atk(index: int) -> int:
	if catalog == null:
		return 0
	return int(catalog.equipment_entry(index).get("atk_bonus", 0))


func _equipment_def(index: int) -> int:
	if catalog == null:
		return 0
	return int(catalog.equipment_entry(index).get("def_bonus", 0))


func most_injured() -> int:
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


func heal(ally: int, amount: int) -> Dictionary:
	if ally < 0 or ally >= hp.size():
		return RpgResult.fail("Anggota tidak dikenal.")
	if amount <= 0:
		return RpgResult.fail("Jumlah pemulihan tidak valid.")
	var before := hp[ally]
	hp[ally] = mini(max_hp(ally), hp[ally] + amount)
	return RpgResult.ok({"ally": ally, "before": before, "after": hp[ally], "heal": hp[ally] - before})


func damage(ally: int, amount: int) -> void:
	if ally < 0 or ally >= hp.size():
		return
	hp[ally] = clampi(hp[ally] - maxi(0, amount), 0, max_hp(ally))


# --- Equipment ---------------------------------------------------------

func equipment_preview(ally: int, candidate: int) -> Dictionary:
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


func equipment_reason(ally: int, candidate: int) -> String:
	if ally < 0 or ally >= equipped.size():
		return "Anggota tidak dikenal."
	if in_battle:
		return "Perlengkapan hanya bisa diganti di luar pertarungan."
	if catalog == null or candidate < 0 or candidate >= catalog.equipment_count():
		return "Perlengkapan tidak dikenal."
	if candidate == int(equipped[ally]):
		return "Sudah terpasang."
	return ""


func equip(ally: int, candidate: int) -> Dictionary:
	var reason := equipment_reason(ally, candidate)
	if reason != "":
		return RpgResult.fail(reason)
	equipped[ally] = candidate
	return RpgResult.ok({"item": candidate, "stats": effective_stats(ally)})


func talisman_preview(candidate: int) -> Dictionary:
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


func talisman_reason(candidate: int) -> String:
	if in_battle:
		return "Talisman hanya bisa diganti di luar pertarungan."
	if catalog == null or candidate < 0 or candidate >= catalog.talisman_count():
		return "Talisman tidak dikenal."
	if candidate == talisman:
		return "Sudah terpasang."
	return ""


func set_talisman(candidate: int) -> Dictionary:
	var reason := talisman_reason(candidate)
	if reason != "":
		return RpgResult.fail(reason)
	talisman = candidate
	return RpgResult.ok({"talisman": candidate, "name": str(catalog.talisman_entry(candidate).get("name", "-"))})


# --- Jobs and skills ---------------------------------------------------

func secondary_options(ally: int) -> Array:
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


func set_secondary(ally: int, job: int) -> Dictionary:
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


func accessible_jobs(ally: int) -> Array:
	var out: Array = [primary_job(ally)]
	if int(secondary[ally]) != NO_JOB:
		out.append(int(secondary[ally]))
	return out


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
	return {
		"hp": hp.duplicate(),
		"equipped": equipped.duplicate(),
		"talisman": talisman,
		"secondary": secondary.duplicate(),
		"job_progress": jobs.to_dict(),
	}


func from_dict(data: Dictionary) -> void:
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

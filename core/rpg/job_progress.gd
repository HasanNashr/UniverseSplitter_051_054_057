class_name RpgJobProgress
extends RefCounted
## Job progression exactly as documented by save_codec.json#job_progress and
## progression.json#job_progression:
##   v1 = bare 4x4 JP matrix, v2 = {v:2, jp:4x4, learned:4x4 bitmask}
## JP is never deducted twice: spending is derived from the learned mask.

var catalog: RpgCatalog
var jp: Array = []
var learned: Array = []


func _init(p_catalog: RpgCatalog = null) -> void:
	catalog = p_catalog
	reset()


func reset() -> void:
	jp.clear()
	learned.clear()
	for i in _rows():
		var jp_row: Array = []
		var learned_row: Array = []
		for j in _cols():
			jp_row.append(0)
			learned_row.append(0)
		jp.append(jp_row)
		learned.append(learned_row)


# --- Decode / encode ---------------------------------------------------

func decode(text: String, in_battle: bool = false) -> Dictionary:
	if in_battle:
		return RpgResult.fail("Job progress tidak bisa dipulihkan saat pertarungan.")
	if text == "":
		reset()
		return RpgResult.ok({"version": 1, "reset": true})
	var parser := JSON.new()
	if parser.parse(text) != OK:
		return RpgResult.fail("Job progress bukan JSON yang valid.")
	var data: Variant = parser.data
	var version := 1
	var jp_matrix: Variant
	var learned_matrix: Variant = null
	if data is Array:
		jp_matrix = data
	elif data is Dictionary:
		version = int(data.get("v", 0))
		if version != 2:
			return RpgResult.fail("Versi job progress tidak dikenal (butuh v=2).")
		jp_matrix = data.get("jp")
		learned_matrix = data.get("learned")
	else:
		return RpgResult.fail("Job progress harus array 4x4 atau objek v2.")
	var parsed_jp := _read_matrix(jp_matrix, "JP")
	if parsed_jp.is_empty():
		return RpgResult.fail("Matriks JP harus 4x4 bilangan bulat.")
	for row in parsed_jp:
		for value in row:
			if value < 0 or value > max_jp():
				return RpgResult.fail("JP melebihi batas %d." % max_jp())
	var parsed_learned: Array = []
	if learned_matrix == null:
		if not (data is Array):
			return RpgResult.fail("Matriks learned harus 4x4 bilangan bulat.")
		for i in _rows():
			var zero_row: Array = []
			for j in _cols():
				zero_row.append(0)
			parsed_learned.append(zero_row)
	else:
		parsed_learned = _read_matrix(learned_matrix, "learned")
		if parsed_learned.is_empty():
			return RpgResult.fail("Matriks learned harus 4x4 bilangan bulat.")
	var invalid := _invalid_learned(parsed_learned)
	if invalid != "":
		return RpgResult.fail(invalid)
	for ally in _rows():
		for job in _cols():
			var spent := spent_jp(job, int(parsed_learned[ally][job]))
			if spent > int(parsed_jp[ally][job]):
				return RpgResult.fail("JP terpakai (%d) melebihi JP dimiliki (%d)." % [spent, int(parsed_jp[ally][job])])
	jp = parsed_jp
	learned = parsed_learned
	return RpgResult.ok({"version": version})


func encode() -> String:
	return JSON.stringify({"v": 2, "jp": jp.duplicate(true), "learned": learned.duplicate(true)})


func _read_matrix(value: Variant, label: String) -> Array:
	if not (value is Array):
		return []
	var rows: Array = value
	if rows.size() != _rows():
		return []
	var out: Array = []
	for row in rows:
		if not (row is Array) or (row as Array).size() != _cols():
			return []
		var parsed_row: Array = []
		for cell in row:
			var number: Variant = _as_int(cell)
			if number == null:
				return []
			parsed_row.append(number)
		out.append(parsed_row)
	return out


## Godot's JSON parser may hand back floats for integral numbers; strings,
## booleans and fractions are rejected just like serde would reject them.
static func _as_int(value: Variant) -> Variant:
	if typeof(value) == TYPE_INT:
		return value
	if typeof(value) == TYPE_FLOAT:
		var number := float(value)
		if is_finite(number) and number == floor(number) and absf(number) <= 4294967295.0:
			return int(number)
	return null


func _invalid_learned(mask_matrix: Array) -> String:
	for ally in _rows():
		for job in _cols():
			var mask := int(mask_matrix[ally][job])
			if mask < 0:
				return "Bitmask learned tidak boleh negatif."
			if mask > 4294967295:
				return "Bitmask learned melebihi u32."
			var tree := catalog.job_tree(job) if catalog != null else []
			for bit in 32:
				if mask & (1 << bit) == 0:
					continue
				if bit >= tree.size():
					return "Bit skill %d di luar pohon job %d." % [bit, job]
				var requires: Variant = tree[bit].get("requires")
				if requires != null and mask & (1 << int(requires)) == 0:
					return "Prasyarat skill %s belum dipelajari." % str(tree[bit].get("skill_id", ""))
	return ""


# --- Rules -------------------------------------------------------------

func spent_jp(job_index: int, mask: int) -> int:
	var spent := 0
	var tree := catalog.job_tree(job_index) if catalog != null else []
	for i in tree.size():
		if mask & (1 << i) != 0:
			spent += int(tree[i].get("jp_cost", 0))
	return spent


func available_jp(ally: int, job: int) -> int:
	if not _valid_cell(ally, job):
		return 0
	return maxi(0, int(jp[ally][job]) - spent_jp(job, int(learned[ally][job])))


func level(ally: int, job: int) -> int:
	if not _valid_cell(ally, job):
		return 1
	return 1 + int(jp[ally][job]) / jp_per_level()


func is_mastered(ally: int, job: int) -> bool:
	if not _valid_cell(ally, job):
		return false
	return int(jp[ally][job]) >= mastery_threshold()


func max_jp() -> int:
	return catalog.max_jp() if catalog != null else 12


func jp_per_level() -> int:
	return catalog.jp_per_level() if catalog != null else 4


func mastery_threshold() -> int:
	return catalog.mastery_threshold() if catalog != null else 12


func skill_state(ally: int, job: int, tree_index: int) -> Dictionary:
	if catalog == null:
		return {}
	var entry := catalog.tree_entry(job, tree_index)
	if entry.is_empty() or not _valid_cell(ally, job):
		return {}
	var cost := int(entry.get("jp_cost", 0))
	var requires: Variant = entry.get("requires")
	var mask := int(learned[ally][job])
	var is_learned := mask & (1 << tree_index) != 0
	var prereq_ok := requires == null or mask & (1 << int(requires)) != 0
	var available := available_jp(ally, job)
	var reason := "ok"
	if is_learned:
		reason = "learned"
	elif not prereq_ok:
		reason = "requires"
	elif available < cost:
		reason = "jp"
	var skill := catalog.skill_by_id(str(entry.get("skill_id", "")))
	var requires_name := ""
	if requires != null:
		var required_entry := catalog.tree_entry(job, int(requires))
		requires_name = str(catalog.skill_by_id(str(required_entry.get("skill_id", ""))).get("name", ""))
	return {
		"tree_index": tree_index,
		"cost": cost,
		"requires": requires,
		"requires_name": requires_name,
		"learned": is_learned,
		"available": reason == "ok",
		"reason": reason,
		"skill": skill,
		"name": str(skill.get("name", entry.get("skill_id", "Skill"))),
		"kind": str(skill.get("kind", "")),
		"power": int(skill.get("power", 0)),
		"ap_cost": int(skill.get("ap_cost", 0)),
	}


func learn(ally: int, job: int, tree_index: int) -> Dictionary:
	var state := skill_state(ally, job, tree_index)
	if state.is_empty():
		return RpgResult.fail("Skill tidak dikenal.")
	if bool(state["learned"]):
		return RpgResult.fail("Sudah dipelajari.")
	if str(state["reason"]) == "requires":
		return RpgResult.fail("Terkunci: butuh %s." % str(state["requires_name"]) if str(state["requires_name"]) != "" else "Terkunci: prasyarat belum dipelajari.")
	if str(state["reason"]) == "jp":
		return RpgResult.fail("JP kurang: butuh %d JP." % int(state["cost"]))
	learned[ally][job] = int(learned[ally][job]) | (1 << tree_index)
	return RpgResult.ok({
		"name": state["name"],
		"cost": int(state["cost"]),
		"remaining": available_jp(ally, job),
	})


## Battle victory: +2 JP primary, +1 JP secondary, capped like the legacy
## engine. Returns what actually changed so the caller can report it once.
func grant_battle_jp(ally: int, primary_job: int, secondary_job: int) -> Dictionary:
	if not _valid_cell(ally, primary_job):
		return RpgResult.fail("Job utama tidak valid.")
	var cap := max_jp()
	var before_primary := int(jp[ally][primary_job])
	jp[ally][primary_job] = mini(cap, before_primary + _battle_primary())
	var gained_secondary := 0
	if secondary_job >= 0 and secondary_job < _cols() and secondary_job != primary_job:
		var before_secondary := int(jp[ally][secondary_job])
		jp[ally][secondary_job] = mini(cap, before_secondary + _battle_secondary())
		gained_secondary = int(jp[ally][secondary_job]) - before_secondary
	return RpgResult.ok({
		"primary_gain": int(jp[ally][primary_job]) - before_primary,
		"secondary_gain": gained_secondary,
		"capped": int(jp[ally][primary_job]) >= cap,
	})


func _battle_primary() -> int:
	return catalog.battle_jp_primary() if catalog != null else 2


func _battle_secondary() -> int:
	return catalog.battle_jp_secondary() if catalog != null else 1


# --- Serialization -----------------------------------------------------

func to_dict() -> Dictionary:
	return {"jp": jp.duplicate(true), "learned": learned.duplicate(true)}


func from_dict(data: Dictionary) -> void:
	reset()
	var jp_rows: Array = data.get("jp", [])
	for i in mini(jp_rows.size(), jp.size()):
		for j in mini((jp_rows[i] as Array).size(), (jp[i] as Array).size()):
			jp[i][j] = clampi(int(jp_rows[i][j]), 0, max_jp())
	var learned_rows: Array = data.get("learned", [])
	for i in mini(learned_rows.size(), learned.size()):
		for j in mini((learned_rows[i] as Array).size(), (learned[i] as Array).size()):
			learned[i][j] = int(learned_rows[i][j])


# --- Shape helpers -----------------------------------------------------

func _rows() -> int:
	return catalog.ally_count() if catalog != null and catalog.ally_count() > 0 else 4


func _cols() -> int:
	return catalog.job_count() if catalog != null and catalog.job_count() > 0 else 4


func _valid_cell(ally: int, job: int) -> bool:
	return ally >= 0 and ally < jp.size() and job >= 0 and job < (jp[ally] as Array).size()

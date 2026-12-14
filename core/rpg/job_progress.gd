class_name RpgJobProgress
extends RefCounted
## Job progression exactly as documented by save_codec.json#job_progress and
## progression.json#job_progression:
##   v1 = bare 4x4 JP matrix, v2 = {v:2, jp:4x4, learned:4x4 bitmask}
## JP is never deducted twice: spending is derived from the learned mask.
##
## Port ke Rust (gdext): VvJobProgress memegang matriks jp/learned dan seluruh
## aturan decode/encode/skill. Field GDScript tetap sumber data yang terlihat
## oleh pemanggil (dites langsung), jadi shim menyinkronkan sebelum tiap
## panggilan dan menarik hasil mutasi kembali. Definisi katalog dikirim lewat
## set_catalog. Bila ekstensi tidak dimuat, metode jatuh ke implementasi
## GDScript asli (_gd).

const RustBridge = preload("res://core/rust_bridge.gd")

var catalog: RpgCatalog
var jp: Array = []
var learned: Array = []

var _rust: Object = null
var _synced_catalog: RpgCatalog = null


func _init(p_catalog: RpgCatalog = null) -> void:
	catalog = p_catalog
	if ClassDB.class_exists("VvJobProgress"):
		_rust = ClassDB.class_call_static("VvJobProgress", "create")
	_sync_catalog()
	reset()


func reset() -> void:
	if _rust != null:
		_rust.call("reset")
		_pull()
		return
	_gd_reset()


# --- Decode / encode ---------------------------------------------------

func decode(text: String, in_battle: bool = false) -> Dictionary:
	if _rust != null:
		_sync()
		var out: Dictionary = _rust.call("decode", text, in_battle)
		_pull()
		return out
	return _gd_decode(text, in_battle)


func encode() -> String:
	if _rust != null:
		_sync()
		return str(_rust.call("encode"))
	return _gd_encode()


# --- Rules -------------------------------------------------------------

func spent_jp(job_index: int, mask: int) -> int:
	if _rust != null:
		_sync()
		return int(_rust.call("spent_jp", job_index, mask))
	return _gd_spent_jp(job_index, mask)


func available_jp(ally: int, job: int) -> int:
	if _rust != null:
		_sync()
		return int(_rust.call("available_jp", ally, job))
	return _gd_available_jp(ally, job)


func level(ally: int, job: int) -> int:
	if _rust != null:
		_sync()
		return int(_rust.call("level", ally, job))
	return _gd_level(ally, job)


func is_mastered(ally: int, job: int) -> bool:
	if _rust != null:
		_sync()
		return bool(_rust.call("is_mastered", ally, job))
	return _gd_is_mastered(ally, job)


func max_jp() -> int:
	if _rust != null:
		_sync()
		return int(_rust.call("max_jp"))
	return _gd_max_jp()


func jp_per_level() -> int:
	if _rust != null:
		_sync()
		return int(_rust.call("jp_per_level"))
	return _gd_jp_per_level()


func mastery_threshold() -> int:
	if _rust != null:
		_sync()
		return int(_rust.call("mastery_threshold"))
	return _gd_mastery_threshold()


func skill_state(ally: int, job: int, tree_index: int) -> Dictionary:
	if _rust != null:
		_sync()
		return _rust.call("skill_state", ally, job, tree_index)
	return _gd_skill_state(ally, job, tree_index)


func learn(ally: int, job: int, tree_index: int) -> Dictionary:
	if _rust != null:
		_sync()
		var out: Dictionary = _rust.call("learn", ally, job, tree_index)
		_pull()
		return out
	return _gd_learn(ally, job, tree_index)


## Battle victory: +2 JP primary, +1 JP secondary, capped like the legacy
## engine. Returns what actually changed so the caller can report it once.
func grant_battle_jp(ally: int, primary_job: int, secondary_job: int) -> Dictionary:
	if _rust != null:
		_sync()
		var out: Dictionary = _rust.call("grant_battle_jp", ally, primary_job, secondary_job)
		_pull()
		return out
	return _gd_grant_battle_jp(ally, primary_job, secondary_job)


# --- Serialization -----------------------------------------------------

func to_dict() -> Dictionary:
	if _rust != null:
		_sync()
		return _rust.call("to_dict")
	return _gd_to_dict()


func from_dict(data: Dictionary) -> void:
	if _rust != null:
		_sync()
		_rust.call("from_dict", data)
		_pull()
		return
	_gd_from_dict(data)


# --- Sinkronisasi Rust ---------------------------------------------------

func _sync() -> void:
	if _rust == null:
		return
	_sync_catalog()
	_rust.call("sync", RustBridge.plain(jp), RustBridge.plain(learned))


func _sync_catalog() -> void:
	if catalog == _synced_catalog:
		return
	_synced_catalog = catalog
	if _rust == null:
		return
	var ally_count := 0
	var job_count := 0
	var job_trees: Array = []
	var skills: Array = []
	var max_jp_value := 12
	var jp_per_level_value := 4
	var mastery_threshold_value := 12
	var battle_primary := 2
	var battle_secondary := 1
	if catalog != null:
		ally_count = catalog.ally_count()
		job_count = catalog.job_count()
		for job in job_count:
			job_trees.append(catalog.job_tree(job))
		skills = catalog.skills
		max_jp_value = catalog.max_jp()
		jp_per_level_value = catalog.jp_per_level()
		mastery_threshold_value = catalog.mastery_threshold()
		battle_primary = catalog.battle_jp_primary()
		battle_secondary = catalog.battle_jp_secondary()
	_rust.call(
		"set_catalog",
		catalog != null,
		ally_count,
		job_count,
		job_trees,
		skills,
		max_jp_value,
		jp_per_level_value,
		mastery_threshold_value,
		battle_primary,
		battle_secondary
	)


func _pull() -> void:
	if _rust == null:
		return
	var state: Dictionary = _rust.call("state")
	var jp_rows: Variant = state.get("jp")
	if jp_rows is Array:
		jp = (jp_rows as Array).duplicate(true)
	var learned_rows: Variant = state.get("learned")
	if learned_rows is Array:
		learned = (learned_rows as Array).duplicate(true)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_reset() -> void:
	jp.clear()
	learned.clear()
	for i in _gd_rows():
		var jp_row: Array = []
		var learned_row: Array = []
		for j in _gd_cols():
			jp_row.append(0)
			learned_row.append(0)
		jp.append(jp_row)
		learned.append(learned_row)


func _gd_decode(text: String, in_battle: bool = false) -> Dictionary:
	if in_battle:
		return RpgResult.fail("Job progress tidak bisa dipulihkan saat pertarungan.")
	if text == "":
		_gd_reset()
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
	var parsed_jp := _gd_read_matrix(jp_matrix, "JP")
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
		for i in _gd_rows():
			var zero_row: Array = []
			for j in _gd_cols():
				zero_row.append(0)
			parsed_learned.append(zero_row)
	else:
		parsed_learned = _gd_read_matrix(learned_matrix, "learned")
		if parsed_learned.is_empty():
			return RpgResult.fail("Matriks learned harus 4x4 bilangan bulat.")
	var invalid := _gd_invalid_learned(parsed_learned)
	if invalid != "":
		return RpgResult.fail(invalid)
	for ally in _gd_rows():
		for job in _gd_cols():
			var spent := _gd_spent_jp(job, int(parsed_learned[ally][job]))
			if spent > int(parsed_jp[ally][job]):
				return RpgResult.fail("JP terpakai (%d) melebihi JP dimiliki (%d)." % [spent, int(parsed_jp[ally][job])])
	jp = parsed_jp
	learned = parsed_learned
	return RpgResult.ok({"version": version})


func _gd_encode() -> String:
	return JSON.stringify({"v": 2, "jp": jp.duplicate(true), "learned": learned.duplicate(true)})


func _gd_read_matrix(value: Variant, label: String) -> Array:
	if not (value is Array):
		return []
	var rows: Array = value
	if rows.size() != _gd_rows():
		return []
	var out: Array = []
	for row in rows:
		if not (row is Array) or (row as Array).size() != _gd_cols():
			return []
		var parsed_row: Array = []
		for cell in row:
			var number: Variant = _gd_as_int(cell)
			if number == null:
				return []
			parsed_row.append(number)
		out.append(parsed_row)
	return out


## Godot's JSON parser may hand back floats for integral numbers; strings,
## booleans and fractions are rejected just like serde would reject them.
static func _gd_as_int(value: Variant) -> Variant:
	if typeof(value) == TYPE_INT:
		return value
	if typeof(value) == TYPE_FLOAT:
		var number := float(value)
		if is_finite(number) and number == floor(number) and absf(number) <= 4294967295.0:
			return int(number)
	return null


func _gd_invalid_learned(mask_matrix: Array) -> String:
	for ally in _gd_rows():
		for job in _gd_cols():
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


func _gd_spent_jp(job_index: int, mask: int) -> int:
	var spent := 0
	var tree := catalog.job_tree(job_index) if catalog != null else []
	for i in tree.size():
		if mask & (1 << i) != 0:
			spent += int(tree[i].get("jp_cost", 0))
	return spent


func _gd_available_jp(ally: int, job: int) -> int:
	if not _gd_valid_cell(ally, job):
		return 0
	return maxi(0, int(jp[ally][job]) - _gd_spent_jp(job, int(learned[ally][job])))


func _gd_level(ally: int, job: int) -> int:
	if not _gd_valid_cell(ally, job):
		return 1
	return 1 + int(jp[ally][job]) / jp_per_level()


func _gd_is_mastered(ally: int, job: int) -> bool:
	if not _gd_valid_cell(ally, job):
		return false
	return int(jp[ally][job]) >= mastery_threshold()


func _gd_max_jp() -> int:
	return catalog.max_jp() if catalog != null else 12


func _gd_jp_per_level() -> int:
	return catalog.jp_per_level() if catalog != null else 4


func _gd_mastery_threshold() -> int:
	return catalog.mastery_threshold() if catalog != null else 12


func _gd_skill_state(ally: int, job: int, tree_index: int) -> Dictionary:
	if catalog == null:
		return {}
	var entry := catalog.tree_entry(job, tree_index)
	if entry.is_empty() or not _gd_valid_cell(ally, job):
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


func _gd_learn(ally: int, job: int, tree_index: int) -> Dictionary:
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


func _gd_grant_battle_jp(ally: int, primary_job: int, secondary_job: int) -> Dictionary:
	if not _gd_valid_cell(ally, primary_job):
		return RpgResult.fail("Job utama tidak valid.")
	var cap := max_jp()
	var before_primary := int(jp[ally][primary_job])
	jp[ally][primary_job] = mini(cap, before_primary + _gd_battle_primary())
	var gained_secondary := 0
	if secondary_job >= 0 and secondary_job < _gd_cols() and secondary_job != primary_job:
		var before_secondary := int(jp[ally][secondary_job])
		jp[ally][secondary_job] = mini(cap, before_secondary + _gd_battle_secondary())
		gained_secondary = int(jp[ally][secondary_job]) - before_secondary
	return RpgResult.ok({
		"primary_gain": int(jp[ally][primary_job]) - before_primary,
		"secondary_gain": gained_secondary,
		"capped": int(jp[ally][primary_job]) >= cap,
	})


func _gd_battle_primary() -> int:
	return catalog.battle_jp_primary() if catalog != null else 2


func _gd_battle_secondary() -> int:
	return catalog.battle_jp_secondary() if catalog != null else 1


func _gd_to_dict() -> Dictionary:
	return {"jp": jp.duplicate(true), "learned": learned.duplicate(true)}


func _gd_from_dict(data: Dictionary) -> void:
	_gd_reset()
	var jp_rows: Array = data.get("jp", [])
	for i in mini(jp_rows.size(), jp.size()):
		for j in mini((jp_rows[i] as Array).size(), (jp[i] as Array).size()):
			jp[i][j] = clampi(int(jp_rows[i][j]), 0, max_jp())
	var learned_rows: Array = data.get("learned", [])
	for i in mini(learned_rows.size(), learned.size()):
		for j in mini((learned_rows[i] as Array).size(), (learned[i] as Array).size()):
			learned[i][j] = int(learned_rows[i][j])


# --- Shape helpers -----------------------------------------------------

func _gd_rows() -> int:
	return catalog.ally_count() if catalog != null and catalog.ally_count() > 0 else 4


func _gd_cols() -> int:
	return catalog.job_count() if catalog != null and catalog.job_count() > 0 else 4


func _gd_valid_cell(ally: int, job: int) -> bool:
	return ally >= 0 and ally < jp.size() and job >= 0 and job < (jp[ally] as Array).size()

class_name VfData
extends RefCounted
## Read-only legacy contract plus the small UI session snapshot Vector Flow
## previews run against. No gameplay rules are re-implemented here: every
## preview number is derived from data/legacy/v1 (party, items, progression,
## quests, maps) using rules documented in those documents.
##
## Session seeds are documented legacy fixtures, not invented values:
##   HP            -> final ally_hp of traces/battle.seed7.json [77,70,120,75]
##   JP / learned  -> accepted save_codec job_progress case "v2-valid"
##   coins/tonics  -> supplies initial (10 coins / 1 tonic)
##
## Port ke Rust (gdext): logika katalog/aturan murni dihitung VvVfData bila
## ekstensi dimuat; jika tidak, metode jatuh ke implementasi GDScript asli
## (_gd_). Dokumen yang dimuat, snapshot sesi dan signal changed tetap di sini.

signal changed

const RustBridge = preload("res://core/rust_bridge.gd")
const LEGACY_DIR := "res://data/legacy/v1/"
const LegacyContent = preload("res://core/data/legacy_content.gd")
const NO_JOB := 255
const JP_PER_LEVEL := 4
const MASTERY_THRESHOLD := 12

static var _shared: VfData = null
static var _hero_textures: Array[Texture2D] = []

var allies: Array = []
var jobs: Array = []
var equipment: Array = []
var talismans: Array = []
var skills: Array = []
var consumables: Array = []
var maps: Array = []
var quests: Dictionary = {}
var progression: Dictionary = {}
var supplies: Dictionary = {}

# Mutable session snapshot (UI-only; persisted through SaveService).
var hp: Array[int] = []
var equipped: Array[int] = []
var talisman := 0
var jp: Array = []
var learned: Array = []
var secondary: Array[int] = []
var coins := 10
var tonics := 1

var selected_ally := 0

var _loaded := false


func select_ally(index: int) -> void:
	var next := clampi(index, 0, maxi(0, allies.size() - 1))
	if next == selected_ally:
		return
	selected_ally = next
	changed.emit()


static func shared() -> VfData:
	if _shared == null:
		_shared = VfData.new()
		_shared.load_legacy()
	return _shared


static func reset_shared() -> void:
	_shared = null


func load_legacy() -> void:
	if _loaded:
		return
	var party := LegacyContent.load_document("party")
	var items := LegacyContent.load_document("items_skills")
	var prog := _load_json("progression.json") as Dictionary
	var quest_doc := LegacyContent.load_document("quests")
	var map_doc := _load_json("maps.json") as Dictionary
	allies = party.get("allies", [])
	jobs = party.get("jobs", [])
	equipment = party.get("equipment", [])
	talismans = party.get("talismans", [])
	skills = items.get("skills", [])
	consumables = items.get("consumables", [])
	quests = quest_doc
	progression = prog
	maps = map_doc.get("maps", [])
	supplies = items.get("supplies_initial", {"coins": 10, "tonics": 1})

	hp.clear()
	equipped.clear()
	secondary.clear()
	jp.clear()
	learned.clear()
	for i in allies.size():
		hp.append(int(allies[i].get("base_stats", {}).get("max_hp", 1)))
		equipped.append(0)
		secondary.append(NO_JOB)
		var job_row: Array = []
		var learned_row: Array = []
		for j in jobs.size():
			job_row.append(0)
			learned_row.append(0)
		jp.append(job_row)
		learned.append(learned_row)
	coins = int(supplies.get("coins", 10))
	tonics = int(supplies.get("tonics", 1))
	_seed_from_legacy_fixtures()
	_loaded = true


func _load_json(file: String) -> Variant:
	var path := LEGACY_DIR + file
	if ResourceLoader.exists(path):
		var resource: Variant = load(path)
		if resource is JSON:
			return (resource as JSON).data
	var handle := FileAccess.open(path, FileAccess.READ)
	if handle == null:
		push_error("VfData: gagal membaca " + path)
		return {}
	var parsed: Variant = JSON.parse_string(handle.get_as_text())
	handle.close()
	return parsed if parsed != null else {}


## Seeds documented legacy fixtures so previews exercise real rules
## (most-injured tonic target, learned/prerequisite JP reasons).
func _seed_from_legacy_fixtures() -> void:
	var trace := _load_json("traces/battle.seed7.json") as Dictionary
	var frames: Array = trace.get("frames", [])
	if not frames.is_empty():
		var last: Array = frames[frames.size() - 1]
		var ally_hp: Array = last[9] if last.size() > 9 else []
		for i in mini(ally_hp.size(), hp.size()):
			hp[i] = clampi(int(ally_hp[i]), 1, ally_max_hp(i))
	# save_codec job_progress accepted case "v2-valid":
	# jp [[5,0,0,0],...] learned [[1,0,0,0],...]  (tree bit 0 costs 5 JP)
	if jp.size() > 0 and jp[0].size() > 0:
		jp[0][0] = 5
		learned[0][0] = 1


# --- Catalog helpers ---------------------------------------------------

func ally_count() -> int:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "ally_count", RustBridge.plain(allies))
	return allies.size()


func ally(index: int) -> Dictionary:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "ally", RustBridge.plain(allies), index)
	return _gd_ally(index)


func ally_name(index: int) -> String:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "ally_name", RustBridge.plain(allies), index)
	return str(ally(index).get("name", "Anggota"))


func ally_role(index: int) -> String:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "ally_role", RustBridge.plain(allies), index)
	return str(ally(index).get("role", ""))


func ally_max_hp(index: int) -> int:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "ally_max_hp", RustBridge.plain(allies), index)
	return int(ally(index).get("base_stats", {}).get("max_hp", 1))


func ally_base_atk(index: int) -> int:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "ally_base_atk", RustBridge.plain(allies), index)
	return int(ally(index).get("base_stats", {}).get("atk", 0))


func ally_base_def(index: int) -> int:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "ally_base_def", RustBridge.plain(allies), index)
	return int(ally(index).get("base_stats", {}).get("def", 0))


func ally_primary_job(index: int) -> int:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "ally_primary_job", RustBridge.plain(allies), index)
	return int(ally(index).get("primary_job", 0))


func job_name(job: int) -> String:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "job_name", RustBridge.plain(jobs), job, NO_JOB)
	if job == NO_JOB or job < 0 or job >= jobs.size():
		return "Tidak ada"
	return str(jobs[job].get("name", "Job %d" % job))


func job_color(job: int) -> Color:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "job_color", RustBridge.plain(jobs), job, NO_JOB, VfTheme.MUTED)
	if job == NO_JOB or job < 0 or job >= jobs.size():
		return VfTheme.MUTED
	var rgb: Array = jobs[job].get("color", [55, 205, 188])
	return Color8(int(rgb[0]), int(rgb[1]), int(rgb[2]))


func equipment_name(index: int) -> String:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "equipment_name", RustBridge.plain(equipment), index)
	return str(equipment[index].get("name", "Perlengkapan %d" % index)) if index >= 0 and index < equipment.size() else "Tanpa perlengkapan"


func equipment_atk(index: int) -> int:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "equipment_atk", RustBridge.plain(equipment), index)
	return int(equipment[index].get("atk_bonus", 0)) if index >= 0 and index < equipment.size() else 0


func equipment_def(index: int) -> int:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "equipment_def", RustBridge.plain(equipment), index)
	return int(equipment[index].get("def_bonus", 0)) if index >= 0 and index < equipment.size() else 0


func talisman_name(index: int) -> String:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "talisman_name", RustBridge.plain(talismans), index)
	return str(talismans[index].get("name", "Talisman %d" % index)) if index >= 0 and index < talismans.size() else "-"


func talisman_effect(index: int) -> String:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "talisman_effect", RustBridge.plain(talismans), index)
	return str(talismans[index].get("effect", "")) if index >= 0 and index < talismans.size() else ""


func skill_by_id(stable_id: String) -> Dictionary:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "skill_by_id", RustBridge.plain(skills), stable_id)
	for skill in skills:
		if str(skill.get("stable_id", "")) == stable_id:
			return skill
	return {}


func portrait_path(index: int) -> String:
	var name := ally_name(index).to_lower()
	for ext in ["svg", "png"]:
		var path := "res://assets/ui/portraits/%s.%s" % [name, ext]
		if ResourceLoader.exists(path):
			return path
	return ""


## High-resolution, original artwork is separate from the small pixel portraits.
func hero_art(index: int) -> Texture2D:
	if _hero_textures.is_empty():
		var atlas: Texture2D = load("res://assets/ui/art/party-atlas-v2.png")
		if atlas != null:
			for region in [Rect2(0, 0, 631, 604), Rect2(631, 0, 631, 604), Rect2(0, 604, 631, 642), Rect2(631, 604, 631, 642)]:
				var tile := AtlasTexture.new()
				tile.atlas = atlas
				tile.region = region
				tile.filter_clip = true
				_hero_textures.append(tile)
	if index >= 0 and index < _hero_textures.size():
		return _hero_textures[index]
	var path := portrait_path(index)
	return load(path) if path != "" else null


## Vol.6 menu illustrations (1024x1024) keyed by the verified ally identity
## (0 Vektor, 1 Lina, 2 Bram, 3 Sari). Separate from hero_art: these are menu
## composition artwork, never gameplay sprites or the 96px portraits.
func menu_illustration(index: int) -> Texture2D:
	var path := "res://assets/ui/art/menu_illustrations/%s.png" % ally_name(index).to_lower()
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return hero_art(index)


# --- Party stats -------------------------------------------------------

func effective_stats(index: int) -> Dictionary:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "effective_stats", RustBridge.plain(allies), RustBridge.plain(equipment), RustBridge.plain(equipped), index)
	var item := equipped[index] if index < equipped.size() else 0
	return {
		"atk": ally_base_atk(index) + equipment_atk(item),
		"def": ally_base_def(index) + equipment_def(item),
	}


## Mirror legacy injured_ally(): skip downed/full HP, pick the smallest
## hp/max_hp ratio by cross multiplication; ties keep the first candidate.
func most_injured() -> int:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "most_injured", RustBridge.plain(hp), RustBridge.plain(allies))
	var best := -1
	for i in mini(hp.size(), allies.size()):
		var max_hp := ally_max_hp(i)
		if hp[i] <= 0 or hp[i] >= max_hp:
			continue
		if best < 0:
			best = i
			continue
		if hp[i] * ally_max_hp(best) < hp[best] * max_hp:
			best = i
	return best


# --- Inventory ---------------------------------------------------------

func tonic() -> Dictionary:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "tonic", RustBridge.plain(consumables))
	return consumables[0] if not consumables.is_empty() else {}


func tonic_heal() -> int:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "tonic_heal", RustBridge.plain(consumables))
	return int(tonic().get("heal_amount", 20))


func tonic_price() -> int:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "tonic_price", RustBridge.plain(consumables))
	return int(tonic().get("shop_price", 5))


func tonic_max() -> int:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "tonic_max", RustBridge.plain(consumables))
	return int(tonic().get("max_hold", 9))


func tonic_preview() -> Dictionary:
	if ClassDB.class_exists("VvVfData"):
		var rust_result: Dictionary = ClassDB.class_call_static("VvVfData", "tonic_preview", RustBridge.plain(hp), RustBridge.plain(allies), RustBridge.plain(consumables), tonics, coins)
		tonics = int(rust_result["tonics"])
		rust_result.erase("tonics")
		return rust_result
	var target := most_injured()
	var result := {
		"target": target,
		"target_name": ally_name(target) if target >= 0 else "",
		"before": hp[target] if target >= 0 else 0,
		"max": ally_max_hp(target) if target >= 0 else 0,
		"after": 0,
		"heal": 0,
		"use_reason": "",
		"buy_reason": "",
		"rule": str(tonic().get("target_rule", "")),
	}
	if target >= 0:
		result["after"] = mini(result["max"], result["before"] + tonic_heal())
		result["heal"] = result["after"] - result["before"]
		if tonics <= 0:
			result["use_reason"] = "Tonik habis."
	if tonics > tonic_max():
		tonics = tonic_max()
	if coins < tonic_price():
		result["buy_reason"] = "Koin kurang: butuh %d, punya %d." % [tonic_price(), coins]
	elif tonics >= tonic_max():
		result["buy_reason"] = "Persediaan tonik penuh (%d)." % tonic_max()
	return result


func use_tonic() -> Dictionary:
	if ClassDB.class_exists("VvVfData"):
		var plan: Dictionary = ClassDB.class_call_static("VvVfData", "use_tonic", RustBridge.plain(hp), RustBridge.plain(allies), RustBridge.plain(consumables), tonics)
		if not bool(plan["ok"]):
			return {"ok": false, "reason": plan["reason"]}
		tonics = int(plan["tonics"])
		hp[int(plan["target"])] = int(plan["after"])
		changed.emit()
		return {"ok": true, "target": plan["target"], "heal": plan["heal"], "after": plan["after"]}
	var target := most_injured()
	if tonics <= 0 or target < 0:
		return {"ok": false, "reason": "Tidak ada penerima tonik."}
	tonics -= 1
	var before := hp[target]
	hp[target] = mini(ally_max_hp(target), hp[target] + tonic_heal())
	changed.emit()
	return {"ok": true, "target": target, "heal": hp[target] - before, "after": hp[target]}


func buy_tonic() -> Dictionary:
	if ClassDB.class_exists("VvVfData"):
		var plan: Dictionary = ClassDB.class_call_static("VvVfData", "buy_tonic", RustBridge.plain(consumables), tonics, coins)
		if not bool(plan["ok"]):
			return {"ok": false, "reason": plan["reason"]}
		coins = int(plan["coins"])
		tonics = int(plan["tonics"])
		changed.emit()
		return {"ok": true, "tonics": tonics, "coins": coins}
	if tonics >= tonic_max():
		return {"ok": false, "reason": "Persediaan penuh."}
	if coins < tonic_price():
		return {"ok": false, "reason": "Koin kurang."}
	coins -= tonic_price()
	tonics += 1
	changed.emit()
	return {"ok": true, "tonics": tonics, "coins": coins}


# --- Equipment ---------------------------------------------------------

func equip(ally_index: int, item_index: int) -> void:
	if ally_index < 0 or ally_index >= equipped.size():
		return
	if item_index < 0 or item_index >= equipment.size():
		return
	equipped[ally_index] = item_index
	changed.emit()


func equipment_preview(ally_index: int, candidate: int) -> Dictionary:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "equipment_preview", RustBridge.plain(allies), RustBridge.plain(equipment), RustBridge.plain(equipped), ally_index, candidate)
	var current: int = equipped[ally_index] if ally_index < equipped.size() else 0
	var now := effective_stats(ally_index)
	var base := {
		"atk": now["atk"] - equipment_atk(current),
		"def": now["def"] - equipment_def(current),
	}
	var target := candidate if candidate >= 0 and candidate < equipment.size() else current
	var preview := {
		"atk": base["atk"] + equipment_atk(target),
		"def": base["def"] + equipment_def(target),
	}
	return {
		"current": current,
		"candidate": target,
		"changed": target != current,
		"now": now,
		"preview": preview,
		"delta": {"atk": preview["atk"] - now["atk"], "def": preview["def"] - now["def"]},
		"item": equipment_name(target),
	}


# --- Jobs and skills ---------------------------------------------------

func jp_state(ally_index: int, job: int) -> Dictionary:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "jp_state", RustBridge.plain(jp), RustBridge.plain(learned), RustBridge.plain(jobs), ally_index, job, JP_PER_LEVEL, MASTERY_THRESHOLD)
	var total := int(jp[ally_index][job]) if ally_index < jp.size() and job < jp[ally_index].size() else 0
	var mask := int(learned[ally_index][job]) if ally_index < learned.size() and job < learned[ally_index].size() else 0
	var spent := 0
	var tree: Array = jobs[job].get("tree", []) if job >= 0 and job < jobs.size() else []
	for entry in tree:
		var index := int(entry.get("index", 0))
		if mask & (1 << index) != 0:
			spent += int(entry.get("jp_cost", 0))
	return {
		"jp": total,
		"spent": spent,
		"available": maxi(0, total - spent),
		"level": 1 + total / JP_PER_LEVEL,
		"mastery": total >= MASTERY_THRESHOLD,
		"max": MASTERY_THRESHOLD,
	}


func skill_state(ally_index: int, job: int, tree_index: int) -> Dictionary:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "skill_state", RustBridge.plain(jobs), RustBridge.plain(skills), RustBridge.plain(jp), RustBridge.plain(learned), ally_index, job, tree_index, JP_PER_LEVEL, MASTERY_THRESHOLD)
	var tree: Array = jobs[job].get("tree", []) if job >= 0 and job < jobs.size() else []
	if tree_index < 0 or tree_index >= tree.size():
		return {}
	var entry: Dictionary = tree[tree_index]
	var cost := int(entry.get("jp_cost", 0))
	var requires: Variant = entry.get("requires")
	var mask := int(learned[ally_index][job]) if ally_index < learned.size() and job < learned[ally_index].size() else 0
	var state := jp_state(ally_index, job)
	var is_learned := mask & (1 << tree_index) != 0
	var prereq_ok := requires == null or (mask & (1 << int(requires))) != 0
	var reason := "ok"
	if is_learned:
		reason = "learned"
	elif not prereq_ok:
		reason = "requires"
	elif state["available"] < cost:
		reason = "jp"
	var skill := skill_by_id(str(entry.get("skill_id", "")))
	var requires_name := ""
	if requires != null and int(requires) < tree.size():
		requires_name = str(skill_by_id(str(tree[int(requires)].get("skill_id", ""))).get("name", ""))
	return {
		"tree_index": tree_index,
		"cost": cost,
		"requires": requires,
		"requires_name": requires_name,
		"learned": is_learned,
		"available": reason == "ok",
		"reason": reason,
		"reason_text": skill_reason_text({"learned": is_learned, "reason": reason, "cost": cost, "requires": requires_name}),
		"skill": skill,
		"name": str(skill.get("name", entry.get("skill_id", "Skill"))),
		"kind": str(skill.get("kind", "")),
		"power": int(skill.get("power", 0)),
		"ap_cost": int(skill.get("ap_cost", 0)),
	}


## Same text ladder as the web Vector Flow pages.
func skill_reason_text(skill: Dictionary) -> String:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "skill_reason_text", skill)
	if bool(skill.get("learned", false)):
		return "Sudah dipelajari."
	var reason := str(skill.get("reason", ""))
	var cost := int(skill.get("cost", 0))
	if reason == "requires":
		var requires := str(skill.get("requires", ""))
		return "Terkunci: butuh %s." % requires if requires != "" else "Terkunci: prasyarat belum dipelajari."
	if reason == "jp":
		return "JP kurang: butuh %d JP." % cost
	if reason == "ok":
		return "Siap dipelajari · %d JP." % cost
	return "Terkunci · %d JP." % cost


func learn_skill(ally_index: int, job: int, tree_index: int) -> Dictionary:
	if ClassDB.class_exists("VvVfData"):
		var plan: Dictionary = ClassDB.class_call_static("VvVfData", "learn_skill", RustBridge.plain(jobs), RustBridge.plain(skills), RustBridge.plain(jp), RustBridge.plain(learned), ally_index, job, tree_index, JP_PER_LEVEL, MASTERY_THRESHOLD)
		if not bool(plan["ok"]):
			return {"ok": false, "reason": plan["reason"]}
		learned[ally_index][job] = int(plan["learned_value"])
		changed.emit()
		return {"ok": true, "name": plan["name"], "remaining": plan["remaining"]}
	var state := skill_state(ally_index, job, tree_index)
	if state.is_empty():
		return {"ok": false, "reason": "Skill tidak dikenal."}
	if bool(state["learned"]):
		return {"ok": false, "reason": "Sudah dipelajari."}
	if state["reason"] == "requires":
		return {"ok": false, "reason": state["reason_text"]}
	if state["reason"] == "jp":
		return {"ok": false, "reason": state["reason_text"]}
	learned[ally_index][job] = int(learned[ally_index][job]) | (1 << tree_index)
	changed.emit()
	return {"ok": true, "name": state["name"], "remaining": jp_state(ally_index, job)["available"]}


func secondary_options(ally_index: int) -> Array:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "secondary_options", RustBridge.plain(allies), RustBridge.plain(jobs), RustBridge.plain(secondary), ally_index, NO_JOB)
	var primary := ally_primary_job(ally_index)
	var options: Array = []
	for j in jobs.size():
		options.append({
			"index": j,
			"name": job_name(j),
			"label": job_name(j) + (" (utama)" if j == primary else ""),
			"current": secondary[ally_index] == j,
			"disabled": j == primary,
			"reason": "Job utama tidak bisa dipakai sebagai job sekunder." if j == primary else "",
		})
	options.append({
		"index": NO_JOB,
		"name": "Tidak ada",
		"label": "Tidak ada",
		"current": secondary[ally_index] == NO_JOB,
		"disabled": false,
		"reason": "",
	})
	return options


func set_secondary(ally_index: int, job: int) -> Dictionary:
	if ClassDB.class_exists("VvVfData"):
		var plan: Dictionary = ClassDB.class_call_static("VvVfData", "set_secondary", RustBridge.plain(allies), job, ally_index, NO_JOB)
		if not bool(plan["ok"]):
			return {"ok": false, "reason": plan["reason"]}
		secondary[ally_index] = job
		changed.emit()
		return {"ok": true, "job": job}
	if job != NO_JOB and job == ally_primary_job(ally_index):
		return {"ok": false, "reason": "Job utama tidak bisa dipakai sebagai job sekunder."}
	secondary[ally_index] = job
	changed.emit()
	return {"ok": true, "job": job}


# --- Journal / quests ---------------------------------------------------

func main_quest() -> Dictionary:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "main_quest", quests)
	return quests.get("main_quest", {})


func main_quest_title() -> String:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "main_quest_title", quests)
	return str(main_quest().get("title", "Kristal di Timur"))


## Fresh expedition: no story flags yet, so the ladder falls to the default.
func main_quest_text() -> String:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "main_quest_text", quests)
	var stages: Array = main_quest().get("stages", [])
	var fallback := "Bicaralah dengan Kakek Vektor di Kampung Vektor."
	for stage in stages:
		if stage.get("flag", null) == null:
			fallback = str(stage.get("text", fallback))
	return fallback


func side_quest() -> Dictionary:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "side_quest", quests)
	return quests.get("side_quest", {})


func puzzles() -> Array:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "puzzles", quests)
	return [
		{"id": "vector_gate", "title": "Gerbang Vektor", "detail": "Jumlahkan tiga arus lalu tulis resultan di Jurnal.", "data": quests.get("vector_gate", {})},
		{"id": "forest_current", "title": "Arus Hutan", "detail": "Pilih dua arus di kolam rahasia Hutan Titik.", "data": quests.get("forest_current", {})},
		{"id": "harbor_chart", "title": "Bagan Pelabuhan", "detail": "Hitung dot product dua vektor untuk Kapten Perahu.", "data": quests.get("harbor_chart", {})},
	]


# --- Maps --------------------------------------------------------------

func map_count() -> int:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "map_count", RustBridge.plain(maps))
	return maps.size()


func map_info(index: int) -> Dictionary:
	if ClassDB.class_exists("VvVfData"):
		return ClassDB.class_call_static("VvVfData", "map_info", RustBridge.plain(maps), index)
	if index < 0 or index >= maps.size():
		return {}
	var map: Dictionary = maps[index]
	return {
		"index": index,
		"name": str(map.get("name", "Peta %d" % index)),
		"w": int(map.get("w", 0)),
		"h": int(map.get("h", 0)),
		"spawn": map.get("spawn", [0.0, 0.0]),
		"tiles": map.get("tiles", []),
	}


# --- Save snapshot -----------------------------------------------------

func snapshot() -> Dictionary:
	return {
		"hp": hp.duplicate(),
		"equipped": equipped.duplicate(),
		"talisman": talisman,
		"jp": jp.duplicate(true),
		"learned": learned.duplicate(true),
		"secondary": secondary.duplicate(),
		"coins": coins,
		"tonics": tonics,
	}


func apply_snapshot(data: Dictionary) -> void:
	if data.has("hp") and data["hp"] is Array:
		for i in mini(hp.size(), data["hp"].size()):
			hp[i] = int(data["hp"][i])
	if data.has("equipped") and data["equipped"] is Array:
		for i in mini(equipped.size(), data["equipped"].size()):
			equipped[i] = int(data["equipped"][i])
	talisman = int(data.get("talisman", talisman))
	if data.has("jp") and data["jp"] is Array:
		for i in mini(jp.size(), data["jp"].size()):
			for j in mini(jp[i].size(), data["jp"][i].size()):
				jp[i][j] = int(data["jp"][i][j])
	if data.has("learned") and data["learned"] is Array:
		for i in mini(learned.size(), data["learned"].size()):
			for j in mini(learned[i].size(), data["learned"][i].size()):
				learned[i][j] = int(data["learned"][i][j])
	if data.has("secondary") and data["secondary"] is Array:
		for i in mini(secondary.size(), data["secondary"].size()):
			secondary[i] = int(data["secondary"][i])
	coins = int(data.get("coins", coins))
	tonics = int(data.get("tonics", tonics))
	changed.emit()


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_ally(index: int) -> Dictionary:
	return allies[clampi(index, 0, allies.size() - 1)] if not allies.is_empty() else {}

extends SceneTree
## Phase 8 RPG core tests: stage_state and job-progress golden cases from
## save_codec.json, party/job/equipment/supplies/journal rules and the v2
## slot + browser-local persistence split.
##
## Port ke Rust (gdext): helper murni (_test_root_dir, _unique_count) dijalankan
## VvRpgRunTests bila ekstensi dimuat; runner, check/eq, dan semua nilai golden
## tetap di sini (itu oracle). Jika tidak, helper jatuh ke implementasi _gd_.
##
## Run:
##   godot --headless --path . -s tests/rpg/run_tests.gd

const CatalogScript = preload("res://core/rpg/catalog.gd")
const StageScript = preload("res://core/rpg/stage_state.gd")
const JobScript = preload("res://core/rpg/job_progress.gd")
const PartyScript = preload("res://core/rpg/party_state.gd")
const InventoryScript = preload("res://core/rpg/inventory_state.gd")
const JournalScript = preload("res://core/rpg/journal_state.gd")
const SaveProfileScript = preload("res://core/rpg/save_profile.gd")
const SaveStoreScript = preload("res://core/rpg/save_store.gd")
const SessionScript = preload("res://core/rpg/rpg_session.gd")
const RustBridge = preload("res://core/rust_bridge.gd")

var checks := 0
var failures := 0
var catalog: RpgCatalog


func _init() -> void:
	print("== Phase 8 RPG core tests ==")
	catalog = CatalogScript.from_legacy()
	_test_catalog()
	_test_stage_golden()
	_test_stage_rules()
	_test_job_golden()
	_test_job_rules()
	_test_party()
	_test_inventory()
	_test_journal()
	_test_save_store()
	_test_file_backend()
	_test_session()
	print("== %d checks, %d failures ==" % [checks, failures])
	quit(1 if failures > 0 else 0)


func check(condition: bool, name: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		print("FAIL: ", name)


func eq(actual: Variant, expected: Variant, name: String) -> void:
	checks += 1
	if actual != expected:
		failures += 1
		print("FAIL: %s (expected %s, got %s)" % [name, str(expected), str(actual)])


func _test_root_dir(base_root: String, ticks: int) -> String:
	if ClassDB.class_exists("VvRpgRunTests"):
		return ClassDB.class_call_static("VvRpgRunTests", "test_root_dir", base_root, ticks)
	return _gd_test_root_dir(base_root, ticks)


func _gd_test_root_dir(base_root: String, ticks: int) -> String:
	return (base_root if base_root != "" else "user://").path_join("phase8_test_%d" % ticks)


func _unique_count(values: Array) -> int:
	if ClassDB.class_exists("VvRpgRunTests"):
		return ClassDB.class_call_static("VvRpgRunTests", "unique_count", RustBridge.plain(values))
	return _gd_unique_count(values)


func _gd_unique_count(values: Array) -> int:
	var unique := {}
	for value in values:
		unique[value] = true
	return unique.size()


# --- Catalog -----------------------------------------------------------

func _test_catalog() -> void:
	eq(catalog.ally_count(), 4, "catalog: four allies")
	eq(catalog.job_count(), 4, "catalog: four jobs")
	eq(catalog.equipment_count(), 3, "catalog: three equipment")
	eq(catalog.talisman_count(), 4, "catalog: four talismans")
	eq(catalog.map_count(), 8, "catalog: eight maps")
	eq(catalog.all_enemies().size(), 24, "catalog: 24 enemy bits")
	eq(catalog.all_trainers().size(), 9, "catalog: 9 trainer bits")
	eq(catalog.tonic_price(), 5, "catalog: tonic price")
	eq(catalog.tonic_heal(), 20, "catalog: tonic heal")
	eq(catalog.tonic_max(), 9, "catalog: tonic max")
	eq(catalog.max_jp(), 12, "catalog: max JP")
	eq(catalog.jp_per_level(), 4, "catalog: JP per level")
	eq(catalog.flag_bit("FLAG_KEY"), 4, "catalog: FLAG_KEY bit")
	eq(catalog.skill_by_id("skill:tebas").get("name"), "TEBAS", "catalog: skill lookup")
	eq(catalog.mastery_skill_for(0), "skill:sayatan-resultan", "catalog: mastery skill")
	eq(catalog.crate_tiles_of_map(2).size(), 1, "catalog: one crate on map 2")


# --- stage_state golden ------------------------------------------------

func _test_stage_golden() -> void:
	var cases: Array = catalog.save_codec.get("stage_state", {}).get("cases", [])
	eq(cases.size(), 6, "stage golden: six cases")
	for entry in cases:
		var stage := StageScript.new(catalog)
		stage.set_map(int(entry.get("map", 0)))
		var result := stage.decode(str(entry.get("input", "")))
		check(bool(result.get("ok", false)), "stage golden %s decodes" % entry.get("id"))
		var expected: Dictionary = entry.get("expected", {})
		for key in expected:
			match str(key):
				"flags": eq(stage.flags, int(expected[key]), "%s flags" % entry.get("id"))
				"coins": eq(stage.coins, int(expected[key]), "%s coins" % entry.get("id"))
				"tonics": eq(stage.tonics, int(expected[key]), "%s tonics" % entry.get("id"))
				"chart": eq(stage.chart, bool(expected[key]), "%s chart" % entry.get("id"))
				"report": eq(stage.report, bool(expected[key]), "%s report" % entry.get("id"))
				"sq": eq(stage.sq, int(expected[key]), "%s sq" % entry.get("id"))
				"vg": eq(stage.vg, bool(expected[key]), "%s vg" % entry.get("id"))
				"fc": eq(stage.fc, int(expected[key]), "%s fc" % entry.get("id"))
				"enemy_count": eq(stage.enemy_count(), int(expected[key]), "%s enemy_count" % entry.get("id"))
				"trainer_count": eq(stage.trainer_count(), int(expected[key]), "%s trainer_count" % entry.get("id"))
				"cleared_enemy_ids": eq(stage.cleared_enemy_ids(), expected[key], "%s cleared_enemy_ids" % entry.get("id"))
				"cleared_trainer_ids": eq(stage.cleared_trainer_ids(), expected[key], "%s cleared_trainer_ids" % entry.get("id"))
				"gate2_open": eq(stage.gate_open(2), bool(expected[key]), "%s gate2_open" % entry.get("id"))
				_:
					check(false, "stage golden: unknown expected key " + str(key))
		eq(stage.encode(), str(entry.get("expected_encoded", "")), "stage golden %s re-encodes" % entry.get("id"))


# --- stage_state rules -------------------------------------------------

func _test_stage_rules() -> void:
	var fresh := StageScript.new(catalog)
	var documented := str(catalog.save_codec.get("stage_state", {}).get("fresh_value_at_spawn", ""))
	eq(fresh.encode(), documented, "fresh stage equals documented spawn value")

	# Empty string changes nothing.
	fresh.flags = 7
	fresh.coins = 3
	var untouched := fresh.encode()
	var empty := fresh.decode("")
	check(bool(empty.get("ok", false)), "empty string decodes")
	eq(fresh.encode(), untouched, "empty string changes nothing")

	# Left-to-right: later duplicates win; unknown keys and bare parts ignored.
	var ordered := StageScript.new(catalog)
	ordered.decode("v1|zz=9|f=5|f=9|lone|coins=4")
	eq(ordered.flags, 9, "duplicate field: later wins")
	eq(ordered.coins, 4, "unknown keys ignored")
	eq(ordered.tonics, 1, "missing tonic keeps default")

	# u8 overflow keeps the previous value (Rust parse failure).
	var overflow := StageScript.new(catalog)
	overflow.decode("f=7")
	overflow.decode("f=300")
	eq(overflow.flags, 7, "u8 overflow keeps previous")

	# Clamps and defaults.
	var clamped := StageScript.new(catalog)
	clamped.decode("v1|f=300|coins=abc|tonics=99|sq=9|vg=2|fc=9|chart=2")
	eq(clamped.flags, 0, "invalid flags stays zero")
	eq(clamped.coins, 10, "invalid coins defaults to 10")
	eq(clamped.tonics, 9, "tonics clamped to 9")
	eq(clamped.sq, 3, "sq clamped to 3")
	eq(clamped.vg, false, "vg only equals 1")
	eq(clamped.fc, 2, "fc clamped to 2")
	eq(clamped.chart, false, "chart only equals 1")

	# Crate groups and sanitation: no invented crates, map bounds clamp.
	var crates := StageScript.new(catalog)
	crates.decode("c=//999,999;1,1/")
	eq(crates.crate_tile(2), Vector2i(95, 95), "crate clamped to map bounds")
	eq((crates.crates[0] as Array).size(), 0, "no crate invented on empty map")
	eq((crates.crates[2] as Array).size(), 1, "extra crate pairs dropped")
	eq((crates.crates[3] as Array).size(), 0, "group 3 empty")

	# Map-relative c= needs set_map first.
	var relative := StageScript.new(catalog)
	relative.set_map(2)
	relative.decode("c=7,6")
	eq(relative.crate_tile(2), Vector2i(7, 6), "map-relative crate")
	eq(relative.gate_open(2), false, "crate off plate keeps gate closed")

	# to_dict/from_dict round-trip (used by the save path).
	var roundtrip := StageScript.new(catalog)
	roundtrip.set_map(1)
	roundtrip.decode("v1|f=69|e=100000000000000000000001|t=100000000|c=//8,8/|coins=42|tonics=2|chart=1|report=0|sq=1|vg=0|fc=1")
	var restored := StageScript.new(catalog)
	restored.from_dict(roundtrip.to_dict())
	eq(restored.encode(), roundtrip.encode(), "stage dict round-trip")


# --- job progress golden ----------------------------------------------

func _test_job_golden() -> void:
	var cases: Array = catalog.save_codec.get("job_progress", {}).get("cases", [])
	eq(cases.size(), 7, "job golden: seven cases")
	for entry in cases:
		var progress := JobScript.new(catalog)
		var result := progress.decode(str(entry.get("input", "")))
		eq(bool(result.get("ok", false)), bool(entry.get("accepted", false)), "job golden %s accepted" % entry.get("id"))
		if bool(entry.get("accepted", false)):
			var encoded := progress.encode()
			var again := JobScript.new(catalog)
			var roundtrip := again.decode(encoded)
			check(bool(roundtrip.get("ok", false)), "job golden %s round-trips" % entry.get("id"))
			eq(again.encode(), encoded, "job golden %s stable encode" % entry.get("id"))
	var valid := JobScript.new(catalog)
	valid.decode(str(cases[1].get("input", "")))
	eq(valid.jp[0][0], 5, "v2-valid JP")
	eq(valid.learned[0][0], 1, "v2-valid learned")
	eq(valid.available_jp(0, 0), 0, "v2-valid no available JP")
	eq(valid.level(0, 0), 2, "v2-valid level")


# --- job rules ---------------------------------------------------------

func _test_job_rules() -> void:
	var progress := JobScript.new(catalog)
	var before := progress.encode()
	var rejected := progress.decode("{\"v\":2,\"jp\":[[13,0,0,0],[0,0,0,0],[0,0,0,0],[0,0,0,0]],\"learned\":[[0,0,0,0],[0,0,0,0],[0,0,0,0],[0,0,0,0]]}")
	check(not bool(rejected.get("ok", true)), "reject JP over max")
	eq(progress.encode(), before, "failed decode leaves state unchanged")
	var battle := progress.decode("[[0,0,0,0],[0,0,0,0],[0,0,0,0],[0,0,0,0]]", true)
	check(not bool(battle.get("ok", true)), "restore rejected during battle")
	var missing_learned := progress.decode("{\"v\":2,\"jp\":[[0,0,0,0],[0,0,0,0],[0,0,0,0],[0,0,0,0]]}")
	check(not bool(missing_learned.get("ok", true)), "v2 requires learned matrix")
	var huge_mask := progress.decode("{\"v\":2,\"jp\":[[0,0,0,0],[0,0,0,0],[0,0,0,0],[0,0,0,0]],\"learned\":[[4294967296,0,0,0],[0,0,0,0],[0,0,0,0],[0,0,0,0]]}")
	check(not bool(huge_mask.get("ok", true)), "learned mask must fit u32")

	# Learn: prerequisite first, then cost, then mastery at 12.
	progress.jp[0][0] = 5
	var locked := progress.learn(0, 0, 1)
	check(not bool(locked.get("ok", true)), "learn blocked by prerequisite")
	var first := progress.learn(0, 0, 0)
	check(bool(first.get("ok", false)), "learn first skill")
	eq(progress.available_jp(0, 0), 0, "learn spends derived JP")
	var poor := progress.learn(0, 0, 1)
	check(not bool(poor.get("ok", true)), "learn blocked by JP")
	progress.jp[0][0] = 12
	check(progress.is_mastered(0, 0), "mastery at 12 JP")
	var second := progress.learn(0, 0, 1)
	check(bool(second.get("ok", false)), "learn second with enough JP")
	eq(progress.spent_jp(0, int(progress.learned[0][0])), 12, "spent JP derived from mask")

	# Battle JP: +2 primary, +1 secondary, hard cap 12.
	var gain := JobScript.new(catalog)
	gain.jp[0][0] = 11
	var rewards := gain.grant_battle_jp(0, 0, 1)
	eq(int(rewards.get("primary_gain", 0)), 1, "battle JP capped at 12")
	eq(int(rewards.get("secondary_gain", 0)), 1, "secondary battle JP")
	eq(int(gain.jp[0][1]), 1, "secondary JP stored")

	# Encode v1 input as canonical v2.
	var v1 := JobScript.new(catalog)
	v1.decode("[[1,0,0,0],[0,0,0,0],[0,0,0,0],[0,0,0,0]]")
	var parsed: Variant = JSON.parse_string(v1.encode())
	eq(int(parsed.get("v", 0)), 2, "v1 input encodes as v2")


# --- party -------------------------------------------------------------

func _test_party() -> void:
	var party := PartyScript.new(catalog)
	eq(party.max_hp(0), 90, "party: Vektor max HP")
	eq(int(party.effective_stats(0)["atk"]), 12, "party: base ATK")
	var preview := party.equipment_preview(0, 1)
	eq(int(preview["preview"]["atk"]), 16, "party: equipment preview ATK")
	eq(int(preview["delta"]["atk"]), 4, "party: equipment delta")
	eq(int(party.equipped[0]), 0, "party: preview does not mutate")
	var equipped := party.equip(0, 1)
	check(bool(equipped.get("ok", false)), "party: equip")
	eq(int(party.effective_stats(0)["atk"]), 16, "party: equipped ATK")
	var same := party.equip(0, 1)
	check(not bool(same.get("ok", true)), "party: equipping same item is disabled with reason")
	party.in_battle = true
	check(not bool(party.equip(0, 2).get("ok", true)), "party: no equipment change in battle")
	party.in_battle = false

	var talisman := party.talisman_preview(1)
	eq(str(talisman["name"]), "Pelita", "party: talisman preview")
	eq(int(party.talisman), 0, "party: talisman preview no mutation")
	check(bool(party.set_talisman(1).get("ok", false)), "party: set talisman")
	eq(party.talisman, 1, "party: talisman stored")

	check(not bool(party.set_secondary(0, 0).get("ok", true)), "party: primary not secondary")
	check(bool(party.set_secondary(0, 1).get("ok", false)), "party: set secondary")
	eq(party.secondary[0], 1, "party: secondary stored")
	check(not bool(party.learn_skill(0, 2, 0).get("ok", true)), "party: cannot learn inaccessible job")
	party.jobs.jp[0][0] = 5
	check(bool(party.learn_skill(0, 0, 0).get("ok", false)), "party: learn primary skill")
	party.jobs.jp[0][0] = 12
	var skills := party.skill_list(0)
	check(skills.has("skill:sayatan-resultan"), "party: mastery skill in list")
	eq(_unique_count(skills), skills.size(), "party: skill list has no duplicates")

	party.hp[0] = 45
	party.hp[1] = 35
	eq(party.most_injured(), 0, "party: injured tie keeps first")
	var healed := party.heal(0, 20)
	eq(int(healed.get("after", 0)), 65, "party: heal")
	party.hp[0] = 1
	party.heal(0, 999)
	eq(party.hp[0], 90, "party: heal clamps to max")


# --- inventory ---------------------------------------------------------

func _test_inventory() -> void:
	var party := PartyScript.new(catalog)
	var inventory := InventoryScript.new(catalog)
	eq(inventory.coins, 10, "inventory: initial coins")
	eq(inventory.tonics, 1, "inventory: initial tonics")
	party.hp[0] = 77
	var preview := inventory.use_preview(party)
	eq(int(preview["target"]), 0, "inventory: preview target")
	eq(int(preview["heal"]), 13, "inventory: preview heal capped")
	eq(inventory.tonics, 1, "inventory: preview does not consume")
	eq(party.hp[0], 77, "inventory: preview does not heal")
	var used := inventory.use_tonic(party)
	check(bool(used.get("ok", false)), "inventory: use tonic")
	eq(inventory.tonics, 0, "inventory: tonic consumed")
	eq(party.hp[0], 90, "inventory: tonic healed")
	check(not bool(inventory.use_tonic(party).get("ok", true)), "inventory: no tonic left")

	inventory.coins = 10
	inventory.near_merchant = false
	var no_merchant := inventory.buy_preview()
	eq(bool(no_merchant["can_buy"]), false, "inventory: buy needs merchant")
	check(str(no_merchant["buy_reason"]).contains("Pedagang"), "inventory: merchant reason")
	inventory.near_merchant = true
	check(bool(inventory.buy_preview()["can_buy"]), "inventory: buy with merchant")
	var bought := inventory.buy_tonic()
	check(bool(bought.get("ok", false)), "inventory: buy tonic")
	eq(inventory.coins, 5, "inventory: coins spent once")
	eq(inventory.tonics, 1, "inventory: tonic added")
	inventory.coins = 4
	check(not bool(inventory.buy_tonic().get("ok", true)), "inventory: cannot buy without coins")
	eq(inventory.coins, 4, "inventory: failed buy never goes negative")
	inventory.coins = 100
	inventory.tonics = 9
	check(not bool(inventory.buy_tonic().get("ok", true)), "inventory: stock cap")
	eq(inventory.tonics, 9, "inventory: stock never over cap")
	inventory.in_battle = true
	check(not bool(inventory.buy_tonic().get("ok", true)), "inventory: no shop in battle")


# --- journal -----------------------------------------------------------

func _test_journal() -> void:
	var stage := StageScript.new(catalog)
	var journal := JournalScript.new(catalog)
	var quest := journal.main_quest(stage)
	eq(str(quest["title"]), "Kristal di Timur", "journal: quest title")
	check(str(quest["text"]).contains("Kakek Vektor"), "journal: default objective")
	stage.flags = catalog.flag_bit("FLAG_QUEST")
	check(str(journal.main_quest(stage)["text"]).contains("Kunci Danau"), "journal: quest flag advances")
	stage.flags = catalog.flag_bit("FLAG_ENDING")
	check(bool(journal.main_quest(stage)["done"]), "journal: ending done")

	stage.sq = 1
	eq(str(journal.side_quest(stage)["stage_label"]), "active", "journal: side quest stage")
	stage.vg = true
	stage.fc = 2
	eq(str(journal.puzzles(stage)[0]["progress"]), "selesai", "journal: vector gate progress")
	eq(str(journal.puzzles(stage)[1]["progress"]), "hadiah diambil", "journal: forest current progress")

	# Bestiary follows cleared bits and exploration.
	var enemy_id := str(catalog.all_enemies()[0].get("stable_id", ""))
	stage.set_enemy_cleared(enemy_id, true)
	journal.sync_from_stage(stage)
	var entries := journal.bestiary_entries()
	var first := entries[0] as Dictionary
	check(int(first["defeated"]) >= 1, "journal: bestiary defeated")
	journal.visit_map(1)
	check(journal.is_map_discovered(1), "journal: map discovered")
	check(not journal.is_map_discovered(3), "journal: other map hidden")

	# Reward ids are idempotent.
	var inventory := InventoryScript.new(catalog)
	inventory.coins = 0
	var reward := journal.grant_reward("forest_current", inventory)
	check(bool(reward.get("first_time", false)), "journal: reward first time")
	eq(inventory.coins, 20, "journal: reward coins once")
	var again := journal.grant_reward("forest_current", inventory)
	eq(inventory.coins, 20, "journal: reward not duplicated")
	eq(bool(again.get("first_time", true)), false, "journal: second grant reports no payout")
	var side := journal.grant_reward("side_quest", inventory)
	eq(int(side.get("coins", 0)), 25, "journal: side quest coins")
	eq(inventory.tonics, 2, "journal: side quest tonic")
	check(not bool(journal.grant_reward("nope", inventory).get("ok", true)), "journal: unknown reward rejected")


# --- save store --------------------------------------------------------

func _test_save_store() -> void:
	var backend := SaveStoreScript.MemoryBackend.new()
	var store := SaveStoreScript.new("mem://saves", backend)
	store.set_profile("uji/profil 1")
	eq(store.profile, "uji_profil_1", "store: profile sanitised")

	var stage := StageScript.new(catalog)
	stage.set_map(1)
	stage.decode("v1|f=69|e=|t=|c=|coins=42|tonics=2|chart=1|report=0")
	var party := PartyScript.new(catalog)
	party.equip(0, 1)
	party.set_talisman(2)
	var journal := JournalScript.new(catalog)
	journal.visit_map(1)

	var slot_envelope := SaveProfileScript.build_slot("uji_profil_1", 1, 1, stage)
	check(bool(SaveProfileScript.validate_slot(slot_envelope).get("ok", false)), "store: slot envelope valid")
	var local_envelope := SaveProfileScript.build_local("uji_profil_1", party, journal)
	check(bool(SaveProfileScript.validate_local(local_envelope).get("ok", false)), "store: local envelope valid")
	check(not local_envelope.has("inventory"), "store: local envelope has no duplicated inventory")

	check(bool(store.write_slot(1, slot_envelope).get("ok", false)), "store: write slot")
	check(bool(store.write_local(local_envelope).get("ok", false)), "store: write local")
	var read := store.read_slot(1)
	check(bool(read.get("ok", false)), "store: read slot")
	eq(int((read["envelope"] as Dictionary).get("revision", 0)), 1, "store: revision preserved")

	# Revision guard: stale writers are rejected.
	var stale := SaveProfileScript.build_slot("uji_profil_1", 1, 1, stage)
	check(not bool(store.write_slot(1, stale, 0).get("ok", true)), "store: expected revision mismatch rejected")
	check(not bool(store.write_slot(1, stale).get("ok", true)), "store: revision must increase")
	var next := SaveProfileScript.build_slot("uji_profil_1", 1, 2, stage)
	check(bool(store.write_slot(1, next, 1).get("ok", false)), "store: next revision accepted")

	# Corrupt file is reported, never silently replaced.
	backend.write_text(store.slot_path(2), "{rusak")
	var corrupt := store.read_slot(2)
	check(not bool(corrupt.get("ok", true)), "store: corrupt slot reported")
	check(str(corrupt["reason"]).contains("rusak"), "store: corrupt reason")

	# Profiles are separate namespaces.
	store.set_profile("lain")
	check(not bool(store.read_slot(1).get("ok", true)), "store: other profile has no slot")
	check(not bool(store.read_local().get("ok", true)), "store: other profile has no local data")
	store.set_profile("uji_profil_1")
	check(bool(store.read_slot(1).get("ok", false)), "store: original profile intact")

	# Credentials are refused at the envelope boundary.
	var leaky := slot_envelope.duplicate(true)
	leaky["password"] = "x"
	check(not bool(SaveProfileScript.validate_slot(leaky).get("ok", true)), "store: credentials rejected")

	# Legacy import keeps raw strings and decodes both codecs.
	var imported := SaveProfileScript.import_legacy(
		catalog,
		"v1|f=69|e=|t=|c=|coins=42|tonics=2|chart=1|report=0",
		1,
		"{\"v\":2,\"jp\":[[5,0,0,0],[0,0,0,0],[0,0,0,0],[0,0,0,0]],\"learned\":[[1,0,0,0],[0,0,0,0],[0,0,0,0],[0,0,0,0]]}"
	)
	check(bool(imported.get("ok", false)), "store: legacy import stage")
	eq(int(imported["stage"].coins), 42, "store: legacy import coins")
	check(bool(imported["job_result"].get("ok", false)), "store: legacy import job")
	eq(str(imported["legacy_raw"]["stage_state"]).begins_with("v1|"), true, "store: legacy raw preserved")


# --- file backend (real user:// path) ----------------------------------

func _test_file_backend() -> void:
	var test_root := OS.get_environment("VV_QA_SAVE_ROOT")
	var root_dir := _test_root_dir(test_root, Time.get_ticks_usec())
	var store := SaveStoreScript.new(root_dir)
	store.set_profile("profil uji")
	var stage := StageScript.new(catalog)
	stage.set_map(2)
	stage.decode("v1|f=5|coins=7|tonics=3")
	var envelope := SaveProfileScript.build_slot("profil_uji", 1, 1, stage)
	var written := store.write_slot(1, envelope)
	check(bool(written.get("ok", false)), "file: slot written to user://")
	var read := store.read_slot(1)
	check(bool(read.get("ok", false)), "file: slot read back")
	eq(int((read.get("envelope", {}) as Dictionary).get("revision", 0)), 1, "file: revision survives disk")
	var party := PartyScript.new(catalog)
	party.equip(0, 1)
	var journal := JournalScript.new(catalog)
	check(bool(store.write_local(SaveProfileScript.build_local("profil_uji", party, journal)).get("ok", false)), "file: local written")
	check(bool(store.read_local().get("ok", false)), "file: local read back")
	var rows := store.slot_summaries()
	eq(rows.size(), 3, "file: three slot summaries")
	eq(int(rows[0].get("slot", 0)), 1, "file: slot summary order")
	check(bool(rows[0].get("ok", false)), "file: slot summary readable")
	store.clear_slot(1)
	store.clear_local()
	check(not bool(store.read_slot(1).get("ok", true)), "file: cleared slot is empty")
	DirAccess.remove_absolute(root_dir.path_join("profil_uji"))
	DirAccess.remove_absolute(root_dir)


# --- session -----------------------------------------------------------

func _test_session() -> void:
	var backend := SaveStoreScript.MemoryBackend.new()
	var store := SaveStoreScript.new("mem://session", backend)
	var session := SessionScript.new(catalog, store)
	eq(session.inventory.coins, 10, "session: fresh coins")
	eq(session.inventory.tonics, 1, "session: fresh tonics")
	eq(session.near_merchant(), false, "session: not at merchant on map 0")
	session.set_map(6)
	eq(session.near_merchant(), true, "session: merchant on map 6")

	session.inventory.tonics = 3
	session.stage.flags = 69
	session.party.hp[0] = 40
	session.party.equip(0, 2)
	session.party.jobs.jp[0][0] = 5
	session.party.jobs.learned[0][0] = 1
	session.journal.visit_map(6)
	var saved := session.save_slot(1)
	check(bool(saved.get("ok", false)), "session: save slot 1")
	eq(int(saved.get("revision", 0)), 1, "session: revision 1")

	# Mutate everything, then load and prove the round-trip.
	session.inventory.tonics = 0
	session.inventory.coins = 0
	session.stage.flags = 0
	session.party.hp[0] = 1
	session.party.equip(0, 0)
	session.party.jobs.jp[0][0] = 0
	session.party.jobs.learned[0][0] = 0
	var loaded := session.load_slot(1)
	check(bool(loaded.get("ok", false)), "session: load slot 1")
	eq(session.inventory.tonics, 3, "session: tonics restored from stage")
	eq(session.stage.flags, 69, "session: flags restored")
	eq(session.party.hp[0], 40, "session: HP restored from local")
	eq(int(session.party.equipped[0]), 2, "session: equipment restored from local")
	eq(int(session.party.jobs.jp[0][0]), 5, "session: JP restored")
	eq(int(session.party.jobs.learned[0][0]), 1, "session: learned restored")

	# A corrupt slot must not partially mutate the session.
	backend.write_text(store.slot_path(2), "{rusak")
	var flags_before := session.stage.flags
	var corrupt := session.load_slot(2)
	check(not bool(corrupt.get("ok", true)), "session: corrupt slot rejected")
	eq(session.stage.flags, flags_before, "session: corrupt slot leaves state unchanged")

	# Second save bumps revision, not overwrites silently.
	var second := session.save_slot(1)
	check(bool(second.get("ok", false)), "session: second save")
	eq(int(second.get("revision", 0)), 2, "session: revision 2")

	# Fresh session cannot load a different profile's save.
	var other_store := SaveStoreScript.new("mem://session", backend)
	other_store.set_profile("lain")
	var other := SessionScript.new(catalog, other_store)
	var foreign := other.load_slot(1)
	check(not bool(foreign.get("ok", true)), "session: other profile cannot load")

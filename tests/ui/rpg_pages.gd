extends Node
## Phase 8 Vector Flow RPG page tests. Drives the real menu scene so pages,
## focus markers and the deferred repaint path are exercised together.
##
## Run through the scene so autoloads (AudioService, SaveService, App) exist:
##   godot --headless --path . res://tests/rpg/RpgUiTestRunner.tscn
##
## Port ke Rust (gdext): helper pohon murni memakai VvRpgPages bila ekstensi
## dimuat; jika tidak, fallback implementasi GDScript asli (_gd_).

const SaveStoreScript = preload("res://core/rpg/save_store.gd")
const SessionScript = preload("res://core/rpg/rpg_session.gd")

var checks := 0
var failures := 0
var menu: VfMenu
var session: RpgSession
var store: RpgSaveStore
var backend


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	print("== Phase 8 Vector Flow RPG page tests ==")
	await get_tree().process_frame
	VfData.reset_shared()
	backend = SaveStoreScript.MemoryBackend.new()
	store = SaveStoreScript.new("mem://ui", backend)
	store.set_profile("lokal")
	session = SessionScript.new(null, store)
	SessionScript.install_shared(session)
	var packed: PackedScene = load("res://scenes/ui/VectorFlowMenu.tscn")
	menu = packed.instantiate()
	menu.auto_open = false
	menu.audio_enabled = false
	get_tree().root.add_child(menu)
	await get_tree().process_frame
	menu.open()
	await get_tree().process_frame

	await _test_inventory()
	await _test_gear()
	await _test_jobs()
	await _test_save()
	await _test_journal_map_party()
	_test_unique_actions()

	menu.queue_free()
	await get_tree().process_frame
	print("== %d checks, %d failures ==" % [checks, failures])
	get_tree().quit(1 if failures > 0 else 0)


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


func _page(page_name: String) -> Variant:
	menu.goto_page(page_name, {"silent": true})
	return menu._pages[page_name]


func _find_by_meta(node: Node, key: String, value: int) -> Button:
	if ClassDB.class_exists("VvRpgPages"):
		return ClassDB.class_call_static("VvRpgPages", "find_by_meta", node, key, value)
	return _gd_find_by_meta(node, key, value)


# --- Inventori ---------------------------------------------------------

func _test_inventory() -> void:
	var page: Variant = _page("inventory")
	await get_tree().process_frame
	session.party.hp[0] = 50
	session.inventory.tonics = 2
	session.notify()
	await get_tree().process_frame
	var use_button: Button = page._use
	var buy_button: Button = page._buy
	check(not use_button.disabled, "inventory: use enabled with injury and tonic")
	check(buy_button.disabled, "inventory: buy disabled away from merchant")
	check(str(buy_button.tooltip_text).contains("Pedagang"), "inventory: buy reason names merchant")
	eq(int(page._target_bar.value), 50, "inventory: preview does not mutate HP")
	use_button.pressed.emit()
	eq(session.party.hp[0], 70, "inventory: tonic healed most injured")
	eq(session.inventory.tonics, 1, "inventory: tonic consumed once")
	check(int(page._target_bar.value) >= 50, "inventory: repaint after use")

	# Shop only near the merchant (Pasar Titik, map 6).
	session.set_map(6)
	await get_tree().process_frame
	check(not buy_button.disabled, "inventory: buy enabled at merchant")
	var coins_before := session.inventory.coins
	buy_button.pressed.emit()
	eq(session.inventory.coins, coins_before - 5, "inventory: buy spends one price")
	session.inventory.coins = 0
	session.notify()
	await get_tree().process_frame
	check(buy_button.disabled, "inventory: buy disabled without coins")
	buy_button.pressed.emit()
	eq(session.inventory.coins, 0, "inventory: failed buy never goes negative")


# --- Perlengkapan ------------------------------------------------------

func _test_gear() -> void:
	var page: Variant = _page("gear")
	await get_tree().process_frame
	data_select(0)
	await get_tree().process_frame
	var equipment_before := int(session.party.equipped[0])
	var option := _find_by_meta(page, "vf_item", 1)
	check(option != null, "gear: equipment option exists")
	if option != null:
		option.pressed.emit()
		await get_tree().process_frame
		eq(int(session.party.equipped[0]), equipment_before, "gear: preview does not equip")
		check(str(page._preview.text).contains("16"), "gear: preview shows new ATK")
		var confirm: Button = page._confirm
		check(not confirm.disabled, "gear: confirm enabled for change")
		confirm.pressed.emit()
		await get_tree().process_frame
		eq(int(session.party.equipped[0]), 1, "gear: confirm equips once")
		check(confirm.disabled, "gear: confirm disabled after equipping")

	# Cancel throws the pending selection away.
	var option2 := _find_by_meta(page, "vf_item", 2)
	if option2 != null:
		option2.pressed.emit()
		await get_tree().process_frame
		var cancel: Button = page._cancel
		check(not cancel.disabled, "gear: cancel enabled with pending change")
		cancel.pressed.emit()
		await get_tree().process_frame
		eq(int(session.party.equipped[0]), 1, "gear: cancel keeps old equipment")

	# Talisman shares the same preview/confirm discipline.
	var talisman_chip := _find_by_meta(page, "vf_talisman", 2)
	check(talisman_chip != null, "gear: talisman option exists")
	if talisman_chip != null:
		talisman_chip.pressed.emit()
		await get_tree().process_frame
		eq(int(session.party.talisman), 0, "gear: talisman preview does not mutate")
		var talisman_confirm: Button = page._talisman_confirm
		check(not talisman_confirm.disabled, "gear: talisman confirm enabled")
		talisman_confirm.pressed.emit()
		await get_tree().process_frame
		eq(int(session.party.talisman), 2, "gear: talisman applied")

	# In battle the reason is explicit and the mutation is refused.
	session.set_in_battle(true)
	await get_tree().process_frame
	var locked_option := _find_by_meta(page, "vf_item", 0)
	if locked_option != null:
		locked_option.pressed.emit()
		await get_tree().process_frame
		var locked_confirm: Button = page._confirm
		check(locked_confirm.disabled, "gear: confirm disabled in battle")
		check(str(locked_confirm.tooltip_text).contains("pertarungan"), "gear: battle reason is explicit")
		var equipped_now := int(session.party.equipped[0])
		locked_confirm.pressed.emit()
		eq(int(session.party.equipped[0]), equipped_now, "gear: battle press cannot mutate")
	session.set_in_battle(false)
	await get_tree().process_frame


# --- Skill & Job -------------------------------------------------------

func _test_jobs() -> void:
	var page: Variant = _page("jobs")
	await get_tree().process_frame
	data_select(0)
	await get_tree().process_frame
	session.party.jobs.jp[0][0] = 5
	session.notify()
	await get_tree().process_frame
	var skill0 := _find_by_meta(page, "vf_skill", 0)
	check(skill0 != null, "jobs: skill row exists")
	if skill0 != null:
		skill0.pressed.emit()
		await get_tree().process_frame
		var learn: Button = page._learn
		check(not learn.disabled, "jobs: learn enabled with JP")
		learn.pressed.emit()
		await get_tree().process_frame
		eq(int(session.party.jobs.learned[0][0]), 1, "jobs: learned bit set")
		eq(session.party.jobs.available_jp(0, 0), 0, "jobs: available JP never negative")
		check(learn.disabled, "jobs: learned skill disabled")

	# Insufficient JP: explicit reason, no mutation.
	var skill1 := _find_by_meta(page, "vf_skill", 1)
	if skill1 != null:
		skill1.pressed.emit()
		await get_tree().process_frame
		var learn2: Button = page._learn
		check(learn2.disabled, "jobs: learn disabled without JP")
		check(str(learn2.tooltip_text).contains("JP"), "jobs: JP reason is explicit")
		learn2.pressed.emit()
		eq(int(session.party.jobs.learned[0][0]), 1, "jobs: refused learn changes nothing")

	# Enough JP unlocks the prerequisite skill exactly once.
	session.party.jobs.jp[0][0] = 12
	session.notify()
	await get_tree().process_frame
	(skill1 as Button).pressed.emit()
	await get_tree().process_frame
	(page._learn as Button).pressed.emit()
	await get_tree().process_frame
	eq(int(session.party.jobs.learned[0][0]), 3, "jobs: second skill learned")
	eq(int(session.party.jobs.spent_jp(0, 3)), 12, "jobs: spent JP derived")

	# Secondary job confirm / cancel.
	var job_chip := _find_by_meta(page, "vf_job", 1)
	check(job_chip != null, "jobs: secondary option exists")
	if job_chip != null:
		job_chip.pressed.emit()
		await get_tree().process_frame
		eq(int(session.party.secondary[0]), 255, "jobs: secondary preview does not mutate")
		var job_confirm: Button = page._job_confirm
		check(not job_confirm.disabled, "jobs: secondary confirm enabled")
		job_confirm.pressed.emit()
		await get_tree().process_frame
		eq(int(session.party.secondary[0]), 1, "jobs: secondary applied")


# --- Simpan ------------------------------------------------------------

func _test_save() -> void:
	var page: Variant = _page("save")
	await get_tree().process_frame
	session.inventory.coins = 42
	session.inventory.tonics = 4
	session.party.hp[0] = 33
	session.party.equip(0, 2)
	session.notify()
	await get_tree().process_frame
	page._selected_slot = 1
	(page._save as Button).pressed.emit()
	await get_tree().process_frame
	check(bool(backend.exists(store.slot_path(1))), "save: slot file written")
	check(bool(backend.exists(store.local_path())), "save: local profile file written separately")
	var slot_read := store.read_slot(1)
	check(bool(slot_read.get("ok", false)), "save: slot readable")
	eq(int((slot_read["envelope"] as Dictionary).get("revision", 0)), 1, "save: revision 1")

	session.inventory.coins = 0
	session.inventory.tonics = 0
	session.party.hp[0] = 1
	session.party.equip(0, 0)
	session.notify()
	await get_tree().process_frame
	(page._load as Button).pressed.emit()
	await get_tree().process_frame
	eq(session.inventory.coins, 42, "save: coins round-trip")
	eq(session.inventory.tonics, 4, "save: tonics round-trip")
	eq(session.party.hp[0], 33, "save: HP round-trip from local")
	eq(int(session.party.equipped[0]), 2, "save: equipment round-trip from local")

	# Corrupt slot: reported, load disabled, never silently overwritten.
	backend.write_text(store.slot_path(2), "{rusak")
	page._selected_slot = 2
	page.refresh()
	check(str(page._slot.text).contains("rusak"), "save: corrupt slot reported")
	check((page._load as Button).disabled, "save: corrupt slot cannot load")

	# Profiles are separate namespaces.
	page._profile.text = "lain"
	(page._profile_apply as Button).pressed.emit()
	await get_tree().process_frame
	page._selected_slot = 1
	page.refresh()
	check((page._load as Button).disabled, "save: other profile sees no slot")
	page._profile.text = "lokal"
	(page._profile_apply as Button).pressed.emit()
	await get_tree().process_frame
	page._selected_slot = 1
	page.refresh()
	check(not (page._load as Button).disabled, "save: original profile slot still there")


# --- Jurnal, Peta, Regu ------------------------------------------------

func _test_journal_map_party() -> void:
	var journal: Variant = _page("journal")
	await get_tree().process_frame
	session.stage.flags = session.catalog.flag_bit("FLAG_QUEST")
	session.notify()
	await get_tree().process_frame
	check(str(journal._main_text.text).contains("Kunci Danau"), "journal: flag advances objective")
	var enemy_id := str(session.catalog.all_enemies()[0].get("stable_id", ""))
	session.mark_enemy_defeated(enemy_id)
	await get_tree().process_frame
	check(journal._bestiary_rows.get_child_count() > 0, "journal: bestiary rows exist")
	if journal._bestiary_rows.get_child_count() > 0:
		var first_bestiary := journal._bestiary_rows.get_child(0) as Label
		check(first_bestiary != null and first_bestiary.text.contains("dilihat"), "journal: bestiary row shows progress")

	var map: Variant = _page("map")
	await get_tree().process_frame
	var chip := _find_by_meta(map, "vf_map", 1)
	if chip != null:
		chip.pressed.emit()
		await get_tree().process_frame
		check(str(map._name.text).contains("belum dikunjungi"), "map: undiscovered region")
		session.journal.visit_map(1)
		session.notify()
		await get_tree().process_frame
		check(str(map._name.text).contains("dikunjungi") and not str(map._name.text).contains("belum"), "map: discovery updates the page")

	var party: Variant = _page("party")
	await get_tree().process_frame
	check(str(party._skills.text) != "", "party: skill list rendered")
	check(str(party._progress.text).contains("JP per job"), "party: job progress rendered")


func data_select(index: int) -> void:
	VfData.shared().select_ally(index)


# --- No duplicate controls --------------------------------------------

func _test_unique_actions() -> void:
	for page_name in VfMenu.PAGE_ORDER:
		menu.goto_page(page_name, {"silent": true})
		var seen := {}
		var duplicates: Array[String] = []
		_collect_actions(menu._root, seen, duplicates)
		check(duplicates.is_empty(), "no duplicate actions in %s: %s" % [page_name, ", ".join(duplicates)])


func _collect_actions(node: Node, seen: Dictionary, duplicates: Array[String]) -> void:
	if ClassDB.class_exists("VvRpgPages"):
		duplicates.assign(ClassDB.class_call_static("VvRpgPages", "collect_actions", node, seen))
		return
	_gd_collect_actions(node, seen, duplicates)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_find_by_meta(node: Node, key: String, value: int) -> Button:
	if node is Button and node.has_meta(key) and int(node.get_meta(key)) == value:
		return node as Button
	for child in node.get_children():
		var found := _gd_find_by_meta(child, key, value)
		if found != null:
			return found
	return null


func _gd_collect_actions(node: Node, seen: Dictionary, duplicates: Array[String]) -> void:
	for child in node.get_children():
		if child is Control:
			var control := child as Control
			var action := str(control.get_meta("vf_action", ""))
			if action != "" and control.is_visible_in_tree() and control.focus_mode != Control.FOCUS_NONE:
				if seen.has(action):
					duplicates.append(action)
				seen[action] = true
		_gd_collect_actions(child, seen, duplicates)

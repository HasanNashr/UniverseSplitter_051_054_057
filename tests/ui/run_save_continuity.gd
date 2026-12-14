extends Node
## End-to-end save continuity: play a mixed run in the real world scene, save
## to a slot, restart the session and the world, load the slot and compare
## every persisted subsystem one by one (map, tile position, party, inventory,
## coins, journal, flags, chest/puzzle progress).
##
## Also covers repeated overwrite of one slot, an old v2 slot without embedded
## party/journal, and Continue from the title after a restart.
##
## Run with a disposable native save root (never the real user:// saves):
##   VV_QA_SAVE_ROOT=E:/Hermes/cache/scratch/vv_qa_saves \
##   godot --headless --path . res://tests/ui/SaveContinuityRunner.tscn

const WorldScene = preload("res://scenes/world/WorldPhase9.tscn")
const MainScene = preload("res://scenes/boot/Main.tscn")
const PlayerMover = preload("res://scripts/world/player_mover.gd")

const PROFILE := "kontinuitas"

var checks := 0
var failures := 0
var root := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	root = OS.get_environment("VV_QA_SAVE_ROOT")
	if root == "":
		print("FAIL: VV_QA_SAVE_ROOT must point at a disposable native save directory.")
		get_tree().quit(1)
		return
	var created := DirAccess.make_dir_recursive_absolute(root)
	if created != OK and created != ERR_ALREADY_EXISTS:
		print("FAIL: cannot create save root: ", root)
		get_tree().quit(1)
		return
	print("== Save continuity tests ==")
	await _test_midrun_restart()
	await _test_repeated_overwrite()
	await _test_old_slot_compatibility()
	await _test_save_page_roundtrip()
	await _test_quick_save_roundtrip()
	await _test_continue_from_title()
	print(_summary())
	get_tree().quit(1 if failures > 0 else 0)


# --- Assertions ---------------------------------------------------------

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


## One check per snapshot section; mismatches are printed with their path.
func _section(name: String, expected: Variant, actual: Variant) -> void:
	var problems: Array = []
	_collect_diff(name, expected, actual, problems)
	checks += 1
	if not problems.is_empty():
		failures += 1
		print("FAIL: %s (%d difference(s))" % [name, problems.size()])
		for problem in problems.slice(0, 12):
			print("   - ", problem)


## Port ke Rust (gdext): diff snapshot dan utilitas kamus memakai
## VvRunSaveContinuity bila ekstensi dimuat; asersi tetap di GDScript.
func _collect_diff(path: String, a: Variant, b: Variant, out: Array) -> void:
	if ClassDB.class_exists("VvRunSaveContinuity"):
		ClassDB.class_call_static("VvRunSaveContinuity", "collect_diff", path, a, b, out)
		return
	_gd_collect_diff(path, a, b, out)


func _find_key(data: Dictionary, key: String) -> Variant:
	if ClassDB.class_exists("VvRunSaveContinuity"):
		return ClassDB.class_call_static("VvRunSaveContinuity", "find_key", data, key)
	return _gd_find_key(data, key)


func _sorted_string_keys(data: Dictionary) -> Array:
	if ClassDB.class_exists("VvRunSaveContinuity"):
		return ClassDB.class_call_static("VvRunSaveContinuity", "sorted_string_keys", data)
	return _gd_sorted_string_keys(data)


func _sorted_int_keys(data: Dictionary) -> Array:
	if ClassDB.class_exists("VvRunSaveContinuity"):
		return ClassDB.class_call_static("VvRunSaveContinuity", "sorted_int_keys", data)
	return _gd_sorted_int_keys(data)


func _summary() -> String:
	if ClassDB.class_exists("VvRunSaveContinuity"):
		return ClassDB.class_call_static("VvRunSaveContinuity", "summary", checks, failures)
	return _gd_summary()


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_summary() -> String:
	return "== SAVE CONTINUITY: %d checks, %d failures ==" % [checks, failures]


func _gd_collect_diff(path: String, a: Variant, b: Variant, out: Array) -> void:
	if a is Dictionary and b is Dictionary:
		var keys := {}
		for key in a:
			keys[str(key)] = true
		for key in b:
			keys[str(key)] = true
		var ordered: Array = keys.keys()
		ordered.sort()
		for key in ordered:
			_gd_collect_diff(path + "." + str(key), _gd_find_key(a, str(key)), _gd_find_key(b, str(key)), out)
		return
	if a is Array and b is Array:
		if (a as Array).size() != (b as Array).size():
			out.append("%s size %d != %d" % [path, (a as Array).size(), (b as Array).size()])
			return
		for i in (a as Array).size():
			_gd_collect_diff("%s[%d]" % [path, i], a[i], b[i], out)
		return
	if typeof(a) in [TYPE_INT, TYPE_FLOAT] and typeof(b) in [TYPE_INT, TYPE_FLOAT]:
		if not is_equal_approx(float(a), float(b)):
			out.append("%s %s != %s" % [path, str(a), str(b)])
		return
	if a != b:
		out.append("%s %s != %s" % [path, str(a), str(b)])


func _gd_find_key(data: Dictionary, key: String) -> Variant:
	for candidate in data:
		if str(candidate) == key:
			return data[candidate]
	return null


# --- Fixtures -----------------------------------------------------------

func _case_dir(name: String) -> String:
	var dir := root.path_join("%s_%d" % [name, Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(dir)
	return dir


func _new_session(dir: String) -> RpgSession:
	var store := RpgSaveStore.new(dir)
	store.set_profile(PROFILE)
	var session := RpgSession.new(RpgCatalog.from_legacy(), store)
	RpgSession.install_shared(session)
	return session


func _boot_world() -> Node:
	var world: Node = WorldScene.instantiate()
	add_child(world)
	await get_tree().process_frame
	world.controller.encounters_enabled = false
	world.controller.set_physics_process(false)
	return world


func _drop_world(world: Node) -> void:
	get_tree().paused = false
	if world != null and is_instance_valid(world):
		world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	RpgSession.reset_shared()
	VfData.reset_shared()


# --- Play helpers (all go through the real controller/session) ----------

func _walk(world: Node, mask: int, ticks: int) -> void:
	var controller = world.controller
	controller.external_mask = mask
	for i in ticks:
		controller.fixed_tick()
	controller.external_mask = -1


func _drain_dialogue(controller) -> void:
	var guard := 0
	while controller.dialogue_active and guard < 200:
		controller.advance_dialogue()
		guard += 1


func _stand_and_interact(world: Node, at: Vector2) -> void:
	world.controller.enter_map(world.state.map_index, at)
	world.controller.fixed_tick()
	world.controller.interact()
	_drain_dialogue(world.controller)


func _talk_to_first_npc(world: Node) -> String:
	for npc in world.defs.npcs_on(world.state.map_index):
		var center: Vector2 = world.controller._center_of(npc)
		_stand_and_interact(world, center)
		return str(npc.get("stable_id", ""))
	return ""


func _read_first_sign(world: Node) -> String:
	for sign in world.defs.signs_on(world.state.map_index):
		var center: Vector2 = world.controller._center_of(sign)
		_stand_and_interact(world, center)
		return str(sign.get("stable_id", ""))
	return ""


func _open_first_chest(world: Node) -> String:
	for map_index in range(world.defs.maps.size()):
		var chests: Array = world.defs.chests_on(map_index)
		if chests.is_empty():
			continue
		var chest: Dictionary = chests[0]
		var center: Vector2 = world.controller._center_of(chest)
		world.controller.enter_map(map_index, center)
		world.controller.fixed_tick()
		world.controller.interact()
		_drain_dialogue(world.controller)
		return str(chest.get("stable_id", ""))
	return ""


func _fight(world: Node) -> Dictionary:
	var controller = world.controller
	controller.enter_map(1, Vector2(112, 24))
	var enemy: Dictionary = world.defs.enemies_on(1)[0]
	controller.start_battle({
		"kind": int(enemy.get("kind", 0)),
		"hp": 45,
		"stable_id": str(enemy.get("stable_id", "")),
		"trainer": false,
	})
	await get_tree().process_frame
	var result: Dictionary = controller.resolve_battle_auto()
	await get_tree().process_frame
	if world.battle_scene != null and is_instance_valid(world.battle_scene):
		world.battle_scene._on_overlay_continue()
	await get_tree().process_frame
	controller.set_physics_process(false)
	return result


# --- Snapshot -----------------------------------------------------------

func _snapshot(world: Node, session: RpgSession) -> Dictionary:
	var state = world.state
	var tile: Vector2i = world.controller.tile_of(state.player_pos)
	return {
		"map": int(state.map_index),
		"tile": "%d,%d" % [tile.x, tile.y],
		"pos": [state.player_pos.x, state.player_pos.y],
		"facing": [state.facing.x, state.facing.y],
		"stamina": float(state.stamina),
		"stage_state": state.stage_state_text(),
		"flags": int(state.flags),
		"party": session.party.to_dict(),
		"inventory": session.inventory.to_dict(),
		"journal": session.journal.to_dict(),
		"chests": _sorted_string_keys(state.chest_taken),
		"clues": state.clues.duplicate(true),
		"visited": _sorted_int_keys(state.visited),
		"talked": _sorted_string_keys(state.talked),
		"portal_uses": int(state.portal_uses),
		"ticks": int(state.ticks),
		"session_pos": [session.position.x, session.position.y],
		"session_slot": int(session.current_slot),
		"session_revision": int(session.revision),
	}


func _compare_snapshot(expected: Dictionary, actual: Dictionary, skip: Array = []) -> void:
	for key in expected:
		if skip.has(key):
			continue
		_section("continuity." + str(key), expected[key], actual.get(key))


func _gd_sorted_string_keys(data: Dictionary) -> Array:
	var keys: Array = []
	for key in data:
		keys.append(str(key))
	keys.sort()
	return keys


func _gd_sorted_int_keys(data: Dictionary) -> Array:
	var keys: Array = []
	for key in data:
		keys.append(int(key))
	keys.sort()
	return keys


# --- 1. Mid-run save, restart, load -------------------------------------

func _test_midrun_restart() -> void:
	print("-- mid-run save, restart, load --")
	var dir := _case_dir("midrun")
	var session := _new_session(dir)
	var world := await _boot_world()

	# Real field movement from the village spawn.
	world.controller.enter_map(0, world.defs.spawn(0))
	var start_pos: Vector2 = world.state.player_pos
	_walk(world, PlayerMover.BTN_RIGHT, 12)
	check(world.state.player_pos != start_pos, "walking moves the player on the map")

	# NPC talk, sign clue, chest.
	world.controller.enter_map(1, Vector2(112, 24))
	var talked := _talk_to_first_npc(world)
	check(talked != "", "talked to an NPC")
	var sign_id := _read_first_sign(world)
	check(sign_id != "", "read a sign for a journal clue")
	var chest_id := _open_first_chest(world)
	check(chest_id != "", "opened a chest")
	check(world.state.chest_taken.has(chest_id), "chest recorded as taken")

	# Real battle, then party progression from its rewards.
	var battle := await _fight(world)
	check(str(battle.get("outcome", "")) == "won", "battle resolved as a win")
	session.equip(0, 1)
	session.set_talisman(1)
	session.set_secondary(0, 1)
	world.state.party.jobs.jp[0][0] = 6
	check(bool(session.learn_skill(0, 0, 0).get("ok", false)), "learned a skill after battle")
	world.state.party.damage(1, 30)
	check(bool(session.use_tonic().get("ok", false)), "used a tonic")

	# Merchant purchase, vector gate puzzle, crate on the plate, quest flag.
	world.controller.enter_map(6, world.defs.spawn(6))
	session.sync_context()
	check(bool(session.buy_tonic().get("ok", false)), "bought a tonic at the merchant")
	world.controller.enter_map(5, Vector2(176, 48))
	world.controller.submit_vector_gate(Vector2i(4, 5))
	_drain_dialogue(world.controller)
	check(bool(world.state.stage.vg), "vector gate solved")
	world.controller.enter_map(2, world.defs.spawn(2))
	var plates: Array = world.defs.plates_on(2)
	if not plates.is_empty():
		var tile: Array = (plates[0] as Dictionary)["tile"]
		world.state.set_crate_tile(2, Vector2i(int(tile[0]), int(tile[1])))
	check(bool(world.controller.gate_open(world.defs.gate_by_id(2, 2))), "plate gate open with the crate")
	world.controller.run_command("flag:FLAG_QUEST")
	check(bool(world.state.has_flag_name("FLAG_QUEST")), "quest flag set")
	check(bool(session.grant_reward("side_quest").get("first_time", false)), "side quest reward granted once")

	# End on a non-spawn tile so position restore is meaningful.
	world.controller.enter_map(2, Vector2(40, 72))
	_walk(world, PlayerMover.BTN_RIGHT, 5)

	# Save through the same open-menu path the Save page uses.
	world.open_menu()
	await get_tree().process_frame
	var saved := session.save_slot(1)
	check(bool(saved.get("ok", false)), "slot 1 saved")
	var expected := _snapshot(world, session)
	world.close_menu()
	await get_tree().process_frame

	var stored := session.store.read_slot(1)
	check(bool(stored.get("ok", false)), "slot 1 readable on disk")
	if bool(stored.get("ok", false)):
		var envelope: Dictionary = stored["envelope"]
		check(envelope.has("party") and envelope.has("journal"), "slot embeds party and journal")
		check(envelope.has("field_snapshot"), "slot embeds the field snapshot")
		eq(int(envelope.get("revision", 0)), 1, "first save revision is one")

	# Restart: drop the world and the session, keep only the save directory.
	await _drop_world(world)
	var session2 := _new_session(dir)
	var world2 := await _boot_world()
	check(session2.stage.flags == 0 and session2.stage.coins == 10, "restart starts from a fresh session")
	var loaded := session2.load_slot(1)
	check(bool(loaded.get("ok", false)), "slot 1 loads after restart")
	await get_tree().process_frame
	var actual := _snapshot(world2, session2)
	_compare_snapshot(expected, actual)
	eq(int(loaded.get("revision", 0)), int(expected["session_revision"]), "loaded revision matches the saved one")

	# Loading must not pay a granted reward a second time.
	var coins_after := session2.inventory.coins
	var repeat := session2.grant_reward("side_quest")
	check(not bool(repeat.get("first_time", true)), "side quest reward is not paid twice after reload")
	eq(session2.inventory.coins, coins_after, "reload does not duplicate coins")

	# Saving another slot must not contaminate slot 1 through the shared
	# local.json (slot 1 carries its own embedded party/journal).
	session2.party.hp[0] = 7
	session2.inventory.add_coins(13)
	session2.journal.visit_map(7)
	check(bool(session2.save_slot(2).get("ok", false)), "slot 2 saved over slot 1's local profile")
	check(bool(session2.load_slot(1).get("ok", false)), "slot 1 reloads after slot 2 save")
	var again := _snapshot(world2, session2)
	_compare_snapshot(expected, again)
	await _drop_world(world2)


# --- 2. Repeated overwrite of the same slot -----------------------------

func _test_repeated_overwrite() -> void:
	print("-- repeated overwrite of one slot --")
	var dir := _case_dir("overwrite")
	var session := _new_session(dir)
	session.set_map(3)
	session.position = Vector2(80, 96)
	var revisions: Array = []
	for i in 3:
		session.inventory.add_coins(5)
		session.party.jobs.jp[0][0] = mini(12, int(session.party.jobs.jp[0][0]) + 2)
		session.party.hp[0] = maxi(1, int(session.party.hp[0]) - 7)
		session.journal.mark_enemy_seen("enemy:01-hutan-titik:00")
		var saved := session.save_slot(1)
		check(bool(saved.get("ok", false)), "overwrite %d accepted" % (i + 1))
		revisions.append(int(saved.get("revision", 0)))
	eq(revisions, [1, 2, 3], "revision increases on each overwrite")
	var final_party := session.party.to_dict()
	var final_journal := session.journal.to_dict()
	var final_coins := session.inventory.coins

	var fresh := _new_session(dir)
	var loaded := fresh.load_slot(1)
	check(bool(loaded.get("ok", false)), "overwritten slot loads")
	_section("overwrite.party", final_party, fresh.party.to_dict())
	_section("overwrite.journal", final_journal, fresh.journal.to_dict())
	eq(fresh.inventory.coins, final_coins, "coins are not duplicated across overwrites")
	eq(fresh.inventory.coins, 25, "coins equal the real total (10 + 3 x 5)")
	eq(int(fresh.revision), 3, "loaded revision is the last one")

	# Saving the just-loaded slot continues the same revision chain.
	fresh.inventory.add_coins(1)
	var resaved := fresh.save_slot(1)
	check(bool(resaved.get("ok", false)), "save after load accepted")
	eq(int(resaved.get("revision", 0)), 4, "save after load continues the revision chain")
	var again := _new_session(dir)
	check(bool(again.load_slot(1).get("ok", false)), "reload after post-load save")
	eq(again.inventory.coins, 26, "post-load save keeps exactly one extra coin")


# --- 3. Old slot compatibility (before embedded party/journal) ----------

func _test_old_slot_compatibility() -> void:
	print("-- old v2 slot without embedded party/journal --")
	var dir := _case_dir("oldslot")
	var store := RpgSaveStore.new(dir)
	store.set_profile(PROFILE)
	var catalog := RpgCatalog.from_legacy()
	var stage := RpgStageState.new(catalog)
	stage.set_map(3)
	stage.decode("v1|f=69|coins=33|tonics=4|sq=1|fc=2")
	var party := RpgParty.new(catalog)
	party.hp[0] = 12
	party.equip(0, 2)
	party.jobs.jp[0][0] = 7
	var journal := RpgJournal.new(catalog)
	journal.visit_map(3)
	journal.mark_enemy_seen("enemy:01-hutan-titik:00")

	var old_slot := RpgSaveProfile.build_slot(PROFILE, 1, 3, stage, Vector2(80, 96))
	check(not old_slot.has("party"), "fixture really is an old-style slot")
	check(bool(store.write_slot(1, old_slot).get("ok", false)), "old slot written")
	check(bool(store.write_local(RpgSaveProfile.build_local(PROFILE, party, journal)).get("ok", false)), "old local profile written")

	var session := _new_session(dir)
	# Prime unrelated state so a fallback that forgets to reset would leak.
	session.party.hp[0] = 1
	session.party.jobs.jp[2][2] = 9
	session.journal.granted_rewards["primed"] = true
	var loaded := session.load_slot(1)
	check(bool(loaded.get("ok", false)), "old slot loads")
	eq(session.stage.coins, 33, "old slot coins")
	eq(session.stage.map_id, 3, "old slot map")
	eq(session.position, Vector2(80, 96), "old slot position")
	eq(int(session.party.hp[0]), 12, "old slot party HP from local profile")
	eq(int(session.party.equipped[0]), 2, "old slot equipment from local profile")
	eq(int(session.party.jobs.jp[0][0]), 7, "old slot JP from local profile")
	check(not session.journal.granted_rewards.has("primed"), "old slot journal replaces primed entries")

	# The next save upgrades the old slot to the embedded format.
	var upgraded := session.save_slot(1)
	check(bool(upgraded.get("ok", false)), "old slot upgrades on next save")
	eq(int(upgraded.get("revision", 0)), 4, "upgrade keeps the revision chain")

	var fresh := _new_session(dir)
	check(bool(fresh.load_slot(1).get("ok", false)), "upgraded slot loads")
	eq(int(fresh.party.hp[0]), 12, "upgraded slot embeds party")
	eq(int(fresh.party.equipped[0]), 2, "upgraded slot embeds equipment")
	eq(fresh.stage.coins, 33, "upgraded slot keeps coins")

	# Once embedded, a stale local profile must not override the slot.
	store.write_local(RpgSaveProfile.build_local(PROFILE, RpgParty.new(catalog), RpgJournal.new(catalog)))
	var poisoned := _new_session(dir)
	check(bool(poisoned.load_slot(1).get("ok", false)), "upgraded slot loads with a stale local profile")
	eq(int(poisoned.party.hp[0]), 12, "embedded party wins over stale local data")

	# A slot from a version that embedded party/journal but had no field
	# snapshot must still restore the world block and the embedded party.
	var no_snapshot := RpgSaveProfile.build_slot(PROFILE, 2, 1, stage, Vector2(64, 80))
	no_snapshot["party"] = party.to_dict()
	no_snapshot["journal"] = journal.to_dict()
	check(bool(store.write_slot(2, no_snapshot).get("ok", false)), "slot without field snapshot written")
	var mid := _new_session(dir)
	check(bool(mid.load_slot(2).get("ok", false)), "slot without field snapshot loads")
	eq(mid.position, Vector2(64, 80), "position comes from the slot world block")
	eq(int(mid.party.hp[0]), 12, "embedded party loads without a field snapshot")
	eq(mid.stage.coins, 33, "stage loads without a field snapshot")


# --- 4. Save page UI: save, overwrite with confirmation, load -----------

func _test_save_page_roundtrip() -> void:
	print("-- Save page UI: save, overwrite with confirmation, load --")
	var dir := _case_dir("savepage")
	var session := _new_session(dir)
	var world := await _boot_world()

	world.controller.enter_map(3, world.defs.spawn(3))
	_walk(world, PlayerMover.BTN_RIGHT, 8)
	world.state.stage.coins = 44
	world.state.stage.tonics = 5
	session.sync_supplies_from_stage()
	session.equip(0, 1)
	session.set_talisman(1)
	session.party.hp[0] = 55
	session.party.jobs.jp[0][0] = 5
	session.journal.mark_enemy_seen("enemy:01-hutan-titik:00")

	world.open_menu()
	await get_tree().process_frame
	var menu = world.menu_layer
	menu.goto_page("save", {"silent": true})
	var page = menu._pages["save"]
	page._selected_slot = 1
	page.refresh()

	# First save through the actual Simpan button.
	page._save.pressed.emit()
	await get_tree().process_frame
	check(bool(session.store.read_slot(1).get("ok", false)), "Save page writes slot 1")
	var expected := _snapshot(world, session)
	eq(int(expected["session_revision"]), 1, "Save page save starts revision one")

	# Save slot 2, then go back to slot 1: overwriting another slot asks first.
	page._selected_slot = 2
	page.refresh()
	page._save.pressed.emit()
	await get_tree().process_frame
	check(bool(session.store.read_slot(2).get("ok", false)), "Save page writes slot 2 too")
	_walk(world, PlayerMover.BTN_LEFT, 8)
	world.state.party.damage(0, 20)
	session.inventory.add_coins(9)
	session.equip(0, 2)
	session.set_talisman(2)
	session.party.jobs.jp[0][1] = 4
	session.journal.visit_map(4)
	page._selected_slot = 1
	page.refresh()
	page._save.pressed.emit()
	await get_tree().process_frame
	var dialog := _find_child_class(page, "ConfirmationDialog")
	check(dialog != null, "Save page asks before overwriting another slot")
	if dialog != null:
		dialog.confirmed.emit()
		await get_tree().process_frame
	var overwritten := session.store.read_slot(1)
	check(bool(overwritten.get("ok", false)), "overwritten slot readable")
	if bool(overwritten.get("ok", false)):
		eq(int((overwritten["envelope"] as Dictionary).get("revision", 0)), 2, "confirmed overwrite bumps the revision")
	var expected2 := _snapshot(world, session)

	# Move to another map, mutate again, then load through the Muat button.
	world.controller.enter_map(6, world.defs.spawn(6))
	_walk(world, PlayerMover.BTN_UP, 6)
	world.state.party.damage(2, 25)
	session.inventory.add_coins(3)
	session.journal.visit_map(7)
	page._load.pressed.emit()
	# Freeze the field before the deferred menu close unpauses it, so the
	# comparison is against the loaded snapshot, not extra live ticks.
	world.controller.set_physics_process(false)
	await get_tree().process_frame
	await get_tree().process_frame
	check(not world.menu_open, "load from the page closes the menu")
	var actual := _snapshot(world, session)
	_compare_snapshot(expected2, actual)
	await _drop_world(world)


func _find_child_class(node: Node, class_name_value: String) -> Node:
	for child in node.get_children():
		if child.is_class(class_name_value):
			return child
		var found := _find_child_class(child, class_name_value)
		if found != null:
			return found
	return null


# --- 5. Quick save payload (Continue "Simpanan cepat", in memory) ------

func _test_quick_save_roundtrip() -> void:
	print("-- quick save payload (Continue quick path, in memory) --")
	var dir := _case_dir("quicksave")
	var session := _new_session(dir)
	var world := await _boot_world()
	world.controller.enter_map(4, world.defs.spawn(4))
	_walk(world, PlayerMover.BTN_RIGHT, 7)
	world.state.stage.coins = 61
	session.sync_supplies_from_stage()
	session.party.hp[0] = 33
	session.equip(0, 1)
	session.journal.mark_enemy_seen("enemy:01-hutan-titik:00")
	session.journal.granted_rewards["side_quest"] = true
	var payload: Dictionary = world.quick_save_payload()
	check(payload.has("world") and payload.has("session"), "quick save carries world and session")
	var expected := _snapshot(world, session)
	# The same JSON round-trip SaveService performs on disk.
	var stored: Dictionary = JSON.parse_string(JSON.stringify(payload))

	# Wipe everything, then apply the quick save exactly like Continue does.
	session.reset_new()
	world.controller.reset_world()
	check(session.journal.granted_rewards.is_empty(), "reset clears the journal")
	world.controller.set_physics_process(false)
	check(world.apply_quick_save(stored), "quick save applies")
	await get_tree().process_frame
	var actual := _snapshot(world, session)
	_compare_snapshot(expected, actual)

	# A pre-fix quick save only had "world": still accepted.
	check(world.apply_quick_save({"world": stored["world"]}), "old quick save without session block still applies")
	check(not world.apply_quick_save({}), "empty quick save is rejected")
	await _drop_world(world)


# --- 6. Continue from the title after a restart -------------------------

func _test_continue_from_title() -> void:
	print("-- Continue from title after restart --")
	var dir := _case_dir("continue")
	var session := _new_session(dir)
	var world := await _boot_world()
	world.controller.enter_map(4, world.defs.spawn(4))
	_walk(world, PlayerMover.BTN_DOWN, 6)
	session.party.hp[0] = 41
	session.equip(0, 2)
	session.set_talisman(2)
	session.party.jobs.jp[0][0] = 8
	world.state.stage.coins = 57
	world.state.stage.tonics = 3
	session.sync_supplies_from_stage()
	world.controller.run_command("flag:FLAG_QUEST")
	world.open_menu()
	await get_tree().process_frame
	var saved := session.save_slot(1)
	var expected := _snapshot(world, session)
	world.close_menu()
	await get_tree().process_frame
	check(bool(saved.get("ok", false)), "continue slot saved")
	await _drop_world(world)

	# Restart as the player would: new session, then the real Main/Title.
	var session2 := _new_session(dir)
	var main: Node = MainScene.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var title := App.current_scene
	check(title != null, "title scene is mounted")
	if title == null:
		return
	var continue_button := title.get_node_or_null("Margin/Row/Deck/ButtonBox/ContinueButton") as Button
	check(continue_button != null, "title has a Continue button")
	if continue_button == null:
		return
	continue_button.pressed.emit()
	await get_tree().process_frame
	var slot_button := _find_button_prefix(title, "Slot 1")
	check(slot_button != null and not slot_button.disabled, "Continue lists slot 1")
	if slot_button == null:
		return
	slot_button.pressed.emit()
	for i in 6:
		await get_tree().process_frame
	var loaded_world := App.current_scene
	check(loaded_world != null and loaded_world.get("controller") != null, "Continue loads the world")
	if loaded_world == null or loaded_world.get("controller") == null:
		return
	var actual := _snapshot(loaded_world, session2)
	# The live world keeps ticking after boot, so compare durable progress
	# only; the mid-run test above compares ticks/stamina with a frozen clock.
	_compare_snapshot(expected, actual, ["ticks", "stamina"])
	eq(int(loaded_world.state.map_index), int(expected["map"]), "Continue restores the map")
	main.queue_free()
	await get_tree().process_frame
	RpgSession.reset_shared()
	VfData.reset_shared()


func _find_button_prefix(node: Node, prefix: String) -> Button:
	if node is Button and (node as Button).text.begins_with(prefix):
		return node as Button
	for child in node.get_children():
		var found := _find_button_prefix(child, prefix)
		if found != null:
			return found
	return null

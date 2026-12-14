extends Node
## Port ke Rust (gdext): _within memakai VvRunModernSave bila ekstensi dimuat;
## jika tidak, fallback implementasi GDScript asli (_gd_).
const WorldScene = preload("res://scenes/world/WorldPhase9.tscn")
var checks := 0
var failures := 0
func check(ok: bool, name: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", name)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	var store := RpgSaveStore.new("mem://modern_save", RpgSaveStore.MemoryBackend.new())
	var session := RpgSession.new(RpgCatalog.from_legacy(), store)
	RpgSession.install_shared(session)
	var world := WorldScene.instantiate()
	add_child(world)
	await get_tree().process_frame
	world.controller.encounters_enabled = false
	world.state.stage.coins = 47
	world.state.stage.tonics = 4
	world.controller.coins_changed.emit(47)
	check(session.inventory.coins == 47 and session.inventory.tonics == 4, "field rewards synchronize to menu")
	world.state.party.hp[0] = 40
	var used := session.use_tonic()
	check(used.get("ok", false) and world.state.stage.tonics == 3 and world.state.party.hp[0] == 60, "tonic updates stage and field party immediately")
	world.state.party.equipped[0] = 1
	world.state.party.jobs.jp[0][0] = 5
	world.state.party.jobs.learned[0][0] = 1
	world.controller.enter_map(0, Vector2(112,96))
	world.state.clues["test-clue"] = "Arah uji"
	world.open_menu()
	var save1 := session.save_slot(1)
	check(save1.get("ok", false) and world.state.stage.coins == 47, "slot one saves earned coins")
	world.close_menu()
	await get_tree().process_frame
	world.controller.enter_map(6, Vector2(112,24))
	world.state.party.hp[0] = 25
	world.state.party.equipped[0] = 2
	world.state.party.jobs.jp[0][0] = 7
	world.state.stage.coins = 91
	world.state.stage.tonics = 2
	world.state.clues.clear()
	world.open_menu()
	var save2 := session.save_slot(2)
	check(save2.get("ok", false) and int(save2.get("revision", 0)) == 1, "new slot starts revision one")
	var rejected := session.save_slot(1)
	check(not rejected.get("ok", true) and rejected.get("needs_confirmation", false), "cross-slot overwrite requires confirmation")
	var load1 := session.load_slot(1)
	check(load1.get("ok", false), "load slot 1")
	await get_tree().process_frame
	check(world.state.map_index == 0 and _within(world.state.player_pos, Vector2(112,96), 0.5), "slot load updates actual world position")
	check(world.state.party.hp[0] == 60 and world.state.party.equipped[0] == 1, "slot 1 retains independent gear and HP")
	check(world.state.party.jobs.jp[0][0] == 5 and world.state.party.jobs.learned[0][0] == 1, "slot 1 retains own job progress")
	check(world.state.stage.coins == 47 and session.inventory.coins == 47 and world.state.clues.has("test-clue"), "slot 1 retains currency and world clue")
	var load2 := session.load_slot(2)
	check(load2.get("ok", false) and world.state.map_index == 6, "load slot 2 restores different area")
	check(world.state.party.hp[0] == 25 and world.state.party.equipped[0] == 2 and world.state.stage.coins == 91, "slot 2 isolated progress")
	check(not world.state.clues.has("test-clue"), "slot 2 does not inherit slot 1 clue")
	check(RpgSaveStore.sanitize_profile("..") == "lokal", "profile path sanitation")
	world.queue_free()
	await get_tree().process_frame
	RpgSession.reset_shared()
	print("MODERN SAVE INTEGRATION: %d checks, %d failures" % [checks, failures])
	get_tree().quit(1 if failures else 0)


## Jarak posisi ke target di bawah toleransi; target dan toleransi tetap
## milik runner.
func _within(pos: Vector2, target: Vector2, tolerance: float) -> bool:
	if ClassDB.class_exists("VvRunModernSave"):
		return ClassDB.class_call_static("VvRunModernSave", "within", pos, target, tolerance)
	return _gd_within(pos, target, tolerance)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_within(pos: Vector2, target: Vector2, tolerance: float) -> bool:
	return pos.distance_to(target) < tolerance

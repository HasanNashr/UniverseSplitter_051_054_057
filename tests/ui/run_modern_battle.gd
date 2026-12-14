extends Node
## Port ke Rust (gdext): _encounter_request memakai VvRunModernBattle bila
## ekstensi dimuat; jika tidak, fallback implementasi GDScript asli (_gd_).
const WorldScene = preload("res://scenes/world/WorldPhase9.tscn")
const Art = preload("res://scripts/battle/combat_art.gd")
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", message)

func _ready() -> void:
	await get_tree().process_frame
	var world := WorldScene.instantiate()
	add_child(world)
	await get_tree().process_frame
	world.controller.encounters_enabled = false
	world.controller.enter_map(1, Vector2(112,24))
	world.state.party.equipped[0] = 1
	world.state.party.talisman = 1
	world.state.party.jobs.jp[0][0] = 5
	world.state.party.jobs.learned[0][0] = 1
	var enemy: Dictionary = world.defs.enemies_on(1)[0]
	var coins: int = world.state.stage.coins
	world.controller.start_battle(_encounter_request(enemy, 45))
	await get_tree().process_frame
	var combat: BattleState = world.controller.battle_controller.state
	check(world.battle_layer != null and world.battle_scene != null, "actual encounter opens visual arena")
	check(world.battle_scene.state == combat, "one BattleState instance")
	check(world.battle_scene.controller == world.controller.battle_controller, "one controller instance")
	check(not world.battle_scene.auto_tick, "only field owns tick clock")
	check(world.battle_scene.arena.region_index == 1, "region passed to backdrop")
	for i in 4:
		var slot := world.battle_scene.arena.get_node_or_null("HeroArt/Hero%d" % i) as BattleActorSlot
		check(slot != null and slot.anim != null and slot.anim.is_playing(), "hero %d slot plays its authored animation" % i)
	var enemy_slot := world.battle_scene.arena.get_node_or_null("EnemyArt") as BattleActorSlot
	check(enemy_slot != null and enemy_slot.anim != null and enemy_slot.anim.is_playing(), "enemy slot plays its authored animation")
	for i in 4:
		var hero := Art.hero(i) as AtlasTexture
		check(hero != null and hero.region.size == Vector2(56, 56), "hero %d uses logical pixel grid" % i)
		check(hero != null and hero.atlas.resource_path == Art.PARTY, "hero %d uses new pixel atlas" % i)
	for i in 7:
		var foe := Art.foe(i) as AtlasTexture
		check(foe != null and foe.region.size == Vector2(72, 72), "enemy %d has clean pixel cell" % i)
	var awakened := Art.foe(4, true) as AtlasTexture
	check(awakened != null and awakened.region.position == Vector2(216, 72), "awakened boss has its own cell")
	check(world.state.party.in_battle, "RPG mutation locked")
	check(combat.equipment[0] == 1 and combat.attack_stat(0) == 16, "equipment bonus shared")
	check(combat.talisman == 1 and combat.ap == 4, "talisman applied before AP initialization")
	check(combat.job_progress[0][0] == 5 and combat.job_learned[0][0] == 1, "learned and JP copied in")
	for i in 300:
		if combat.phase == CombatTypes.Phase.MENU: break
		world.controller.fixed_tick()
	var before_hp := combat.enemy_hp
	world.battle_scene.activate_command("quick")
	check(combat.enemy_hp < before_hp, "pointer command damages authoritative enemy")
	var result: Dictionary = world.controller.resolve_battle_auto()
	check(result.get("outcome", "") == "won", "same engine wins")
	check(not world.state.party.in_battle, "RPG mutation unlocked after result")
	check(world.state.party.jobs.jp[0][0] == 7, "JP reward persists into party")
	check(world.state.stage.coins > coins, "world receives coin reward")
	var reward_total: int = world.state.stage.coins
	world.battle_scene.activate_command("quick")
	check(world.state.stage.coins == reward_total, "late input cannot duplicate reward")
	check(world.battle_layer != null and not world.controller.is_physics_processing(), "world waits for result dismissal")
	await get_tree().process_frame
	world.battle_scene._on_overlay_continue()
	check(world.battle_layer == null and world.controller.is_physics_processing(), "continue returns to field")
	check(world.hud.visible, "HUD restored")
	world.queue_free()
	await get_tree().process_frame
	print("MODERN BATTLE INTEGRATION: %d checks, %d failures" % [checks, failures])
	get_tree().quit(1 if failures else 0)


## Battle request dari definisi musuh; hp tetap fixture di pemanggil.
func _encounter_request(enemy: Dictionary, hp: int) -> Dictionary:
	if ClassDB.class_exists("VvRunModernBattle"):
		return ClassDB.class_call_static("VvRunModernBattle", "encounter_request", enemy, hp)
	return _gd_encounter_request(enemy, hp)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_encounter_request(enemy: Dictionary, hp: int) -> Dictionary:
	return {"kind": int(enemy.get("kind", 0)), "hp": hp, "stable_id": str(enemy["stable_id"]), "trainer": false}

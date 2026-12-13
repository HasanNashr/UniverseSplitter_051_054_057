extends Node
## Capture the combat VFX in the real battle scene (visual QA, not a game scene).
##
##   godot --path . res://tests/benchmark/BattleCapture.tscn -- \
##       --shot-dir=E:/Hermes/cache/scratch/vv_battle_shots
##
## Opens an actual encounter through the world controller (same path as
## tests/ui/run_modern_battle.gd), triggers a basic attack and a guard, and
## writes one PNG per effect. Windowed run: headless has no rendering.

const WorldScene = preload("res://scenes/world/WorldPhase9.tscn")

var shot_dir := ""
var kind_override := -1
var action := "quick"
var map_override := 1
## QA fixture: equipment per ally (0 none, 1 Lencana Daya, 2 Jubah Pelindung).
var equipment_override: Array[int] = []
## QA fixture: ally index to down before the defeat capture (-1 = skip).
var down_ally := -1


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-dir="):
			shot_dir = arg.substr("--shot-dir=".length())
		elif arg.begins_with("--kind="):
			kind_override = int(arg.substr("--kind=".length()))
		elif arg.begins_with("--action="):
			action = arg.substr("--action=".length())
		elif arg.begins_with("--map="):
			map_override = int(arg.substr("--map=".length()))
		elif arg.begins_with("--equipment="):
			for part in arg.substr("--equipment=".length()).split(","):
				equipment_override.append(int(part))
		elif arg.begins_with("--down-ally="):
			down_ally = int(arg.substr("--down-ally=".length()))
	if shot_dir == "":
		push_error("Butuh --shot-dir=<path>")
		get_tree().quit(1)
		return
	await get_tree().process_frame
	var world := WorldScene.instantiate()
	add_child(world)
	await get_tree().process_frame
	world.controller.encounters_enabled = false
	world.controller.enter_map(map_override, Vector2(112, 24))
	var enemies: Array = world.defs.enemies_on(map_override)
	var enemy: Dictionary = enemies[0] if not enemies.is_empty() else {"kind": 0, "stable_id": "capture:placeholder"}
	var kind := int(enemy.get("kind", 0)) if kind_override < 0 else kind_override
	if not equipment_override.is_empty():
		for i in mini(4, equipment_override.size()):
			var result: Dictionary = world.state.party.equip(i, equipment_override[i])
			print("EQUIP ally%d=%d -> %s" % [i, equipment_override[i], str(result)])
	world.controller.start_battle({"kind": kind, "hp": 45, "stable_id": str(enemy["stable_id"]), "trainer": false})
	await get_tree().process_frame
	var combat: BattleState = world.controller.battle_controller.state
	for i in 300:
		if combat.phase == CombatTypes.Phase.MENU:
			break
		world.controller.fixed_tick()
	await _shot("00-battle-before")
	await _shot("00-party-idle")
	world.battle_scene.activate_command(action)
	await _advance_to(CombatTypes.Phase.PLAYER_ANIM, world)
	await _shot("01-attack-vfx")
	await get_tree().create_timer(0.2).timeout
	await _shot("02-attack-vfx-late")
	if down_ally >= 0 and down_ally < combat.allies.size():
		var ally := combat.allies[down_ally] as BattleState.AllyState
		ally.hp = 0
		ally.downed = true
		await get_tree().create_timer(0.55).timeout
		await _shot("03-defeat-ally%d" % down_ally)
	get_tree().quit(0)


func _advance_to(phase: int, world: Node) -> void:
	var combat: BattleState = world.controller.battle_controller.state
	for i in 120:
		if combat.phase == phase:
			break
		world.controller.fixed_tick()
	# Let the strip play into a visible mid-animation frame.
	await get_tree().create_timer(0.18).timeout


func _shot(key: String) -> void:
	await RenderingServer.frame_post_draw
	var host := get_tree().root.find_child("CombatVfx", true, false)
	if host != null:
		var names: Array[String] = []
		for child in host.get_children():
			names.append("%s@%s anim=%s frame=%d visible=%s" % [child.name, str((child as Node2D).position), str(child.get("animation")), int(child.get("frame")), str(child.get("visible"))])
		print("VFX children: ", names)
	var enemy_slot := get_tree().root.find_child("EnemyArt", true, false)
	if enemy_slot != null:
		var fr := enemy_slot.get_node_or_null("Motion/Frames")
		var ar := enemy_slot.get_node_or_null("Motion/Art")
		print("EnemyArt frames: ", "none" if fr == null else "visible=%s anim=%s frames=%s scale=%s offset=%s tex=%s" % [str(fr.visible), str(fr.animation), str(fr.sprite_frames != null), str(fr.scale), str(fr.offset), str(fr.sprite_frames.get_frame_texture(fr.animation, 0).get_size() if fr.sprite_frames != null and fr.sprite_frames.has_animation(fr.animation) and fr.sprite_frames.get_frame_count(fr.animation) > 0 else "?")], " art visible: ", "none" if ar == null else str(ar.visible))
	for i in 4:
		var hs := get_tree().root.find_child("Hero%d" % i, true, false)
		if hs == null:
			continue
		var hf := hs.get_node_or_null("Motion/Frames")
		var ha := hs.get_node_or_null("Motion/Art")
		var he := hs.get_node_or_null("Motion/EquipmentFront")
		var overlay := "none"
		if he != null and he.texture is AtlasTexture:
			overlay = "visible=%s region=%s pos=%s" % [str(he.visible), str((he.texture as AtlasTexture).region), str(he.global_position)]
		elif he != null:
			overlay = "visible=%s texture=%s" % [str(he.visible), str(he.texture)]
		print("Hero%d frames: " % i, "none" if hf == null else "visible=%s anim=%s frame=%d scale=%s" % [str(hf.visible), str(hf.animation), hf.frame, str(hf.scale)], " art visible: ", "none" if ha == null else str(ha.visible), " equipment front: ", overlay)
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		push_error("Screenshot kosong: " + key)
		return
	DirAccess.make_dir_recursive_absolute(shot_dir)
	image.save_png(shot_dir.path_join(key + ".png"))
	print("SHOT ", key)

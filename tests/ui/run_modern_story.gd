extends Node
const WorldScene = preload("res://scenes/world/WorldPhase9.tscn")
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", label)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	var world := WorldScene.instantiate()
	add_child(world)
	await get_tree().process_frame
	world.controller.enter_map(0, Vector2(64,80))
	world.controller.press_interact()
	world.controller.fixed_tick()
	await get_tree().process_frame
	check(world.cinematic_layer != null and world.cinematic != null, "actual Kakek interaction triggers cinematic")
	check(get_tree().paused and world.controller.dialogue_active, "dialogue remains pending during cinematic")
	check(world.cinematic.audio == AudioService.director, "cinematic shares game audio")
	world.cinematic.request_skip("test")
	await get_tree().process_frame
	check(world.state.has_flag_name("FLAG_CUTSCENE_EAST"), "skip records cinematic flag in actual world")
	check(not get_tree().paused and world.cinematic_layer == null, "skip returns player to world safely")
	check(world.controller.dialogue_active and not world.state.has_flag_name("FLAG_QUEST"), "dialogue not skipped or completed twice")
	while world.controller.dialogue_active:
		world.controller.advance_dialogue()
	check(world.state.has_flag_name("FLAG_QUEST"), "quest completes on normal dialogue advance")
	world.controller.press_interact()
	world.controller.fixed_tick()
	check(world.cinematic_layer == null, "no repeated cinematic on next dialogue")
	check(AudioService.director.current_bgm == "field_kampung", "field music restored")
	world.queue_free()
	await get_tree().process_frame
	print("MODERN STORY INTEGRATION: %d checks, %d failures" % [checks, failures])
	get_tree().quit(1 if failures else 0)

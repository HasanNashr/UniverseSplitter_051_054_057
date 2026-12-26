extends Node
const WorldScene = preload("res://scenes/world/WorldPhase9.tscn")
var checks := 0
var failures := 0

func check(condition: bool, name: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		print("FAIL: ", name)

## Port ke Rust (gdext): baris laporan memakai VvRunPhase15 bila dimuat.
func _summary() -> String:
	if ClassDB.class_exists("VvRunPhase15"):
		return ClassDB.class_call_static("VvRunPhase15", "summary", checks, failures)
	return _gd_summary()

## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---

func _gd_summary() -> String:
	return "PHASE 15 PUZZLES AND ART: %d checks, %d failures" % [checks, failures]

# Closing is synchronous with reduced motion, otherwise it fades for 0.12 s.
# Poll the world-owned completion state with a deadline; awaiting `closed`
# after _close() would miss the synchronous reduced-motion signal.
func _wait_for_puzzle_close(world: Node) -> void:
	var deadline := Time.get_ticks_msec() + 1000
	while world.puzzle_layer != null and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	var world := WorldScene.instantiate()
	add_child(world)
	await get_tree().process_frame
	var data := VfData.shared()
	for i in 4:
		var art := data.hero_art(i)
		check(art is AtlasTexture, "ally %d high resolution artwork" % i)
		check(art == data.hero_art(i), "ally %d cached texture instance" % i)
		check(art.get_width() >= 600 and art.get_height() >= 600, "ally %d atlas dimensions" % i)
	world.controller.enter_map(5, Vector2(192, 48))
	world._open_puzzle()
	await get_tree().process_frame
	var puzzle: Control = world.puzzle_layer.get_child(0)
	check(get_tree().paused, "world paused")
	check(puzzle.grid.terms.size() == 3, "three public vectors")
	puzzle.x_input.text = "abc"
	puzzle.y_input.text = "5"
	puzzle._submit()
	check(not world.state.stage.vg and puzzle.feedback.text.contains("bilangan bulat"), "invalid input rejected")
	puzzle.x_input.text = "3"
	puzzle._submit()
	check(not world.state.stage.vg and puzzle.feedback.text.contains("X"), "wrong X marked")
	check(puzzle.x_input.text == "3" and puzzle.y_input.text == "5", "answer retained")
	puzzle.x_input.text = "4"
	puzzle.y_input.text = "4"
	puzzle._submit()
	check(not world.state.stage.vg and puzzle.feedback.text.contains("Y"), "wrong Y marked")
	puzzle.y_input.text = "5"
	puzzle._submit()
	check(world.state.stage.vg and puzzle.solved, "correct opens gate")
	puzzle._close()
	await _wait_for_puzzle_close(world)
	check(not get_tree().paused and world.puzzle_layer == null, "close resumes world")
	await get_tree().process_frame
	world.controller.enter_map(1, Vector2(43 * 16, 20 * 16))
	world.state.stage.fc = 1
	var before: int = world.state.stage.coins
	world._open_puzzle()
	await get_tree().process_frame
	puzzle = world.puzzle_layer.get_child(0)
	puzzle._toggle(1)
	puzzle._toggle(2)
	puzzle._submit()
	check(world.state.stage.fc == 1 and world.state.stage.coins == before, "wrong currents free retry")
	check(not puzzle.choices[1].button_pressed and not puzzle.choices[2].button_pressed, "wrong clears selected buttons")
	puzzle._toggle(0)
	puzzle._toggle(1)
	puzzle._submit()
	check(world.state.stage.fc == 2 and world.state.stage.coins == before + 20, "correct currents reward once")
	puzzle._submit()
	check(world.state.stage.coins == before + 20, "cannot repeat reward")
	puzzle._close()
	await _wait_for_puzzle_close(world)
	await get_tree().process_frame
	var cap: Vector2i = world.controller.director.captain_tile()
	world.controller.enter_map(7, Vector2(cap * 16))
	world._open_puzzle()
	await get_tree().process_frame
	puzzle = world.puzzle_layer.get_child(0)
	puzzle.x_input.text = "3"
	puzzle._submit()
	check(not world.state.stage.chart and puzzle.feedback.text.contains("belum tepat"), "wrong dot retained")
	puzzle.x_input.text = "2"
	puzzle._submit()
	check(world.state.stage.chart and puzzle.solved, "correct dot accepted")
	puzzle._close()
	await _wait_for_puzzle_close(world)
	await get_tree().process_frame
	world.queue_free()
	await get_tree().process_frame
	print(_summary())
	get_tree().quit(1 if failures else 0)

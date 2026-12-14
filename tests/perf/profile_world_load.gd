extends Node
## Profiler untuk biaya muat scene dunia (M2 performance).
##
## Jalankan sebagai scene (butuh autoload):
##   godot --headless --path . res://tests/perf/ProfileWorldLoad.tscn -- --mode=direct
## Mode:
##   direct  - muat WorldPhase9 sekali, ukur.
##   repeat  - muat 3x; muat kedua/ketiga menunjukkan biaya cache.
##   parts   - muat tiap dependensi langsung satu per satu (dengan waktu),
##             lalu muat scene dunia; selisihnya menunjukkan biaya tak terduga.
##   deps    - cetak dependensi resource yang dilaporkan ResourceLoader.
##
## Port ke Rust (gdext): parsing argumen dan format baris [PROFILE] dijalankan
## VvProfileWorldLoad bila ekstensi dimuat; pemuatan resource dan pengukuran
## waktu tetap di sini. Jika tidak, helper jatuh ke implementasi _gd_.

const TARGET := "res://scenes/world/WorldPhase9.tscn"
const PARTS := [
	"res://scripts/world/world_phase9.gd",
	"res://scripts/world/world_controller.gd",
	"res://scripts/world/world_view.gd",
	"res://scripts/world/hud.gd",
	"res://scenes/world/entities/PlayerActor.tscn",
	"res://scenes/vfx/Atmosphere.tscn",
]


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var parsed := _parse_args(OS.get_cmdline_user_args())
	var mode: String = parsed["mode"]
	var one_path: String = parsed["path"]
	match mode:
		"one":
			_timed(one_path.get_file(), one_path)
		"repeat":
			for i in 3:
				_timed("world #%d" % (i + 1), TARGET)
		"parts":
			for part in PARTS:
				_timed("part " + part.get_file(), part)
			_timed("world after parts", TARGET)
		"deps":
			for dep in ResourceLoader.get_dependencies(TARGET):
				print("[DEP] ", dep)
			_timed("world", TARGET)
		"inst":
			# Sama seperti PerfRunner._test_scene_budgets untuk scene dunia.
			var packed := load(TARGET) as PackedScene
			var node := packed.instantiate()
			get_tree().root.add_child(node)
			node.free()
		"regions":
			# Sama seperti PerfRunner._test_region_cycles.
			var packed := load(TARGET) as PackedScene
			var world := packed.instantiate()
			get_tree().root.add_child(world)
			var controller = world.get("controller")
			for map_index in [1, 2, 3, 4, 0]:
				controller.enter_map(map_index, world.defs.spawn(map_index))
			world.free()
		"menu":
			# Biaya buka menu V2 pertama vs berikutnya lewat scene dunia asli,
			# plus akumulasi setelah 10 siklus buka/tutup.
			var world := (load(TARGET) as PackedScene).instantiate()
			get_tree().root.add_child(world)
			ProjectSettings.set_setting("vector_flow/use_v2", true)
			_timed_call("menu open cold", func(): world.open_menu())
			world.close_menu()
			await get_tree().process_frame
			_timed_call("menu open warm", func(): world.open_menu())
			world.close_menu()
			await get_tree().process_frame
			var nodes0 := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
			var mem0 := int(Performance.get_monitor(Performance.MEMORY_STATIC))
			for i in 10:
				world.open_menu()
				world.close_menu()
				await get_tree().process_frame
			print("[PROFILE] 10 menu cycles: node %d -> %d, memori %.2f -> %.2f MiB" % [
				nodes0, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
				mem0 / 1048576.0, int(Performance.get_monitor(Performance.MEMORY_STATIC)) / 1048576.0])
			world.free()
		"features":
			# Biaya aktivasi pertama vs berikutnya untuk resource yang kini
			# dimuat malas dari dunia.
			for path in [
				"res://scenes/ui/v2/VectorFlowMenuV2.tscn",
				"res://scenes/battle/BattleScene.tscn",
				"res://scenes/cinematics/KristalTimur.tscn",
				"res://scripts/ui/vector_puzzle.gd",
			]:
				_timed("cold " + path.get_file(), path)
				_timed("warm " + path.get_file(), path)
		_:
			_timed("world", TARGET)
	get_tree().quit()


func _parse_args(args: PackedStringArray) -> Dictionary:
	if ClassDB.class_exists("VvProfileWorldLoad"):
		return ClassDB.class_call_static("VvProfileWorldLoad", "parse_args", args)
	return _gd_parse_args(args)


func _gd_parse_args(args: PackedStringArray) -> Dictionary:
	var mode := "direct"
	var one_path := ""
	for arg in args:
		if arg.begins_with("--mode="):
			mode = arg.trim_prefix("--mode=")
		elif arg.begins_with("--path="):
			one_path = arg.trim_prefix("--path=")
	return {"mode": mode, "path": one_path}


func _timed(label: String, path: String) -> void:
	var t0 := Time.get_ticks_usec()
	var res := load(path)
	var dt := (Time.get_ticks_usec() - t0) / 1000.0
	print(_format_timed(label, dt, res != null))


func _format_timed(label: String, dt: float, ok: bool) -> String:
	if ClassDB.class_exists("VvProfileWorldLoad"):
		return ClassDB.class_call_static("VvProfileWorldLoad", "format_timed", label, dt, ok)
	return _gd_format_timed(label, dt, ok)


func _gd_format_timed(label: String, dt: float, ok: bool) -> String:
	return "[PROFILE] %-28s %8.1f ms  %s" % [label, dt, "ok" if ok else "NULL"]


func _timed_call(label: String, action: Callable) -> void:
	var t0 := Time.get_ticks_usec()
	action.call()
	var dt := (Time.get_ticks_usec() - t0) / 1000.0
	print(_format_call(label, dt))


func _format_call(label: String, dt: float) -> String:
	if ClassDB.class_exists("VvProfileWorldLoad"):
		return ClassDB.class_call_static("VvProfileWorldLoad", "format_call", label, dt)
	return _gd_format_call(label, dt)


func _gd_format_call(label: String, dt: float) -> String:
	return "[PROFILE] %-28s %8.1f ms" % [label, dt]

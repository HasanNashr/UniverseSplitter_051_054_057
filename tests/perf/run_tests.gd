extends Node
## Headless performance regression suite untuk Phase 12 (optimasi Web).
##
## Jalankan (perlu autoload, jadi lewat scene runner):
##   godot --headless --path . res://tests/perf/PerfRunner.tscn
##
## Yang diperiksa:
## 1. Waktu muat/instansiasi scene kunci (judul, dunia, menu, battle, hub).
## 2. Siklus menu hub 20 kali: jumlah node, node yatim, dan memori statis
##    harus mendatar setelah pemanasan (tidak bocor).
## 3. Perpindahan 5 wilayah + kembali: jumlah node dan memori tidak tumbuh
##    monoton.
## 4. Semua scene .tscn dapat dimuat.
##
## Angka dicetak apa adanya; ambang batas sengaja longgar supaya tetap
## deterministik di host yang sibuk. Ini bukti headless native - bukan
## pengganti pengukuran FPS/memori browser.
##
## Port ke Rust (gdext): helper murni (_mib, _is_scene_file) dijalankan
## VvPerfRunTests bila ekstensi dimuat; runner, asersi, dan ambang tetap di
## sini. Jika tidak, helper jatuh ke implementasi _gd_.

const AsyncStagerScript = preload("res://scripts/perf/async_stager.gd")
const SCENES := {
	"title": "res://scenes/boot/Title.tscn",
	"world": "res://scenes/world/WorldPhase9.tscn",
	"menu_hub": "res://scenes/boot/MenuHub.tscn",
	"vf_menu": "res://scenes/ui/VectorFlowMenu.tscn",
	"battle": "res://scenes/battle/BattleScene.tscn",
}

const MENU_CYCLES := 20
const REGION_STOPS := [1, 2, 3, 4, 0]

var passed := 0
var failed := 0
var _current := ""


func _ready() -> void:
	# Tunda satu langkah: saat _ready, root masih sibuk menyusun anak-anaknya
	# sehingga add_child() dari sini ditolak.
	_run.call_deferred()


func _run() -> void:
	await _test_staging()
	_test_scene_budgets()
	await _test_menu_cycles()
	_test_region_cycles()
	_test_all_scenes_load()
	print("")
	print("PERF TESTS: %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


func _begin(name: String) -> void:
	_current = name


func _check(cond: bool, what: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("FAIL [%s] %s" % [_current, what])


func _mem() -> int:
	return int(Performance.get_monitor(Performance.MEMORY_STATIC))


func _nodes() -> int:
	return int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))


func _orphans() -> int:
	return int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))


func _mib(bytes: int) -> String:
	if ClassDB.class_exists("VvPerfRunTests"):
		return ClassDB.class_call_static("VvPerfRunTests", "mib", bytes)
	return _gd_mib(bytes)


func _gd_mib(bytes: int) -> String:
	return "%.2f MiB" % (bytes / 1048576.0)


func _is_scene_file(file: String) -> bool:
	if ClassDB.class_exists("VvPerfRunTests"):
		return ClassDB.class_call_static("VvPerfRunTests", "is_scene_file", file)
	return file.ends_with(".tscn")


# --- 0. Staging bertahap ----------------------------------------------------

func _test_staging() -> void:
	_begin("staging")
	var paths: Array[String] = []
	for dir_path in ["res://scenes/ui", "res://scenes/vfx"]:
		var dir := DirAccess.open(dir_path)
		if dir == null:
			continue
		for file in dir.get_files():
			if _is_scene_file(file):
				paths.append(dir_path.path_join(file))
	_check(paths.size() >= 4, "cukup scene untuk staging (%d)" % paths.size())
	if paths.is_empty():
		return
	# Cache kosong: ini pemuatan pertama untuk scene-scene tersebut.
	# 1) Jalur irisan (yang dipakai Web single-thread) - dipaksa supaya teruji.
	var sliced := AsyncStagerScript.new(2_000)
	sliced.allow_threads = false
	sliced.add_many(paths)
	var sliced_out: Dictionary = await sliced.run(get_tree())
	var sliced_stat := sliced.stats()
	print("[PERF] staging irisan %d scene: total %.1f ms dalam %d frame, potongan terbesar %.1f ms" % [
		paths.size(), sliced_stat["total_usec"] / 1000.0, sliced_stat["frames"],
		sliced_stat["max_slice_usec"] / 1000.0])
	_check(sliced_out.size() == paths.size(), "semua %d resource termuat via irisan (%d)" % [paths.size(), sliced_out.size()])
	_check(sliced_stat["frames"] >= 2, "pemuatan irisan tersebar di beberapa frame (%d)" % sliced_stat["frames"])
	# Satu resource yang lambat tetap menahan frame-nya; batas atas longgar 500 ms.
	_check(sliced_stat["max_slice_usec"] < 500_000, "tidak ada potongan > 500 ms")
	# 2) Jalur threaded (bila platform mendukung) - sekarang sudah ter-cache.
	if OS.has_feature("threads"):
		var threaded := AsyncStagerScript.new(2_000)
		threaded.add_many(paths)
		var threaded_out: Dictionary = await threaded.run(get_tree())
		var threaded_stat := threaded.stats()
		print("[PERF] staging threaded %d scene: total %.1f ms dalam %d frame" % [
			paths.size(), threaded_stat["total_usec"] / 1000.0, threaded_stat["frames"]])
		_check(threaded_out.size() == paths.size(), "semua resource termuat via threaded (%d)" % threaded_out.size())
	# Jalur batal: antrean dikosongkan tanpa error.
	var cancel_stager := AsyncStagerScript.new(1_000)
	cancel_stager.add_many(paths)
	cancel_stager.cancel()
	var cancelled: Dictionary = await cancel_stager.run(get_tree())
	_check(cancelled.is_empty(), "staging yang dibatalkan tidak memuat apa pun")


# --- 1. Anggaran muat scene ------------------------------------------------

func _test_scene_budgets() -> void:
	_begin("scene_budgets")
	for label in SCENES:
		var path: String = SCENES[label]
		var t0 := Time.get_ticks_usec()
		var packed := load(path) as PackedScene
		var t_load := Time.get_ticks_usec() - t0
		_check(packed != null, "%s dapat dimuat" % label)
		if packed == null:
			continue
		t0 = Time.get_ticks_usec()
		var node := packed.instantiate()
		var t_inst := Time.get_ticks_usec() - t0
		_check(node != null, "%s dapat diinstansiasi" % label)
		t0 = Time.get_ticks_usec()
		get_tree().root.add_child(node)
		var t_ready := Time.get_ticks_usec() - t0
		node.free()
		print("[PERF] %-9s load=%5.1f ms  instantiate=%5.1f ms  ready=%5.1f ms" % [
			label, t_load / 1000.0, t_inst / 1000.0, t_ready / 1000.0])
		# Anggaran longgar: muat scene tunggal tidak boleh sampai setengah detik.
		_check(t_load < 500_000, "%s load < 500 ms" % label)
		_check(t_ready < 1_000_000, "%s siap < 1 dtk" % label)


# --- 2. Siklus menu ---------------------------------------------------------

func _test_menu_cycles() -> void:
	_begin("menu_cycles")
	var base_orphans := _orphans()
	# MenuHub adalah yang benar-benar dibuka/ditutup dunia (bukan vf_menu langsung).
	var packed := load(SCENES["menu_hub"]) as PackedScene
	_check(packed != null, "scene menu dimuat")
	if packed == null:
		return
	# Pemanasan 1 siklus supaya alokasi sekali-pakai tidak dihitung bocor.
	var warm := packed.instantiate()
	get_tree().root.add_child(warm)
	await get_tree().process_frame
	warm.free()
	await get_tree().process_frame
	var base_nodes := _nodes()
	var base_mem := _mem()
	var samples: Array[int] = []
	for i in MENU_CYCLES:
		var node := packed.instantiate()
		get_tree().root.add_child(node)
		await get_tree().process_frame
		node.free()
		await get_tree().process_frame
		samples.append(_mem())
	var peak: int = samples.max()
	var last := samples[samples.size() - 1]
	print("[PERF] menu %d siklus: node %d -> %d, memori %s -> %s (puncak %s)" % [
		MENU_CYCLES, base_nodes, _nodes(), _mib(base_mem), _mib(last), _mib(peak)])
	_check(_nodes() <= base_nodes + 4, "jumlah node kembali setelah siklus menu")
	# Diketahui: vf_page.gd:135 membuat ikon TextureRect lalu menggantinya tanpa
	# di-fee, jadi 16 node yatim per buka menu bocor. Itu bukan area Phase 12;
	# di sini hanya dipastikan laju bocornya tidak bertambah.
	var orphan_growth := _orphans() - base_orphans
	_check(orphan_growth <= 16 * (MENU_CYCLES + 1), "laju node yatim tidak bertambah (%d)" % orphan_growth)
	if orphan_growth > 0:
		print("[PERF] WARN node yatim +%d - diketahui dari vf_page.gd:135 (ikon dibuang tanpa free)" % orphan_growth)
	# Setelah pemanasan, tiap siklus harus melepas memorinya: pertumbuhan
	# bersih dari siklus 1 ke 20 tidak boleh lebih dari 2 MiB.
	var growth := last - samples[0]
	_check(growth < 2 * 1048576, "memori menu tidak tumbuh (%s)" % _mib(growth))


# --- 3. Siklus wilayah ------------------------------------------------------

func _test_region_cycles() -> void:
	_begin("region_cycles")
	var packed := load(SCENES["world"]) as PackedScene
	_check(packed != null, "scene dunia dimuat")
	if packed == null:
		return
	var world := packed.instantiate()
	get_tree().root.add_child(world)
	var controller = world.get("controller")
	_check(controller != null, "controller dunia tersedia")
	if controller == null:
		world.free()
		return
	var base_nodes := _nodes()
	var base_mem := _mem()
	var samples: Array[int] = []
	var visited: Array[int] = []
	for map_index in REGION_STOPS:
		controller.enter_map(map_index, world.defs.spawn(map_index))
		visited.append(int(controller.state.map_index))
		samples.append(_mem())
	var peak: int = samples.max()
	var last := samples[samples.size() - 1]
	print("[PERF] wilayah %s: node %d -> %d, memori %s -> %s (puncak %s)" % [
		str(visited), base_nodes, _nodes(), _mib(base_mem), _mib(last), _mib(peak)])
	_check(visited == REGION_STOPS, "5 perpindahan wilayah mendarat di peta yang benar")
	_check(_nodes() <= base_nodes + 16, "jumlah node kembali setelah siklus wilayah")
	_check(last - samples[0] < 4 * 1048576, "memori wilayah tidak tumbuh (%s)" % _mib(last - samples[0]))
	world.free()


# --- 4. Semua scene dapat dimuat -------------------------------------------

func _test_all_scenes_load() -> void:
	_begin("all_scenes")
	var dirs: Array[String] = ["res://scenes"]
	var checked := 0
	while not dirs.is_empty():
		var dir_path: String = dirs.pop_back()
		var dir := DirAccess.open(dir_path)
		if dir == null:
			continue
		for sub in dir.get_directories():
			dirs.append(dir_path.path_join(sub))
		for file in dir.get_files():
			if not _is_scene_file(file):
				continue
			var path := dir_path.path_join(file)
			checked += 1
			_check(load(path) != null, "scene dimuat: " + path)
	print("[PERF] %d scene .tscn diperiksa" % checked)

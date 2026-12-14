class_name AsyncStager
extends RefCounted
## Memuat sekumpulan resource tanpa menahan satu frame lama.
##
## Latar belakang (terukur di Phase 12): di Web single-thread tidak ada thread
## untuk ResourceLoader.load_threaded_*, dan satu scene besar tetap tidak bisa
## dipotong di tengah load(). Yang bisa dilakukan adalah menyebar pemuatan
## banyak resource ke beberapa frame dan memindahkannya ke saat idle
## (mis. layar judul) supaya klik pemain tidak menunggu.
##
## Di platform berfitur "threads" kelas ini memakai ResourceLoader threaded
## sungguhan; di Web single-thread ia memakai irisan per-frame dengan anggaran
## waktu.
##
## Pemakaian:
##   var stager := AsyncStager.new(4_000)      # 4 ms per frame
##   stager.add_many(["res://scenes/boot/MenuHub.tscn", ...])
##   var hasil := await stager.run(tree)       # Dictionary path -> Resource
##   var stat := stager.stats()                # untuk log/QA
##
## Catatan: anggaran berlaku ANTAR resource. Satu resource yang lebih lambat
## dari anggaran tetap menahan frame selama load-nya (tidak bisa dipotong).
##
## Port ke Rust (gdext): VvAsyncStager memegang aritmetika murni (clamp
## anggaran, progress, keputusan threaded, kamus stats); loop await dan state
## antrean tetap di sini. Bila ekstensi tidak dimuat, metode jatuh ke
## implementasi GDScript asli (_gd).

var budget_usec: int
var allow_threads := true
var _queue: Array[String] = []
var _paths: Array[String] = []
var _cancelled := false
var _max_slice_usec := 0
var _total_usec := 0
var _frames := 0


func _init(p_budget_usec: int = 4_000) -> void:
	budget_usec = _normalized_budget(p_budget_usec)


func _normalized_budget(p_budget_usec: int) -> int:
	if ClassDB.class_exists("VvAsyncStager"):
		return ClassDB.class_call_static("VvAsyncStager", "normalized_budget", p_budget_usec)
	return _gd_normalized_budget(p_budget_usec)


func add(path: String) -> void:
	_queue.append(path)
	_paths.append(path)


func add_many(paths: Array) -> void:
	for path in paths:
		add(str(path))


func size() -> int:
	return _paths.size()


func progress() -> float:
	if ClassDB.class_exists("VvAsyncStager"):
		return ClassDB.class_call_static("VvAsyncStager", "progress", _paths.size(), _queue.size())
	return _gd_progress()


func _threaded() -> bool:
	if ClassDB.class_exists("VvAsyncStager"):
		return ClassDB.class_call_static("VvAsyncStager", "threaded", allow_threads, OS.has_feature("threads"))
	return _gd_threaded()


func cancel() -> void:
	_cancelled = true
	_queue.clear()


func stats() -> Dictionary:
	if ClassDB.class_exists("VvAsyncStager"):
		return ClassDB.class_call_static(
			"VvAsyncStager", "stats", _paths.size(), _max_slice_usec,
			_total_usec, _frames, budget_usec, _threaded())
	return _gd_stats()


## Menjalankan staging sampai selesai; hasilnya path -> Resource yang berhasil.
func run(tree: SceneTree) -> Dictionary:
	var out: Dictionary = {}
	if _queue.is_empty():
		return out
	if _threaded():
		return await _run_threaded(tree, out)
	return await _run_sliced(tree, out)


func _run_sliced(tree: SceneTree, out: Dictionary) -> Dictionary:
	while not _queue.is_empty() and not _cancelled:
		_frames += 1
		var frame_start := Time.get_ticks_usec()
		while not _queue.is_empty():
			var path: String = _queue[0]
			var t0 := Time.get_ticks_usec()
			var res := load(path)
			var slice := Time.get_ticks_usec() - t0
			_max_slice_usec = maxi(_max_slice_usec, slice)
			if res != null:
				out[path] = res
			_queue.pop_front()
			if Time.get_ticks_usec() - frame_start >= budget_usec:
				break
		_total_usec += Time.get_ticks_usec() - frame_start
		if not _queue.is_empty():
			await tree.process_frame
	return out


func _run_threaded(tree: SceneTree, out: Dictionary) -> Dictionary:
	# Request semua dulu, lalu poll status tiap frame.
	var pending: Array[String] = []
	for path in _queue:
		if ResourceLoader.load_threaded_request(path) == OK:
			pending.append(path)
	_queue.clear()
	_total_usec = 0
	while not pending.is_empty() and not _cancelled:
		_frames += 1
		var frame_start := Time.get_ticks_usec()
		var still: Array[String] = []
		for path in pending:
			var status := ResourceLoader.load_threaded_get_status(path)
			if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				still.append(path)
			elif status == ResourceLoader.THREAD_LOAD_LOADED:
				var res := ResourceLoader.load_threaded_get(path)
				if res != null:
					out[path] = res
			# THREAD_LOAD_FAILED / INVALID_RESOURCE: lewati, biar stats jujur.
		pending = still
		_max_slice_usec = maxi(_max_slice_usec, Time.get_ticks_usec() - frame_start)
		_total_usec += Time.get_ticks_usec() - frame_start
		if not pending.is_empty():
			await tree.process_frame
	return out


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_normalized_budget(p_budget_usec: int) -> int:
	return maxi(1, p_budget_usec)


func _gd_progress() -> float:
	if _paths.is_empty():
		return 1.0
	return float(_paths.size() - _queue.size()) / float(_paths.size())


func _gd_threaded() -> bool:
	return allow_threads and OS.has_feature("threads")


func _gd_stats() -> Dictionary:
	return {
		"requested": _paths.size(),
		"max_slice_usec": _max_slice_usec,
		"total_usec": _total_usec,
		"frames": _frames,
		"budget_usec": budget_usec,
		"threaded": _gd_threaded(),
	}

class_name VfCrystalIdle
extends TextureRect
## Four-frame crystal mark; freezes on frame one under reduced motion.
## Extracted from VfWidgets so it can be placed inside .tscn scenes.
##
## Port ke Rust (gdext): jalur frame dan indeks siklik dihitung VvVfCrystalIdle
## bila ekstensi dimuat; jika tidak, metode jatuh ke implementasi GDScript
## asli (_gd_). Pemuatan tekstur dan Timer tetap di node ini.

var _frames: Array[Texture2D] = []
var _timer: Timer
var _index := 0


func _init(size: int = 28) -> void:
	for i in range(1, _frame_count() + 1):
		var path := _frame_path(i)
		if ResourceLoader.exists(path):
			_frames.append(load(path))
	custom_minimum_size = Vector2(size, size)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not _frames.is_empty():
		texture = _frames[0]


func _ready() -> void:
	if _frames.size() < 2:
		return
	_timer = Timer.new()
	_timer.wait_time = 0.18
	_timer.autostart = true
	_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_timer.timeout.connect(_tick)
	add_child(_timer)


func set_reduced(reduced: bool) -> void:
	if _timer == null:
		return
	if reduced:
		_timer.stop()
		_index = 0
		if not _frames.is_empty():
			texture = _frames[0]
	else:
		_timer.start()


func _tick() -> void:
	if _frames.is_empty():
		return
	_index = _next_index(_index, _frames.size())
	texture = _frames[_index]


func _frame_count() -> int:
	if ClassDB.class_exists("VvVfCrystalIdle"):
		return ClassDB.class_call_static("VvVfCrystalIdle", "frame_count")
	return _gd_frame_count()


func _frame_path(index: int) -> String:
	if ClassDB.class_exists("VvVfCrystalIdle"):
		return ClassDB.class_call_static("VvVfCrystalIdle", "frame_path", index)
	return _gd_frame_path(index)


func _next_index(index: int, count: int) -> int:
	if ClassDB.class_exists("VvVfCrystalIdle"):
		return ClassDB.class_call_static("VvVfCrystalIdle", "next_index", index, count)
	return _gd_next_index(index, count)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_frame_count() -> int:
	return 4


func _gd_frame_path(index: int) -> String:
	return "res://assets/ui/icons/crystal-idle-%d.png" % index


func _gd_next_index(index: int, count: int) -> int:
	return (index + 1) % count

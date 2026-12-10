class_name VfCrystalIdle
extends TextureRect
## Four-frame crystal mark; freezes on frame one under reduced motion.
## Extracted from VfWidgets so it can be placed inside .tscn scenes.

var _frames: Array[Texture2D] = []
var _timer: Timer
var _index := 0


func _init(size: int = 28) -> void:
	for i in range(1, 5):
		var path := "res://assets/ui/icons/crystal-idle-%d.png" % i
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
	_index = (_index + 1) % _frames.size()
	texture = _frames[_index]

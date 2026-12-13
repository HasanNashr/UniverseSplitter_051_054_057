extends Control
## M7.3 candidate animation preview (development only).
##
## Editor: open res://tests/benchmark/M7AnimationPreview.tscn and press F6.
## Capture: godot --path . --resolution 1280x720 \
##   res://tests/benchmark/M7AnimationPreview.tscn -- --shot-dir=E:/path/shots
##
## Four rows show the approved battle idle beside the delivered candidate strip
## on real BattleActorSlot instances at the 1280x720 battle display height.
## Nothing here touches production resources, combat state or save files.

var _rows: Array[Control] = []
var _status: Label
var _shot_dir := ""


func _ready() -> void:
	_status = get_node("Margin/Root/Footer/Status") as Label
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-dir="):
			_shot_dir = arg.trim_prefix("--shot-dir=")
	for child in get_node("Margin/Root/Rows").get_children():
		if child.has_method("play_cycle"):
			_rows.append(child)
	if not _shot_dir.is_empty():
		_status.text = "capture mode"
		_capture_all()
		return
	_status.text = "Spasi: putar ulang semua baris - setiap baris juga punya tombol Putar"
	for index in _rows.size():
		_cycle_row(_rows[index], index)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		for row in _rows:
			row.play_cycle()


func _cycle_row(row: Control, index: int) -> void:
	await get_tree().create_timer(0.4 + index * 1.1).timeout
	if not is_inside_tree():
		return
	row.play_cycle()
	while is_inside_tree():
		await row.cycle_finished
		await get_tree().create_timer(0.9).timeout
		if is_inside_tree():
			row.play_cycle()


func _capture_all() -> void:
	DirAccess.make_dir_recursive_absolute(_shot_dir)
	for row in _rows:
		await row.capture_to(_shot_dir, row.capture_prefix())
		await row.capture_transitions_to(_shot_dir, row.capture_prefix())
	print("M7 PREVIEW CAPTURE DONE: ", _shot_dir)
	get_tree().quit(0)

extends Control
## Deterministic frame capture for the East Crystal cinematic.
##
## The Web browser session on this host runs at <1 FPS (software rendering), so
## later shots are verified by rendering a fixed-FPS movie natively instead:
##
##   godot --path . --fixed-fps 30 --write-movie build/phase10/capture/frame.png \
##         res://scenes/cinematics/CinematicCapture.tscn
##
## With --write-movie Godot writes frame_00000001.png, ... at exactly 30 FPS and
## the scene quits itself when the timeline ends. The cinematic uses a fresh
## ledger and does not pause the tree (movie capture keeps running).
##
## Port ke Rust (gdext): VvCinematicCapture memegang perhitungan waktu tunggu;
## Control ini tetap memegang instansiasi scene, await dan quit. Bila ekstensi
## tidak dimuat, metode jatuh ke implementasi GDScript asli (_gd).

const CINEMATIC_SCENE := preload("res://scenes/cinematics/KristalTimur.tscn")

var cinematic: CinematicPlayer

var _rust: Object = null


func _init() -> void:
	if ClassDB.class_exists("VvCinematicCapture"):
		_rust = ClassDB.class_call_static("VvCinematicCapture", "create")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cinematic = CINEMATIC_SCENE.instantiate()
	add_child(cinematic)
	cinematic.pause_tree = false
	cinematic.play(EastCrystalScript.build(), CinematicLedger.new())
	await get_tree().create_timer(_wait_seconds(cinematic.script_data.duration())).timeout
	get_tree().quit()


func _wait_seconds(duration: float) -> float:
	if _rust != null:
		return float(_rust.call("wait_seconds", duration))
	return _gd_wait_seconds(duration)


func _gd_wait_seconds(duration: float) -> float:
	return duration + 0.5

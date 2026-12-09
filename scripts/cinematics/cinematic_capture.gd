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

const CINEMATIC_SCENE := preload("res://scenes/cinematics/KristalTimur.tscn")

var cinematic: CinematicPlayer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cinematic = CINEMATIC_SCENE.instantiate()
	add_child(cinematic)
	cinematic.pause_tree = false
	cinematic.play(EastCrystalScript.build(), CinematicLedger.new())
	await get_tree().create_timer(cinematic.script_data.duration() + 0.5).timeout
	get_tree().quit()

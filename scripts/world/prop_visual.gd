extends Node2D
## Reusable village prop: static art plus a ground-footprint collider.
##
## Everything is a plain scene node so the prop stays editable in the Godot
## editor: the sprite, the collision rectangle and this script's exports all
## show up in the Inspector. `prop_id` is a stable name for quests, save data
## or dialogue to reference; `collision_enabled` toggles only the collider.
##
## Port ke Rust (gdext): keputusan process mode collider dihitung VvPropVisual
## bila ekstensi dimuat; node, scene dan export tetap di sini. Tanpa ekstensi,
## metode jatuh ke implementasi GDScript asli (_gd).

@export var prop_id: StringName = &""
@export var collision_enabled := true:
	set(value):
		collision_enabled = value
		_apply_collision()


func _ready() -> void:
	_apply_collision()


func _apply_collision() -> void:
	var body := get_node_or_null("Body") as StaticBody2D
	if body == null:
		return
	if ClassDB.class_exists("VvPropVisual"):
		body.process_mode = int(ClassDB.class_call_static("VvPropVisual", "body_process_mode", collision_enabled))
		return
	_gd_apply_collision()


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_apply_collision() -> void:
	var body := get_node_or_null("Body") as StaticBody2D
	if body != null:
		body.process_mode = Node.PROCESS_MODE_INHERIT if collision_enabled else Node.PROCESS_MODE_DISABLED

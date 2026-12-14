class_name VfTransitionsV2
extends Control
## Diagonal wipe overlay for Vector Flow V2.
##
## A ShaderMaterial on a full-rect ColorRect; play_in() reveals the menu,
## play_out() covers it before closing. Interruptible and reduced-motion aware
## (reduced motion snaps instead of animating). Presentation only.
##
## Port ke Rust (gdext): VvVfTransitionsV2 memegang keputusan murni _animate
## (snap saat reduced motion, rentang progress, durasi); ShaderMaterial dan
## Tween tetap di sini. Bila ekstensi tidak dimuat, jatuh ke _gd_animate.

@export var duration_in := 0.34
@export var duration_out := 0.22

var _rect: ColorRect
var _material: ShaderMaterial
var _tween: Tween
var reduced_motion := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect = get_node_or_null("Wipe") as ColorRect
	if _rect != null:
		_material = _rect.material as ShaderMaterial
		set_progress(1.0)


func set_progress(value: float) -> void:
	if _material != null:
		_material.set_shader_parameter("progress", value)


## 1 -> 0: the wipe uncovers the menu.
func play_in() -> void:
	_animate(1.0, 0.0, duration_in)


## 0 -> 1: the wipe covers the menu.
func play_out() -> void:
	_animate(0.0, 1.0, duration_out)


func _animate(from_value: float, to_value: float, duration: float) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if not ClassDB.class_exists("VvVfTransitionsV2"):
		_gd_animate(from_value, to_value, duration)
		return
	var plan: Dictionary = ClassDB.class_call_static("VvVfTransitionsV2", "animate_plan", from_value, to_value, duration, reduced_motion or VfMotion.prefers_reduced_motion())
	if bool(plan["snap"]):
		set_progress(float(plan["progress"]))
		return
	set_progress(float(plan["from"]))
	_tween = create_tween()
	_tween.tween_method(set_progress, float(plan["from"]), float(plan["to"]), float(plan["duration"]))


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_animate(from_value: float, to_value: float, duration: float) -> void:
	if reduced_motion or VfMotion.prefers_reduced_motion():
		set_progress(to_value)
		return
	set_progress(from_value)
	_tween = create_tween()
	_tween.tween_method(set_progress, from_value, to_value, duration)

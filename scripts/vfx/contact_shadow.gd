class_name ContactShadow
extends Node2D
## Soft elliptical contact shadow under an actor's feet.
##
## Parent it under a non-y-sorted layer that draws below the actor layer
## (see VfxKit.add_contact_shadow), then call track(actor). It only reads the
## actor's global position; it never touches gameplay state.
##
## Port ke Rust (gdext): VvContactShadow memegang geometri murni (ukuran dan
## offset quad, parameter shader, posisi track); node ColorRect, material dan
## @export tetap di sini. Bila ekstensi tidak dimuat, metode jatuh ke
## implementasi GDScript asli (_gd_).

const SHADER := preload("res://assets/shaders/hd2d_contact_shadow.gdshader")

@export var radius := 10.0:
	set(value):
		radius = maxf(value, 1.0)
		if _rect != null:
			_resize()
@export var squash := 0.42
@export var strength := 1.0
@export var softness := 0.6

var _rect: ColorRect
var _material: ShaderMaterial
var _actor: Node2D
var _offset := Vector2(0, 2)


func _ready() -> void:
	_build()
	set_process(true)


func _build() -> void:
	if _rect != null:
		return
	_rect = ColorRect.new()
	_rect.name = "ShadowQuad"
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	var params := _shadow_params()
	for key in params:
		_material.set_shader_parameter(String(key), params[key])
	_rect.material = _material
	add_child(_rect)
	_resize()


func _resize() -> void:
	var side: Vector2 = Vector2(radius * 2.0, radius * 2.0)
	var offset: Vector2 = -side * 0.5
	if ClassDB.class_exists("VvContactShadow"):
		side = ClassDB.class_call_static("VvContactShadow", "quad_size", radius)
		offset = ClassDB.class_call_static("VvContactShadow", "quad_position", radius)
	_rect.size = side
	_rect.position = offset


func track(actor: Node2D, offset := Vector2(0, 2)) -> void:
	_actor = actor
	_offset = offset
	_update_position()


func untrack() -> void:
	_actor = null


func set_strength(value: float) -> void:
	if ClassDB.class_exists("VvContactShadow"):
		strength = ClassDB.class_call_static("VvContactShadow", "clamp_strength", value)
	else:
		strength = clampf(value, 0.0, 1.0)
	if _material != null:
		_material.set_shader_parameter("strength", strength)


func _process(_delta: float) -> void:
	_update_position()


func _update_position() -> void:
	if _actor != null and is_instance_valid(_actor):
		if ClassDB.class_exists("VvContactShadow"):
			global_position = ClassDB.class_call_static("VvContactShadow", "track_position",
				_actor.global_position, _offset)
		else:
			global_position = _actor.global_position + _offset


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _shadow_params() -> Dictionary:
	if ClassDB.class_exists("VvContactShadow"):
		return ClassDB.class_call_static("VvContactShadow", "shadow_params", squash, strength, softness)
	return {"squash": squash, "strength": strength, "softness": softness}

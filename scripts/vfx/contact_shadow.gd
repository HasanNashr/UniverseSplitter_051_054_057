class_name ContactShadow
extends Node2D
## Soft elliptical contact shadow under an actor's feet.
##
## Parent it under a non-y-sorted layer that draws below the actor layer
## (see VfxKit.add_contact_shadow), then call track(actor). It only reads the
## actor's global position; it never touches gameplay state.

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
	_material.set_shader_parameter("squash", squash)
	_material.set_shader_parameter("strength", strength)
	_material.set_shader_parameter("softness", softness)
	_rect.material = _material
	add_child(_rect)
	_resize()


func _resize() -> void:
	var side := Vector2(radius * 2.0, radius * 2.0)
	_rect.size = side
	_rect.position = -side * 0.5


func track(actor: Node2D, offset := Vector2(0, 2)) -> void:
	_actor = actor
	_offset = offset
	_update_position()


func untrack() -> void:
	_actor = null


func set_strength(value: float) -> void:
	strength = clampf(value, 0.0, 1.0)
	if _material != null:
		_material.set_shader_parameter("strength", strength)


func _process(_delta: float) -> void:
	_update_position()


func _update_position() -> void:
	if _actor != null and is_instance_valid(_actor):
		global_position = _actor.global_position + _offset

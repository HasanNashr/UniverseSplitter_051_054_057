class_name CrystalLight
extends Node2D
## Local crystal glow for the HD-2D field.
##
## Default is a single additive quad (works everywhere, including Web
## Compatibility). Set enable_point_light only when the tier budget allows a
## real PointLight2D and the scene has been profiled.
##
## Port ke Rust (gdext): VvCrystalLight memegang geometri dan nilai shader
## murni (clamp radius, ukuran/offset quad, parameter glow, skala tekstur
## point light); node, material dan @export tetap di sini. Bila ekstensi
## tidak dimuat, metode jatuh ke implementasi GDScript asli (_gd_).

const SHADER := preload("res://assets/shaders/hd2d_crystal_light.gdshader")

@export var radius := 48.0:
	set(value):
		radius = _clamp_radius(value)
		if _rect != null:
			_resize()
@export var light_color := Color(0.42, 0.95, 0.82)
@export var intensity := 0.75
@export var falloff := 2.4
@export var flicker := 0.08
@export var reduced_motion := false:
	set(value):
		reduced_motion = value
		if _material != null:
			_material.set_shader_parameter("reduced_motion", reduced_motion)
@export var enable_point_light := false
@export var point_energy := 0.6

var _rect: ColorRect
var _material: ShaderMaterial
var _point: PointLight2D


func _ready() -> void:
	_build()


func _build() -> void:
	if _rect != null:
		return
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	var params := _glow_params()
	for key in params:
		_material.set_shader_parameter(String(key), params[key])
	_rect = ColorRect.new()
	_rect.name = "GlowQuad"
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.material = _material
	add_child(_rect)
	_resize()
	if enable_point_light:
		_point = PointLight2D.new()
		_point.name = "PointLight"
		_point.texture = VfxTextures.radial_soft(64, Color.WHITE, 1.8, 0.2)
		_point.energy = point_energy
		_point.color = light_color
		_point.texture_scale = _point_scale()
		add_child(_point)


func _resize() -> void:
	var side: Vector2 = Vector2(radius * 2.0, radius * 2.0)
	var offset: Vector2 = -side * 0.5
	if ClassDB.class_exists("VvCrystalLight"):
		side = ClassDB.class_call_static("VvCrystalLight", "quad_size", radius)
		offset = ClassDB.class_call_static("VvCrystalLight", "quad_position", radius)
	_rect.size = side
	_rect.position = offset
	if _point != null:
		_point.texture_scale = _point_scale()


func set_reduced_motion(value: bool) -> void:
	reduced_motion = value


func set_tint(value: Color) -> void:
	light_color = value
	if _material != null:
		_material.set_shader_parameter("light_color", value)
	if _point != null:
		_point.color = value


func glow_color() -> Color:
	return light_color


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _clamp_radius(value: float) -> float:
	if ClassDB.class_exists("VvCrystalLight"):
		return ClassDB.class_call_static("VvCrystalLight", "clamp_radius", value)
	return maxf(value, 2.0)


func _glow_params() -> Dictionary:
	if ClassDB.class_exists("VvCrystalLight"):
		return ClassDB.class_call_static("VvCrystalLight", "glow_params",
			light_color, intensity, falloff, flicker, reduced_motion)
	return {
		"light_color": light_color, "intensity": intensity, "falloff": falloff,
		"flicker": flicker, "reduced_motion": reduced_motion,
	}


func _point_scale() -> float:
	if ClassDB.class_exists("VvCrystalLight"):
		return ClassDB.class_call_static("VvCrystalLight", "point_scale", radius)
	return radius / 32.0

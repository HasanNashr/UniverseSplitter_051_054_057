class_name WaterVfx
extends Node2D
## Animated HD-2D water patch.
##
## Two integration modes:
##  1. Drop this node over a water region and call configure(size, tier).
##  2. Reuse the material on the existing water TileMapLayer:
##       water_layer.material = WaterVfx.make_material(reduced_motion)
##
## No screen texture, no extra viewport: one quad and a cheap canvas shader.
##
## Port ke Rust (gdext): VvWaterVfx menghitung nilai parameter shader dan
## clamp patch_size bila ekstensi dimuat; material, sprite dan shader tetap di
## sini. Jika tidak, metode jatuh ke implementasi GDScript asli (_gd_).

const SHADER := preload("res://assets/shaders/hd2d_water.gdshader")

@export var patch_size := Vector2i(160, 96):
	set(value):
		patch_size = _clamp_size(value)
		if _sprite != null:
			_sprite.region_rect = Rect2(0, 0, patch_size.x, patch_size.y)
@export var shallow_tint := Color(0.36, 0.72, 0.68)
@export var deep_tint := Color(0.05, 0.22, 0.32)
@export var foam_color := Color(0.82, 0.94, 0.90)
@export var flow_speed := 0.45
@export var caustic_strength := 0.35
@export var foam_strength := 0.45
@export var reduced_motion := false:
	set(value):
		reduced_motion = value
		if water_material != null:
			water_material.set_shader_parameter("reduced_motion", reduced_motion)
## True for standalone pond patches (elliptical clip); false when the
## material is applied to an existing water TileMapLayer.
@export var patch_mask := true:
	set(value):
		patch_mask = value
		if water_material != null:
			water_material.set_shader_parameter("ellipse_mask", patch_mask)
@export var tier := VfxTier.Tier.MEDIUM:
	set(value):
		tier = clampi(value, 0, 2)
		if water_material != null:
			_apply_params()

var water_material: ShaderMaterial
var _sprite: Sprite2D


func _ready() -> void:
	_build()


func _build() -> void:
	if _sprite != null:
		return
	water_material = make_material(reduced_motion)
	_apply_params()
	_sprite = Sprite2D.new()
	_sprite.name = "WaterSurface"
	_sprite.texture = VfxTextures.water_tile()
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_sprite.region_enabled = true
	_sprite.region_rect = Rect2(0, 0, patch_size.x, patch_size.y)
	_sprite.material = water_material
	add_child(_sprite)


static func make_material(p_reduced_motion := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("reduced_motion", p_reduced_motion)
	return mat


static func _clamp_size(value: Vector2i) -> Vector2i:
	if ClassDB.class_exists("VvWaterVfx"):
		return ClassDB.class_call_static("VvWaterVfx", "clamp_size", value)
	return Vector2i(maxi(value.x, 1), maxi(value.y, 1))


func _apply_params() -> void:
	if water_material == null:
		return
	var values := _params()
	for key in values:
		water_material.set_shader_parameter(key, values[key])


func _params() -> Dictionary:
	if ClassDB.class_exists("VvWaterVfx"):
		return ClassDB.class_call_static("VvWaterVfx", "params", tier,
			shallow_tint, deep_tint, foam_color, flow_speed, caustic_strength,
			foam_strength, reduced_motion, patch_mask)
	return _gd_params()


func configure(size: Vector2i, p_tier := VfxTier.Tier.MEDIUM) -> void:
	patch_size = size
	tier = p_tier
	if _sprite == null:
		_build()
	_sprite.region_rect = Rect2(0, 0, patch_size.x, patch_size.y)


func set_reduced_motion(value: bool) -> void:
	reduced_motion = value


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_params() -> Dictionary:
	var low := tier == VfxTier.Tier.LOW
	return {
		"shallow_tint": shallow_tint,
		"deep_tint": deep_tint,
		"foam_color": foam_color,
		"flow_speed": flow_speed,
		# Low tier halves the per-pixel work but keeps the surface readable.
		"caustic_strength": caustic_strength * (0.5 if low else 1.0),
		"foam_strength": foam_strength,
		"wobble_pixels": 0.0 if low else 0.35,
		"reduced_motion": reduced_motion,
		"ellipse_mask": patch_mask,
	}

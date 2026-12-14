class_name Atmosphere
extends CanvasLayer
## Region tint + vignette for the HD-2D field.
##
## Add it to the scene that owns the world and set `region` to one of the
## presets below (or pass explicit tint/vignette overrides). Put it on a layer
## below the HUD so text stays at full contrast. One full-rect quad, no screen
## texture and no post-processing pass.
##
## Port ke Rust (gdext): VvAtmosphere memegang keputusan murni (preset region
## dan nilai shader akhir); node ColorRect, material dan @export tetap di
## sini. Bila ekstensi tidak dimuat, metode jatuh ke implementasi GDScript
## asli (_gd_).

const SHADER := preload("res://assets/shaders/hd2d_atmosphere.gdshader")

const REGIONS := {
	"village": {
		"top": Color(0.10, 0.24, 0.30), "bottom": Color(0.18, 0.12, 0.10),
		"tint": 0.12, "vignette": 0.28, "softness": 0.62,
	},
	"forest": {
		"top": Color(0.07, 0.26, 0.22), "bottom": Color(0.10, 0.14, 0.09),
		"tint": 0.15, "vignette": 0.34, "softness": 0.58,
	},
	"cave": {
		"top": Color(0.12, 0.08, 0.20), "bottom": Color(0.05, 0.04, 0.10),
		"tint": 0.22, "vignette": 0.45, "softness": 0.52,
	},
	"tower": {
		"top": Color(0.08, 0.14, 0.26), "bottom": Color(0.10, 0.08, 0.16),
		"tint": 0.16, "vignette": 0.36, "softness": 0.56,
	},
	"coast": {
		"top": Color(0.10, 0.26, 0.34), "bottom": Color(0.16, 0.16, 0.12),
		"tint": 0.10, "vignette": 0.24, "softness": 0.66,
	},
	"default": {
		"top": Color(0.05, 0.18, 0.24), "bottom": Color(0.10, 0.07, 0.12),
		"tint": 0.16, "vignette": 0.35, "softness": 0.60,
	},
}

@export var region := "village":
	set(value):
		region = value
		if _material != null:
			_apply_region()
## Negative leaves the region preset in charge.
@export var tint_strength := -1.0:
	set(value):
		tint_strength = value
		if _material != null:
			_apply_region()
@export var vignette_strength := -1.0:
	set(value):
		vignette_strength = value
		if _material != null:
			_apply_region()
@export var reduced_motion := false:
	set(value):
		reduced_motion = value
		if _material != null:
			_material.set_shader_parameter("reduced_motion", reduced_motion)
@export var tier := VfxTier.Tier.MEDIUM:
	set(value):
		tier = clampi(value, 0, 2)
		if _material != null:
			_apply_region()

var _rect: ColorRect
var _material: ShaderMaterial


func _ready() -> void:
	_build()


func _build() -> void:
	if _rect != null:
		return
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_rect = ColorRect.new()
	_rect.name = "AtmosphereQuad"
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.material = _material
	add_child(_rect)
	_apply_region()


func _apply_region() -> void:
	if _material == null:
		return
	if ClassDB.class_exists("VvAtmosphere"):
		var state: Dictionary = ClassDB.class_call_static("VvAtmosphere", "shader_state",
			region, tint_strength, vignette_strength, tier, reduced_motion)
		for key in state:
			_material.set_shader_parameter(String(key), state[key])
		return
	_gd_apply_region()


func set_region(value: String) -> void:
	region = value


func set_reduced_motion(value: bool) -> void:
	reduced_motion = value


func material() -> ShaderMaterial:
	return _material


static func region_names() -> Array[String]:
	if ClassDB.class_exists("VvAtmosphere"):
		var out: Array[String] = []
		for key in ClassDB.class_call_static("VvAtmosphere", "region_names"):
			out.append(String(key))
		return out
	return _gd_region_names()


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_apply_region() -> void:
	if _material == null:
		return
	var cfg: Dictionary = REGIONS.get(region, REGIONS["default"])
	_material.set_shader_parameter("top_tint", cfg["top"])
	_material.set_shader_parameter("bottom_tint", cfg["bottom"])
	var tint := float(cfg["tint"]) if tint_strength < 0.0 else tint_strength
	var vig := float(cfg["vignette"]) if vignette_strength < 0.0 else vignette_strength
	# Low tier keeps the mood but trims the vignette and dither cost.
	if tier == VfxTier.Tier.LOW:
		vig *= 0.7
		_material.set_shader_parameter("dither_strength", 0.012)
	else:
		_material.set_shader_parameter("dither_strength", 0.02)
	_material.set_shader_parameter("tint_strength", tint)
	_material.set_shader_parameter("vignette_strength", vig)
	_material.set_shader_parameter("vignette_softness", cfg["softness"])
	_material.set_shader_parameter("reduced_motion", reduced_motion)


static func _gd_region_names() -> Array[String]:
	var out: Array[String] = []
	for key in REGIONS.keys():
		out.append(String(key))
	return out

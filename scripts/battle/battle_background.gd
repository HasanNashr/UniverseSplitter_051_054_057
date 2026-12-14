class_name BattleBackground
extends Control
## Editable battle background. Landscape V2 uses registered scenery or a
## single original plate, with the arena owning cinematic camera transforms.
##
## Far / Middle / Near are plain TextureRect layers (480x320 artwork each when
## the external art arrives) that the script offsets at different rates for
## parallax. Until the art exists the Far layer falls back to the existing
## CombatArt backdrop, so the battle keeps its current look. Nothing here
## touches combat state.
##
## Editor-first: textures, parallax factors, grade colour and particle preset
## are exported properties; the scene tree owns the structure.
##
## Port ke Rust (gdext): perencanaan layer memakai VvBattleBackground bila
## ekstensi dimuat; jika tidak, jatuh ke implementasi GDScript asli (_gd_).
## @export, konstanta dan node layer tetap di file ini.

const Art = preload("res://scripts/battle/combat_art.gd")

@export var far_parallax := 0.15
@export var middle_parallax := 0.35
@export var near_parallax := 0.6
## Region presets, assigned in BattleBackground.tscn. A region without a
## preset keeps the legacy backdrop on the Far layer.
@export var presets: Array[BattleBackgroundPreset] = []
## Hard clamp for the parallax offset so layers never reveal an empty edge.
@export var max_offset := 6.0
## Gentle idle drift in pixels (skipped under reduced motion).
@export var drift_strength := 1.5
@export var drift_speed := 0.35
## Region grade painted over the layers (alpha 0 disables it).
@export var grade_color := Color(0.04, 0.09, 0.12, 0.18)
## Optional ambient particle preset name; empty disables particles.
@export var particle_preset := ""

var region_index := 0
var registered_landscape := false
var _reduced := false
var _time := 0.0
var _offset := Vector2.ZERO
var _active_preset: BattleBackgroundPreset
var _rust: Object = null

@onready var far := get_node_or_null("Far") as TextureRect
@onready var middle := get_node_or_null("Middle") as TextureRect
@onready var near := get_node_or_null("Near") as TextureRect
@onready var grade := get_node_or_null("Grade") as ColorRect
@onready var horizon := get_node_or_null("Horizon") as TextureRect
@onready var particles := get_node_or_null("Particles") as Node2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reduced = VfMotion.prefers_reduced_motion()
	set_process(true)
	resized.connect(_fit_landscape_layers)


## Called by BattleArena when a battle binds.
func configure(region: int) -> void:
	region_index = region
	var preset := _preset_for(region)
	_active_preset = preset
	var helper := _rust_helper()
	if helper != null:
		var plan: Dictionary = helper.call("configure", _preset_snapshot(preset), region, registered_landscape,
			DevelopmentPreview.candidates_enabled(), Art.backdrop(region), grade_color)
		_apply_plan(plan)
		return
	_gd_configure(region)


func _rust_helper() -> Object:
	if _rust == null and ClassDB.class_exists("VvBattleBackground"):
		_rust = ClassDB.class_call_static("VvBattleBackground", "create")
	return _rust


func _preset_snapshot(preset) -> Dictionary:
	if preset == null:
		return {}
	return preset._snapshot()


## Applies a layer plan produced by VvBattleBackground.
func _apply_plan(plan: Dictionary) -> void:
	if far != null:
		far.texture = plan["far"]
	if middle != null:
		middle.texture = plan["middle"]
	if near != null:
		near.texture = plan["near"]
	if grade != null:
		grade.color = plan["grade"]
	set_process(plan["process"])
	if not plan["registered"]:
		_apply_offset()
		return
	if middle != null:
		middle.material = plan["material"]
	if horizon != null:
		horizon.modulate = plan["horizon"]
		horizon.visible = plan["horizon_visible"]
	for layer in [far, middle, near]:
		if layer == null:
			continue
		layer.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		layer.stretch_mode = TextureRect.STRETCH_SCALE
		layer.texture_filter = TEXTURE_FILTER_LINEAR if plan["smooth"] else TEXTURE_FILTER_NEAREST
	_fit_landscape_layers()


func _fit_landscape_layers() -> void:
	if not registered_landscape or far == null or far.texture == null:
		return
	var helper := _rust_helper()
	if helper != null:
		var plan: Dictionary = helper.call("fit", far.texture.get_size(), size)
		for layer in [far, middle, near]:
			if layer != null:
				layer.size = plan["size"]
				layer.position = plan["position"]
		return
	_gd_fit_landscape_layers()


func _preset_for(region: int) -> BattleBackgroundPreset:
	if ClassDB.class_exists("VvBattleBackgroundPreset"):
		for preset in presets:
			if preset != null and preset._matches_region(region):
				return preset
		return null
	return _gd_preset_for(region)


func set_view_offset(offset: Vector2) -> void:
	if registered_landscape:
		return
	_offset = offset
	_apply_offset()


func _apply_offset() -> void:
	var helper := _rust_helper()
	if helper != null:
		var plan: Dictionary = helper.call("offset_plan", _offset, max_offset, far_parallax, middle_parallax, near_parallax)
		if far != null:
			far.position = plan["far"]
		if middle != null:
			middle.position = plan["middle"]
		if near != null:
			near.position = plan["near"]
		return
	_gd_apply_offset()


func _process(delta: float) -> void:
	if _reduced:
		return
	_time += delta
	if ClassDB.class_exists("VvBattleBackground"):
		set_view_offset(ClassDB.class_call_static("VvBattleBackground", "drift", _time, drift_speed, drift_strength))
		return
	var drift := Vector2(sin(_time * drift_speed) * drift_strength, cos(_time * drift_speed * 0.7) * drift_strength * 0.4)
	set_view_offset(drift)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_configure(region: int) -> void:
	region_index = region
	var preset := _gd_preset_for(region)
	_active_preset = preset
	if preset != null:
		if far != null:
			far.texture = preset.far if preset.far != null else Art.backdrop(region)
		if middle != null:
			middle.texture = preset.middle
		if near != null:
			near.texture = preset.near
	elif far != null:
		far.texture = Art.backdrop(region)
		if middle != null:
			middle.texture = null
		if near != null:
			near.texture = null
	if grade != null:
		grade.color = preset.grade_color if preset != null else grade_color
	if registered_landscape:
		_gd_configure_landscape()
		return
	_gd_apply_offset()


func _gd_configure_landscape() -> void:
	set_process(false)
	var plate: Texture2D = null
	if _active_preset != null and _active_preset.landscape_plate_enabled:
		var development_blocked := _active_preset.landscape_plate_development_only and not DevelopmentPreview.candidates_enabled()
		if not development_blocked:
			plate = _active_preset.landscape_plate
	if plate != null:
		if far != null:
			far.texture = plate
		if middle != null:
			middle.texture = null
		if near != null:
			near.texture = null
	else:
		# Reversible old-art override: restore the preset's layers, so disabling
		# the plate at runtime really brings the previous artwork back.
		if far != null:
			far.texture = _active_preset.far if _active_preset != null and _active_preset.far != null else Art.backdrop(region_index)
		if middle != null:
			middle.texture = _active_preset.middle if _active_preset != null else null
		if near != null:
			near.texture = _active_preset.near if _active_preset != null else null
	var legacy_backdrop := plate == null and (_active_preset == null or _active_preset.far == null)
	var smooth := plate != null or legacy_backdrop
	if legacy_backdrop and grade != null:
		grade.color = grade_color
	if middle != null:
		middle.material = _active_preset.landscape_middle_material if _active_preset != null and not legacy_backdrop else null
	for layer in [far, middle, near]:
		if layer == null:
			continue
		layer.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		layer.stretch_mode = TextureRect.STRETCH_SCALE
		layer.texture_filter = TEXTURE_FILTER_LINEAR if smooth else TEXTURE_FILTER_NEAREST
	if horizon != null:
		var tint := _active_preset.horizon_haze if _active_preset != null and not legacy_backdrop else Color(0.37, 0.33, 0.52, 0.10)
		horizon.modulate = tint
		horizon.visible = tint.a > 0.0
	_gd_fit_landscape_layers()


func _gd_fit_landscape_layers() -> void:
	if not registered_landscape or far == null or far.texture == null:
		return
	var source := far.texture.get_size()
	var cover := maxf(size.x / source.x, size.y / source.y)
	var frame_size := (source * cover).ceil()
	var crop_y := _active_preset.landscape_crop_y if _active_preset != null else 0.5
	var frame_position := ((size - frame_size) * Vector2(0.5, crop_y)).floor()
	for layer in [far, middle, near]:
		if layer != null:
			layer.size = frame_size
			layer.position = frame_position


func _gd_preset_for(region: int) -> BattleBackgroundPreset:
	for preset in presets:
		if preset != null and preset.region_index == region:
			return preset
	return null


func _gd_apply_offset() -> void:
	var clamped := _offset.limit_length(max_offset)
	if far != null:
		far.position = -clamped * (_active_preset.far_parallax if _active_preset != null else far_parallax)
	if middle != null:
		middle.position = -clamped * (_active_preset.middle_parallax if _active_preset != null else middle_parallax)
	if near != null:
		near.position = -clamped * (_active_preset.near_parallax if _active_preset != null else near_parallax)

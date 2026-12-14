class_name RegionEnvironment
extends Node2D
## Resource-driven living-world presentation for the field.
##
## One node owns everything atmospheric that is not terrain art: the region's
## ambient particles, optional water shimmer, a subtle ambient colour and a
## bounded set of warm/crystal glows. Profiles are editable Resources
## (resources/world/region_environment.tres), so a region's mood is data, not
## code in the world controller.
##
## Bounded by design: at most one ambient layer, three glows and two smoke
## sources per region, all freed when the region changes. Reduced motion turns
## emitters off and freezes flicker instead of moving things slowly.
##
## Port ke Rust (gdext): keputusan murni (rencana glow berbatas, batas smoke,
## warna ambient, ringkasan debug) dihitung VvRegionEnvironment bila ekstensi
## dimuat; node, material dan scene tetap di sini. Tanpa ekstensi, metode
## jatuh ke implementasi GDScript asli (_gd).

const RustBridge = preload("res://core/rust_bridge.gd")

const MAX_GLOWS := 3
const MAX_SMOKE := 2
const LIGHTING_SETTING := "vector_flow/use_hd2d_lighting"

@export var profile_set: RegionEnvironmentSet
@export var tier := VfxTier.Tier.MEDIUM
@export var reduced_motion := false:
	set(value):
		reduced_motion = value
		_apply_reduced_motion()
@export var enabled := true:
	set(value):
		enabled = value
		if not enabled:
			clear()

var _ambient: AmbientParticles
var _glows: Array[CrystalLight] = []
var _smoke: Array[CPUParticles2D] = []
var _modulate: CanvasModulate
var _water: CanvasItem
var _water_material: ShaderMaterial
var _previous_water_material: Material
var _profile: RegionEnvironmentProfile
var _map_index := -1
var _view := Rect2(0, 0, 240, 160)
var _runtime_glows: Array[Vector2] = []
var _runtime_glow_color := Color(1.0, 0.82, 0.45)
var _runtime_glow_radius := 26.0
var _light_cell := Vector2.INF
@onready var _directional := get_node_or_null("Directional") as DirectionalLight2D
@onready var _ground_air := get_node_or_null("GroundAir") as ColorRect


static func lighting_enabled() -> bool:
	return bool(ProjectSettings.get_setting(LIGHTING_SETTING, false)) and not DevelopmentPreview.legacy_requested()


func _ready() -> void:
	# Purely reactive: WorldView calls apply_region/update_view.
	set_process(false)


## Extra glow points discovered at runtime (for example authored lamp posts).
func set_runtime_glows(points: Array[Vector2], color: Color, radius: float) -> void:
	_runtime_glows = points.duplicate()
	_runtime_glow_color = color
	_runtime_glow_radius = radius


func apply_region(map_index: int, view: Rect2, water_layer: CanvasItem = null) -> void:
	if not enabled:
		return
	_view = view
	if _water != null and _water != water_layer:
		_restore_water()
	_water = water_layer
	var changed := map_index != _map_index
	_map_index = map_index
	_profile = _profile_for(map_index)
	if _profile == null:
		clear()
		return
	var lighting := lighting_enabled()
	if not lighting:
		_apply_ambient_color()
	if changed:
		_rebuild()
		if lighting:
			_apply_ambient_color()
			_apply_lighting()
	if changed or not lighting:
		_apply_water()
	_sync_lighting_view()


func update_view(view: Rect2) -> void:
	if view == _view:
		return
	_view = view
	_sync_lighting_view()


func active_preset() -> String:
	return "" if _profile == null else _profile.particle_preset


func glow_count() -> int:
	return _glows.size()


func smoke_count() -> int:
	return _smoke.size()


func particle_total() -> int:
	return 0 if _ambient == null else _ambient.particle_total()


func clear() -> void:
	if _ambient != null:
		_ambient.queue_free()
		_ambient = null
	for glow in _glows:
		if is_instance_valid(glow):
			glow.queue_free()
	_glows.clear()
	for puff in _smoke:
		if is_instance_valid(puff):
			puff.queue_free()
	_smoke.clear()
	if _modulate != null:
		_modulate.color = Color.WHITE
	_restore_water()
	if _directional != null:
		_directional.enabled = false
	if _ground_air != null:
		_ground_air.hide()
	_light_cell = Vector2.INF
	_profile = null
	_map_index = -1


func _profile_for(index: int) -> RegionEnvironmentProfile:
	if profile_set == null:
		return null
	return profile_set.profile_for(index)


func _rebuild() -> void:
	# clear() resets the current profile, so keep the one we are building for.
	var profile := _profile
	clear()
	if profile == null:
		return
	_profile = profile
	_map_index = profile.map_index
	if profile.particle_strength > 0.0:
		_ambient = AmbientParticles.new()
		_ambient.name = "Ambient"
		_ambient.density = profile.particle_strength
		add_child(_ambient)
		_ambient.configure(profile.particle_preset, _view, tier)
		_ambient.reduced_motion = reduced_motion
	# Authored glows plus runtime-discovered ones (lamps), capped.
	var points: Array[Vector2] = []
	var colors: Array[Color] = []
	var radii: Array[float] = []
	var authored_points := profile.glow_points.duplicate()
	if lighting_enabled():
		authored_points.append_array(profile.lighting_glow_points)
	if ClassDB.class_exists("VvRegionEnvironment"):
		var plan: Array = ClassDB.class_call_static(
			"VvRegionEnvironment", "glow_plan",
			RustBridge.plain(authored_points),
			RustBridge.plain(_runtime_glows),
			_view,
			profile.glow_color,
			profile.glow_radius,
			_runtime_glow_color,
			_runtime_glow_radius,
			MAX_GLOWS)
		for entry in plan:
			points.append(entry["position"])
			colors.append(entry["color"])
			radii.append(entry["radius"])
	else:
		_gd_collect_glow_points(authored_points, points, colors, radii)
	for i in mini(points.size(), MAX_GLOWS):
		var glow := CrystalLight.new()
		glow.name = "RegionGlow%d" % i
		glow.position = points[i]
		glow.light_color = colors[i]
		glow.radius = radii[i]
		glow.flicker = 0.06
		if lighting_enabled():
			glow.intensity = 0.24
			glow.enable_point_light = true
			glow.point_energy = profile.local_light_energy
		glow.reduced_motion = reduced_motion
		# Sit above actors but under the foreground canopy: the host node is
		# an air layer, its light pools belong near the ground.
		glow.z_index = -5
		add_child(glow)
		_glows.append(glow)
	var smoke: Array = profile.smoke_points
	if ClassDB.class_exists("VvRegionEnvironment"):
		smoke = ClassDB.class_call_static("VvRegionEnvironment", "smoke_points", RustBridge.plain(profile.smoke_points), MAX_SMOKE)
	for i in mini(smoke.size(), MAX_SMOKE):
		_add_smoke(smoke[i])
	_apply_reduced_motion()


func _add_smoke(at: Vector2) -> void:
	var puff := CPUParticles2D.new()
	puff.name = "Smoke%d" % _smoke.size()
	puff.position = at
	puff.amount = 5
	puff.one_shot = false
	puff.lifetime = 4.5
	puff.preprocess = 2.0
	puff.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	puff.emission_sphere_radius = 3.0
	puff.direction = Vector2(0, -1)
	puff.spread = 18.0
	puff.initial_velocity_min = 3.0
	puff.initial_velocity_max = 6.0
	puff.gravity = Vector2(1.2, -2.5)
	puff.damping_min = 0.4
	puff.damping_max = 1.0
	puff.scale_amount_min = 0.5
	puff.scale_amount_max = 1.4
	puff.texture = VfxTextures.radial_soft(6, Color(0.78, 0.78, 0.74, 0.55), 1.6, 0.15)
	puff.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	puff.color = Color(0.86, 0.86, 0.82, 0.55)
	puff.emitting = not reduced_motion
	add_child(puff)
	_smoke.append(puff)


func _apply_reduced_motion() -> void:
	if _ambient != null:
		_ambient.reduced_motion = reduced_motion
	for glow in _glows:
		if is_instance_valid(glow):
			glow.reduced_motion = reduced_motion
	for puff in _smoke:
		if is_instance_valid(puff):
			puff.emitting = not reduced_motion
	if _water_material != null:
		_water_material.set_shader_parameter("reduced_motion", reduced_motion)
	if _ground_air != null and _ground_air.material is ShaderMaterial:
		_ground_air.material.set_shader_parameter("reduced_motion", reduced_motion)


func _apply_ambient_color() -> void:
	if _profile == null:
		return
	if _modulate == null:
		_modulate = CanvasModulate.new()
		_modulate.name = "RegionAmbientColor"
		add_child(_modulate)
	if ClassDB.class_exists("VvRegionEnvironment"):
		_modulate.color = ClassDB.class_call_static("VvRegionEnvironment", "ambient_modulate", _profile.ambient_color, _profile.lighting_ambient_color, lighting_enabled())
		return
	_modulate.color = _gd_ambient_color()


func _apply_water() -> void:
	if _water == null:
		return
	if _profile != null and _profile.water_shimmer:
		if _water_material == null:
			_water_material = WaterVfx.make_material(reduced_motion)
		if lighting_enabled():
			_water_material.set_shader_parameter("reflection_color", _profile.water_highlight)
			_water_material.set_shader_parameter("reflection_strength", _profile.water_reflection)
			_water_material.set_shader_parameter("wobble_pixels", 0.10)
		if _water.material != _water_material:
			_previous_water_material = _water.material
		_water.material = _water_material


func _restore_water() -> void:
	if is_instance_valid(_water) and _water_material != null and _water.material == _water_material:
		_water.material = _previous_water_material
		_previous_water_material = null


func _apply_lighting() -> void:
	if not lighting_enabled():
		return
	if _directional != null:
		_directional.color = _profile.directional_color
		_directional.energy = _profile.directional_energy
		_directional.enabled = _profile.directional_energy > 0.0
	if _ground_air != null and _ground_air.material is ShaderMaterial:
		_ground_air.material.set_shader_parameter("fog_tint", _profile.fog_color)
		_ground_air.material.set_shader_parameter("density", _profile.fog_density * (0.65 if tier == VfxTier.Tier.LOW else 1.0))
		_ground_air.material.set_shader_parameter("shaft_strength", 0.0 if tier == VfxTier.Tier.LOW else _profile.shaft_strength)
		_ground_air.material.set_shader_parameter("shaft_direction", _profile.shadow_direction.normalized())
		_ground_air.show()


func _sync_lighting_view() -> void:
	if _ambient != null:
		_ambient.set_view_area(_view)
	if _profile == null or not lighting_enabled():
		return
	if _ground_air != null and _ground_air.visible:
		_ground_air.position = _view.position.floor()
		_ground_air.size = _view.size.ceil() + Vector2.ONE
	var cell := _view.get_center().snapped(Vector2(48, 48))
	if cell == _light_cell or _glows.is_empty():
		return
	_light_cell = cell
	var authored_points := _profile.glow_points.duplicate()
	authored_points.append_array(_profile.lighting_glow_points)
	var points := authored_points.duplicate()
	points.append_array(_runtime_glows)
	points.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return a.distance_squared_to(cell) < b.distance_squared_to(cell))
	for i in _glows.size():
		var glow := _glows[i]
		glow.visible = i < points.size()
		if not glow.visible:
			continue
		var point: Vector2 = points[i]
		var crystal := authored_points.has(point)
		glow.position = point
		glow.radius = _profile.glow_radius if crystal else _runtime_glow_radius
		glow.set_tint(_profile.glow_color if crystal else _runtime_glow_color)


func debug_summary() -> String:
	var preset := "" if _profile == null else _profile.particle_preset
	if ClassDB.class_exists("VvRegionEnvironment"):
		return str(ClassDB.class_call_static("VvRegionEnvironment", "debug_summary", _map_index, preset, particle_total(), _glows.size(), _smoke.size(), _runtime_glows.size()))
	return _gd_debug_summary()


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_ambient_color() -> Color:
	var color: Color = _profile.ambient_color
	if lighting_enabled():
		color *= _profile.lighting_ambient_color
	return color


func _gd_collect_glow_points(authored_points: Array, points: Array[Vector2], colors: Array[Color], radii: Array[float]) -> void:
	for point in authored_points:
		points.append(point)
		colors.append(_profile.glow_color)
		radii.append(_profile.glow_radius)
	# Nearest runtime glows first: the cap should drop far-away lamps, not the
	# one the player is standing next to.
	var sorted_glows := _runtime_glows.duplicate()
	var view_center := _view.get_center()
	sorted_glows.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return a.distance_squared_to(view_center) < b.distance_squared_to(view_center))
	for point in sorted_glows:
		points.append(point)
		colors.append(_runtime_glow_color)
		radii.append(_runtime_glow_radius)


func _gd_debug_summary() -> String:
	var preset := "" if _profile == null else _profile.particle_preset
	return "map=%d preset=%s particles=%d glows=%d smoke=%d runtime_glows=%d" % [
		_map_index, preset, particle_total(), _glows.size(), _smoke.size(), _runtime_glows.size()]

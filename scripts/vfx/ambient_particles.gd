class_name AmbientParticles
extends Node2D
## Tiered ambient particle layers: dust, leaves, fireflies, or a mix.
##
## Counts come from VfxTier so the same scene scales from Low Web/mobile
## (12 particles total) to High desktop (36). Reduced motion turns the
## emitters off entirely instead of moving them slowly.
##
## Port ke Rust (gdext): VvAmbientParticles memegang keputusan murni (daftar
## layer per preset, tuning per jenis, jumlah setelah density, geometri area
## emisi); node CPUParticles2D dan VfxTextures tetap di sini. Bila ekstensi
## tidak dimuat, metode jatuh ke implementasi GDScript asli (_gd_).

@export_enum("dust", "leaves", "fireflies", "mixed") var preset := "mixed":
	set(value):
		preset = value
		if is_inside_tree():
			_build()
@export var tier := VfxTier.Tier.MEDIUM:
	set(value):
		tier = clampi(value, 0, 2)
		if is_inside_tree():
			_build()
@export var area := Rect2(0, 0, 240, 160):
	set(value):
		area = value
		if is_inside_tree() and not _suspend_rebuild:
			_build()
@export var reduced_motion := false:
	set(value):
		reduced_motion = value
		for layer in _layers:
			if is_instance_valid(layer):
				layer.emitting = not reduced_motion
## Multiplies every layer's particle count (0.5 = half as many). Bounded by the
## tier budget, so a density above 1 never exceeds the documented budget.
@export_range(0.0, 1.5, 0.05) var density := 1.0:
	set(value):
		density = clampf(value, 0.0, 1.5)
		if is_inside_tree():
			_build()

var _layers: Array[CPUParticles2D] = []
var _suspend_rebuild := false


func _ready() -> void:
	_build()


func configure(p_preset: String, p_area: Rect2, p_tier: int) -> void:
	preset = p_preset
	area = p_area
	tier = clampi(p_tier, 0, 2)
	# Explicit configuration always builds; the property setters keep their
	# in-tree guard so editor tweaks do not spawn nodes before _ready.
	_build()


func _build() -> void:
	clear()
	for kind in _layer_kinds():
		_add(String(kind))


func _layer_kinds() -> Array:
	if ClassDB.class_exists("VvAmbientParticles"):
		return ClassDB.class_call_static("VvAmbientParticles", "layer_kinds", preset)
	return _gd_layer_kinds()


func _layer_amount(count: int) -> int:
	if ClassDB.class_exists("VvAmbientParticles"):
		return int(ClassDB.class_call_static("VvAmbientParticles", "layer_amount", count, density))
	return _gd_layer_amount(count)


func _layer_config(kind: String) -> Dictionary:
	if ClassDB.class_exists("VvAmbientParticles"):
		return ClassDB.class_call_static("VvAmbientParticles", "layer_config", kind)
	return _gd_layer_config(kind)


func _add(kind: String) -> void:
	var count := VfxTier.particle_count(kind, tier)
	if density <= 0.0:
		return
	count = _layer_amount(count)
	if count <= 0:
		return
	var cfg := _layer_config(kind)
	var p := CPUParticles2D.new()
	p.name = kind.capitalize()
	p.amount = count
	p.one_shot = false
	p.explosiveness = 0.15
	p.preprocess = 2.0
	p.randomness = 0.6
	p.local_coords = false
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	var center: Vector2 = area.position + area.size * 0.5
	var extents: Vector2 = area.size * 0.5
	if ClassDB.class_exists("VvAmbientParticles"):
		center = ClassDB.class_call_static("VvAmbientParticles", "view_center", area)
		extents = ClassDB.class_call_static("VvAmbientParticles", "view_extents", area)
	p.emission_rect_extents = extents
	p.position = center
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if cfg.is_empty():
		p.queue_free()
		return
	match String(cfg["texture"]):
		"leaf":
			p.texture = VfxTextures.leaf()
		"firefly":
			p.texture = VfxTextures.firefly()
		_:
			p.texture = VfxTextures.dust()
	p.lifetime = float(cfg["lifetime"])
	p.direction = cfg["direction"]
	p.spread = float(cfg["spread"])
	p.initial_velocity_min = float(cfg["velocity_min"])
	p.initial_velocity_max = float(cfg["velocity_max"])
	p.gravity = cfg["gravity"]
	p.damping_min = float(cfg["damping_min"])
	p.damping_max = float(cfg["damping_max"])
	p.scale_amount_min = float(cfg["scale_min"])
	p.scale_amount_max = float(cfg["scale_max"])
	p.angular_velocity_min = float(cfg["angular_min"])
	p.angular_velocity_max = float(cfg["angular_max"])
	p.color = cfg["color"]
	# Gentle alpha fade in/out over each particle's lifetime.
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.0))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	ramp.add_point(0.2, Color(1, 1, 1, 1.0))
	ramp.add_point(0.8, Color(1, 1, 1, 1.0))
	p.color_ramp = ramp
	p.emitting = not reduced_motion
	add_child(p)
	_layers.append(p)


func clear() -> void:
	for layer in _layers:
		if is_instance_valid(layer):
			layer.queue_free()
	_layers.clear()


## Follow the camera without restarting the layers: repositions and resizes the
## emission window in place. Assigning `area` directly would rebuild (and so
## restart) every particle each time the camera moves.
func set_view_area(rect: Rect2) -> void:
	if rect == area:
		return
	_suspend_rebuild = true
	area = rect
	_suspend_rebuild = false
	var center: Vector2 = rect.position + rect.size * 0.5
	var extents: Vector2 = rect.size * 0.5
	if ClassDB.class_exists("VvAmbientParticles"):
		center = ClassDB.class_call_static("VvAmbientParticles", "view_center", rect)
		extents = ClassDB.class_call_static("VvAmbientParticles", "view_extents", rect)
	for layer in _layers:
		if is_instance_valid(layer):
			layer.position = center
			layer.emission_rect_extents = extents


func layer_count() -> int:
	return _layers.size()


func particle_total() -> int:
	var total := 0
	for layer in _layers:
		if is_instance_valid(layer):
			total += layer.amount
	return total


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_layer_kinds() -> Array:
	if preset == "mixed":
		return ["dust", "leaves", "fireflies"]
	return [preset]


func _gd_layer_amount(count: int) -> int:
	return maxi(1, roundi(float(count) * density))


func _gd_layer_config(kind: String) -> Dictionary:
	var cfg := {}
	match kind:
		"dust":
			cfg = {
				"texture": "dust", "lifetime": 6.0, "direction": Vector2(0.3, -1.0),
				"spread": 30.0, "velocity_min": 1.5, "velocity_max": 5.0,
				"gravity": Vector2(0.4, -1.2), "damping_min": 0.0, "damping_max": 0.0,
				"scale_min": 0.8, "scale_max": 1.6, "angular_min": 0.0, "angular_max": 0.0,
				"color": Color(0.88, 0.92, 0.82, 0.35),
			}
		"leaves":
			cfg = {
				"texture": "leaf", "lifetime": 7.0, "direction": Vector2(1.0, 0.6),
				"spread": 45.0, "velocity_min": 4.0, "velocity_max": 10.0,
				"gravity": Vector2(4.0, 9.0), "damping_min": 2.0, "damping_max": 4.0,
				"scale_min": 1.0, "scale_max": 2.0, "angular_min": -90.0, "angular_max": 90.0,
				"color": Color(0.85, 0.78, 0.52, 0.8),
			}
		"fireflies":
			cfg = {
				"texture": "firefly", "lifetime": 8.0, "direction": Vector2(0.0, -1.0),
				"spread": 180.0, "velocity_min": 1.0, "velocity_max": 6.0,
				"gravity": Vector2(0.0, -0.6), "damping_min": 1.0, "damping_max": 2.5,
				"scale_min": 1.0, "scale_max": 1.8, "angular_min": 0.0, "angular_max": 0.0,
				"color": Color(1.0, 0.93, 0.62, 0.9),
			}
		"pollen":
			cfg = {
				"texture": "dust", "lifetime": 9.0, "direction": Vector2(0.6, -0.4),
				"spread": 70.0, "velocity_min": 1.0, "velocity_max": 4.0,
				"gravity": Vector2(0.6, -0.8), "damping_min": 0.4, "damping_max": 1.2,
				"scale_min": 0.7, "scale_max": 1.4, "angular_min": 0.0, "angular_max": 0.0,
				"color": Color(1.0, 0.96, 0.72, 0.75),
			}
		"spores":
			cfg = {
				"texture": "dust", "lifetime": 7.5, "direction": Vector2(-0.4, -0.8),
				"spread": 55.0, "velocity_min": 0.8, "velocity_max": 3.2,
				"gravity": Vector2(0.2, -1.0), "damping_min": 0.5, "damping_max": 1.4,
				"scale_min": 0.8, "scale_max": 1.5, "angular_min": 0.0, "angular_max": 0.0,
				"color": Color(0.72, 0.95, 0.66, 0.7),
			}
		"embers":
			cfg = {
				"texture": "firefly", "lifetime": 5.5, "direction": Vector2(0.0, -1.0),
				"spread": 35.0, "velocity_min": 2.0, "velocity_max": 5.0,
				"gravity": Vector2(0.3, -2.2), "damping_min": 0.4, "damping_max": 1.0,
				"scale_min": 0.5, "scale_max": 1.1, "angular_min": 0.0, "angular_max": 0.0,
				"color": Color(1.0, 0.62, 0.32, 0.85),
			}
		"petals":
			cfg = {
				"texture": "leaf", "lifetime": 8.0, "direction": Vector2(0.8, 0.5),
				"spread": 40.0, "velocity_min": 2.0, "velocity_max": 6.0,
				"gravity": Vector2(2.0, 4.0), "damping_min": 1.0, "damping_max": 2.0,
				"scale_min": 0.7, "scale_max": 1.3, "angular_min": -70.0, "angular_max": 70.0,
				"color": Color(0.98, 0.72, 0.80, 0.8),
			}
	return cfg

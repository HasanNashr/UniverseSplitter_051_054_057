class_name AmbientParticles
extends Node2D
## Tiered ambient particle layers: dust, leaves, fireflies, or a mix.
##
## Counts come from VfxTier so the same scene scales from Low Web/mobile
## (12 particles total) to High desktop (36). Reduced motion turns the
## emitters off entirely instead of moving them slowly.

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
	if preset == "mixed":
		for kind in ["dust", "leaves", "fireflies"]:
			_add(kind)
	else:
		_add(preset)


func _add(kind: String) -> void:
	var count := VfxTier.particle_count(kind, tier)
	if density <= 0.0:
		return
	count = maxi(1, roundi(float(count) * density))
	if count <= 0:
		return
	var p := CPUParticles2D.new()
	p.name = kind.capitalize()
	p.amount = count
	p.one_shot = false
	p.explosiveness = 0.15
	p.lifetime = 5.0
	p.preprocess = 2.0
	p.randomness = 0.6
	p.local_coords = false
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = area.size * 0.5
	p.position = area.position + area.size * 0.5
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	match kind:
		"dust":
			p.texture = VfxTextures.dust()
			p.lifetime = 6.0
			p.direction = Vector2(0.3, -1.0)
			p.spread = 30.0
			p.initial_velocity_min = 1.5
			p.initial_velocity_max = 5.0
			p.gravity = Vector2(0.4, -1.2)
			p.scale_amount_min = 0.8
			p.scale_amount_max = 1.6
			p.color = Color(0.88, 0.92, 0.82, 0.35)
		"leaves":
			p.texture = VfxTextures.leaf()
			p.lifetime = 7.0
			p.direction = Vector2(1.0, 0.6)
			p.spread = 45.0
			p.initial_velocity_min = 4.0
			p.initial_velocity_max = 10.0
			p.gravity = Vector2(4.0, 9.0)
			p.damping_min = 2.0
			p.damping_max = 4.0
			p.scale_amount_min = 1.0
			p.scale_amount_max = 2.0
			p.angular_velocity_min = -90.0
			p.angular_velocity_max = 90.0
			p.color = Color(0.85, 0.78, 0.52, 0.8)
		"fireflies":
			p.texture = VfxTextures.firefly()
			p.lifetime = 8.0
			p.direction = Vector2(0.0, -1.0)
			p.spread = 180.0
			p.initial_velocity_min = 1.0
			p.initial_velocity_max = 6.0
			p.gravity = Vector2(0.0, -0.6)
			p.damping_min = 1.0
			p.damping_max = 2.5
			p.scale_amount_min = 1.0
			p.scale_amount_max = 1.8
			p.color = Color(1.0, 0.93, 0.62, 0.9)
		"pollen":
			p.texture = VfxTextures.dust()
			p.lifetime = 9.0
			p.direction = Vector2(0.6, -0.4)
			p.spread = 70.0
			p.initial_velocity_min = 1.0
			p.initial_velocity_max = 4.0
			p.gravity = Vector2(0.6, -0.8)
			p.damping_min = 0.4
			p.damping_max = 1.2
			p.scale_amount_min = 0.7
			p.scale_amount_max = 1.4
			p.color = Color(1.0, 0.96, 0.72, 0.75)
		"spores":
			p.texture = VfxTextures.dust()
			p.lifetime = 7.5
			p.direction = Vector2(-0.4, -0.8)
			p.spread = 55.0
			p.initial_velocity_min = 0.8
			p.initial_velocity_max = 3.2
			p.gravity = Vector2(0.2, -1.0)
			p.damping_min = 0.5
			p.damping_max = 1.4
			p.scale_amount_min = 0.8
			p.scale_amount_max = 1.5
			p.color = Color(0.72, 0.95, 0.66, 0.7)
		"embers":
			p.texture = VfxTextures.firefly()
			p.lifetime = 5.5
			p.direction = Vector2(0.0, -1.0)
			p.spread = 35.0
			p.initial_velocity_min = 2.0
			p.initial_velocity_max = 5.0
			p.gravity = Vector2(0.3, -2.2)
			p.damping_min = 0.4
			p.damping_max = 1.0
			p.scale_amount_min = 0.5
			p.scale_amount_max = 1.1
			p.color = Color(1.0, 0.62, 0.32, 0.85)
		"petals":
			p.texture = VfxTextures.leaf()
			p.lifetime = 8.0
			p.direction = Vector2(0.8, 0.5)
			p.spread = 40.0
			p.initial_velocity_min = 2.0
			p.initial_velocity_max = 6.0
			p.gravity = Vector2(2.0, 4.0)
			p.damping_min = 1.0
			p.damping_max = 2.0
			p.scale_amount_min = 0.7
			p.scale_amount_max = 1.3
			p.angular_velocity_min = -70.0
			p.angular_velocity_max = 70.0
			p.color = Color(0.98, 0.72, 0.80, 0.8)
		_:
			p.queue_free()
			return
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
	for layer in _layers:
		if is_instance_valid(layer):
			layer.position = rect.position + rect.size * 0.5
			layer.emission_rect_extents = rect.size * 0.5


func layer_count() -> int:
	return _layers.size()


func particle_total() -> int:
	var total := 0
	for layer in _layers:
		if is_instance_valid(layer):
			total += layer.amount
	return total

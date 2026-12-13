class_name FieldVfx
extends Node2D
## Bounded, event-driven field effects.
##
## Call `burst(kind, at)` from a real gameplay event; each effect is a one-shot
## CPU particle puff that frees itself when finished. The pool is capped, so a
## spam of events drops the oldest effect instead of growing the tree. Nothing
## here reads or writes gameplay state, and reduced motion disables bursts.

const MAX_EFFECTS := 8

@export var reduced_motion := false:
	set(value):
		reduced_motion = value
		if reduced_motion:
			for effect in _effects:
				if is_instance_valid(effect):
					effect.queue_free()
			_effects.clear()
@export_range(1, 16, 1) var max_effects := MAX_EFFECTS

var _effects: Array[CPUParticles2D] = []


func _ready() -> void:
	# Air layer: above actors, below the foreground canopy.
	z_index = 8


## Spawns one effect. Returns null when reduced motion is on or the effect is
## saturated; callers never need to handle the returned node.
func burst(kind: String, at: Vector2) -> CPUParticles2D:
	if reduced_motion or not is_inside_tree():
		return null
	_prune()
	while _effects.size() >= max_effects:
		var oldest: CPUParticles2D = _effects.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()
	var p := CPUParticles2D.new()
	p.name = "Burst_" + kind
	p.position = at
	p.one_shot = true
	p.emitting = true
	p.local_coords = false
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 4.0
	match kind:
		"dust":
			p.amount = 4
			p.lifetime = 0.55
			p.texture = VfxTextures.dust()
			p.direction = Vector2(0, -1)
			p.spread = 60.0
			p.initial_velocity_min = 6.0
			p.initial_velocity_max = 14.0
			p.gravity = Vector2(0, 6)
			p.scale_amount_min = 0.6
			p.scale_amount_max = 1.0
			p.color = Color(0.72, 0.66, 0.5, 0.55)
		"portal":
			p.amount = 10
			p.lifetime = 0.8
			p.texture = VfxTextures.firefly()
			p.direction = Vector2(0, -1)
			p.spread = 180.0
			p.initial_velocity_min = 10.0
			p.initial_velocity_max = 26.0
			p.gravity = Vector2(0, -6)
			p.damping_min = 1.0
			p.damping_max = 3.0
			p.scale_amount_min = 0.6
			p.scale_amount_max = 1.4
			p.color = Color(0.35, 0.9, 0.85, 0.8)
		"quest":
			p.amount = 12
			p.lifetime = 0.9
			p.texture = VfxTextures.firefly()
			p.direction = Vector2(0, -1)
			p.spread = 120.0
			p.initial_velocity_min = 8.0
			p.initial_velocity_max = 22.0
			p.gravity = Vector2(0, -10)
			p.damping_min = 0.8
			p.damping_max = 2.0
			p.scale_amount_min = 0.6
			p.scale_amount_max = 1.3
			p.color = Color(0.95, 0.85, 0.5, 0.85)
		_:
			p.queue_free()
			return null
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = ramp
	p.finished.connect(p.queue_free)
	add_child(p)
	_effects.append(p)
	return p


func active_effects() -> int:
	_prune()
	return _effects.size()


func _prune() -> void:
	var alive: Array[CPUParticles2D] = []
	for effect in _effects:
		if is_instance_valid(effect) and effect.emitting:
			alive.append(effect)
	_effects = alive

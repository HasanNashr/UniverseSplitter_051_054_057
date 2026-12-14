class_name FieldVfx
extends Node2D
## Bounded, event-driven field effects.
##
## Call `burst(kind, at)` from a real gameplay event; each effect is a one-shot
## CPU particle puff that frees itself when finished. The pool is capped, so a
## spam of events drops the oldest effect instead of growing the tree. Nothing
## here reads or writes gameplay state, and reduced motion disables bursts.
##
## Port ke Rust (gdext): VvFieldVfx memegang tuning murni per jenis burst dan
## nama node; pool, pengecekan tree/reduced motion dan pembuatan
## CPUParticles2D tetap di sini. Bila ekstensi tidak dimuat, metode jatuh ke
## implementasi GDScript asli (_gd_).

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
	var cfg := _burst_config(kind)
	var p := CPUParticles2D.new()
	p.name = _burst_name(kind)
	p.position = at
	p.one_shot = true
	p.emitting = true
	p.local_coords = false
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 4.0
	if cfg.is_empty():
		p.queue_free()
		return null
	match String(cfg["texture"]):
		"firefly":
			p.texture = VfxTextures.firefly()
		_:
			p.texture = VfxTextures.dust()
	p.amount = int(cfg["amount"])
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
	p.color = cfg["color"]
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


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _burst_config(kind: String) -> Dictionary:
	if ClassDB.class_exists("VvFieldVfx"):
		return ClassDB.class_call_static("VvFieldVfx", "burst_config", kind)
	return _gd_burst_config(kind)


func _burst_name(kind: String) -> String:
	if ClassDB.class_exists("VvFieldVfx"):
		return str(ClassDB.class_call_static("VvFieldVfx", "burst_name", kind))
	return "Burst_" + kind


func _gd_burst_config(kind: String) -> Dictionary:
	match kind:
		"dust":
			return {
				"texture": "dust", "amount": 4, "lifetime": 0.55,
				"direction": Vector2(0, -1), "spread": 60.0,
				"velocity_min": 6.0, "velocity_max": 14.0, "gravity": Vector2(0, 6),
				"damping_min": 0.0, "damping_max": 0.0,
				"scale_min": 0.6, "scale_max": 1.0,
				"color": Color(0.72, 0.66, 0.5, 0.55),
			}
		"portal":
			return {
				"texture": "firefly", "amount": 10, "lifetime": 0.8,
				"direction": Vector2(0, -1), "spread": 180.0,
				"velocity_min": 10.0, "velocity_max": 26.0, "gravity": Vector2(0, -6),
				"damping_min": 1.0, "damping_max": 3.0,
				"scale_min": 0.6, "scale_max": 1.4,
				"color": Color(0.35, 0.9, 0.85, 0.8),
			}
		"quest":
			return {
				"texture": "firefly", "amount": 12, "lifetime": 0.9,
				"direction": Vector2(0, -1), "spread": 120.0,
				"velocity_min": 8.0, "velocity_max": 22.0, "gravity": Vector2(0, -10),
				"damping_min": 0.8, "damping_max": 2.0,
				"scale_min": 0.6, "scale_max": 1.3,
				"color": Color(0.95, 0.85, 0.5, 0.85),
			}
	return {}

class_name VfxStrip
extends AnimatedSprite2D
## One-shot combat effect played from an editable SpriteFrames resource.
##
## The Vol.3 strips are 64x64 frames with the anchor in the frame centre, so
## the node simply sits at the target point (an actor's feet or the enemy
## centre), plays once and frees itself. `frames` is exported so the resource
## stays swappable from the Inspector; reduced motion is handled by the caller
## that spawns it (BattleScene), not here.
##
## Port ke Rust (gdext): VvVfxStrip memutuskan boleh-main dan speed_scale bila
## ekstensi dimuat; node, material additive, sinyal dan play() tetap di sini.
## Jika tidak, metode jatuh ke implementasi GDScript asli (_gd_).

@export var frames: SpriteFrames = preload("res://resources/vfx/vfx_frames_vol3.tres")
@export var effect_id: StringName = &"vfx_impact"
@export var fps_override := 0.0
@export var blend_additive := false


func _ready() -> void:
	if frames == null:
		queue_free()
		return
	sprite_frames = frames
	var animation := String(effect_id)
	var has_animation := frames.has_animation(animation)
	var plan := _play_plan(true, has_animation,
		frames.get_animation_speed(animation) if has_animation else 0.0)
	if not bool(plan["valid"]):
		queue_free()
		return
	if blend_additive:
		var additive := CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = additive
	animation_finished.connect(queue_free)
	play(animation)
	speed_scale = float(plan["speed_scale"])


func _play_plan(has_frames: bool, has_animation: bool, authored: float) -> Dictionary:
	if ClassDB.class_exists("VvVfxStrip"):
		return ClassDB.class_call_static("VvVfxStrip", "play_plan",
			has_frames, has_animation, fps_override, authored)
	return _gd_play_plan(has_frames, has_animation, authored)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_play_plan(has_frames: bool, has_animation: bool, authored: float) -> Dictionary:
	if not has_frames or not has_animation:
		return {"valid": false, "speed_scale": 1.0}
	var speed := 1.0
	if fps_override > 0.0 and authored > 0.0:
		speed = fps_override / authored
	return {"valid": true, "speed_scale": speed}

class_name VfxStrip
extends AnimatedSprite2D
## One-shot combat effect played from an editable SpriteFrames resource.
##
## The Vol.3 strips are 64x64 frames with the anchor in the frame centre, so
## the node simply sits at the target point (an actor's feet or the enemy
## centre), plays once and frees itself. `frames` is exported so the resource
## stays swappable from the Inspector; reduced motion is handled by the caller
## that spawns it (BattleScene), not here.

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
	if not frames.has_animation(animation):
		queue_free()
		return
	if blend_additive:
		var additive := CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = additive
	animation_finished.connect(queue_free)
	play(animation)
	var authored := frames.get_animation_speed(animation)
	if fps_override > 0.0 and authored > 0.0:
		speed_scale = fps_override / authored

class_name BattleActorSlot
extends Node2D
## Reusable battle actor visual.
##
## BattleArena places the root at the actor's feet and assigns the Art texture.
## The authored AnimationPlayer animates only the Motion child (idle bob,
## attack lunge, hurt/hit shake, break loop), so placement and animation never
## write the same property. Animations live in ActorSlot.tscn and are editable
## in the Animation panel.

var _idle_phase := 0.0
var _idle_animation: StringName = &"idle"
var _motion_enabled := true
var _frames: AnimatedSprite2D

## Emitted when a one-shot SpriteFrames animation finishes (the battle code
## returns the actor to its idle animation from here).
signal frames_finished(animation: StringName)

@onready var anim: AnimationPlayer = get_node_or_null("Anim") as AnimationPlayer


func _ready() -> void:
	if anim != null:
		anim.animation_finished.connect(_on_animation_finished)
	_frames = get_node_or_null("Motion/Frames") as AnimatedSprite2D
	if _frames != null:
		_frames.animation_finished.connect(_on_frames_finished)


func _on_frames_finished(animation: StringName) -> void:
	frames_finished.emit(animation)


func art() -> Sprite2D:
	return get_node_or_null("Motion/Art") as Sprite2D


## The native AnimatedSprite2D slot (SpriteFrames artwork). Empty by default.
func frames() -> AnimatedSprite2D:
	return _frames


func has_frames_animation(animation: StringName) -> bool:
	return _frames != null and _frames.sprite_frames != null and _frames.sprite_frames.has_animation(animation) \
		and _frames.sprite_frames.get_frame_count(animation) > 0


## Assigns a SpriteFrames resource and starts `animation` (or hides the slot
## when the animation has no frames, keeping the static Art fallback visible).
## Looping comes from the resource itself, so a one-shot strip simply emits
## `frames_finished` when it ends.
func set_frames(frames: SpriteFrames, animation: StringName) -> bool:
	if _frames == null:
		return false
	_frames.sprite_frames = frames
	if frames == null or not frames.has_animation(animation) or frames.get_frame_count(animation) == 0:
		_frames.visible = false
		return false
	_frames.visible = true
	_frames.animation = animation
	_frames.play()
	_frames.set_frame_and_progress(0, 0.0)
	return true


## Shows the animated slot at a display height, keeping the feet anchor on the
## node origin (the pack metadata stores the margin below the feet).
func fit_frames(display_height: float) -> void:
	if _frames == null or _frames.sprite_frames == null:
		return
	var texture := _frames.sprite_frames.get_frame_texture(_frames.animation, 0)
	if texture == null:
		return
	var scale := display_height / maxf(1.0, float(texture.get_height()))
	_frames.scale = Vector2(scale, scale)
	var margin := float(_frames.sprite_frames.get_meta("anchor_margin", 0))
	_frames.offset = Vector2(0, -(float(texture.get_height()) * 0.5 - margin))


## Hides the animated slot and restores the static Art fallback.
func clear_frames() -> void:
	if _frames != null:
		_frames.visible = false
		_frames.stop()
	var sprite := art()
	if sprite != null:
		sprite.visible = true


func vfx_anchor() -> Vector2:
	var marker := get_node_or_null("Motion/VfxAnchor") as Marker2D
	return marker.global_position if marker != null else global_position


func damage_anchor() -> Vector2:
	var marker := get_node_or_null("Motion/DamageAnchor") as Marker2D
	return marker.global_position if marker != null else global_position


func target_anchor() -> Vector2:
	var marker := get_node_or_null("Motion/TargetAnchor") as Marker2D
	return marker.global_position if marker != null else global_position


## Current animated offset on top of the root position.
func motion_offset() -> Vector2:
	var motion := get_node_or_null("Motion") as Node2D
	return motion.position if motion != null else Vector2.ZERO


func set_motion_enabled(value: bool) -> void:
	if value == _motion_enabled:
		return
	_motion_enabled = value
	if anim == null:
		return
	if not value:
		anim.stop()
		var motion := get_node_or_null("Motion") as Node2D
		if motion != null:
			motion.position = Vector2.ZERO
			motion.modulate = Color.WHITE
	elif anim.has_animation(_idle_animation):
		start_idle(_idle_phase, _idle_animation)


func start_idle(phase := 0.0, animation: StringName = &"idle") -> void:
	_idle_phase = phase
	_idle_animation = animation
	if anim == null or not _motion_enabled or not anim.has_animation(animation):
		return
	anim.play(animation)
	anim.seek(fposmod(phase, anim.current_animation_length), true)


func play_once(animation: StringName) -> void:
	if anim == null or not _motion_enabled or not anim.has_animation(animation):
		return
	anim.play(animation)


func _on_animation_finished(_animation: StringName) -> void:
	if _motion_enabled:
		start_idle(_idle_phase, _idle_animation)

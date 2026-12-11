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

@onready var anim: AnimationPlayer = get_node_or_null("Anim") as AnimationPlayer


func _ready() -> void:
	if anim != null:
		anim.animation_finished.connect(_on_animation_finished)


func art() -> Sprite2D:
	return get_node_or_null("Motion/Art") as Sprite2D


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

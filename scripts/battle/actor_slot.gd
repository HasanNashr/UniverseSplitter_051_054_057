class_name BattleActorSlot
extends Node2D
## Reusable battle actor visual.
##
## BattleArena places the root at the actor's feet and assigns the Art texture.
## The authored AnimationPlayer animates only the Motion child (idle bob,
## attack lunge, hurt/hit shake, break loop), so placement and animation never
## write the same property. Animations live in ActorSlot.tscn and are editable
## in the Animation panel.

const EquipmentVisual = preload("res://scripts/battle/battle_equipment_visual.gd")

@export_group("Equipment appearance")
## Canonical equipment belongs to this actor regardless of their equipped stats.
@export var canonical_visual: EquipmentVisual
## Optional authored overlays keyed by IDs from the existing equipment catalog.
@export var equipment_visuals: Array[EquipmentVisual] = []

var _idle_phase := 0.0
var _idle_animation: StringName = &"idle"
var _motion_enabled := true
var _frames: AnimatedSprite2D
var _equipped_visual_id: StringName
var _equipped_visual: EquipmentVisual
var _canonical_behind: Sprite2D
var _canonical_front: Sprite2D
var _equipment_behind: Sprite2D
var _equipment_front: Sprite2D
var _last_attachment_flip := false

## Emitted when a one-shot SpriteFrames animation finishes (the battle code
## returns the actor to its idle animation from here).
signal frames_finished(animation: StringName)

@onready var anim: AnimationPlayer = get_node_or_null("Anim") as AnimationPlayer


func _ready() -> void:
	if anim != null:
		anim.animation_finished.connect(_on_animation_finished)
	_frames = get_node_or_null("Motion/Frames") as AnimatedSprite2D
	_canonical_behind = get_node_or_null("Motion/CanonicalBehind") as Sprite2D
	_canonical_front = get_node_or_null("Motion/CanonicalFront") as Sprite2D
	_equipment_behind = get_node_or_null("Motion/EquipmentBehind") as Sprite2D
	_equipment_front = get_node_or_null("Motion/EquipmentFront") as Sprite2D
	_resolve_equipped_visual()
	if _frames != null:
		_frames.animation_finished.connect(_on_frames_finished)
		_frames.frame_changed.connect(_refresh_attachments)
		_frames.animation_changed.connect(_refresh_attachments)
	_refresh_attachments()


func _on_frames_finished() -> void:
	frames_finished.emit(_frames.animation)


func set_equipment_visual_id(id: StringName) -> void:
	_equipped_visual_id = id
	_resolve_equipped_visual()
	_refresh_attachments()


func _resolve_equipped_visual() -> void:
	_equipped_visual = null
	for visual in equipment_visuals:
		if visual != null and visual.equipment_id == _equipped_visual_id:
			_equipped_visual = visual
			break


func _refresh_attachments() -> void:
	if _frames != null:
		_last_attachment_flip = _frames.flip_h
	if _frames == null or _frames.sprite_frames == null or not _frames.visible:
		_set_attachment(_canonical_behind, null)
		_set_attachment(_canonical_front, null)
		_set_attachment(_equipment_behind, null)
		_set_attachment(_equipment_front, null)
		return
	_update_attachment_pair(canonical_visual, _canonical_behind, _canonical_front)
	_update_attachment_pair(_equipped_visual, _equipment_behind, _equipment_front)


func _update_attachment_pair(visual: EquipmentVisual, behind: Sprite2D, front: Sprite2D) -> void:
	# Overlays authored for another body revision (e.g. the legacy unarmed art)
	# stay hidden instead of floating over a mismatched sprite.
	if visual != null and not visual.matches_frames(_frames.sprite_frames):
		visual = null
	if visual == null:
		_set_attachment(behind, null)
		_set_attachment(front, null)
	elif visual.behind_body:
		_set_attachment(front, null)
		_set_attachment(behind, visual)
	else:
		_set_attachment(behind, null)
		_set_attachment(front, visual)


func _set_attachment(sprite: Sprite2D, visual: EquipmentVisual) -> void:
	if sprite == null:
		return
	var texture: Texture2D
	if visual != null:
		var count := _frames.sprite_frames.get_frame_count(_frames.animation)
		texture = visual.texture_for(_frames.animation, _frames.frame, count)
	sprite.visible = texture != null
	sprite.texture = texture
	if texture != null:
		var correction := visual.offset_for(_frames.animation, _frames.frame)
		if _frames.flip_h:
			correction.x = -correction.x
		sprite.scale = _frames.scale
		sprite.offset = _frames.offset + correction
		sprite.flip_h = _frames.flip_h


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
	if frames == null or not frames.has_animation(animation) or frames.get_frame_count(animation) == 0:
		_frames.sprite_frames = frames
		_frames.visible = false
		_refresh_attachments()
		return false
	var changed_resource := _frames.sprite_frames != frames
	if changed_resource:
		_frames.sprite_frames = frames
	_frames.visible = true
	if changed_resource or _frames.animation != animation or not _frames.is_playing() or not frames.get_animation_loop(animation):
		_frames.play(animation)
		_frames.set_frame_and_progress(0, 0.0)
	_refresh_attachments()
	return true


## Shows the animated slot at a display height, keeping the feet anchor on the
## node origin (the pack metadata stores the margin below the feet).
func fit_frames(display_height: float) -> void:
	if _frames == null or not has_frames_animation(_frames.animation):
		return
	var texture := _frames.sprite_frames.get_frame_texture(_frames.animation, 0)
	if texture == null:
		return
	var scale := display_height / maxf(1.0, float(texture.get_height()))
	var margin := float(_frames.sprite_frames.get_meta("anchor_margin", 0))
	var desired_scale := Vector2(scale, scale)
	var desired_offset := Vector2(0, -(float(texture.get_height()) * 0.5 - margin))
	if _frames.scale != desired_scale or _frames.offset != desired_offset or _last_attachment_flip != _frames.flip_h:
		_frames.scale = desired_scale
		_frames.offset = desired_offset
		_refresh_attachments()


## Hides the animated slot and restores the static Art fallback.
func clear_frames() -> void:
	if _frames != null:
		_frames.visible = false
		_frames.stop()
	_refresh_attachments()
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

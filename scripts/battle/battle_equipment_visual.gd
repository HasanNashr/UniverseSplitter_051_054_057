class_name BattleEquipmentVisual
extends Resource
## Approved, character-specific overlays authored against a battle SpriteFrames set.
## An absent animation or mismatched frame count leaves the base sprite unmodified.

## Explicit stable equipment ID, e.g. "equipment:1". Canonical visuals ignore it.
@export var equipment_id: StringName
@export var frames: SpriteFrames
@export var behind_body := false
## The exact base SpriteFrames revision this overlay was authored against.
## When set, ActorSlot hides the overlay for any other base set - the legacy
## unarmed artwork or a future body revision - instead of misaligning it.
@export var target_frames: SpriteFrames
## Optional offsets keyed by animation. Each entry uses base-frame pixels,
## positive right/down in the unflipped sprite. The overlay canvas is centered
## on the base frame before the correction is applied.
@export var frame_offsets: Dictionary[StringName, PackedVector2Array]


## True when this overlay may be drawn on the given base animation set.
func matches_frames(base: SpriteFrames) -> bool:
	return target_frames == null or target_frames == base


func texture_for(animation: StringName, frame: int, base_count: int) -> Texture2D:
	if frames == null or not frames.has_animation(animation):
		return null
	if frames.get_frame_count(animation) != base_count or frame < 0 or frame >= base_count:
		return null
	return frames.get_frame_texture(animation, frame)


func offset_for(animation: StringName, frame: int) -> Vector2:
	var offsets: PackedVector2Array = frame_offsets.get(animation, PackedVector2Array())
	return offsets[frame] if frame < offsets.size() else Vector2.ZERO

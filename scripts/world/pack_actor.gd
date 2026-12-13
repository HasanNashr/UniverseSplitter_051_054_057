extends Node2D
## Four-direction actor driven by an editable SpriteFrames resource.
##
## The pack atlases are 4x4 grids of 96x96 cells: rows down/left/right/up,
## column 0 is the standing pose and columns 1-3 are walk poses. The frame
## regions are 96x88 so the feet sit on the bottom edge of every texture;
## the sprite is scaled and offset once in `PackActor.tscn`, so instances only
## override the exported state below.

@export var sprite_frames: SpriteFrames:
	set(value):
		sprite_frames = value
		if is_inside_tree():
			_sync()

## Direction names match the atlas row order.
@export_enum("down", "left", "right", "up") var facing := "down":
	set(value):
		facing = value
		if is_inside_tree():
			_sync()

## Walk cycle while moving; idle otherwise.
@export var moving := false:
	set(value):
		moving = value
		if is_inside_tree():
			_sync()

## Animation speed multiplier for the walk cycle (1 = authored fps).
@export var speed_scale := 1.0:
	set(value):
		speed_scale = value
		if is_inside_tree():
			_sync()


func _ready() -> void:
	_sync(true)


## Only touch the AnimatedSprite2D when the state actually changes: calling
## play() on every setter would restart the cycle each frame and freeze the
## actor on frame 0 while it moves.
func _sync(force := false) -> void:
	var anim := get_node_or_null("Anim") as AnimatedSprite2D
	if anim == null:
		return
	if sprite_frames != null and anim.sprite_frames != sprite_frames:
		anim.sprite_frames = sprite_frames
	var anim_name := ("walk_" if moving else "idle_") + facing
	if anim.sprite_frames == null or not anim.sprite_frames.has_animation(anim_name):
		return
	anim.speed_scale = speed_scale
	if force or anim.animation != anim_name:
		anim.animation = anim_name
		anim.play()
	elif not anim.is_playing():
		anim.play()


## Point the actor at a movement vector; keeps the last direction when stopped.
func face_vector(direction: Vector2) -> void:
	if direction == Vector2.ZERO:
		return
	if absf(direction.x) > absf(direction.y):
		facing = "right" if direction.x > 0.0 else "left"
	else:
		facing = "down" if direction.y > 0.0 else "up"

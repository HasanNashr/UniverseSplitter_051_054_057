extends RefCounted
## Pure movement, collision, stamina and camera math.
##
## Every value comes from the shared GameTuning resource
## (res://core/tuning/game_tuning.tres), which starts at the legacy contract
## values from data/legacy/v1/formulas.json (verified against the Rust source):
## walk 0.9 px/frame, sprint 1.5 px/frame at 60 Hz, 12x12 hitbox inset
## 2..13.9 px, solid tiles {1, 6}, out of bounds solid, axis X then Y,
## stamina gate 8 / drain 0.15 / regen 0.1, camera clamp to the 240x160 view
## with 0.18 lerp and 0.4 px snap.
##
## No Node, no clock, no IO: deterministic and directly unit-testable.

const TUNING := preload("res://core/tuning/game_tuning.tres")

const TILE := 16

## Legacy input mask bits (game_wasm u8 input).
const BTN_UP := 1
const BTN_DOWN := 2
const BTN_LEFT := 4
const BTN_RIGHT := 8
const BTN_A := 16
const BTN_B := 32
const BTN_P := 64
const BTN_SPRINT := 128

## Public aliases kept at the legacy names; the values come from TUNING.
static var BOX_MIN: Vector2 = TUNING.box_min
static var BOX_MAX: Vector2 = TUNING.box_max
static var WALK_SPEED: float = TUNING.walk_speed
static var SPRINT_SPEED: float = TUNING.sprint_speed
## Ice slides faster than normal ground (legacy movement.ice_target_speed).
static var ICE_WALK_SPEED: float = TUNING.ice_walk_speed
static var ICE_SPRINT_SPEED: float = TUNING.ice_sprint_speed
static var SPRINT_START_MIN: float = TUNING.sprint_start_min
static var SPRINT_DRAIN: float = TUNING.sprint_drain
static var STAMINA_REGEN: float = TUNING.stamina_regen
static var STAMINA_MAX: float = TUNING.stamina_max
static var MOVING_THRESHOLD: float = TUNING.moving_threshold
static var CAM_VIEW: Vector2 = TUNING.cam_view
static var CAM_LERP: float = TUNING.cam_lerp
static var CAM_SNAP: float = TUNING.cam_snap


static func dir_from_mask(mask: int) -> Vector2:
	var x := 0.0
	var y := 0.0
	if mask & BTN_RIGHT:
		x += 1.0
	if mask & BTN_LEFT:
		x -= 1.0
	if mask & BTN_DOWN:
		y += 1.0
	if mask & BTN_UP:
		y -= 1.0
	return Vector2(x, y)


## velocity = normalize(input) * (sprinting ? 1.5 : 0.9)
static func velocity(dir: Vector2, sprinting: bool) -> Vector2:
	if dir.length_squared() < 0.000001:
		return Vector2.ZERO
	return dir.normalized() * (SPRINT_SPEED if sprinting else WALK_SPEED)


## One stamina tick. Sprint may start at >= 8 and continues while > 0.
## `sprint_held` must already exclude standing still: the legacy trace shows
## stamina regenerating when the sprint bit is held without a move direction.
## Returns {"stamina": float, "sprinting": bool}.
static func tick_stamina(stamina: float, sprint_held: bool, was_sprinting: bool) -> Dictionary:
	var sprinting := false
	if sprint_held:
		if was_sprinting:
			sprinting = stamina > 0.0
		else:
			sprinting = stamina >= SPRINT_START_MIN
	var next := stamina
	if sprinting:
		next = maxf(0.0, stamina - SPRINT_DRAIN)
	else:
		next = minf(STAMINA_MAX, stamina + STAMINA_REGEN)
	return {"stamina": next, "sprinting": sprinting}


## Any solid corner of the [x+2, x+13.9] box blocks. `solid` takes (px, py).
static func hits_wall(pos: Vector2, solid: Callable) -> bool:
	var corners := [
		pos + BOX_MIN,
		pos + Vector2(BOX_MAX.x, BOX_MIN.y),
		pos + Vector2(BOX_MIN.x, BOX_MAX.y),
		pos + BOX_MAX,
	]
	for c in corners:
		if bool(solid.call(c.x, c.y)):
			return true
	return false


## Legacy axis order: X first, then Y with the resolved X (wall sliding).
static func move_with_collision(pos: Vector2, motion: Vector2, solid: Callable) -> Vector2:
	var out := pos
	if motion.x != 0.0:
		var nx := out.x + motion.x
		if not hits_wall(Vector2(nx, out.y), solid):
			out.x = nx
	if motion.y != 0.0:
		var ny := out.y + motion.y
		if not hits_wall(Vector2(out.x, ny), solid):
			out.y = ny
	return out


## cam = clamp(player + 8 - (120, 80), 0, map_px - (240, 160))
static func camera_target(center: Vector2, map_px: Vector2) -> Vector2:
	var upper := (map_px - CAM_VIEW).max(Vector2.ZERO)
	return (center - CAM_VIEW * 0.5).clamp(Vector2.ZERO, upper)


## cam += (target - cam) * 0.18, snapped when closer than 0.4 px.
static func camera_follow(cam: Vector2, target: Vector2) -> Vector2:
	var next := cam + (target - cam) * CAM_LERP
	if next.distance_to(target) < CAM_SNAP:
		return target
	return next


## Adds a constant wind/current force to an intended motion. The force is a
## plain vector in pixels per tick, exactly like the velocity model.
static func with_wind(motion: Vector2, wind: Vector2) -> Vector2:
	return motion + wind


## One ice step: keeps momentum, blends toward the input direction with a small
## grip factor, and decays toward zero when there is no input. `friction` is the
## fraction of the previous velocity kept per tick.
static func ice_velocity(velocity: Vector2, dir: Vector2, sprinting: bool, friction := 0.9) -> Vector2:
	var target := dir.normalized() * (ICE_SPRINT_SPEED if sprinting else ICE_WALK_SPEED)
	var next := velocity * friction + target * (1.0 - friction)
	if target.length_squared() < 0.000001 and next.length() < 0.05:
		return Vector2.ZERO
	return next


## Removes the velocity component that points into an axis-aligned wall (the
## normal projection), so a slide along the wall keeps its tangential speed.
static func project_on_normal(velocity: Vector2, blocked_x: bool, blocked_y: bool) -> Vector2:
	var out := velocity
	if blocked_x:
		out.x = 0.0
	if blocked_y:
		out.y = 0.0
	return out


## Centre a fixed-aspect logical rect inside a real viewport (letterbox).
static func fit_rect(viewport: Vector2, logical: Vector2) -> Rect2:
	if viewport.x <= 0.0 or viewport.y <= 0.0 or logical.x <= 0.0 or logical.y <= 0.0:
		return Rect2(Vector2.ZERO, logical)
	var scale := minf(viewport.x / logical.x, viewport.y / logical.y)
	var size := logical * scale
	return Rect2((viewport - size) * 0.5, size)

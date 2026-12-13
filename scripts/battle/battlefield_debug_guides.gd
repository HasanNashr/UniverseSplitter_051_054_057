class_name BattlefieldDebugGuides
extends Node2D
## Development-only overlay for BattlefieldProfile tuning.
##
## Draws the measured ground horizon, the feet depth band, the HUD-safe rect
## and the final (clamped) party/foe anchors on top of the live battlefield, so
## positions can be judged against the actual artwork instead of guesswork.
## It is only added by the capture/preview harness - production scenes never
## instantiate it.

var arena: BattleArena


func _ready() -> void:
	z_index = 100
	set_process(true)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if arena == null or arena.profile == null or arena.size.x < 8.0:
		return
	var profile: BattlefieldProfile = arena.profile
	var stage := arena.size
	var font := ThemeDB.fallback_font
	var green := Color(0.35, 1, 0.45, 0.85)
	_hline(profile.ground_horizon * stage.y, Color(1, 0.35, 0.3, 0.9), "horizon %.2f" % profile.ground_horizon, font, stage)
	_hline(profile.ground_depth.x * stage.y, green, "feet back %.3f" % profile.ground_depth.x, font, stage)
	_hline(profile.ground_depth.y * stage.y, green, "feet front %.3f" % profile.ground_depth.y, font, stage)
	draw_rect(
		Rect2(profile.actor_safe_rect.position * stage, profile.actor_safe_rect.size * stage),
		Color(1, 0.85, 0.3, 0.6), false, 2.0)
	draw_string(font, profile.actor_safe_rect.position * stage + Vector2(8, 18),
		"HUD-safe", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.85, 0.3, 0.9))
	var allies := arena.battle.allies.size() if arena.battle != null else 0
	for i in 4:
		if i >= profile.party_offsets.size():
			break
		var raw := (profile.party_anchor + profile.party_offsets[i]) * stage
		draw_arc(raw, 18.0, 0.0, TAU, 24, Color(0.3, 0.8, 1, 0.45), 1.0)
		var at := arena.ally_marker(i) if i < allies else raw
		draw_circle(at, 5.0, Color(0.3, 0.8, 1, 1))
		draw_string(font, at + Vector2(8, 14), "P%d" % i, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.8, 0.95, 1))
	var raw_foe := profile.enemy_anchor * stage
	draw_arc(raw_foe, 22.0, 0.0, TAU, 24, Color(1, 0.4, 1, 0.45), 1.0)
	var foe := arena.enemy_center()
	draw_line(foe - Vector2(14, 0), foe + Vector2(14, 0), Color(1, 0.4, 1, 1), 2.0)
	draw_line(foe - Vector2(0, 14), foe + Vector2(0, 14), Color(1, 0.4, 1, 1), 2.0)
	draw_string(font, foe + Vector2(10, -10), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.8, 1))


func _hline(y: float, color: Color, label: String, font: Font, stage: Vector2) -> void:
	draw_line(Vector2(0, y), Vector2(stage.x, y), color, 2.0)
	draw_string(font, Vector2(8, y - 4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, color)

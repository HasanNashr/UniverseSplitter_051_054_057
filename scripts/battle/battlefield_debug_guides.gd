class_name BattlefieldDebugGuides
extends Node2D
## Development-only overlay for BattlefieldProfile tuning.
##
## Draws the measured ground horizon, the feet depth band, the HUD-safe rect
## and the final (clamped) party/foe anchors on top of the live battlefield, so
## positions can be judged against the actual artwork instead of guesswork.
## It is only added by the capture/preview harness - production scenes never
## instantiate it.
##
## Port ke Rust (gdext): VvBattlefieldDebugGuides menghitung geometri
## stage-normalized; node ini tetap menggambar. Bila ekstensi tidak dimuat,
## geometri jatuh ke implementasi GDScript asli (_gd).

const RustBridge = preload("res://core/rust_bridge.gd")

var arena: BattleArena


func _ready() -> void:
	z_index = 100
	set_process(true)


func _process(_delta: float) -> void:
	queue_redraw()


func _layout() -> Dictionary:
	if ClassDB.class_exists("VvBattlefieldDebugGuides"):
		return ClassDB.class_call_static("VvBattlefieldDebugGuides", "layout",
			arena.profile.ground_horizon, arena.profile.ground_depth, arena.profile.party_anchor,
			RustBridge.plain(arena.profile.party_offsets), arena.profile.enemy_anchor,
			arena.profile.actor_safe_rect, arena.size)
	return _gd_layout()


func _draw() -> void:
	if arena == null or arena.profile == null or arena.size.x < 8.0:
		return
	var profile: BattlefieldProfile = arena.profile
	var stage := arena.size
	var font := ThemeDB.fallback_font
	var green := Color(0.35, 1, 0.45, 0.85)
	var guides := _layout()
	_hline(guides["horizon_y"], Color(1, 0.35, 0.3, 0.9), "horizon %.2f" % profile.ground_horizon, font, stage)
	_hline(guides["feet_back_y"], green, "feet back %.3f" % profile.ground_depth.x, font, stage)
	_hline(guides["feet_front_y"], green, "feet front %.3f" % profile.ground_depth.y, font, stage)
	draw_rect(guides["safe_rect"], Color(1, 0.85, 0.3, 0.6), false, 2.0)
	draw_string(font, guides["safe_rect"].position + Vector2(8, 18),
		"HUD-safe", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.85, 0.3, 0.9))
	var allies := arena.battle.allies.size() if arena.battle != null else 0
	var party_points: Array = guides["party_points"]
	for i in party_points.size():
		var raw: Vector2 = party_points[i]
		draw_arc(raw, 18.0, 0.0, TAU, 24, Color(0.3, 0.8, 1, 0.45), 1.0)
		var at := arena.ally_marker(i) if i < allies else raw
		draw_circle(at, 5.0, Color(0.3, 0.8, 1, 1))
		draw_string(font, at + Vector2(8, 14), "P%d" % i, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.8, 0.95, 1))
	var raw_foe: Vector2 = guides["foe_point"]
	draw_arc(raw_foe, 22.0, 0.0, TAU, 24, Color(1, 0.4, 1, 0.45), 1.0)
	var foe := arena.enemy_center()
	draw_line(foe - Vector2(14, 0), foe + Vector2(14, 0), Color(1, 0.4, 1, 1), 2.0)
	draw_line(foe - Vector2(0, 14), foe + Vector2(0, 14), Color(1, 0.4, 1, 1), 2.0)
	draw_string(font, foe + Vector2(10, -10), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.8, 1))


func _hline(y: float, color: Color, label: String, font: Font, stage: Vector2) -> void:
	draw_line(Vector2(0, y), Vector2(stage.x, y), color, 2.0)
	draw_string(font, Vector2(8, y - 4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, color)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_layout() -> Dictionary:
	var profile: BattlefieldProfile = arena.profile
	var stage := arena.size
	var points: Array = []
	for i in 4:
		if i >= profile.party_offsets.size():
			break
		points.append((profile.party_anchor + profile.party_offsets[i]) * stage)
	return {
		"horizon_y": profile.ground_horizon * stage.y,
		"feet_back_y": profile.ground_depth.x * stage.y,
		"feet_front_y": profile.ground_depth.y * stage.y,
		"safe_rect": Rect2(profile.actor_safe_rect.position * stage, profile.actor_safe_rect.size * stage),
		"party_points": points,
		"foe_point": profile.enemy_anchor * stage,
	}

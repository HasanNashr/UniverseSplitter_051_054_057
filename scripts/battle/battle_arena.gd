class_name BattleArena
extends Control
## Layered-2D battle stage drawn procedurally in the Vector Flow palette.
## Presentation only: it reads BattleState and never mutates it.

const ENEMY_POS := Vector2(0.70, 0.42)

var battle: BattleState
var pulse := 0.0
var hit_flash := 0.0
var shake := 0.0
var _last_enemy_hp := -1
var _last_ally_hp: Array = []
var _popups: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func bind(state: BattleState) -> void:
	battle = state
	_last_enemy_hp = state.enemy_hp
	_last_ally_hp = _ally_hp()
	queue_redraw()


func _ally_hp() -> Array:
	var out: Array = []
	if battle == null:
		return out
	for ally in battle.allies:
		out.append(ally.hp)
	return out


func _process(delta: float) -> void:
	pulse += delta * 2.2
	hit_flash = maxf(0.0, hit_flash - delta * 3.2)
	shake = maxf(0.0, shake - delta * 5.0)
	for popup in _popups:
		popup["life"] = float(popup["life"]) - delta
		popup["y"] = float(popup["y"]) - delta * 36.0
	_popups = _popups.filter(func(entry: Dictionary) -> bool: return float(entry["life"]) > 0.0)
	if battle != null:
		if _last_enemy_hp >= 0 and battle.enemy_hp != _last_enemy_hp:
			var diff := _last_enemy_hp - battle.enemy_hp
			if diff > 0:
				_add_popup("-%d" % diff, _enemy_center() + Vector2(0, -46), VfTheme.GOLD)
				hit_flash = 1.0
				shake = 1.0
			elif diff < 0:
				_add_popup("+%d" % -diff, _enemy_center() + Vector2(0, -46), VfTheme.TEAL)
			_last_enemy_hp = battle.enemy_hp
		var hp := _ally_hp()
		for i in mini(hp.size(), _last_ally_hp.size()):
			var delta_hp: int = int(hp[i]) - int(_last_ally_hp[i])
			if delta_hp < 0:
				_add_popup("-%d" % -delta_hp, _ally_marker(i) + Vector2(0, -18), VfTheme.DANGER)
			elif delta_hp > 0:
				_add_popup("+%d" % delta_hp, _ally_marker(i) + Vector2(0, -18), VfTheme.TEAL)
		_last_ally_hp = hp
	queue_redraw()


func _add_popup(text: String, at: Vector2, color: Color) -> void:
	_popups.append({"text": text, "x": at.x, "y": at.y, "life": 0.9, "color": color})


func _enemy_center() -> Vector2:
	return Vector2(size.x * ENEMY_POS.x, size.y * ENEMY_POS.y)


func _ally_marker(index: int) -> Vector2:
	return Vector2(26.0 + index * 34.0, size.y - 24.0)


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	# Deep field with a lighter horizon band.
	for band in 8:
		var t := float(band) / 8.0
		var color := VfTheme.NAVY.lerp(VfTheme.SURFACE_DEEP, t * 0.9)
		draw_rect(Rect2(0, size.y * t, size.x, size.y / 8.0 + 1.0), color)
	draw_rect(Rect2(0, size.y * 0.55, size.x, size.y * 0.45), Color(VfTheme.SURFACE, 0.35))
	# Vector beams.
	for i in 5:
		var y := size.y * (0.18 + i * 0.13)
		draw_line(Vector2(0, y), Vector2(size.x, y - size.y * 0.12), Color(VfTheme.TEAL, 0.045), 1.5)
	draw_line(Vector2(0, size.y * 0.62), Vector2(size.x, size.y * 0.5), Color(VfTheme.GOLD, 0.10), 1.0)
	# Ground ellipse.
	draw_set_transform(_enemy_center() + Vector2(0, 52), 0.0, Vector2(1.0, 0.28))
	draw_circle(Vector2.ZERO, 58.0, Color(VfTheme.NAVY, 0.55))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if battle != null:
		_draw_enemy()
		_draw_party_markers()
	_draw_popups()
	if hit_flash > 0.0:
		draw_rect(rect, Color(1, 1, 1, 0.16 * hit_flash))


func _draw_enemy() -> void:
	var center := _enemy_center()
	var offset := Vector2(randf_range(-2.0, 2.0), randf_range(-1.0, 1.0)) * shake
	center += offset
	var kind := battle.kind
	var base := _kind_color(kind)
	var broken := battle.break_recovery
	var breathe := 1.0 + sin(pulse) * 0.03
	# Glow.
	for ring in 3:
		draw_circle(center, (44.0 + ring * 14.0) * breathe, Color(base, 0.05 - ring * 0.012))
	# Crystal body: tall shard plus two wings.
	var body := PackedVector2Array([
		center + Vector2(0, -54) * breathe,
		center + Vector2(26, -16) * breathe,
		center + Vector2(18, 30) * breathe,
		center + Vector2(0, 48) * breathe,
		center + Vector2(-18, 30) * breathe,
		center + Vector2(-26, -16) * breathe,
	])
	draw_colored_polygon(body, Color(base, 0.55 if broken else 0.85))
	draw_polyline(body + PackedVector2Array([body[0]]), Color(base.lightened(0.35), 0.9), 2.0)
	var inner := PackedVector2Array([
		center + Vector2(0, -34),
		center + Vector2(13, -8),
		center + Vector2(0, 22),
		center + Vector2(-13, -8),
	])
	draw_colored_polygon(inner, Color(VfTheme.IVORY, 0.18 if broken else 0.45))
	# Eye/core.
	draw_circle(center + Vector2(0, -6), 6.0, Color(VfTheme.IVORY, 0.85))
	draw_circle(center + Vector2(0, -6), 10.0 + sin(pulse * 1.7) * 2.0, Color(base, 0.25))
	# Wings.
	for side in [-1.0, 1.0]:
		var wing := PackedVector2Array([
			center + Vector2(22 * side, -8),
			center + Vector2(52 * side, -26),
			center + Vector2(46 * side, 10),
			center + Vector2(20 * side, 22),
		])
		draw_colored_polygon(wing, Color(base, 0.30))
		draw_polyline(wing + PackedVector2Array([wing[0]]), Color(base, 0.6), 1.0)
	if broken:
		for i in 3:
			var start := center + Vector2(-10 + i * 9, -40)
			var finish := center + Vector2(-2 + i * 7, 30)
			draw_line(start, finish, Color(VfTheme.IVORY, 0.8), 1.5)
			draw_line(start.lerp(finish, 0.5), start.lerp(finish, 0.5) + Vector2(8, 4), Color(VfTheme.GOLD, 0.7), 1.0)
	# Boss phase two aura.
	if battle.phase_two:
		draw_arc(center, 66.0 + sin(pulse * 2.0) * 4.0, 0, TAU, 40, Color(VfTheme.DANGER, 0.45), 2.0)


func _kind_color(kind: int) -> Color:
	match kind:
		0:
			return Color("#7fae7a")
		1:
			return Color("#6f9fd8")
		2:
			return Color("#9a7fd0")
		4:
			return VfTheme.GOLD
		5:
			return VfTheme.TEAL
		6:
			return Color("#e07a5f")
	return Color("#8fb0a8")


func _draw_party_markers() -> void:
	var acting := battle.active_ally()
	for i in battle.allies.size():
		var ally = battle.allies[i]
		var pos := _ally_marker(i)
		var accent := VfTheme.accent_for(i)
		if ally.downed:
			draw_line(pos + Vector2(-8, -8), pos + Vector2(8, 8), Color(VfTheme.MUTED, 0.8), 2.0)
			draw_line(pos + Vector2(8, -8), pos + Vector2(-8, 8), Color(VfTheme.MUTED, 0.8), 2.0)
			continue
		draw_circle(pos, 9.0, Color(accent, 0.25))
		draw_circle(pos, 5.0, accent)
		if i == acting:
			draw_arc(pos, 13.0 + sin(pulse * 3.0) * 1.5, 0, TAU, 24, VfTheme.IVORY, 2.0)


func _draw_popups() -> void:
	var font := ThemeDB.fallback_font
	for popup in _popups:
		var alpha: float = clampf(float(popup["life"]) / 0.9, 0.0, 1.0)
		var color: Color = popup["color"]
		draw_string(font, Vector2(float(popup["x"]) - 20.0, float(popup["y"])),
			str(popup["text"]), HORIZONTAL_ALIGNMENT_CENTER, 40.0, 18, Color(color, alpha))

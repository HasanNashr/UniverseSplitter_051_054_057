class_name BattleArena
extends Control
## Native visual battlefield, tied to live BattleState. No gameplay mutations.
const Art = preload("res://scripts/battle/combat_art.gd")
var battle: BattleState
var region_index := 0
var pulse := 0.0
var hit_flash := 0.0
var shake := 0.0
var _attack_time := 0.0
var _attack_actor := -1
var _hurt_time := 0.0
var _hurt_ally := -1
var _last_actor := -1
var _last_enemy_hp := -1
var _last_ally_hp: Array = []
var _popups: Array[Dictionary] = []
var _backdrop: Texture2D
var _heroes: Array[Texture2D] = []
var _enemy: Texture2D
var _last_kind := -1
var _last_awakened := false
var _reduced := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	resized.connect(queue_redraw)
	_reduced = VfMotion.prefers_reduced_motion()
	set_process(true)

func bind(state: BattleState) -> void:
	battle = state
	_backdrop = Art.backdrop(region_index)
	_heroes.clear()
	for i in 4: _heroes.append(Art.hero(i))
	_enemy = Art.foe(state.kind, state.phase_two)
	_last_kind = state.kind
	_last_awakened = state.phase_two
	_last_enemy_hp = state.enemy_hp
	_last_ally_hp = _ally_hp()
	_last_actor = state.active_ally()
	queue_redraw()

func _ally_hp() -> Array:
	var out: Array = []
	if battle != null:
		for ally in battle.allies: out.append(ally.hp)
	return out

func _process(delta: float) -> void:
	pulse += delta * 2.2
	hit_flash = maxf(0.0, hit_flash - delta * 4.0)
	shake = maxf(0.0, shake - delta * 5.0)
	_attack_time = maxf(0.0, _attack_time - delta * 2.8)
	_hurt_time = maxf(0.0, _hurt_time - delta * 3.4)
	for popup in _popups:
		popup["life"] = float(popup["life"]) - delta
		if not _reduced: popup["y"] = float(popup["y"]) - delta * 28.0
	_popups = _popups.filter(func(entry: Dictionary) -> bool: return float(entry["life"]) > 0.0)
	if battle == null:
		queue_redraw()
		return
	if battle.kind != _last_kind or battle.phase_two != _last_awakened:
		_enemy = Art.foe(battle.kind, battle.phase_two)
		_last_kind = battle.kind
		_last_awakened = battle.phase_two
	if _last_enemy_hp >= 0 and battle.enemy_hp != _last_enemy_hp:
		var diff := _last_enemy_hp - battle.enemy_hp
		if diff > 0:
			AudioService.sfx("battle_hit", -4.0)
			_add_popup("-%d" % diff, _enemy_center() + Vector2(0, -_enemy_height() * 0.62), VfTheme.GOLD)
			hit_flash = 1.0
			shake = 1.0
			_attack_actor = _last_actor
			_attack_time = 1.0
		elif diff < 0:
			_add_popup("+%d" % -diff, _enemy_center(), VfTheme.TEAL)
		_last_enemy_hp = battle.enemy_hp
	var hp := _ally_hp()
	for i in mini(hp.size(), _last_ally_hp.size()):
		var delta_hp := int(hp[i]) - int(_last_ally_hp[i])
		if delta_hp < 0:
			AudioService.sfx("battle_hit", -6.0, 0.84)
			_add_popup("-%d" % -delta_hp, _ally_marker(i) - Vector2(0, _hero_height() * 0.75), VfTheme.DANGER)
			_hurt_time = 1.0
			_hurt_ally = i
		elif delta_hp > 0:
			_add_popup("+%d" % delta_hp, _ally_marker(i) - Vector2(0, _hero_height() * 0.75), VfTheme.TEAL)
	_last_ally_hp = hp
	if battle.active_ally() >= 0:
		_last_actor = battle.active_ally()
	queue_redraw()

func _hero_height() -> float:
	return _pixel_height(minf(size.y * (0.50 if size.x < 520 else 0.46), size.x * (0.22 if size.x < 520 else 0.15)), 56.0)

func _enemy_height() -> float:
	var proportional := 0.49 if battle != null and battle.kind == 0 else 0.75
	return _pixel_height(minf(size.y * proportional, size.x * 0.36), 72.0)

func _pixel_height(target: float, logical: float) -> float:
	var factor := target / logical
	return floorf(factor) * logical if factor >= 2.0 else target

func _enemy_center() -> Vector2:
	return Vector2(size.x * 0.74, size.y * 0.83)

func _ally_marker(index: int) -> Vector2:
	# 2x2 staggered formation, all feet grounded. Front row Vektor/Bram.
	var points := [Vector2(0.29, 0.86), Vector2(0.13, 0.65), Vector2(0.16, 0.94), Vector2(0.33, 0.66)]
	return points[clampi(index, 0, 3)] * size

func _add_popup(text: String, at: Vector2, color: Color) -> void:
	_popups.append({"text": text, "x": at.x, "y": at.y, "life": 0.8, "color": color})

func _shadow(at: Vector2, radius: float, color: Color = Color(0.01, 0.03, 0.05, 0.55)) -> void:
	draw_set_transform(at, 0.0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, radius, color)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_art(tex: Texture2D, feet: Vector2, height: float, tint: Color = Color.WHITE) -> void:
	if tex == null:
		return
	# Pixel-perfect integer magnification on the large stage; on compact
	# viewports retain legibility with nearest-neighbour fractional scaling.
	var scale_factor := height / maxf(float(tex.get_height()), 1.0)
	var art_size := Vector2(tex.get_size()) * scale_factor
	var anchor := (feet + Vector2(0, 2.0 * scale_factor)).round()
	var origin := (anchor - Vector2(art_size.x * 0.5, art_size.y)).round()
	draw_texture_rect(tex, Rect2(origin, art_size.round()), false, tint)

func _draw() -> void:
	if size.x < 8 or size.y < 8:
		return
	draw_rect(Rect2(Vector2.ZERO, size), VfTheme.NAVY)
	if _backdrop != null:
		# Crop to the stage aspect, favour the ground so feet remain readable.
		var original := Vector2(_backdrop.get_size())
		var target_ratio := size.x / size.y
		var crop := original
		if original.x / original.y > target_ratio:
			crop.x = original.y * target_ratio
		else:
			crop.y = original.x / target_ratio
		var offset := (original - crop) * Vector2(0.5, 0.66)
		draw_texture_rect_region(_backdrop, Rect2(Vector2.ZERO, size), Rect2(offset, crop))
	# Gentle environmental grade. Background remains visible and is never flashed.
	draw_rect(Rect2(Vector2.ZERO, size), Color("#07131d24"))
	if battle == null:
		return
	# Back row, then front row (fixed y-sort ordering).
	for i in [1, 3, 0, 2]:
		if i < battle.allies.size(): _draw_hero(i)
	_draw_enemy()
	_draw_popups()

func _draw_hero(index: int) -> void:
	var ally = battle.allies[index]
	var accent := VfTheme.accent_for(index)
	var feet := _ally_marker(index)
	var height := _hero_height()
	_shadow(feet, height * 0.29)
	if index == battle.active_ally() and not ally.downed:
		# Active ally indicator independent of colour: solid ground ring and triangular pointer.
		draw_set_transform(feet, 0.0, Vector2(1.0, 0.24))
		draw_arc(Vector2.ZERO, height * 0.35, 0, TAU, 32, Color("#f1e9d8"), 2.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var pointer := feet - Vector2(0, height * 50.0 / 56.0 + 5)
		draw_colored_polygon(PackedVector2Array([pointer + Vector2(-6,-7), pointer + Vector2(6,-7), pointer]), VfTheme.IVORY)
	if not _reduced:
		feet.y += sin(pulse + index * 1.4) * 1.1
		if index == _attack_actor and _attack_time > 0:
			feet.x += sin(_attack_time * PI) * minf(38.0, size.x * 0.065)
		if index == _hurt_ally and _hurt_time > 0:
			feet.x -= sin(_hurt_time * PI) * 10.0
	var tint := Color(0.44,0.44,0.50,0.76) if ally.downed else Color.WHITE
	if index == _hurt_ally and _hurt_time > 0.55:
		tint = tint.lerp(VfTheme.DANGER, 0.4)
	if index < _heroes.size() and _heroes[index] != null:
		_draw_art(_heroes[index], feet, height, tint)
	else:
		draw_circle(feet - Vector2(0, height * 0.45), height * 0.22, accent)
	if ally.downed:
		draw_string(ThemeDB.fallback_font, feet - Vector2(10, 6), "KO", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, VfTheme.IVORY)

func _draw_enemy() -> void:
	var feet := _enemy_center()
	var height := _enemy_height()
	_shadow(feet, height * 0.37)
	if not _reduced:
		feet.y += sin(pulse * 0.8) * 2.0
		feet.x += sin(pulse * 15.0) * shake * 3.0
	if _enemy != null:
		var tint := Color(0.72,0.79,0.86,0.91) if battle.break_recovery else Color.WHITE
		if battle.enemy_hp <= 0: tint.a = 0.27
		_draw_art(_enemy, feet, height, tint)
	else:
		draw_circle(feet - Vector2(0,height * 0.5), height * 0.30, VfTheme.GOLD)
	if hit_flash > 0 and not _reduced:
		var center := feet - Vector2(0,height * 0.45)
		var radius := lerpf(height * 0.42, height * 0.08, hit_flash)
		draw_arc(center, radius, 0, TAU, 36, Color(VfTheme.GOLD, hit_flash * 0.65), 2.0, true)
		for i in 5:
			var direction := Vector2.from_angle(i * TAU / 5.0 + pulse)
			draw_line(center + direction * radius, center + direction * (radius + 7), Color(VfTheme.IVORY, hit_flash * 0.75), 2.0, true)
	if battle.break_recovery:
		draw_string(ThemeDB.fallback_font, feet - Vector2(28,height + 7), "BREAK!", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, VfTheme.GOLD)

func _draw_popups() -> void:
	var font := ThemeDB.fallback_font
	for popup in _popups:
		var alpha := clampf(float(popup["life"]) / 0.8, 0.0, 1.0)
		var color: Color = popup["color"]
		var pos := Vector2(float(popup["x"]) - 32.0, maxf(float(popup["y"]), 18.0))
		draw_string_outline(font, pos, str(popup["text"]), HORIZONTAL_ALIGNMENT_CENTER, 64.0, 19, 4, Color(0.02,0.04,0.06,alpha))
		draw_string(font, pos, str(popup["text"]), HORIZONTAL_ALIGNMENT_CENTER, 64.0, 19, Color(color, alpha))

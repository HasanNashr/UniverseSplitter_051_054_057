class_name BattleArenaOverlay
extends Control
## Text and impact effects for BattleArena, rendered above the art sprite
## nodes. The arena owns the state; this node only draws on top so the legacy
## order (background -> shadows/rings -> art -> flash/text/popups) survives the
## move of the art into editable scene nodes.
##
## It reuses the exact drawing primitives the arena used, so the migration is
## visually identical; the pixel A/B of the battle capture is the acceptance
## check.

var arena: BattleArena


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if arena == null:
		arena = get_parent() as BattleArena


func _draw() -> void:
	if arena == null or arena.battle == null:
		return
	if arena.size.x < 8 or arena.size.y < 8:
		return
	_draw_hero_text()
	_draw_enemy_effects()
	_draw_popups()


func _draw_hero_text() -> void:
	var font := ThemeDB.fallback_font
	for i in [1, 3, 0, 2]:
		if i >= arena.battle.allies.size():
			continue
		var ally = arena.battle.allies[i]
		if not ally.downed:
			continue
		var feet := arena.hero_feet(i)
		draw_string(font, feet - Vector2(10, 6), "KO", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, VfTheme.IVORY)


func _draw_enemy_effects() -> void:
	var feet := arena.enemy_feet()
	var height := arena.enemy_height()
	if arena.hit_flash > 0 and not arena.effects_reduced():
		var center := feet - Vector2(0, height * 0.45)
		var radius := lerpf(height * 0.42, height * 0.08, arena.hit_flash)
		draw_arc(center, radius, 0, TAU, 36, Color(VfTheme.GOLD, arena.hit_flash * 0.65), 2.0, true)
		for i in 5:
			var direction := Vector2.from_angle(i * TAU / 5.0 + arena.pulse)
			draw_line(center + direction * radius, center + direction * (radius + 7), Color(VfTheme.IVORY, arena.hit_flash * 0.75), 2.0, true)
	if arena.battle.break_recovery:
		draw_string(ThemeDB.fallback_font, feet - Vector2(28, height + 7), "BREAK!", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, VfTheme.GOLD)


func _draw_popups() -> void:
	var font := ThemeDB.fallback_font
	for popup in arena.popups():
		var alpha := clampf(float(popup["life"]) / 0.8, 0.0, 1.0)
		var color: Color = popup["color"]
		var pos := Vector2(float(popup["x"]) - 32.0, maxf(float(popup["y"]), 18.0))
		draw_string_outline(font, pos, str(popup["text"]), HORIZONTAL_ALIGNMENT_CENTER, 64.0, 19, 4, Color(0.02, 0.04, 0.06, alpha))
		draw_string(font, pos, str(popup["text"]), HORIZONTAL_ALIGNMENT_CENTER, 64.0, 19, Color(color, alpha))

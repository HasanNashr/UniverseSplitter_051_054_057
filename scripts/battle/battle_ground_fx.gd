class_name BattleGroundFx
extends Node2D
## Ground-level battle presentation drawn ABOVE the authored background and
## BELOW the actor sprites: atmosphere grading, contact shadows and the
## active-ally ring/pointer.
##
## BattleArena owns the state and the geometry; this node only paints, so the
## shadows and turn indicator are no longer covered by the layered background
## child. When this node is absent the arena keeps its legacy self-drawn path.

var arena: BattleArena


func _ready() -> void:
	z_index = 0
	set_process(true)


func _process(_delta: float) -> void:
	if arena != null:
		queue_redraw()


func _draw() -> void:
	if arena == null or arena.size.x < 8 or arena.size.y < 8:
		return
	arena.paint_atmosphere(self)
	if arena.battle == null:
		return
	for index in arena.battle.allies.size():
		var feet := arena.hero_shadow_point(index)
		var height := arena.hero_height_at(index)
		arena.paint_shadow(self, feet, height * arena.hero_shadow_ratio)
		var ally: BattleState.AllyState = arena.battle.allies[index]
		if index == arena.battle.active_ally() and not ally.downed:
			_draw_active_indicator(feet, height)
	arena.paint_shadow(self, arena.enemy_shadow_point(), arena.enemy_height() * arena.enemy_shadow_ratio)


func _draw_active_indicator(feet: Vector2, height: float) -> void:
	if ClassDB.class_exists("VvBattleGroundFx"):
		var plan: Dictionary = ClassDB.class_call_static("VvBattleGroundFx", "active_indicator", feet, height)
		draw_set_transform(feet, 0.0, plan["squash"])
		draw_arc(Vector2.ZERO, plan["radius"], 0.0, TAU, 32, Color("#f1e9d8"), 2.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_colored_polygon(plan["polygon"], VfTheme.IVORY)
		return
	_gd_draw_active_indicator(feet, height)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_draw_active_indicator(feet: Vector2, height: float) -> void:
	# Same geometry as the arena's legacy indicator: a squashed ground ring
	# plus a triangular pointer above the head.
	draw_set_transform(feet, 0.0, Vector2(1.0, 0.24))
	draw_arc(Vector2.ZERO, height * 0.35, 0.0, TAU, 32, Color("#f1e9d8"), 2.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var pointer := feet - Vector2(0, height * 50.0 / 56.0 + 5)
	draw_colored_polygon(
		PackedVector2Array([pointer + Vector2(-6, -7), pointer + Vector2(6, -7), pointer]),
		VfTheme.IVORY)

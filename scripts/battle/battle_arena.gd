class_name BattleArena
extends Control
## Native visual battlefield, tied to live BattleState. No gameplay mutations.
const Art = preload("res://scripts/battle/combat_art.gd")
## Per-character battle SpriteFrames (Vol.4A), in verified ally index order
## (0 Vektor, 1 Lina, 2 Bram, 3 Sari - data/legacy/v1/party.json). Each file is
## its own resource; no character shares another's sheet.
const PARTY_BATTLE_FRAMES := [
	preload("res://resources/characters/party_vektor_battle_frames.tres"),
	preload("res://resources/characters/party_lina_battle_frames.tres"),
	preload("res://resources/characters/party_bram_battle_frames.tres"),
	preload("res://resources/characters/party_sari_battle_frames.tres"),
]

## Presentation layout, tunable per BattleScene in the Inspector. Defaults are
## the legacy values, so an untouched scene renders exactly as before.
@export var formation_points: Array[Vector2] = [
	Vector2(0.33, 0.90), Vector2(0.12, 0.82), Vector2(0.19, 0.95), Vector2(0.26, 0.83),
]
## Per-slot display scale so the back row reads smaller than the front row
## (perspective) instead of floating at the same size higher up the screen.
@export var formation_scale: Array[float] = [1.0, 0.90, 1.04, 0.92]
@export var enemy_anchor := Vector2(0.74, 0.83)
@export var hero_height_tall := 0.46
@export var hero_height_compact := 0.50
@export var hero_width_tall := 0.15
@export var hero_width_compact := 0.22
@export var hero_height_cap := 56.0
@export var enemy_height_ratio := 0.75
@export var slime_height_ratio := 0.49
@export var enemy_width_ratio := 0.36
@export var enemy_height_cap := 72.0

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
## Art and text nodes authored in BattleScene.tscn. When present they render
## the battle; when absent the arena falls back to drawing everything itself.
var _hero_slots: Array[BattleActorSlot] = []
var _enemy_slot: BattleActorSlot
var _overlay: Control
## Optional editable three-layer background authored in BattleScene.tscn.
var _layered_background: BattleBackground
var _break_anim := false
## Last battle phase seen by the presentation layer (boss charge cue).
var _last_battle_phase := -1
var _enemy_frames_linked := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	resized.connect(queue_redraw)
	_reduced = VfMotion.prefers_reduced_motion()
	_bind_art_nodes()
	set_process(true)


func _bind_art_nodes() -> void:
	_hero_slots.clear()
	for i in 4:
		var slot := get_node_or_null("HeroArt/Hero%d" % i) as BattleActorSlot
		_hero_slots.append(slot)
		if slot != null:
			slot.set_motion_enabled(not _reduced)
			slot.start_idle(fposmod(float(i) * 0.636, 2.856), &"idle")
			_configure_hero_frames(slot, i)
			if not slot.frames_finished.is_connected(_on_hero_frames_finished):
				slot.frames_finished.connect(_on_hero_frames_finished.bind(i))
	_enemy_slot = get_node_or_null("EnemyArt") as BattleActorSlot
	if _enemy_slot != null:
		_enemy_slot.set_motion_enabled(not _reduced)
		_enemy_slot.start_idle(0.0, &"idle_enemy")
		if not _enemy_frames_linked:
			_enemy_slot.frames_finished.connect(_on_enemy_frames_finished)
			_enemy_frames_linked = true
	_overlay = get_node_or_null("Overlay") as Control
	_layered_background = get_node_or_null("BattleBackground") as BattleBackground


## Public read-only views used by the overlay node.
func hero_height() -> float:
	return _hero_height()


func enemy_height() -> float:
	return _enemy_height()


func enemy_center() -> Vector2:
	return _enemy_center()


func ally_marker(index: int) -> Vector2:
	return _ally_marker(index)


## Feet position including the authored idle/hit animation offset.
func hero_feet(index: int) -> Vector2:
	if index >= 0 and index < _hero_slots.size() and _hero_slots[index] != null:
		return _hero_slots[index].position + _hero_slots[index].motion_offset()
	return _ally_marker(index)


func enemy_feet() -> Vector2:
	if _enemy_slot != null:
		return _enemy_slot.position + _enemy_slot.motion_offset()
	return _enemy_center()


func effects_reduced() -> bool:
	return _reduced


func popups() -> Array:
	return _popups

func bind(state: BattleState) -> void:
	battle = state
	_backdrop = Art.backdrop(region_index)
	if _layered_background != null:
		_layered_background.configure(region_index)
	_heroes.clear()
	for i in 4: _heroes.append(Art.hero(i))
	_enemy = Art.foe(state.kind, state.phase_two)
	_last_kind = state.kind
	_last_awakened = state.phase_two
	_last_enemy_hp = state.enemy_hp
	_last_ally_hp = _ally_hp()
	_last_actor = state.active_ally()
	_last_battle_phase = state.phase
	_configure_enemy_frames()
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
		_configure_enemy_frames()
	if battle.phase != _last_battle_phase:
		if battle.phase == CombatTypes.Phase.PLAYER_ANIM:
			var actor := battle.active_ally()
			match battle.effect:
				CombatTypes.SkillKind.GUARD:
					_play_hero(actor, &"guard")
				CombatTypes.SkillKind.HEAL:
					_play_hero(actor, &"cast")
		if battle.phase == CombatTypes.Phase.ENEMY_ANIM:
			_play_enemy_attack()
		_last_battle_phase = battle.phase
	if _last_enemy_hp >= 0 and battle.enemy_hp != _last_enemy_hp:
		var diff := _last_enemy_hp - battle.enemy_hp
		if diff > 0:
			AudioService.sfx("battle_hit", -4.0)
			_add_popup("-%d" % diff, _enemy_center() + Vector2(0, -_enemy_height() * 0.62), VfTheme.GOLD)
			hit_flash = 1.0
			shake = 1.0
			if _enemy_slot != null:
				_enemy_slot.play_once(&"hit")
			_play_enemy_hurt()
			_attack_actor = _last_actor
			_attack_time = 1.0
			_play_hero(_attack_actor, &"attack")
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
			_play_hero(i, &"hurt")
		elif delta_hp > 0:
			_add_popup("+%d" % delta_hp, _ally_marker(i) - Vector2(0, _hero_height() * 0.75), VfTheme.TEAL)
	_last_ally_hp = hp
	if battle.active_ally() >= 0:
		_last_actor = battle.active_ally()
	if battle.break_recovery and not _break_anim:
		_break_anim = true
		if _enemy_slot != null:
			_enemy_slot.play_once(&"break")
	elif not battle.break_recovery and _break_anim:
		_break_anim = false
		if _enemy_slot != null:
			_enemy_slot.start_idle(0.0, &"idle_enemy")
	queue_redraw()

func _play_hero(index: int, animation: StringName) -> void:
	if index < 0 or index >= _hero_slots.size() or _hero_slots[index] == null:
		return
	var slot := _hero_slots[index]
	slot.play_once(animation)
	var mapped := &""
	match str(animation):
		"attack":
			mapped = &"attack"
		"hurt":
			mapped = &"hit"
		"guard":
			mapped = &"guard"
	if mapped != &"" and slot.has_frames_animation(mapped):
		slot.set_frames(PARTY_BATTLE_FRAMES[index], mapped)
		slot.fit_frames(_hero_height_at(index))


## Party SpriteFrames slot (Vol.4A, one resource per character). Missing or
## rejected animations simply fall back to the static CombatArt hero.
func _configure_hero_frames(slot: BattleActorSlot, index: int) -> void:
	if slot == null or index >= PARTY_BATTLE_FRAMES.size():
		return
	if slot.set_frames(PARTY_BATTLE_FRAMES[index], &"battle_idle"):
		slot.fit_frames(_hero_height_at(index))


func _on_hero_frames_finished(_animation: StringName, index: int) -> void:
	if index < 0 or index >= _hero_slots.size() or _hero_slots[index] == null:
		return
	if _hero_slots[index].has_frames_animation(&"battle_idle"):
		_hero_slots[index].set_frames(PARTY_BATTLE_FRAMES[index], &"battle_idle")
		_hero_slots[index].fit_frames(_hero_height())


## The enemy's SpriteFrames slot (Vol.3). Only kinds with accepted battle art
## switch; everything else keeps the static CombatArt texture.
func _configure_enemy_frames() -> void:
	if _enemy_slot == null or battle == null:
		return
	var idle := EnemyPresentation.idle_animation(battle.kind, battle.phase_two)
	if idle == &"" or not _enemy_slot.set_frames(EnemyPresentation.frames(), idle):
		_enemy_slot.clear_frames()
		return
	_enemy_slot.fit_frames(_enemy_height())
	var art := _enemy_slot.art()
	if art != null:
		art.visible = false


func _play_enemy_hurt() -> void:
	if _enemy_slot == null or battle == null:
		return
	var animation := EnemyPresentation.hurt_animation(battle.kind)
	if animation == &"" or not _enemy_slot.has_frames_animation(animation):
		return
	_enemy_slot.set_frames(EnemyPresentation.frames(), animation)
	_enemy_slot.fit_frames(_enemy_height())


## Boss charge cue, paired with the existing hit/impact effects.
func _play_enemy_attack() -> void:
	if _enemy_slot == null or battle == null:
		return
	var animation := EnemyPresentation.attack_animation(battle.kind, battle.phase_two)
	if animation == &"" or not _enemy_slot.has_frames_animation(animation):
		return
	_enemy_slot.set_frames(EnemyPresentation.frames(), animation)
	_enemy_slot.fit_frames(_enemy_height())


## Completion signal: one-shots return to the looping idle.
func _on_enemy_frames_finished(_animation: StringName) -> void:
	if battle == null or _enemy_slot == null:
		return
	var idle := EnemyPresentation.idle_animation(battle.kind, battle.phase_two)
	if idle != &"":
		_enemy_slot.set_frames(EnemyPresentation.frames(), idle)
		_enemy_slot.fit_frames(_enemy_height())


func _hero_height() -> float:
	var compact := size.x < 520
	var ratio := hero_height_compact if compact else hero_height_tall
	var width_ratio := hero_width_compact if compact else hero_width_tall
	return _pixel_height(minf(size.y * ratio, size.x * width_ratio), hero_height_cap)


## Height for one formation slot: the shared base times the per-slot
## perspective scale (Inspector editable).
func _hero_height_at(index: int) -> float:
	var factor := formation_scale[index] if index >= 0 and index < formation_scale.size() else 1.0
	return _hero_height() * factor


func _enemy_height() -> float:
	var proportional := slime_height_ratio if battle != null and battle.kind == 0 else enemy_height_ratio
	return _pixel_height(minf(size.y * proportional, size.x * enemy_width_ratio), enemy_height_cap)

func _pixel_height(target: float, logical: float) -> float:
	var factor := target / logical
	return floorf(factor) * logical if factor >= 2.0 else target

func _enemy_center() -> Vector2:
	return enemy_anchor * size


func _ally_marker(index: int) -> Vector2:
	# 2x2 staggered formation, all feet grounded. Front row Vektor/Bram.
	if formation_points.is_empty():
		return Vector2.ZERO
	return formation_points[clampi(index, 0, formation_points.size() - 1)] * size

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


## Same geometry as _draw_art, applied to an authored Sprite2D node. `base` is
## the sprite's parent world position (slot root plus animated motion), so the
## art lands exactly where the parent draw call would have put it.
func _sync_art(sprite: Sprite2D, tex: Texture2D, feet: Vector2, height: float, tint: Color, base := Vector2.ZERO) -> void:
	if tex == null:
		sprite.visible = false
		return
	var scale_factor := height / maxf(float(tex.get_height()), 1.0)
	var art_size := Vector2(tex.get_size()) * scale_factor
	var anchor := (feet + Vector2(0, 2.0 * scale_factor)).round()
	var origin := (anchor - Vector2(art_size.x * 0.5, art_size.y)).round()
	var rounded := art_size.round()
	sprite.texture = tex
	sprite.centered = false
	sprite.position = origin - base
	sprite.scale = Vector2(
		rounded.x / maxf(1.0, float(tex.get_width())),
		rounded.y / maxf(1.0, float(tex.get_height())))
	sprite.modulate = tint
	sprite.visible = true

func _draw() -> void:
	if size.x < 8 or size.y < 8:
		return
	draw_rect(Rect2(Vector2.ZERO, size), VfTheme.NAVY)
	if _backdrop != null and _layered_background == null:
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
	if _layered_background == null:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#07131d24"))
	if battle == null:
		for slot in _hero_slots:
			if slot != null and slot.art() != null:
				slot.art().visible = false
		if _enemy_slot != null and _enemy_slot.art() != null:
			_enemy_slot.art().visible = false
		return
	# Back row, then front row (fixed y-sort ordering).
	var order := 0
	for i in [1, 3, 0, 2]:
		if i < battle.allies.size():
			if i < _hero_slots.size() and _hero_slots[i] != null:
				_hero_slots[i].z_index = order
			_draw_hero(i)
			order += 1
	if _enemy_slot != null:
		_enemy_slot.z_index = order
	_draw_enemy()
	if _overlay != null:
		_overlay.z_index = order + 1
	_draw_popups()

func _draw_hero(index: int) -> void:
	var ally = battle.allies[index]
	var accent := VfTheme.accent_for(index)
	var feet := _ally_marker(index)
	var height := _hero_height_at(index)
	var slot := _hero_slots[index] if index < _hero_slots.size() else null
	if slot != null:
		slot.position = feet
	_shadow(feet, height * 0.29)
	if index == battle.active_ally() and not ally.downed:
		# Active ally indicator independent of colour: solid ground ring and triangular pointer.
		draw_set_transform(feet, 0.0, Vector2(1.0, 0.24))
		draw_arc(Vector2.ZERO, height * 0.35, 0, TAU, 32, Color("#f1e9d8"), 2.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var pointer := feet - Vector2(0, height * 50.0 / 56.0 + 5)
		draw_colored_polygon(PackedVector2Array([pointer + Vector2(-6,-7), pointer + Vector2(6,-7), pointer]), VfTheme.IVORY)
	var tint := Color(0.44,0.44,0.50,0.76) if ally.downed else Color.WHITE
	var art := slot.art() if slot != null else null
	if art != null:
		var frames := slot.frames()
		if frames != null and frames.visible:
			slot.fit_frames(height)
			art.visible = false
		else:
			_sync_art(art, _heroes[index] if index < _heroes.size() else null, feet, height, tint, slot.position + slot.motion_offset())
	elif index < _heroes.size() and _heroes[index] != null:
		_draw_art(_heroes[index], feet, height, tint)
	else:
		draw_circle(feet - Vector2(0, height * 0.45), height * 0.22, accent)
	if ally.downed and _overlay == null:
		var ko := slot.position + slot.motion_offset() if slot != null else feet
		draw_string(ThemeDB.fallback_font, ko - Vector2(10, 6), "KO", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, VfTheme.IVORY)

func _draw_enemy() -> void:
	var feet := _enemy_center()
	var height := _enemy_height()
	if _enemy_slot != null:
		_enemy_slot.position = feet
	_shadow(feet, height * 0.37)
	var tint := Color(0.72,0.79,0.86,0.91) if battle.break_recovery else Color.WHITE
	if battle.enemy_hp <= 0: tint.a = 0.27
	if _enemy_slot != null:
		var frames := _enemy_slot.frames()
		if frames != null and frames.visible:
			# The SpriteFrames slot is the enemy art; fit it to the live height
			# and keep the static fallback hidden so nothing double-draws.
			_enemy_slot.fit_frames(height)
			_enemy_slot.art().visible = false
		else:
			_sync_art(_enemy_slot.art(), _enemy, feet, height, tint, _enemy_slot.position + _enemy_slot.motion_offset())
	elif _enemy != null:
		_draw_art(_enemy, feet, height, tint)
	else:
		draw_circle(feet - Vector2(0,height * 0.5), height * 0.30, VfTheme.GOLD)
	if _overlay != null:
		return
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
	if _overlay != null:
		return
	var font := ThemeDB.fallback_font
	for popup in _popups:
		var alpha := clampf(float(popup["life"]) / 0.8, 0.0, 1.0)
		var color: Color = popup["color"]
		var pos := Vector2(float(popup["x"]) - 32.0, maxf(float(popup["y"]), 18.0))
		draw_string_outline(font, pos, str(popup["text"]), HORIZONTAL_ALIGNMENT_CENTER, 64.0, 19, 4, Color(0.02,0.04,0.06,alpha))
		draw_string(font, pos, str(popup["text"]), HORIZONTAL_ALIGNMENT_CENTER, 64.0, 19, Color(color, alpha))

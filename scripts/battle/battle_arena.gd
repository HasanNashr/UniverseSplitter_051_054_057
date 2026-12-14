class_name BattleArena
extends Control
## Native visual battlefield, tied to live BattleState. No gameplay mutations.
##
## Port ke Rust (gdext): matematika layout/presentasi memakai VvBattleArena bila
## ekstensi dimuat; jika tidak, jatuh ke implementasi GDScript asli (_gd_ /
## _hero_height dan kawan-kawan). Node, @export, konstanta dan draw tetap di sini.
const Art = preload("res://scripts/battle/combat_art.gd")
const RustBridge = preload("res://core/rust_bridge.gd")
## Per-character battle SpriteFrames (Vol.4A), in verified ally index order
## (0 Vektor, 1 Lina, 2 Bram, 3 Sari - data/legacy/v1/party.json). Each file is
## its own resource; no character shares another's sheet.
const PARTY_BATTLE_FRAMES := [
	preload("res://resources/characters/party_vektor_battle_frames.tres"),
	preload("res://resources/characters/party_lina_battle_frames.tres"),
	preload("res://resources/characters/party_bram_battle_frames.tres"),
	preload("res://resources/characters/party_sari_battle_frames.tres"),
]
## M7.3 candidate animation preview (Vektor attack, Lina attack, Bram defeat,
## Sari cast). Loaded lazily and used only when the explicit QA switch below is
## on, so production always runs the approved resources above.
const M7_CANDIDATE_FRAME_PATHS := [
	"res://resources/characters/candidates/party_vektor_battle_frames_candidate.tres",
	"res://resources/characters/candidates/party_lina_battle_frames_candidate.tres",
	"res://resources/characters/candidates/party_bram_battle_frames_candidate.tres",
	"res://resources/characters/candidates/party_sari_battle_frames_candidate.tres",
]
## Union of pixels with alpha >= 32 across each approved idle strip, in
## source pixels relative to the actor's foot anchor. Re-measure when an
## idle strip changes. These bounds stay independent of camera/HUD transforms.
const PARTY_IDLE_SILHOUETTES := [
	Rect2(-42, -100, 75, 100), Rect2(-45, -100, 74, 100),
	Rect2(-49, -109, 96, 109), Rect2(-38, -97, 68, 97),
]
const BOSS_IDLE_SILHOUETTE := Rect2(-70, -166, 142, 162)
const BAT_IDLE_SILHOUETTE := Rect2(-44, -74, 86, 58)
const BOSS_PRESENTATION_KINDS := [4, 5, 6]
const STATIC_FOE_SILHOUETTES := [
	Rect2(-33, -61, 66, 61), Rect2(-25, -64, 50, 64),
	Rect2(-33, -53, 66, 53), Rect2(-26, -64, 52, 64),
	Rect2(-29, -64, 57, 64), Rect2(-31, -64, 62, 64),
	Rect2(-33, -64, 66, 64),
]

## Presentation layout, tunable per BattleScene in the Inspector. Defaults are
## the legacy values, so an untouched scene renders exactly as before.
@export var formation_points: Array[Vector2] = [
	Vector2(0.214, 0.94), Vector2(0.134, 0.86), Vector2(0.375, 0.96), Vector2(0.294, 0.87),
]
## Offset applied to the whole formation on wide stages: the command deck owns
## the left column there, and the extra height lets the feet sit a little
## higher. Compact keeps the base formation because the deck is below it.
@export var wide_formation_offset := Vector2(0.28, -0.04)
## Per-slot display scale so the back row reads smaller than the front row
## (perspective) instead of floating at the same size higher up the screen.
@export var formation_scale: Array[float] = [1.0, 0.86, 1.06, 0.88]
## Normalized sub-regions of the arena that each group may occupy. The
## background still fills the whole arena; only actor placement and actor
## height use these rects, so the battlefield can extend behind HUD panels
## without actors standing behind them. Full rects keep legacy behavior.
@export var party_bounds := Rect2(0.0, 0.0, 1.0, 1.0)
@export var enemy_bounds := Rect2(0.0, 0.0, 1.0, 1.0)
## Presentation-only horizontal flips. Canonical art is authored for party
## left (heroes face right) and enemies right (foes face left), so both stay
## false in the production composition; the hooks exist for alternate art.
@export var party_flip_h := false
@export var enemy_flip_h := false
@export var enemy_anchor := Vector2(0.74, 0.83)
## Compact stages stack more HUD above the field, so the foe stands lower.
@export var enemy_anchor_compact := Vector2(0.74, 0.92)
## Normalized nudge applied to the acting ally so the active member steps
## toward the foe without moving the resting formation. Zero keeps legacy.
@export var active_step := Vector2.ZERO
## Cool, slightly dim tint applied to the smaller (farther) formation slots so
## depth reads through tone as well as scale. Front-row slots stay white.
@export var back_row_tint := Color(0.80, 0.87, 0.97)
@export var hero_height_tall := 0.46
@export var hero_height_compact := 0.50
@export var hero_width_tall := 0.15
@export var hero_width_compact := 0.25
@export var hero_height_cap := 56.0
## Legacy pixel-art snapping picks whole multiples of the logical sprite size.
## Battle V2 disables it so actor height can be authored continuously instead
## of jumping from 56 to 112 to 168.
@export var integer_scale_snap := true
## Restrained HD-2D atmosphere (ground haze, edge vignette). Zero keeps the
## legacy flat presentation; Battle V2 raises it.
@export_range(0.0, 1.5) var atmosphere_strength := 0.0
## Multiplies the contact-shadow alpha. Battle V2 raises it slightly so feet
## stay anchored over busy HD-2D ground.
@export_range(0.0, 2.0) var shadow_strength := 1.0
## Vertical placement and squash of the contact-shadow ellipse. Battle V2
## pushes it slightly in front of the feet so the ground contact reads.
@export var shadow_offset := 1.0
@export var shadow_squash := 0.24
@export var shadow_radius_scale := 1.0
## Shadow footprint as a fraction of actor height (party / foe).
@export var hero_shadow_ratio := 0.29
@export var enemy_shadow_ratio := 0.37
@export var enemy_height_ratio := 0.75
@export var slime_height_ratio := 0.49
@export var enemy_width_ratio := 0.36
@export var enemy_height_cap := 72.0
## Optional per-background presentation profiles, assigned on the Arena node in
## BattleScene.tscn. When a profile matches region_index it owns actor
## placement, ground clamping and heights; the legacy exports above remain the
## fallback for a hand-built arena or a narrow portrait viewport.
@export var presentation_profiles: Array[BattlefieldProfile] = []
## Used for regions without a dedicated profile (regions 4-7 still use the
## legacy CombatArt backdrop). Keeps landscape grounding consistent instead of
## falling back to the old arena offsets.
@export var default_profile: BattlefieldProfile

var battle: BattleState
var region_index := 0
## Resolved for the bound region; null keeps the legacy composition.
var profile: BattlefieldProfile
var pulse := 0.0
var hit_flash := 0.0
var shake := 0.0
var _attack_time := 0.0
var _attack_actor := -1
var _turn_steps := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _hurt_time := 0.0
var _hurt_ally := -1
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
var _regional_light: RegionEnvironmentProfile
var _break_anim := false
## Last battle phase seen by the presentation layer (boss charge cue).
var _last_battle_phase := -1
var _enemy_frames_linked := false
## Approved battle frames, or the M7.3 candidates while the QA preview is on.
var _party_frames: Array = PARTY_BATTLE_FRAMES
## Optional authored ground-effect layer. When present it draws above the
## layered background and below the actor sprites (contact shadows, active
## ring, atmosphere); the arena falls back to drawing those itself.
var _ground_fx: BattleGroundFx
## Helper Rust VvBattleArena (null bila ekstensi tidak dimuat).
var _rust: Object = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	resized.connect(queue_redraw)
	_reduced = VfMotion.prefers_reduced_motion()
	_party_frames = _resolve_party_frames()
	_bind_art_nodes()
	set_process(true)
	_rust_helper()


func _bind_art_nodes() -> void:
	_hero_slots.clear()
	for i in 4:
		var slot := get_node_or_null("HeroArt/Hero%d" % i) as BattleActorSlot
		_hero_slots.append(slot)
		if slot != null:
			slot.set_motion_enabled(not _reduced)
			slot.start_idle(fposmod(float(i) * 0.636, 2.856), &"idle")
			var on_finished := _on_hero_frames_finished.bind(i)
			if not slot.frames_finished.is_connected(on_finished):
				slot.frames_finished.connect(on_finished)
	_enemy_slot = get_node_or_null("EnemyArt") as BattleActorSlot
	if _enemy_slot != null:
		_enemy_slot.set_motion_enabled(not _reduced)
		_enemy_slot.start_idle(0.0, &"idle_enemy")
		if not _enemy_frames_linked:
			_enemy_slot.frames_finished.connect(_on_enemy_frames_finished)
			_enemy_frames_linked = true
	_overlay = get_node_or_null("Overlay") as Control
	_layered_background = get_node_or_null("BattleBackground") as BattleBackground
	_ground_fx = get_node_or_null("GroundFx") as BattleGroundFx
	if _ground_fx != null:
		_ground_fx.arena = self


## --- Jembatan Rust (VvBattleArena) ---


func _rust_helper() -> Object:
	if _rust == null and ClassDB.class_exists("VvBattleArena"):
		_rust = ClassDB.class_call_static("VvBattleArena", "create")
		if _rust != null:
			_rust.call("sync_config", _rust_config())
			_rust.call("set_profile", profile)
			_rust.call("set_battle", battle)
	return _rust


func _sync_rust_state() -> void:
	if _rust != null:
		_rust.call("set_profile", profile)
		_rust.call("set_battle", battle)


## Salinan @export yang dibaca helper. Array bertipe dinormalkan dulu.
func _rust_config() -> Dictionary:
	return {
		"formation_points": RustBridge.plain(formation_points),
		"formation_scale": RustBridge.plain(formation_scale),
		"party_bounds": party_bounds,
		"enemy_bounds": enemy_bounds,
		"enemy_anchor": enemy_anchor,
		"enemy_anchor_compact": enemy_anchor_compact,
		"wide_formation_offset": wide_formation_offset,
		"active_step": active_step,
		"back_row_tint": back_row_tint,
		"hero_height_tall": hero_height_tall,
		"hero_height_compact": hero_height_compact,
		"hero_width_tall": hero_width_tall,
		"hero_width_compact": hero_width_compact,
		"hero_height_cap": hero_height_cap,
		"integer_scale_snap": integer_scale_snap,
		"atmosphere_strength": atmosphere_strength,
		"shadow_strength": shadow_strength,
		"shadow_offset": shadow_offset,
		"shadow_squash": shadow_squash,
		"shadow_radius_scale": shadow_radius_scale,
		"hero_shadow_ratio": hero_shadow_ratio,
		"enemy_shadow_ratio": enemy_shadow_ratio,
		"enemy_height_ratio": enemy_height_ratio,
		"slime_height_ratio": slime_height_ratio,
		"enemy_width_ratio": enemy_width_ratio,
		"enemy_height_cap": enemy_height_cap,
	}


## Public read-only views used by the overlay node.
func hero_height() -> float:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("hero_height", size)
	return _hero_height()


func hero_height_at(index: int) -> float:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("hero_height_at", index, size)
	return _hero_height_at(index)


func enemy_height() -> float:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("enemy_height", size)
	return _enemy_height()


func enemy_center() -> Vector2:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("enemy_center", size)
	return _enemy_center()


func ally_marker(index: int) -> Vector2:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("ally_marker", index, size, _turn_steps)
	return _ally_marker(index)


## Stable idle envelopes used by the contextual UI and visual smoke tests.
## Include enough room for the active step without making the deck move
## every time a different ally begins their turn.
func party_visual_bounds() -> Rect2:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("party_visual_bounds", PARTY_IDLE_SILHOUETTES, party_flip_h, size)
	return _gd_party_visual_bounds()


func hero_visual_bounds(index: int) -> Rect2:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("hero_visual_bounds", index, PARTY_IDLE_SILHOUETTES[index], party_flip_h, size)
	return _gd_hero_visual_bounds(index)


func enemy_visual_bounds() -> Rect2:
	var helper := _rust_helper()
	if helper != null:
		var kind := battle.kind if battle != null else 0
		return helper.call("enemy_visual_bounds", _enemy_slot != null, kind,
			EnemyPresentation.BOSS_KIND, EnemyPresentation.BAT_KIND,
			BOSS_IDLE_SILHOUETTE, BAT_IDLE_SILHOUETTE, STATIC_FOE_SILHOUETTES, enemy_flip_h, size)
	return _gd_enemy_visual_bounds()


func _scaled_silhouette(bounds: Rect2, feet: Vector2, factor: float, flip_h: bool) -> Rect2:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("scaled_silhouette", bounds, feet, factor, flip_h)
	return _gd_scaled_silhouette(bounds, feet, factor, flip_h)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_party_visual_bounds() -> Rect2:
	var box := _gd_hero_visual_bounds(0)
	for index in range(1, PARTY_IDLE_SILHOUETTES.size()):
		box = box.merge(_gd_hero_visual_bounds(index))
	if _gd_uses_profile():
		box = box.merge(Rect2(box.position + profile.active_step * size, box.size))
	return box


func _gd_hero_visual_bounds(index: int) -> Rect2:
	var silhouette: Rect2 = PARTY_IDLE_SILHOUETTES[index]
	return _gd_scaled_silhouette(silhouette, _gd_rest_ally_marker(index), _gd_hero_height_at(index) / 128.0, party_flip_h)


func _gd_enemy_visual_bounds() -> Rect2:
	var kind := battle.kind if battle != null else 0
	var center := _gd_enemy_center()
	var height := _gd_enemy_height()
	if _enemy_slot != null and kind == EnemyPresentation.BOSS_KIND:
		return _gd_scaled_silhouette(BOSS_IDLE_SILHOUETTE, center, height / 192.0, enemy_flip_h)
	if _enemy_slot != null and kind == EnemyPresentation.BAT_KIND:
		return _gd_scaled_silhouette(BAT_IDLE_SILHOUETTE, center, height / 96.0, enemy_flip_h)
	var silhouette: Rect2 = STATIC_FOE_SILHOUETTES[clampi(kind, 0, STATIC_FOE_SILHOUETTES.size() - 1)]
	return _gd_scaled_silhouette(silhouette, center, height / 72.0, enemy_flip_h)


func _gd_scaled_silhouette(bounds: Rect2, feet: Vector2, factor: float, flip_h: bool) -> Rect2:
	if flip_h:
		bounds.position.x = -bounds.end.x
	return Rect2(feet + bounds.position * factor, bounds.size * factor)


## Feet position including the authored idle/hit animation offset.
func hero_feet(index: int) -> Vector2:
	if index >= 0 and index < _hero_slots.size() and _hero_slots[index] != null:
		return _hero_slots[index].position + _hero_slots[index].motion_offset()
	return _ally_marker(index)


func enemy_feet() -> Vector2:
	if _enemy_slot != null:
		return _enemy_slot.position + _enemy_slot.motion_offset()
	return _enemy_center()


## Ground contact of an ally including the attack lunge and the authored
## animation's horizontal motion, used by the shadow layer so a shadow never
## detaches from its actor mid-action. Vertical bob is deliberately ignored:
## a contact shadow stays on the ground.
func hero_shadow_point(index: int) -> Vector2:
	var helper := _rust_helper()
	if helper != null:
		var motion_x := 0.0
		if index >= 0 and index < _hero_slots.size() and _hero_slots[index] != null:
			motion_x = _hero_slots[index].motion_offset().x
		return helper.call("ally_shadow_point", index, motion_x, _attack_actor, _attack_time, size)
	var feet := _ally_marker(index)
	if index >= 0 and index < _hero_slots.size() and _hero_slots[index] != null:
		feet.x += _hero_slots[index].motion_offset().x
	if index == _attack_actor and _attack_time > 0.0:
		feet.x += _lunge_offset()
	return feet


## Ground contact of the foe including its impact recoil and authored motion.
func enemy_shadow_point() -> Vector2:
	var helper := _rust_helper()
	if helper != null:
		var motion_x := _enemy_slot.motion_offset().x if _enemy_slot != null else 0.0
		return helper.call("enemy_shadow_point", motion_x, hit_flash, _reduced, size)
	var feet := _enemy_center()
	if _enemy_slot != null:
		feet.x += _enemy_slot.motion_offset().x
	feet.x += _recoil_offset()
	return feet


func effects_reduced() -> bool:
	return _reduced


func apply_reduced_motion(value: bool) -> void:
	_reduced = value or VfMotion.prefers_reduced_motion()
	for slot in _hero_slots:
		if slot != null:
			slot.set_motion_enabled(not _reduced)
	if _enemy_slot != null:
		_enemy_slot.set_motion_enabled(not _reduced)


func popups() -> Array:
	return _popups

func bind(state: BattleState) -> void:
	battle = state
	profile = _profile_for(region_index)
	_sync_rust_state()
	_regional_light = null
	if _layered_background != null and _layered_background.registered_landscape and RegionEnvironment.lighting_enabled():
		var lighting := load("res://resources/world/region_environment.tres") as RegionEnvironmentSet
		if lighting != null:
			_regional_light = lighting.profile_for(region_index)
	_backdrop = Art.backdrop(region_index)
	if _layered_background != null:
		_layered_background.configure(region_index)
	_heroes.clear()
	for i in 4:
		_heroes.append(Art.hero(i))
		_turn_steps[i] = 0.0
		if i < _hero_slots.size() and _hero_slots[i] != null:
			var slot: BattleActorSlot = _hero_slots[i]
			var equipment_id := &""
			if i < state.equipment.size():
				equipment_id = _equipment_visual_id(int(state.equipment[i]))
			if slot.has_method("set_equipment_visual_id"):
				slot.call("set_equipment_visual_id", equipment_id)
			_configure_hero_frames(slot, i)
	_attack_actor = -1
	_attack_time = 0.0
	_enemy = Art.foe(state.kind, state.phase_two)
	_last_kind = state.kind
	_last_awakened = state.phase_two
	_last_enemy_hp = state.enemy_hp
	_last_ally_hp = _ally_hp()
	_last_battle_phase = state.phase
	_configure_enemy_frames()
	queue_redraw()

func _ally_hp() -> Array:
	var out: Array = []
	if battle != null:
		for ally in battle.allies: out.append(ally.hp)
	return out

func _process(delta: float) -> void:
	# The V2 interface retunes the arena's @export values at runtime; keep the
	# Rust helper's copy of the tuning current once per frame.
	if _rust != null:
		_rust.call("sync_config", _rust_config())
	pulse += delta * 2.2
	hit_flash = maxf(0.0, hit_flash - delta * 4.0)
	shake = maxf(0.0, shake - delta * 5.0)
	_attack_time = maxf(0.0, _attack_time - delta * 2.8)
	_hurt_time = maxf(0.0, _hurt_time - delta * 3.4)
	var aged := _popup_aged(_popups, delta)
	_popups.clear()
	for entry in aged:
		_popups.append(entry)
	if battle == null:
		queue_redraw()
		return
	if _uses_profile():
		var acting := _player_actor()
		_turn_steps = _turn_step_values(_turn_steps, acting, delta, profile.turn_step_seconds)
	if battle.kind != _last_kind or battle.phase_two != _last_awakened:
		_enemy = Art.foe(battle.kind, battle.phase_two)
		_last_kind = battle.kind
		_last_awakened = battle.phase_two
		_configure_enemy_frames()
	if battle.phase != _last_battle_phase:
		if battle.phase == CombatTypes.Phase.PLAYER_PREP and battle.strike_status != CombatTypes.Status.NONE:
			_play_hero(_player_actor(), &"cast")
		elif battle.phase == CombatTypes.Phase.PLAYER_ANIM:
			var actor := battle.active_ally()
			match battle.effect:
				CombatTypes.SkillKind.GUARD:
					_play_hero(actor, &"guard")
				CombatTypes.SkillKind.HEAL:
					_play_hero(actor, &"cast")
		if battle.phase == CombatTypes.Phase.ENEMY_ANIM:
			_play_enemy_attack()
		elif battle.phase == CombatTypes.Phase.WON:
			for index in battle.allies.size():
				if not battle.allies[index].downed:
					_play_hero(index, &"victory")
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
			var attacking := _player_actor()
			if attacking >= 0:
				_attack_actor = attacking
				_attack_time = 0.0 if _reduced else 1.0
				_play_hero(attacking, &"attack")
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
			_play_hero(i, &"defeat" if battle.allies[i].downed else &"hurt")
		elif delta_hp > 0:
			_add_popup("+%d" % delta_hp, _ally_marker(i) - Vector2(0, _hero_height() * 0.75), VfTheme.TEAL)
	_last_ally_hp = hp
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
	var mapped := &"hit" if animation == &"hurt" else animation
	if slot.has_frames_animation(mapped):
		slot.set_frames(_party_frames[index], mapped)
		slot.fit_frames(_hero_height_at(index))


## Party SpriteFrames slot (Vol.4A, one resource per character). Missing or
## rejected animations simply fall back to the static CombatArt hero.
func _configure_hero_frames(slot: BattleActorSlot, index: int) -> void:
	if slot == null or index >= _party_frames.size():
		return
	if slot.set_frames(_party_frames[index], &"battle_idle"):
		slot.fit_frames(_hero_height_at(index))


## Approved frames by default. The M7.3 candidates are used only when the
## explicit QA preview switch is on; a missing candidate resource falls back
## to the approved set instead of breaking the battle.
func _resolve_party_frames() -> Array:
	if not _m7_candidate_preview_enabled():
		return PARTY_BATTLE_FRAMES
	var resolved: Array = []
	for path in M7_CANDIDATE_FRAME_PATHS:
		var frames := load(path) as SpriteFrames
		if frames == null:
			push_warning("M7 candidate preview requested but %s is missing; using approved frames." % path)
			return PARTY_BATTLE_FRAMES
		resolved.append(frames)
	print("[DEV] M7 armed battle preview ON (Vol.4A Rev3 armed, reversible; --legacy-art restores approved art)")
	return resolved


## QA-only switch for the M7.3 animation candidates. In an editor or qa_bridge
## run the armed candidates are the normal presentation; a production export
## always keeps the approved resources. --legacy-art (or VV_LEGACY_ART=1)
## restores the approved unarmed artwork explicitly. Headless runs stay on the
## approved set so automated suites are deterministic.
func _m7_candidate_preview_enabled() -> bool:
	return DevelopmentPreview.candidates_enabled()


func _legacy_art_requested() -> bool:
	return DevelopmentPreview.legacy_requested()


func _on_hero_frames_finished(animation: StringName, index: int) -> void:
	if index < 0 or index >= _hero_slots.size() or _hero_slots[index] == null:
		return
	if animation == &"victory" or animation == &"defeat":
		return
	if _hero_slots[index].has_frames_animation(&"battle_idle"):
		_hero_slots[index].set_frames(_party_frames[index], &"battle_idle")
		_hero_slots[index].fit_frames(_hero_height_at(index))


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
	var helper := _rust_helper()
	if helper != null:
		return helper.call("hero_height", size)
	if _uses_profile():
		return profile.hero_height * size.y
	var compact := size.x < 520
	var ratio := hero_height_compact if compact else hero_height_tall
	var width_ratio := hero_width_compact if compact else hero_width_tall
	var stage := _stage_size(party_bounds)
	return _pixel_height(minf(stage.y * ratio, stage.x * width_ratio), hero_height_cap)


## Height for one formation slot: the shared base times the per-slot
## perspective scale (profile-owned for a landscape battlefield).
func _hero_height_at(index: int) -> float:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("hero_height_at", index, size)
	return _gd_hero_height_at(index)


func _gd_hero_height_at(index: int) -> float:
	return _hero_height() * _slot_scale(index)


func _slot_scale(index: int) -> float:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("slot_scale", index, size)
	if _uses_profile() and index >= 0 and index < profile.party_scales.size():
		return profile.party_scales[index]
	return formation_scale[index] if index >= 0 and index < formation_scale.size() else 1.0


func _enemy_height() -> float:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("enemy_height", size)
	return _gd_enemy_height()


func _gd_enemy_height() -> float:
	if _uses_profile():
		var ratio := profile.boss_height if battle != null and battle.kind in BOSS_PRESENTATION_KINDS else profile.regular_enemy_height
		return minf(ratio * size.y, size.x * profile.enemy_width_ratio)
	var proportional := slime_height_ratio if battle != null and battle.kind == 0 else enemy_height_ratio
	var stage := _stage_size(enemy_bounds)
	return _pixel_height(minf(stage.y * proportional, stage.x * enemy_width_ratio), enemy_height_cap)


## A profile drives the composition only on landscape stages. Narrow portrait
## viewports keep the legacy stacked composition, which is deferred support.
func _uses_profile() -> bool:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("uses_profile", size)
	return _gd_uses_profile()


func _gd_uses_profile() -> bool:
	return profile != null and size.x >= 520


func _profile_for(region: int) -> BattlefieldProfile:
	for entry in presentation_profiles:
		if entry != null and entry.region_index == region:
			return entry
	return default_profile


## Region actors are allowed to occupy, in pixels. The background draws over the
## full arena; actors stay inside these safe regions.
func _region(bounds: Rect2) -> Rect2:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("region", bounds, size)
	return Rect2(bounds.position * size, bounds.size * size)


func _stage_size(bounds: Rect2) -> Vector2:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("stage_size", bounds, size)
	return bounds.size * size


func _pixel_height(target: float, logical: float) -> float:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("pixel_height", target, logical)
	if not integer_scale_snap:
		return target
	var factor := target / logical
	return floorf(factor) * logical if factor >= 2.0 else target

func _enemy_center() -> Vector2:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("enemy_center", size)
	return _gd_enemy_center()


func _gd_enemy_center() -> Vector2:
	if _uses_profile():
		return _clamp_actor(profile.enemy_anchor * size)
	var area := _region(enemy_bounds)
	return area.position + (enemy_anchor_compact if size.x < 520 else enemy_anchor) * area.size


func _ally_marker(index: int) -> Vector2:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("ally_marker", index, size, _turn_steps)
	var point := _rest_ally_marker(index)
	if _uses_profile():
		if index >= 0 and index < _turn_steps.size():
			point += profile.active_step * size * _turn_steps[index]
		return _clamp_actor(point)
	if active_step != Vector2.ZERO and battle != null and index == battle.active_ally():
		point += active_step * _stage_size(party_bounds)
	return point


func _rest_ally_marker(index: int) -> Vector2:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("rest_ally_marker", index, size)
	return _gd_rest_ally_marker(index)


func _gd_rest_ally_marker(index: int) -> Vector2:
	if _uses_profile() and not profile.party_offsets.is_empty():
		var slot := clampi(index, 0, profile.party_offsets.size() - 1)
		return _clamp_actor((profile.party_anchor + profile.party_offsets[slot]) * size)
	# Legacy 2x2 staggered formation, all feet grounded.
	if formation_points.is_empty():
		return Vector2.ZERO
	var area := _region(party_bounds)
	var point2: Vector2 = area.position + formation_points[clampi(index, 0, formation_points.size() - 1)] * area.size
	if size.x >= 520:
		point2 += wide_formation_offset * area.size
	return point2


func _player_actor() -> int:
	if battle == null:
		return -1
	match battle.phase:
		CombatTypes.Phase.MENU, CombatTypes.Phase.PLAYER_PREP, CombatTypes.Phase.PLAYER_ANIM:
			return battle.active_ally()
	return -1


func _lunge_offset() -> float:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("lunge_offset", _attack_time, size)
	var distance := profile.attack_step * size.x if _uses_profile() else 22.0
	return distance * _attack_time


func _recoil_offset() -> float:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("recoil_offset", hit_flash, _reduced)
	return 0.0 if _reduced else 7.0 * hit_flash


## Hard composition constraint: an actor's feet stay inside the profile's
## ground depth band and HUD-safe rectangle, whatever the tuning says.
func _clamp_actor(point: Vector2) -> Vector2:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("clamp_actor", point, size)
	var safe := profile.actor_safe_rect
	point.x = clampf(point.x, safe.position.x * size.x, safe.end.x * size.x)
	var top := maxf(profile.ground_depth.x, safe.position.y) * size.y
	var bottom := minf(profile.ground_depth.y, safe.end.y) * size.y
	point.y = clampf(point.y, top, bottom)
	return point

func _add_popup(text: String, at: Vector2, color: Color) -> void:
	_popups.append({"text": text, "x": at.x, "y": at.y, "life": 0.8, "color": color})

## Soft contact shadow: a wide penumbra plus a darker core right under the
## feet, squashed to the ground plane.
func _shadow(at: Vector2, radius: float, color: Color = Color(0.01, 0.03, 0.05, 0.55)) -> void:
	paint_shadow(self, at, radius, color)


## Same contact shadow, drawable on another CanvasItem (the ground-effect layer).
func paint_shadow(canvas: CanvasItem, at: Vector2, radius: float, color: Color = Color(0.01, 0.03, 0.05, 0.55)) -> void:
	var alpha := clampf(color.a * shadow_strength, 0.0, 1.0)
	var scaled_radius := radius * shadow_radius_scale
	if _regional_light != null and _regional_light.shadow_length > 0.0:
		var direction := _regional_light.shadow_direction.normalized()
		var reach := scaled_radius * _regional_light.shadow_length
		canvas.draw_set_transform(at + direction * reach, direction.angle(), Vector2(1.0, 0.23))
		canvas.draw_circle(Vector2.ZERO, scaled_radius * (0.8 + _regional_light.shadow_length), Color(color, alpha * 0.20))
	canvas.draw_set_transform(at + Vector2(0, shadow_offset), 0.0, Vector2(1.0, shadow_squash))
	var helper := _rust_helper()
	if helper != null:
		var rings: Array = helper.call("shadow_rings", radius, color)
		for ring in rings:
			canvas.draw_circle(Vector2.ZERO, ring["radius"], ring["color"])
	else:
		# Soft stacked falloff: overlapping translucent rings fade from a wide
		# penumbra to a small core instead of one opaque black disc.
		var rings := 4
		for i in rings:
			var t := float(i) / float(rings - 1)
			var ring_radius := scaled_radius * lerpf(1.1, 0.45, t)
			var ring_alpha := alpha * lerpf(0.10, 0.34, t)
			canvas.draw_circle(Vector2.ZERO, ring_radius, Color(color, ring_alpha))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_art(tex: Texture2D, feet: Vector2, height: float, tint: Color = Color.WHITE) -> void:
	if tex == null:
		return
	var helper := _rust_helper()
	if helper != null:
		var plan: Dictionary = helper.call("art_rect", Vector2(tex.get_size()), feet, height)
		draw_texture_rect(tex, Rect2(plan["origin"], plan["size"]), false, tint)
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
func _sync_art(sprite: Sprite2D, tex: Texture2D, feet: Vector2, height: float, tint: Color, base := Vector2.ZERO, flip := false) -> void:
	if tex == null:
		sprite.visible = false
		return
	var helper := _rust_helper()
	if helper != null:
		var plan: Dictionary = helper.call("sync_art", Vector2(tex.get_size()), feet, height, base, flip)
		sprite.texture = tex
		sprite.centered = false
		sprite.flip_h = flip
		sprite.position = plan["position"]
		sprite.scale = plan["scale"]
		sprite.modulate = tint
		sprite.visible = true
		return
	var scale_factor := height / maxf(float(tex.get_height()), 1.0)
	var art_size := Vector2(tex.get_size()) * scale_factor
	var anchor := (feet + Vector2(0, 2.0 * scale_factor)).round()
	var origin := (anchor - Vector2(art_size.x * 0.5, art_size.y)).round()
	var rounded := art_size.round()
	sprite.texture = tex
	sprite.centered = false
	sprite.flip_h = flip
	# A flipped Sprite2D mirrors around its origin; shift it so the visible box
	# keeps the same ground-contact centre.
	sprite.position = origin - base + Vector2(rounded.x if flip else 0.0, 0.0)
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
		draw_texture_rect_region(_backdrop, Rect2(Vector2.ZERO, size), _backdrop_crop(Vector2(_backdrop.get_size()), size))
	# Gentle environmental grade. Background remains visible and is never flashed.
	if _layered_background == null:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#07131d24"))
	if _ground_fx == null:
		_draw_atmosphere()
	if battle == null:
		for slot in _hero_slots:
			if slot != null and slot.art() != null:
				slot.art().visible = false
		if _enemy_slot != null and _enemy_slot.art() != null:
			_enemy_slot.art().visible = false
		return
	# Back to front by actual ground contact, so a staggered formation sorts
	# correctly instead of relying on a hardcoded slot order.
	var draw_order: Array = _draw_order(battle.allies.size())
	var order := 0
	for i in draw_order:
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
	# Presentation-only lunge toward the enemy: the feet marker itself moves,
	# so target markers and the active ring stay attached to the sprite.
	if index == _attack_actor and _attack_time > 0.0:
		feet.x += _lunge_offset()
	var slot := _hero_slots[index] if index < _hero_slots.size() else null
	if slot != null:
		slot.position = feet
	if _ground_fx == null:
		_shadow(feet, height * hero_shadow_ratio)
		if index == battle.active_ally() and not ally.downed:
			# Active ally indicator independent of colour: solid ground ring and triangular pointer.
			draw_set_transform(feet, 0.0, Vector2(1.0, 0.24))
			draw_arc(Vector2.ZERO, height * 0.35, 0, TAU, 32, Color("#f1e9d8"), 2.0, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var pointer := feet - Vector2(0, height * 50.0 / 56.0 + 5)
			draw_colored_polygon(PackedVector2Array([pointer + Vector2(-6,-7), pointer + Vector2(6,-7), pointer]), VfTheme.IVORY)
	var tint := _hero_tint(index, ally.downed)
	var art := slot.art() if slot != null else null
	if art != null:
		slot.modulate = tint
		var frames := slot.frames()
		if frames != null:
			frames.flip_h = party_flip_h
		if frames != null and frames.visible:
			slot.fit_frames(height)
			art.visible = false
		else:
			_sync_art(art, _heroes[index] if index < _heroes.size() else null, feet, height, Color.WHITE, slot.position + slot.motion_offset(), party_flip_h)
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
	# Recoil away from the party on impact; decays with hit_flash.
	feet.x += _recoil_offset()
	if _enemy_slot != null:
		_enemy_slot.position = feet
	if _ground_fx == null:
		_shadow(feet, height * enemy_shadow_ratio)
	var tint := _enemy_tint()
	if _enemy_slot != null:
		_enemy_slot.modulate = tint
		var frames := _enemy_slot.frames()
		if frames != null:
			frames.flip_h = enemy_flip_h
		if frames != null and frames.visible:
			# The SpriteFrames slot is the enemy art; fit it to the live height
			# and keep the static fallback hidden so nothing double-draws.
			_enemy_slot.fit_frames(height)
			_enemy_slot.art().visible = false
		else:
			_sync_art(_enemy_slot.art(), _enemy, feet, height, Color.WHITE, _enemy_slot.position + _enemy_slot.motion_offset(), enemy_flip_h)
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

## Restrained depth grading: a soft ground haze toward the front edge plus a
## light edge vignette. Vertex-colour polygons keep it band-free and cheap, and
## sprites stay crisp because nothing is blurred.
func _draw_atmosphere() -> void:
	paint_atmosphere(self)


## Drawable on any CanvasItem so the ground-effect layer can paint it above the
## authored background while the arena keeps a legacy fallback.
func paint_atmosphere(canvas: CanvasItem) -> void:
	var helper := _rust_helper()
	if helper != null:
		var bands: Array = helper.call("atmosphere_bands", size)
		for band in bands:
			canvas.draw_polygon(band["points"], band["colors"])
		return
	if atmosphere_strength <= 0.0:
		return
	var s := clampf(atmosphere_strength, 0.0, 1.5)
	var shade := profile.ground_grade if _uses_profile() else Color(0.012, 0.03, 0.045, 0.20)
	var top := size.y * (profile.ground_horizon if _uses_profile() else 0.52)
	canvas.draw_polygon(
		PackedVector2Array([Vector2(0, top), Vector2(size.x, top), Vector2(size.x, size.y), Vector2(0, size.y)]),
		PackedColorArray([Color(shade, 0.0), Color(shade, 0.0), Color(shade, shade.a * s), Color(shade, shade.a * s)]))
	var edge := Color(0.008, 0.02, 0.032, 1.0)
	var band := maxf(10.0, size.x * 0.02)
	canvas.draw_polygon(
		PackedVector2Array([Vector2(0, 0), Vector2(band, 0), Vector2(band, size.y), Vector2(0, size.y)]),
		PackedColorArray([Color(edge, 0.18 * s), Color(edge, 0.0), Color(edge, 0.0), Color(edge, 0.18 * s)]))
	canvas.draw_polygon(
		PackedVector2Array([Vector2(size.x - band, 0), Vector2(size.x, 0), Vector2(size.x, size.y), Vector2(size.x - band, size.y)]),
		PackedColorArray([Color(edge, 0.0), Color(edge, 0.18 * s), Color(edge, 0.18 * s), Color(edge, 0.0)]))


func _draw_popups() -> void:
	if _overlay != null:
		return
	var font := ThemeDB.fallback_font
	var helper := _rust_helper()
	if helper != null:
		var views: Array = helper.call("popup_views", RustBridge.plain(_popups))
		for view in views:
			draw_string_outline(font, view["position"], str(view["text"]), HORIZONTAL_ALIGNMENT_CENTER, 64.0, 19, 4, Color(0.02,0.04,0.06, view["alpha"]))
			draw_string(font, view["position"], str(view["text"]), HORIZONTAL_ALIGNMENT_CENTER, 64.0, 19, Color(view["color"], view["alpha"]))
		return
	for popup in _popups:
		var alpha := clampf(float(popup["life"]) / 0.8, 0.0, 1.0)
		var color: Color = popup["color"]
		var pos := Vector2(float(popup["x"]) - 32.0, maxf(float(popup["y"]), 18.0))
		draw_string_outline(font, pos, str(popup["text"]), HORIZONTAL_ALIGNMENT_CENTER, 64.0, 19, 4, Color(0.02,0.04,0.06,alpha))
		draw_string(font, pos, str(popup["text"]), HORIZONTAL_ALIGNMENT_CENTER, 64.0, 19, Color(color, alpha))


## --- Pembungkus tipis di atas VvBattleArena ---


func _backdrop_crop(original: Vector2, target: Vector2) -> Rect2:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("crop_backdrop", original, target)
	return _gd_backdrop_crop(original, target)


func _gd_backdrop_crop(original: Vector2, target: Vector2) -> Rect2:
	var target_ratio := target.x / target.y
	var crop := original
	if original.x / original.y > target_ratio:
		crop.x = original.y * target_ratio
	else:
		crop.y = original.x / target_ratio
	var offset := (original - crop) * Vector2(0.5, 0.66)
	return Rect2(offset, crop)


func _draw_order(count: int) -> Array:
	var markers: Array = []
	for i in count:
		markers.append(_ally_marker(i))
	var helper := _rust_helper()
	if helper != null:
		var order: Array = []
		var raw: Array = helper.call("draw_order", RustBridge.plain(markers))
		for value in raw:
			order.append(int(value))
		return order
	return _gd_draw_order(markers)


func _gd_draw_order(markers: Array) -> Array:
	var order: Array[int] = []
	for i in markers.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		var pa: Vector2 = markers[a]
		var pb: Vector2 = markers[b]
		return pa.y < pb.y if not is_equal_approx(pa.y, pb.y) else pa.x < pb.x)
	return order


func _hero_tint(index: int, downed: bool) -> Color:
	var helper := _rust_helper()
	if helper != null:
		var grade := _regional_light.battle_actor_grade if _regional_light != null else Color.WHITE
		return helper.call("hero_tint", index, downed, grade, _regional_light != null, size)
	return _gd_hero_tint(index, downed)


func _gd_hero_tint(index: int, downed: bool) -> Color:
	var tint := Color(0.44,0.44,0.50,0.76) if downed else Color.WHITE
	if not downed:
		var factor := _slot_scale(index)
		tint = Color.WHITE.lerp(back_row_tint, clampf((1.0 - factor) * 2.4, 0.0, 0.5))
	if _regional_light != null:
		tint *= _regional_light.battle_actor_grade
	return tint


func _enemy_tint() -> Color:
	var helper := _rust_helper()
	if helper != null:
		var grade := _regional_light.battle_actor_grade if _regional_light != null else Color.WHITE
		return helper.call("enemy_tint", battle.break_recovery, grade, _regional_light != null, battle.enemy_hp)
	return _gd_enemy_tint()


func _gd_enemy_tint() -> Color:
	var tint := Color(0.72,0.79,0.86,0.91) if battle.break_recovery else Color.WHITE
	if _regional_light != null:
		tint *= _regional_light.battle_actor_grade
	if battle.enemy_hp <= 0:
		tint.a = 0.27
	return tint


func _popup_aged(entries: Array, delta: float) -> Array:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("popup_step", RustBridge.plain(entries), delta, _reduced)
	return _gd_popup_aged(entries, delta)


func _gd_popup_aged(entries: Array, delta: float) -> Array:
	for popup in entries:
		popup["life"] = float(popup["life"]) - delta
		if not _reduced: popup["y"] = float(popup["y"]) - delta * 28.0
	return entries.filter(func(entry: Dictionary) -> bool: return float(entry["life"]) > 0.0)


func _turn_step_values(current: PackedFloat32Array, acting: int, delta: float, step_seconds: float) -> PackedFloat32Array:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("turn_steps", current, acting, delta, step_seconds, _reduced)
	return _gd_turn_step_values(current, acting, delta, step_seconds)


func _gd_turn_step_values(current: PackedFloat32Array, acting: int, delta: float, step_seconds: float) -> PackedFloat32Array:
	var out := current
	var step_delta := delta / maxf(step_seconds, 0.001)
	for index in out.size():
		var target := 1.0 if index == acting else 0.0
		out[index] = target if _reduced else move_toward(out[index], target, step_delta)
	return out


func _equipment_visual_id(value: int) -> StringName:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("equipment_visual_id", value)
	return StringName("equipment:%d" % value)

class_name EnemyPresentation
extends RefCounted
## Maps verified combat identities to the accepted Vol.3 SpriteFrames.
##
## `BattleState.kind` is the engine's enemy identity (0 Lumut Liar, 1 Kelelawar
## Gua, 2 Penjaga Prisma, 4 boss awakened, ...). Only the boss and the slime
## have battle-specific strips in the pack; every other kind keeps the static
## `CombatArt.foe` art as its fallback. Nothing here touches combat state.
##
## Port ke Rust (gdext): pemetaan identitas -> animasi dan pemuatan resource
## dipegang VvEnemyPresentation; konstanta dan cache `_frames` tetap di sini.
## Bila ekstensi tidak dimuat, metode jatuh ke implementasi GDScript asli
## (_gd).

const FRAMES_PATH := "res://resources/characters/enemy_frames_vol3.tres"
const LEGACY_FRAMES_PATH := "res://resources/characters/enemy_frames.tres"
const BOSS_KIND := 4
const SLIME_KIND := 0
const BAT_KIND := 1

static var _frames: SpriteFrames


static func frames() -> SpriteFrames:
	if _frames == null:
		if ClassDB.class_exists("VvEnemyPresentation"):
			_frames = ClassDB.class_call_static("VvEnemyPresentation", "load_frames", FRAMES_PATH)
		else:
			_frames = _gd_frames()
	return _frames


## Looping idle animation, or "" when this kind keeps its existing art.
## Identity is verified per kind: kind 0 is "Lumut Liar" (a moss creature), not
## the supplied slime, so the slime strip stays staged until a slime enemy
## exists. kind 1 is the cave bat, which the supplied bat sheet matches.
static func idle_animation(kind: int, _phase_two: bool) -> StringName:
	if ClassDB.class_exists("VvEnemyPresentation"):
		return ClassDB.class_call_static("VvEnemyPresentation", "idle_animation", kind, _phase_two)
	return _gd_idle_animation(kind, _phase_two)


## One-shot animation when the enemy acts (the boss strip is a charge cue).
static func attack_animation(kind: int, _phase_two: bool) -> StringName:
	if ClassDB.class_exists("VvEnemyPresentation"):
		return ClassDB.class_call_static("VvEnemyPresentation", "attack_animation", kind, _phase_two)
	return _gd_attack_animation(kind, _phase_two)


## One-shot hurt reaction, only where the pack supplies one AND the identity
## matches. The slime hurt strip is staged (no slime enemy yet).
static func hurt_animation(_kind: int) -> StringName:
	if ClassDB.class_exists("VvEnemyPresentation"):
		return ClassDB.class_call_static("VvEnemyPresentation", "hurt_animation", _kind)
	return _gd_hurt_animation(_kind)


## Legacy animation name for the original 32x32 enemy sheet.
static func legacy_animation(kind: int) -> StringName:
	if ClassDB.class_exists("VvEnemyPresentation"):
		return ClassDB.class_call_static("VvEnemyPresentation", "legacy_animation", kind)
	return _gd_legacy_animation(kind)


static func legacy_frames() -> SpriteFrames:
	if ClassDB.class_exists("VvEnemyPresentation"):
		return ClassDB.class_call_static("VvEnemyPresentation", "load_frames", LEGACY_FRAMES_PATH)
	return _gd_legacy_frames()


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


static func _gd_frames() -> SpriteFrames:
	return load(FRAMES_PATH) as SpriteFrames


static func _gd_idle_animation(kind: int, _phase_two: bool) -> StringName:
	if kind == BOSS_KIND:
		return &"boss_idle"
	if kind == BAT_KIND:
		return &"kind_1"
	return &""


static func _gd_attack_animation(kind: int, _phase_two: bool) -> StringName:
	return &"boss_attack" if kind == BOSS_KIND else &""


static func _gd_hurt_animation(_kind: int) -> StringName:
	return &""


static func _gd_legacy_animation(kind: int) -> StringName:
	return StringName("kind_%d" % posmod(kind, 4))


static func _gd_legacy_frames() -> SpriteFrames:
	return load(LEGACY_FRAMES_PATH) as SpriteFrames

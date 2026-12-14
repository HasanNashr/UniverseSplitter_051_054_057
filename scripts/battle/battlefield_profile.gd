class_name BattlefieldProfile
extends Resource
## Per-background battlefield presentation profile.
##
## Actor placement is authored against the visible ground plane of the actual
## battle artwork instead of the arena rectangle: the party cluster, the foe
## anchor, the perspective scale range and the HUD-safe rectangle all derive
## from these values. This is presentation-only - no combat state, rules,
## rewards or save data ever read it.
##
## One profile exists per battle background region and is assigned on the
## Arena node in BattleScene.tscn, so a background with a different horizon or
## ground position can be tuned in the Inspector without touching code.
##
## Port ke Rust (gdext): nilai default tiap field dipegang
## VvBattlefieldProfile dan diterapkan dari _init() bila ekstensi dimuat.
## @export tetap tinggal di sini; nilai .tres tetap otoritatif.

@export var region_index := 0
@export var region_name := ""

## Screen-normalized y where walkable ground begins in the artwork. It is
## documentation for the composition and the floor for sanity checks; the hard
## actor constraint is ground_depth.
@export_range(0.0, 1.0) var ground_horizon := 0.66
## Feet lines (back row, front row) of the visible ground plane. Every actor's
## feet are clamped into this band, so nobody can stand on sky, roofs,
## vegetation or foreground props.
@export var ground_depth := Vector2(0.78, 0.85)

## Centre of the party cluster, as a screen-normalized feet position. The
## party always stays on the LEFT; canonical hero art faces right.
@export var party_anchor := Vector2(0.278, 0.8125)
## Per-ally offsets from party_anchor in ally index order
## (0 Vektor, 1 Lina, 2 Bram, 3 Sari). A compact staggered 2x2 cluster: the
## vertical spread stays inside ground_depth and is never a long diagonal,
## and the diagonal row offset keeps every silhouette readable.
@export var party_offsets: Array[Vector2] = [
	Vector2(-0.046, 0.028), Vector2(-0.141, -0.030),
	Vector2(0.144, 0.038), Vector2(0.049, -0.016),
]
## Perspective scale per ally. Back-row allies are slightly smaller and
## front-row allies slightly larger; the range is deliberately narrow so
## apparent character size stays consistent.
@export var party_scales: Array[float] = [1.0, 0.90, 1.04, 0.92]

## Foe feet anchor, screen-normalized. The foe always stays on the RIGHT;
## canonical foe art faces left.
@export var enemy_anchor := Vector2(0.72, 0.82)

## Actor heights as a fraction of the arena height.
@export var hero_height := 0.219
@export var boss_height := 0.39
@export var regular_enemy_height := 0.24
## Foe width budget as a fraction of arena width, so an oversized boss can
## never swallow the interface. It only binds on very narrow stages.
@export var enemy_width_ratio := 0.24

## Normalized rectangle actors must stay inside (HUD-safe). The interface's
## panels live outside it.
@export var actor_safe_rect := Rect2(0.06, 0.02, 0.84, 0.92)
## Camera zoom pivot in arena-normalized coordinates: the battle line rather
## than the geometric centre, so cinematic punches keep actors framed.
@export var camera_pivot := Vector2(0.50, 0.77)
## Normalized step toward the foe for the acting ally. It returns to zero when
## the next actor takes its turn.
@export var active_step := Vector2(0.011, 0.0)
## Fraction of arena width traveled for the landing beat. The same offset
## anchors the visible actor, contact shadow and projected target marker.
@export var attack_step := 0.019
@export_range(0.0, 0.5) var turn_step_seconds := 0.15
## Foreground grade starts at the ground band. Region presets can use a
## warmer or cooler tone without grading the actors or independent HUD.
@export var ground_grade := Color(0.014, 0.04, 0.06, 0.14)


func _init() -> void:
	if not ClassDB.class_exists("VvBattlefieldProfile"):
		return
	var raw: Variant = ClassDB.class_call_static("VvBattlefieldProfile", "defaults")
	if not raw is Dictionary:
		return
	var values: Dictionary = raw
	region_index = int(values.get("region_index", region_index))
	region_name = str(values.get("region_name", region_name))
	ground_horizon = float(values.get("ground_horizon", ground_horizon))
	ground_depth = values.get("ground_depth", ground_depth)
	party_anchor = values.get("party_anchor", party_anchor)
	party_offsets.assign(values.get("party_offsets", party_offsets))
	party_scales.assign(values.get("party_scales", party_scales))
	enemy_anchor = values.get("enemy_anchor", enemy_anchor)
	hero_height = float(values.get("hero_height", hero_height))
	boss_height = float(values.get("boss_height", boss_height))
	regular_enemy_height = float(values.get("regular_enemy_height", regular_enemy_height))
	enemy_width_ratio = float(values.get("enemy_width_ratio", enemy_width_ratio))
	actor_safe_rect = values.get("actor_safe_rect", actor_safe_rect)
	camera_pivot = values.get("camera_pivot", camera_pivot)
	active_step = values.get("active_step", active_step)
	attack_step = float(values.get("attack_step", attack_step))
	turn_step_seconds = float(values.get("turn_step_seconds", turn_step_seconds))
	ground_grade = values.get("ground_grade", ground_grade)

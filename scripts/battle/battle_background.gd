class_name BattleBackground
extends Control
## Editable three-layer battle background.
##
## Far / Middle / Near are plain TextureRect layers (480x320 artwork each when
## the external art arrives) that the script offsets at different rates for
## parallax. Until the art exists the Far layer falls back to the existing
## CombatArt backdrop, so the battle keeps its current look. Nothing here
## touches combat state.
##
## Editor-first: textures, parallax factors, grade colour and particle preset
## are exported properties; the scene tree owns the structure.

const Art = preload("res://scripts/battle/combat_art.gd")

@export var far_parallax := 0.15
@export var middle_parallax := 0.35
@export var near_parallax := 0.6
## Gentle idle drift in pixels (skipped under reduced motion).
@export var drift_strength := 1.5
@export var drift_speed := 0.35
## Region grade painted over the layers (alpha 0 disables it).
@export var grade_color := Color(0.04, 0.09, 0.12, 0.18)
## Optional ambient particle preset name; empty disables particles.
@export var particle_preset := ""

var region_index := 0
var _reduced := false
var _time := 0.0
var _offset := Vector2.ZERO

@onready var far := get_node_or_null("Far") as TextureRect
@onready var middle := get_node_or_null("Middle") as TextureRect
@onready var near := get_node_or_null("Near") as TextureRect
@onready var grade := get_node_or_null("Grade") as ColorRect
@onready var particles := get_node_or_null("Particles") as Node2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reduced = VfMotion.prefers_reduced_motion()
	set_process(true)


## Called by BattleArena when a battle binds.
func configure(region: int) -> void:
	region_index = region
	var backdrop := Art.backdrop(region)
	if far != null and far.texture == null:
		# Existing backdrop as the fallback far layer until external art lands.
		far.texture = backdrop
	if grade != null:
		grade.color = grade_color
	_apply_offset()


func set_view_offset(offset: Vector2) -> void:
	_offset = offset
	_apply_offset()


func _apply_offset() -> void:
	if far != null:
		far.position = -_offset * far_parallax
	if middle != null:
		middle.position = -_offset * middle_parallax
	if near != null:
		near.position = -_offset * near_parallax


func _process(delta: float) -> void:
	if _reduced:
		return
	_time += delta
	var drift := Vector2(sin(_time * drift_speed) * drift_strength, cos(_time * drift_speed * 0.7) * drift_strength * 0.4)
	set_view_offset(drift)

class_name BattleBackgroundPreset
extends Resource
## One region's three-layer battle background.
##
## Authored as a .tres so the layers, parallax and grade stay editable in the
## Godot Inspector; BattleBackground picks the preset by the verified region
## index (0 Kampung, 1 Hutan, 2 Danau, 3 Gua, ...).

## Verified region identifier (map index from data/legacy/v1/maps.json).
@export var region_index := 0
@export var region_name := ""
@export var far: Texture2D
@export var middle: Texture2D
@export var near: Texture2D
## A complete approved illustration for landscape when the source layers
## have incompatible silhouettes or perspective.
@export var landscape_plate: Texture2D
## Reversible old-art override: false restores the far/middle/near layers
## while the plate stays assigned.
@export var landscape_plate_enabled := true
## Development candidate gate: true keeps the plate in editor F5 and qa_bridge
## runs only (DevelopmentPreview), so a not-yet-approved plate never changes
## production exports or headless suites. Promote by setting it to false after
## approval. The old layers stay the fallback either way.
@export var landscape_plate_development_only := false
@export var landscape_middle_material: Material
@export_range(0.0, 1.0) var landscape_crop_y := 0.5
@export var horizon_haze := Color.TRANSPARENT
@export var far_parallax := 0.0
@export var middle_parallax := 0.02
@export var near_parallax := 0.04
## Painted over the layers; alpha 0 disables.
@export var grade_color := Color(0.04, 0.09, 0.12, 0.18)
## Ambient particle preset for the arena (see AmbientParticles), "" = none.
@export var particle_preset := ""


## Port ke Rust (gdext): helper privat di bawah memakai
## VvBattleBackgroundPreset bila ekstensi dimuat; jika tidak, jatuh ke
## implementasi GDScript asli (_gd_). @export tetap menjadi permukaan authoring.


## Snapshot polos untuk perencana latar Rust (texture/material tetap Variant).
func _snapshot() -> Dictionary:
	if ClassDB.class_exists("VvBattleBackgroundPreset"):
		return ClassDB.class_call_static("VvBattleBackgroundPreset", "snapshot_of", self)
	return _gd_snapshot()


func _matches_region(region: int) -> bool:
	if ClassDB.class_exists("VvBattleBackgroundPreset"):
		return ClassDB.class_call_static("VvBattleBackgroundPreset", "matches_region", self, region)
	return _gd_matches_region(region)


func _plate_allowed(development_enabled: bool) -> bool:
	if ClassDB.class_exists("VvBattleBackgroundPreset"):
		return ClassDB.class_call_static("VvBattleBackgroundPreset", "plate_allowed", self, development_enabled)
	return _gd_plate_allowed(development_enabled)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_snapshot() -> Dictionary:
	return {
		"region_index": region_index,
		"region_name": region_name,
		"far": far,
		"middle": middle,
		"near": near,
		"landscape_plate": landscape_plate,
		"landscape_plate_enabled": landscape_plate_enabled,
		"landscape_plate_development_only": landscape_plate_development_only,
		"landscape_middle_material": landscape_middle_material,
		"landscape_crop_y": landscape_crop_y,
		"horizon_haze": horizon_haze,
		"far_parallax": far_parallax,
		"middle_parallax": middle_parallax,
		"near_parallax": near_parallax,
		"grade_color": grade_color,
		"particle_preset": particle_preset,
	}


func _gd_matches_region(region: int) -> bool:
	return region_index == region


func _gd_plate_allowed(development_enabled: bool) -> bool:
	if not landscape_plate_enabled:
		return false
	return not landscape_plate_development_only or development_enabled

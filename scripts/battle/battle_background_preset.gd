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

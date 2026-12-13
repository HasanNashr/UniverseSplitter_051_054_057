class_name RegionEnvironmentProfile
extends Resource
## One region's living-world presentation, editable in the Inspector.
##
## RegionEnvironment reads these per map index and builds only what the
## profile asks for: an ambient particle layer, water shimmer on the existing
## Water tile layer, a subtle ambient colour, and optional warm/crystal glows.
## Nothing here touches collision, entities or gameplay state.

## Map index this profile belongs to (0..7, see data/legacy/v1/maps.json).
@export_range(0, 7, 1) var map_index := 0
## Human-readable region name, for the Inspector and debug output.
@export var region_name := "Kampung Vektor"
## Atmosphere family, matching the Atmosphere shader presets.
@export_enum("village", "forest", "lake", "cave", "ruins", "tower", "market", "harbor")
var region_kind := "village"
## Ambient particle preset (see AmbientParticles).
@export_enum("dust", "leaves", "fireflies", "mixed", "pollen", "spores", "embers", "petals")
var particle_preset := "leaves"
## Density multiplier is not used to change counts per particle; the tier
## already bounds them. 0 disables the ambient layer for this region.
@export_range(0.0, 1.0, 0.05) var particle_strength := 1.0
## Apply the animated water shader to the region's Water tile layer.
@export var water_shimmer := false
## Multiplied over the whole field. Keep close to white: this is atmosphere,
## not a lighting rewrite.
@export var ambient_color := Color(1, 1, 1, 1)
## Optional authored glow points in world pixels (warm lamps, crystals...).
@export var glow_points: Array[Vector2] = []
@export var glow_color := Color(1.0, 0.82, 0.45)
@export_range(8.0, 96.0, 1.0) var glow_radius := 30.0
## Optional chimney/source smoke points in world pixels.
@export var smoke_points: Array[Vector2] = []

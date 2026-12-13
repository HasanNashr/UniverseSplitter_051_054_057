class_name FootstepSurfaceSet
extends Resource
## Editable terrain-to-footstep mapping for the field.
##
## WorldProof looks up the tile under the player and asks this resource for the
## matching surface. Missing tiles fall back to `default_surface`, so a new tile
## id never silences footsteps. See resources/world/footsteps.tres.

@export var surfaces: Array[FootstepSurface] = []
@export var default_surface := "dirt"


## First matching profile wins; entries are ordered from specific to generic.
func find(tile_id: int) -> FootstepSurface:
	for surface in surfaces:
		if surface != null and surface.matches(tile_id):
			return surface
	return fallback()


func fallback() -> FootstepSurface:
	for surface in surfaces:
		if surface != null and surface.surface_name == default_surface:
			return surface
	if not surfaces.is_empty() and surfaces[0] != null:
		return surfaces[0]
	return FootstepSurface.new()


func surface_name(tile_id: int) -> String:
	return find(tile_id).surface_name

class_name FootstepSurfaceSet
extends Resource
## Editable terrain-to-footstep mapping for the field.
##
## WorldProof looks up the tile under the player and asks this resource for the
## matching surface. Missing tiles fall back to `default_surface`, so a new tile
## id never silences footsteps. See resources/world/footsteps.tres.
##
## Port ke Rust (gdext): urutan pencarian/fallback diputuskan VvFootstepSurfaceSet
## bila ekstensi dimuat; jika tidak, metode jatuh ke implementasi GDScript asli
## (_gd_). @export dan resource FootstepSurface tetap hidup di sini.

const RustBridge = preload("res://core/rust_bridge.gd")

@export var surfaces: Array[FootstepSurface] = []
@export var default_surface := "dirt"


## First matching profile wins; entries are ordered from specific to generic.
func find(tile_id: int) -> FootstepSurface:
	if ClassDB.class_exists("VvFootstepSurfaceSet"):
		var index: int = ClassDB.class_call_static("VvFootstepSurfaceSet", "find_index", _surface_tile_ids(), tile_id)
		if index < 0:
			index = ClassDB.class_call_static("VvFootstepSurfaceSet", "fallback_index", _surface_names(), default_surface)
		if index >= 0:
			return surfaces[index]
		return FootstepSurface.new()
	return _gd_find(tile_id)


func fallback() -> FootstepSurface:
	if ClassDB.class_exists("VvFootstepSurfaceSet"):
		var index: int = ClassDB.class_call_static("VvFootstepSurfaceSet", "fallback_index", _surface_names(), default_surface)
		if index >= 0:
			return surfaces[index]
		return FootstepSurface.new()
	return _gd_fallback()


func surface_name(tile_id: int) -> String:
	if ClassDB.class_exists("VvFootstepSurfaceSet"):
		return ClassDB.class_call_static("VvFootstepSurfaceSet", "surface_name",
			_surface_tile_ids(), _surface_names(), default_surface, tile_id, FootstepSurface.new().surface_name)
	return _gd_surface_name(tile_id)


## Plain per-surface tile ids (null for empty slots), normalized for gdext.
func _surface_tile_ids() -> Array:
	var out: Array = []
	for surface in surfaces:
		out.append(RustBridge.plain(surface.tile_ids) if surface != null else null)
	return out


## Per-surface names (null for empty slots), parallel to `surfaces`.
func _surface_names() -> Array:
	var out: Array = []
	for surface in surfaces:
		out.append(surface.surface_name if surface != null else null)
	return out


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_find(tile_id: int) -> FootstepSurface:
	for surface in surfaces:
		if surface != null and surface.matches(tile_id):
			return surface
	return _gd_fallback()


func _gd_fallback() -> FootstepSurface:
	for surface in surfaces:
		if surface != null and surface.surface_name == default_surface:
			return surface
	if not surfaces.is_empty() and surfaces[0] != null:
		return surfaces[0]
	return FootstepSurface.new()


func _gd_surface_name(tile_id: int) -> String:
	return _gd_find(tile_id).surface_name

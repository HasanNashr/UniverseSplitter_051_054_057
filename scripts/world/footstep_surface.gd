class_name FootstepSurface
extends Resource
## One footstep "surface" profile: which tiles sound like it, and how it feels.
##
## Values are tuning, not gameplay: they only choose the pitch, volume and
## cadence of the existing footstep sample. Movement speed stays authoritative
## in GameTuning/PlayerMover.
##
## Port ke Rust (gdext): matches/step_pitch/step_interval dihitung
## VvFootstepSurface bila ekstensi dimuat; jika tidak, metode jatuh ke
## implementasi GDScript asli (_gd_). @export tetap hidup di sini.

const RustBridge = preload("res://core/rust_bridge.gd")

## Display name used by tests and the debug HUD.
@export var surface_name := "dirt"
## Legacy tile ids (data/legacy/v1/maps.json) that use this profile.
@export var tile_ids: Array[int] = []
## Base playback pitch for a walk step.
@export_range(0.5, 2.0, 0.01) var pitch := 1.0
## Random pitch spread so repeated steps never sound mechanical.
@export_range(0.0, 0.2, 0.005) var pitch_jitter := 0.03
## Added to the shared SFX bus volume for a walk step.
@export_range(-30.0, 0.0, 0.5) var volume_db := -13.0
## Seconds between walk steps.
@export_range(0.1, 0.6, 0.01) var walk_interval := 0.31
## Seconds between sprint steps.
@export_range(0.08, 0.4, 0.01) var sprint_interval := 0.21
## Extra pitch while sprinting (a faster, lighter step).
@export_range(0.5, 2.0, 0.01) var sprint_pitch := 1.12


func matches(tile_id: int) -> bool:
	if ClassDB.class_exists("VvFootstepSurface"):
		return ClassDB.class_call_static("VvFootstepSurface", "matches", RustBridge.plain(tile_ids), tile_id)
	return _gd_matches(tile_id)


func step_pitch(sprinting: bool, jitter: float) -> float:
	if ClassDB.class_exists("VvFootstepSurface"):
		return ClassDB.class_call_static("VvFootstepSurface", "step_pitch", pitch, sprint_pitch, sprinting, jitter)
	return _gd_step_pitch(sprinting, jitter)


func step_interval(sprinting: bool) -> float:
	if ClassDB.class_exists("VvFootstepSurface"):
		return ClassDB.class_call_static("VvFootstepSurface", "step_interval", walk_interval, sprint_interval, sprinting)
	return _gd_step_interval(sprinting)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_matches(tile_id: int) -> bool:
	return tile_ids.has(tile_id)


func _gd_step_pitch(sprinting: bool, jitter: float) -> float:
	return maxf(0.25, (pitch * (sprint_pitch if sprinting else 1.0)) + jitter)


func _gd_step_interval(sprinting: bool) -> float:
	return sprint_interval if sprinting else walk_interval

class_name WorldAtmospherePresets
extends Resource
## Editable HD-2D atmosphere look for the world field.
##
## WorldView applies these values to the Atmosphere shader. Editing this
## resource in the Inspector changes the mood without touching code; the
## defaults are exactly the values the view used to hardcode.
##
## Port ke Rust (gdext): pencarian tint per region dihitung
## VvWorldAtmospherePresets bila ekstensi dimuat; @export dan .tres tetap di
## sini. Tanpa ekstensi, metode jatuh ke implementasi GDScript asli (_gd).

const RustBridge = preload("res://core/rust_bridge.gd")

## One top tint per region (map index 0..7).
@export var region_top_tints: Array[Color] = [
	Color("#c7d7a2"), Color("#79b994"), Color("#74c6db"), Color("#6b69bf"),
	Color("#bcac91"), Color("#d0ac6b"), Color("#d8b889"), Color("#60a7b9"),
]
@export var bottom_tint := Color("#122b36")
@export var tint_strength := 0.055
@export var vignette_strength := 0.28
@export var dither_strength := 0.0


func top_tint(map_index: int) -> Color:
	if ClassDB.class_exists("VvWorldAtmospherePresets"):
		return ClassDB.class_call_static("VvWorldAtmospherePresets", "top_tint", RustBridge.plain(region_top_tints), map_index)
	return _gd_top_tint(map_index)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_top_tint(map_index: int) -> Color:
	if region_top_tints.is_empty():
		return Color.WHITE
	return region_top_tints[clampi(map_index, 0, region_top_tints.size() - 1)]

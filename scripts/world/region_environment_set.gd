class_name RegionEnvironmentSet
extends Resource
## Ordered per-region living-world profiles, one per map index.
##
## Kept as a single editable resource so the whole regional mood can be
## reviewed in one Inspector (resources/world/region_environment.tres).
##
## Port ke Rust (gdext): aturan pencarian profil dihitung VvRegionEnvironmentSet
## bila ekstensi dimuat; @export dan .tres tetap di sini. Tanpa ekstensi,
## metode jatuh ke implementasi GDScript asli (_gd).

const RustBridge = preload("res://core/rust_bridge.gd")

@export var profiles: Array[RegionEnvironmentProfile] = []


func profile_for(map_index: int) -> RegionEnvironmentProfile:
	if ClassDB.class_exists("VvRegionEnvironmentSet"):
		return ClassDB.class_call_static("VvRegionEnvironmentSet", "profile_for", RustBridge.plain(profiles), map_index) as RegionEnvironmentProfile
	return _gd_profile_for(map_index)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_profile_for(map_index: int) -> RegionEnvironmentProfile:
	for profile in profiles:
		if profile != null and profile.map_index == map_index:
			return profile
	return null

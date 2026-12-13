class_name RegionEnvironmentSet
extends Resource
## Ordered per-region living-world profiles, one per map index.
##
## Kept as a single editable resource so the whole regional mood can be
## reviewed in one Inspector (resources/world/region_environment.tres).

@export var profiles: Array[RegionEnvironmentProfile] = []


func profile_for(map_index: int) -> RegionEnvironmentProfile:
	for profile in profiles:
		if profile != null and profile.map_index == map_index:
			return profile
	return null

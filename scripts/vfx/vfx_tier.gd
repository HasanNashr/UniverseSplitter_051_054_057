class_name VfxTier
extends RefCounted
## Quality tiers and per-tier budgets for the Phase 11 HD-2D visual kit.
##
## Budgets follow docs/migration/HD2D_RENDERING_SPECIFICATION.md
## ("Web budgets and fallbacks"): Low Web/mobile gets a handful of ambient
## particles and no dynamic lights, Medium desktop 1-2 localized lights, and
## High is opt-in only after Web validation. Nothing here changes gameplay.

enum Tier { LOW, MEDIUM, HIGH }

const TIER_NAMES: Array[String] = ["low", "medium", "high"]

const BUDGETS := {
	Tier.LOW: {
		"ambient_particles": 12,
		"crystal_lights": 1,
		"contact_shadows": 8,
		"point_lights": 0,
		"water_layers": 1,
		"atmosphere": true,
		"parallax": false,
		"canopy_fade": false,
	},
	Tier.MEDIUM: {
		"ambient_particles": 24,
		"crystal_lights": 2,
		"contact_shadows": 16,
		"point_lights": 1,
		"water_layers": 2,
		"atmosphere": true,
		"parallax": true,
		"canopy_fade": true,
	},
	Tier.HIGH: {
		"ambient_particles": 36,
		"crystal_lights": 3,
		"contact_shadows": 24,
		"point_lights": 2,
		"water_layers": 3,
		"atmosphere": true,
		"parallax": true,
		"canopy_fade": true,
	},
}

## Per-preset particle counts. Mixed sums to the ambient budget of each tier:
## low 12, medium 24, high 36.
const PARTICLE_COUNTS := {
	"dust": [6, 12, 18],
	"leaves": [3, 6, 8],
	"fireflies": [3, 6, 10],
	"pollen": [4, 8, 12],
	"spores": [3, 6, 9],
	"embers": [2, 5, 8],
	"petals": [3, 5, 8],
}


static func budget(tier: int) -> Dictionary:
	return BUDGETS.get(clampi(tier, 0, 2), BUDGETS[Tier.MEDIUM]).duplicate()


static func tier_name(tier: int) -> String:
	return TIER_NAMES[clampi(tier, 0, 2)]


static func tier_from_string(value: String) -> int:
	var index := TIER_NAMES.find(value.to_lower())
	return index if index >= 0 else Tier.MEDIUM


## Runtime default. Mobile Web starts Low; desktop Web Medium; native High.
static func current_tier() -> int:
	if OS.has_feature("mobile"):
		return Tier.LOW
	if OS.has_feature("web"):
		return Tier.MEDIUM
	return Tier.HIGH


static func particle_count(preset: String, tier: int) -> int:
	var row: Array = PARTICLE_COUNTS.get(preset, [0, 0, 0])
	return int(row[clampi(tier, 0, 2)])


## Rough draw-call estimate for docs/profiling: one quad per water layer,
## shadow, glow and particle layer, plus one atmosphere quad.
static func estimated_draw_calls(tier: int) -> int:
	var b := budget(tier)
	return 1 + int(b["water_layers"]) + int(b["contact_shadows"]) \
		+ int(b["crystal_lights"]) * 2 + 3 + 1

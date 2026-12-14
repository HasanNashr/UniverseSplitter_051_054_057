use godot::classes::Os;
use godot::prelude::*;

/// Pure tier and budget queries behind VfxTier.
///
/// VfxTier stays a GDScript RefCounted: it owns the `Tier` enum and the public
/// tables (TIER_NAMES, BUDGETS, PARTICLE_COUNTS). This helper mirrors those
/// tables privately and answers the queries, so the documented numbers keep a
/// single public source of truth in GDScript while the lookup logic runs in
/// Rust. Nothing here changes gameplay.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfxTier {
    base: Base<RefCounted>,
}

// Private mirrors of the GDScript constants (never exported by name).
const TIER_NAMES: [&str; 3] = ["low", "medium", "high"];
const PRESETS: [&str; 7] = [
    "dust", "leaves", "fireflies", "pollen", "spores", "embers", "petals",
];
const PARTICLE_COUNTS: [[i64; 3]; 7] = [
    [6, 12, 18],
    [3, 6, 8],
    [3, 6, 10],
    [4, 8, 12],
    [3, 6, 9],
    [2, 5, 8],
    [3, 5, 8],
];

fn clamp_tier(tier: i64) -> usize {
    tier.clamp(0, 2) as usize
}

/// ambient_particles, crystal_lights, contact_shadows, point_lights, water_layers.
fn budget_values(tier: i64) -> [i64; 5] {
    match clamp_tier(tier) {
        0 => [12, 1, 8, 0, 1],
        2 => [36, 3, 24, 2, 3],
        _ => [24, 2, 16, 1, 2],
    }
}

fn budget_dict(tier: i64) -> Dictionary<Variant, Variant> {
    let values = budget_values(tier);
    let low = clamp_tier(tier) == 0;
    let mut out = Dictionary::<Variant, Variant>::new();
    out.insert("ambient_particles", &values[0].to_variant());
    out.insert("crystal_lights", &values[1].to_variant());
    out.insert("contact_shadows", &values[2].to_variant());
    out.insert("point_lights", &values[3].to_variant());
    out.insert("water_layers", &values[4].to_variant());
    out.insert("atmosphere", &true.to_variant());
    out.insert("parallax", &(!low).to_variant());
    out.insert("canopy_fade", &(!low).to_variant());
    out
}

#[godot_api]
impl VvVfxTier {
    #[func]
    fn budget(tier: i64) -> Dictionary<Variant, Variant> {
        budget_dict(tier)
    }

    #[func]
    fn tier_name(tier: i64) -> GString {
        GString::from(TIER_NAMES[clamp_tier(tier)])
    }

    #[func]
    pub(crate) fn tier_from_string(value: GString) -> i64 {
        let lower = value.to_string().to_lowercase();
        TIER_NAMES
            .iter()
            .position(|name| *name == lower)
            .map(|index| index as i64)
            .unwrap_or(1)
    }

    /// Runtime default. Mobile Web starts Low; desktop Web Medium; native High.
    #[func]
    fn current_tier() -> i64 {
        let os = Os::singleton();
        if os.has_feature("mobile") {
            return 0;
        }
        if os.has_feature("web") {
            return 1;
        }
        2
    }

    #[func]
    fn particle_count(preset: GString, tier: i64) -> i64 {
        let name = preset.to_string();
        let row = PRESETS
            .iter()
            .position(|entry| *entry == name)
            .map(|index| PARTICLE_COUNTS[index])
            .unwrap_or([0, 0, 0]);
        row[clamp_tier(tier)]
    }

    /// One quad per water layer, shadow, glow and particle layer, plus one
    /// atmosphere quad.
    #[func]
    fn estimated_draw_calls(tier: i64) -> i64 {
        let values = budget_values(tier);
        1 + values[4] + values[2] + values[1] * 2 + 3 + 1
    }
}

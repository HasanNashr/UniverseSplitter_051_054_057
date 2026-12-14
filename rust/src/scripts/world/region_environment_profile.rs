use godot::prelude::*;

/// Port of `scripts/world/region_environment_profile.gd`: one region's
/// living-world presentation, editable in the Inspector.
///
/// Every `@export` stays in the GDScript file and the `.tres` values remain
/// authoritative; this helper holds the default field values that `_init()`
/// applies when the extension is loaded (same mirror pattern as
/// `battlefield_profile`).
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRegionEnvironmentProfile {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvRegionEnvironmentProfile {
    /// Default value of every `@export` field, in Inspector order.
    #[func]
    fn defaults() -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("map_index", &0_i64.to_variant());
        out.insert("region_name", &GString::from("Kampung Vektor").to_variant());
        out.insert("region_kind", &GString::from("village").to_variant());
        out.insert("particle_preset", &GString::from("leaves").to_variant());
        out.insert("particle_strength", &1.0_f64.to_variant());
        out.insert("water_shimmer", &false.to_variant());
        out.insert(
            "ambient_color",
            &Color::from_rgba(1.0, 1.0, 1.0, 1.0).to_variant(),
        );
        out.insert("glow_points", &Array::<Variant>::new().to_variant());
        out.insert(
            "glow_color",
            &Color::from_rgba(1.0, 0.82, 0.45, 1.0).to_variant(),
        );
        out.insert("glow_radius", &30.0_f64.to_variant());
        out.insert("smoke_points", &Array::<Variant>::new().to_variant());
        out.insert("lighting_ambient_color", &Color::WHITE.to_variant());
        out.insert(
            "directional_color",
            &Color::from_rgba(1.0, 0.93, 0.76, 1.0).to_variant(),
        );
        out.insert("directional_energy", &0.10_f64.to_variant());
        out.insert(
            "shadow_direction",
            &Vector2::new(0.83, 0.55).to_variant(),
        );
        out.insert("shadow_length", &0.47_f64.to_variant());
        out.insert("local_light_energy", &0.60_f64.to_variant());
        out.insert(
            "lighting_glow_points",
            &Array::<Variant>::new().to_variant(),
        );
        out.insert(
            "fog_color",
            &Color::from_rgba(0.79, 0.85, 0.74, 1.0).to_variant(),
        );
        out.insert("fog_density", &0.08_f64.to_variant());
        out.insert("shaft_strength", &0.0_f64.to_variant());
        out.insert(
            "water_highlight",
            &Color::from_rgba(0.63, 0.87, 0.87, 1.0).to_variant(),
        );
        out.insert("water_reflection", &0.12_f64.to_variant());
        out.insert("battle_actor_grade", &Color::WHITE.to_variant());
        out
    }
}

use godot::prelude::*;

/// Port of `scripts/battle/battlefield_profile.gd`.
///
/// Per-background battlefield presentation profile. The Resource keeps every
/// `@export` (they are the editable contract) and the `.tres` values stay
/// authoritative; this helper owns the default field values so they have one
/// source, and the shim applies them from `_init()` when the extension is
/// loaded.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBattlefieldProfile {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvBattlefieldProfile {
    /// Default values of every exported field, in declaration order.
    #[func]
    fn defaults() -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("region_index", &0i64.to_variant());
        out.insert("region_name", &GString::from("").to_variant());
        out.insert("ground_horizon", &(0.66f64).to_variant());
        out.insert(
            "ground_depth",
            &Vector2::new(0.78, 0.85).to_variant(),
        );
        out.insert(
            "party_anchor",
            &Vector2::new(0.278, 0.8125).to_variant(),
        );
        let offsets: Array<Variant> = [
            Vector2::new(-0.046, 0.028),
            Vector2::new(-0.141, -0.030),
            Vector2::new(0.144, 0.038),
            Vector2::new(0.049, -0.016),
        ]
        .iter()
        .map(|value| value.to_variant())
        .collect();
        out.insert("party_offsets", &offsets.to_variant());
        let scales: Array<Variant> = [1.0f64, 0.90, 1.04, 0.92]
            .iter()
            .map(|value| value.to_variant())
            .collect();
        out.insert("party_scales", &scales.to_variant());
        out.insert("enemy_anchor", &Vector2::new(0.72, 0.82).to_variant());
        out.insert("hero_height", &(0.219f64).to_variant());
        out.insert("boss_height", &(0.39f64).to_variant());
        out.insert("regular_enemy_height", &(0.24f64).to_variant());
        out.insert("enemy_width_ratio", &(0.24f64).to_variant());
        out.insert(
            "actor_safe_rect",
            &Rect2::new(Vector2::new(0.06, 0.02), Vector2::new(0.84, 0.92)).to_variant(),
        );
        out.insert("camera_pivot", &Vector2::new(0.50, 0.77).to_variant());
        out.insert("active_step", &Vector2::new(0.011, 0.0).to_variant());
        out.insert("attack_step", &(0.019f64).to_variant());
        out.insert("turn_step_seconds", &(0.15f64).to_variant());
        out.insert(
            "ground_grade",
            &Color::from_rgba(0.014, 0.04, 0.06, 0.14).to_variant(),
        );
        out
    }
}

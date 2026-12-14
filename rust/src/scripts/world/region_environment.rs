use godot::prelude::*;

/// Port of `scripts/world/region_environment.gd`: resource-driven living-world
/// presentation for the field.
///
/// The node stays a Node2D and keeps every scene object (ambient particles,
/// crystal glows, smoke, water material, lighting). This helper owns the pure
/// decisions: the capped glow plan (authored points plus nearest runtime
/// lamps), the smoke cap, the ambient colour modulation and the debug line.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRegionEnvironment {
    base: Base<RefCounted>,
}

fn vector_of(value: &Variant) -> Option<Vector2> {
    value.try_to::<Vector2>().ok()
}

#[godot_api]
impl VvRegionEnvironment {
    /// Capped glow list for `_rebuild`. Authored points keep their order;
    /// runtime points (lamps) are taken nearest-first to the view centre so
    /// the cap drops far-away lamps, not the one next to the player.
    /// Each entry: `{position: Vector2, color: Color, radius: float}`.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn glow_plan(
        authored: Array<Variant>,
        runtime: Array<Variant>,
        view: Rect2,
        glow_color: Color,
        glow_radius: f64,
        runtime_color: Color,
        runtime_radius: f64,
        max_glows: i64,
    ) -> Array<Variant> {
        let mut planned: Vec<(Vector2, Color, f64)> = Vec::new();
        for point in authored.iter_shared().filter_map(|value| vector_of(&value)) {
            planned.push((point, glow_color, glow_radius));
        }
        let center = view.center();
        let mut nearest: Vec<Vector2> = runtime
            .iter_shared()
            .filter_map(|value| vector_of(&value))
            .collect();
        nearest.sort_by(|a, b| {
            a.distance_squared_to(center)
                .partial_cmp(&b.distance_squared_to(center))
                .unwrap_or(std::cmp::Ordering::Equal)
        });
        for point in nearest {
            planned.push((point, runtime_color, runtime_radius));
        }
        let cap = max_glows.max(0) as usize;
        let mut out = Array::<Variant>::new();
        for (position, color, radius) in planned.into_iter().take(cap) {
            let mut entry: Dictionary<Variant, Variant> = Dictionary::new();
            entry.insert("position", &position.to_variant());
            entry.insert("color", &color.to_variant());
            entry.insert("radius", &radius.to_variant());
            out.push(&entry.to_variant());
        }
        out
    }

    /// First `max_smoke` chimney/source points.
    #[func]
    fn smoke_points(points: Array<Variant>, max_smoke: i64) -> Array<Variant> {
        let cap = max_smoke.max(0) as usize;
        let mut out = Array::<Variant>::new();
        for point in points.iter_shared().take(cap) {
            out.push(&point);
        }
        out
    }

    /// `CanvasModulate` colour: the profile tint, multiplied by the lighting
    /// ambient when HD-2D lighting is on.
    #[func]
    fn ambient_modulate(ambient: Color, lighting_ambient: Color, lighting: bool) -> Color {
        if lighting {
            ambient * lighting_ambient
        } else {
            ambient
        }
    }

    /// `debug_summary` line.
    #[func]
    fn debug_summary(
        map_index: i64,
        preset: GString,
        particles: i64,
        glows: i64,
        smoke: i64,
        runtime_glows: i64,
    ) -> GString {
        GString::from(
            format!(
                "map={} preset={} particles={} glows={} smoke={} runtime_glows={}",
                map_index,
                preset.to_string(),
                particles,
                glows,
                smoke,
                runtime_glows
            )
            .as_str(),
        )
    }
}

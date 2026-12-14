use godot::prelude::*;

/// Pure decisions for the tiered ambient particle layers.
///
/// The Node2D stays in GDScript: it owns the exports, builds the
/// CPUParticles2D layers and resolves the VfxTextures. This helper decides
/// which layers a preset needs, the per-kind tuning, the particle count after
/// the density multiplier and the emission window geometry.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvAmbientParticles {
    base: Base<RefCounted>,
}

fn v2(x: f64, y: f64) -> Vector2 {
    Vector2::new(x as f32, y as f32)
}

fn color(r: f64, g: f64, b: f64, a: f64) -> Color {
    Color::from_rgba(r as f32, g as f32, b as f32, a as f32)
}

#[allow(clippy::too_many_arguments)]
fn config(
    texture: &str,
    lifetime: f64,
    direction: (f64, f64),
    spread: f64,
    velocity: (f64, f64),
    gravity: (f64, f64),
    damping: (f64, f64),
    scale: (f64, f64),
    angular: (f64, f64),
    tint: (f64, f64, f64, f64),
) -> Dictionary<Variant, Variant> {
    let mut out = Dictionary::<Variant, Variant>::new();
    out.insert("texture", &GString::from(texture).to_variant());
    out.insert("lifetime", &lifetime.to_variant());
    out.insert("direction", &v2(direction.0, direction.1).to_variant());
    out.insert("spread", &spread.to_variant());
    out.insert("velocity_min", &velocity.0.to_variant());
    out.insert("velocity_max", &velocity.1.to_variant());
    out.insert("gravity", &v2(gravity.0, gravity.1).to_variant());
    out.insert("damping_min", &damping.0.to_variant());
    out.insert("damping_max", &damping.1.to_variant());
    out.insert("scale_min", &scale.0.to_variant());
    out.insert("scale_max", &scale.1.to_variant());
    out.insert("angular_min", &angular.0.to_variant());
    out.insert("angular_max", &angular.1.to_variant());
    out.insert("color", &color(tint.0, tint.1, tint.2, tint.3).to_variant());
    out
}

/// Per-kind particle tuning, mirroring the match in the GDScript file.
/// Unknown kinds return an empty dictionary (the caller frees the node).
fn layer_config(kind: &str) -> Dictionary<Variant, Variant> {
    match kind {
        "dust" => config(
            "dust",
            6.0,
            (0.3, -1.0),
            30.0,
            (1.5, 5.0),
            (0.4, -1.2),
            (0.0, 0.0),
            (0.8, 1.6),
            (0.0, 0.0),
            (0.88, 0.92, 0.82, 0.35),
        ),
        "leaves" => config(
            "leaf",
            7.0,
            (1.0, 0.6),
            45.0,
            (4.0, 10.0),
            (4.0, 9.0),
            (2.0, 4.0),
            (1.0, 2.0),
            (-90.0, 90.0),
            (0.85, 0.78, 0.52, 0.8),
        ),
        "fireflies" => config(
            "firefly",
            8.0,
            (0.0, -1.0),
            180.0,
            (1.0, 6.0),
            (0.0, -0.6),
            (1.0, 2.5),
            (1.0, 1.8),
            (0.0, 0.0),
            (1.0, 0.93, 0.62, 0.9),
        ),
        "pollen" => config(
            "dust",
            9.0,
            (0.6, -0.4),
            70.0,
            (1.0, 4.0),
            (0.6, -0.8),
            (0.4, 1.2),
            (0.7, 1.4),
            (0.0, 0.0),
            (1.0, 0.96, 0.72, 0.75),
        ),
        "spores" => config(
            "dust",
            7.5,
            (-0.4, -0.8),
            55.0,
            (0.8, 3.2),
            (0.2, -1.0),
            (0.5, 1.4),
            (0.8, 1.5),
            (0.0, 0.0),
            (0.72, 0.95, 0.66, 0.7),
        ),
        "embers" => config(
            "firefly",
            5.5,
            (0.0, -1.0),
            35.0,
            (2.0, 5.0),
            (0.3, -2.2),
            (0.4, 1.0),
            (0.5, 1.1),
            (0.0, 0.0),
            (1.0, 0.62, 0.32, 0.85),
        ),
        "petals" => config(
            "leaf",
            8.0,
            (0.8, 0.5),
            40.0,
            (2.0, 6.0),
            (2.0, 4.0),
            (1.0, 2.0),
            (0.7, 1.3),
            (-70.0, 70.0),
            (0.98, 0.72, 0.8, 0.8),
        ),
        _ => Dictionary::new(),
    }
}

#[godot_api]
impl VvAmbientParticles {
    /// Layer kinds for a preset: mixed expands to dust/leaves/fireflies.
    #[func]
    fn layer_kinds(preset: GString) -> Array<Variant> {
        let preset = preset.to_string();
        let kinds: Vec<String> = if preset == "mixed" {
            vec!["dust".into(), "leaves".into(), "fireflies".into()]
        } else {
            vec![preset]
        };
        kinds
            .iter()
            .map(|kind| GString::from(kind.as_str()).to_variant())
            .collect()
    }

    /// Particle count after the density multiplier, bounded by the tier
    /// budget the caller already resolved through VfxTier.
    #[func]
    fn layer_amount(count: i64, density: f64) -> i64 {
        if density <= 0.0 {
            return 0;
        }
        let scaled = ((count as f64) * density).round() as i64;
        scaled.max(1)
    }

    /// Per-kind particle tuning (texture name, lifetime, motion, tint).
    #[func]
    fn layer_config(kind: GString) -> Dictionary<Variant, Variant> {
        layer_config(kind.to_string().as_str())
    }

    /// Center of the emission window for a view rect.
    #[func]
    fn view_center(rect: Rect2) -> Vector2 {
        rect.position + rect.size * 0.5
    }

    /// Half extents of the emission window for a view rect.
    #[func]
    fn view_extents(rect: Rect2) -> Vector2 {
        rect.size * 0.5
    }
}

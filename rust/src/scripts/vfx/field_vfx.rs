use godot::prelude::*;

/// Pure tuning for the bounded, event-driven field effects.
///
/// The Node2D stays in GDScript: it owns the effect pool, checks the tree
/// and reduced motion, and frees finished puffs. This helper resolves the
/// per-kind CPUParticles2D tuning and the burst node name.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvFieldVfx {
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
    amount: i64,
    lifetime: f64,
    direction: (f64, f64),
    spread: f64,
    velocity: (f64, f64),
    gravity: (f64, f64),
    damping: (f64, f64),
    scale: (f64, f64),
    tint: (f64, f64, f64, f64),
) -> Dictionary<Variant, Variant> {
    let mut out = Dictionary::<Variant, Variant>::new();
    out.insert("texture", &GString::from(texture).to_variant());
    out.insert("amount", &amount.to_variant());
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
    out.insert("color", &color(tint.0, tint.1, tint.2, tint.3).to_variant());
    out
}

/// Per-kind burst tuning, mirroring the match in the GDScript file.
/// Unknown kinds return an empty dictionary (the caller frees the node).
fn burst_config(kind: &str) -> Dictionary<Variant, Variant> {
    match kind {
        "dust" => config(
            "dust",
            4,
            0.55,
            (0.0, -1.0),
            60.0,
            (6.0, 14.0),
            (0.0, 6.0),
            (0.0, 0.0),
            (0.6, 1.0),
            (0.72, 0.66, 0.5, 0.55),
        ),
        "portal" => config(
            "firefly",
            10,
            0.8,
            (0.0, -1.0),
            180.0,
            (10.0, 26.0),
            (0.0, -6.0),
            (1.0, 3.0),
            (0.6, 1.4),
            (0.35, 0.9, 0.85, 0.8),
        ),
        "quest" => config(
            "firefly",
            12,
            0.9,
            (0.0, -1.0),
            120.0,
            (8.0, 22.0),
            (0.0, -10.0),
            (0.8, 2.0),
            (0.6, 1.3),
            (0.95, 0.85, 0.5, 0.85),
        ),
        _ => Dictionary::new(),
    }
}

#[godot_api]
impl VvFieldVfx {
    /// Per-kind burst tuning (texture name, amount, lifetime, motion, tint).
    #[func]
    fn burst_config(kind: GString) -> Dictionary<Variant, Variant> {
        burst_config(kind.to_string().as_str())
    }

    /// Node name of a burst, keeping the pool readable in the tree.
    #[func]
    fn burst_name(kind: GString) -> GString {
        GString::from(format!("Burst_{}", kind).as_str())
    }
}

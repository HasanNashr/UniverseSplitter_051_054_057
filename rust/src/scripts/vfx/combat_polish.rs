use godot::prelude::*;

/// Pure numbers behind the battle feedback overlays.
///
/// The Node2D stays in GDScript: it owns the effect pool, the shader quads
/// and all draw calls. This helper resolves element colours, popup labels,
/// the fade curve and the ring/ray geometry the draw pass reads.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvCombatPolish {
    base: Base<RefCounted>,
}

/// Mirrors `ELEMENT_COLORS` in the GDScript file (kept there as the source
/// of truth).
fn element_color_for(element: &str) -> Color {
    match element {
        "fire" => Color::from_rgba(0.95, 0.42, 0.28, 1.0),
        "ice" => Color::from_rgba(0.48, 0.78, 0.95, 1.0),
        "thunder" => Color::from_rgba(0.95, 0.82, 0.36, 1.0),
        "wind" => Color::from_rgba(0.52, 0.86, 0.55, 1.0),
        "earth" => Color::from_rgba(0.80, 0.62, 0.38, 1.0),
        "light" => Color::from_rgba(0.95, 0.90, 0.68, 1.0),
        "dark" => Color::from_rgba(0.62, 0.48, 0.86, 1.0),
        _ => Color::from_rgba(1.0, 1.0, 1.0, 1.0),
    }
}

#[godot_api]
impl VvCombatPolish {
    /// Colour of an element, white for unknown elements.
    #[func]
    fn element_color(element: GString) -> Color {
        element_color_for(element.to_string().as_str())
    }

    /// Damage popup label: `-N` for a positive amount, `hit` otherwise.
    #[func]
    fn hit_label(amount: i64) -> GString {
        if amount > 0 {
            GString::from(format!("-{}", amount).as_str())
        } else {
            GString::from("hit")
        }
    }

    /// Popup alpha: hold full opacity for the first half of the life.
    #[func]
    fn alpha_at(age: f64, max_life: f64) -> f64 {
        if max_life <= 0.0 {
            return 0.0;
        }
        let p = (age / max_life).clamp(0.0, 1.0);
        ((1.0 - p) * 2.0).min(1.0)
    }

    /// Hit ring radius for progress `p`.
    #[func]
    fn hit_radius(p: f64) -> f64 {
        6.0 + p * 20.0
    }

    /// Weakness ring radius for progress `p`.
    #[func]
    fn weakness_radius(p: f64) -> f64 {
        10.0 + p * 18.0
    }

    /// Weakness icon pulse scale for progress `p`.
    #[func]
    fn pulse(p: f64) -> f64 {
        1.0 + (p * std::f64::consts::PI).sin() * 0.45
    }

    /// One break shatter ray (index 0..5) as [from, to] offsets from the
    /// effect position.
    #[func]
    fn break_ray(index: i64, p: f64) -> PackedVector2Array {
        let angle = index as f64 * std::f64::consts::TAU / 6.0 + 0.35;
        let dir = Vector2::from_angle(angle as f32);
        let length = 5.0 + p * 22.0;
        vec![dir * 4.0, dir * (length as f32)].into()
    }

    /// Shader parameters for a flash quad.
    #[func]
    fn flash_params(color: Color, rays: f64, reduced_motion: bool) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("flash_color", &color.to_variant());
        out.insert("rays", &rays.to_variant());
        out.insert("reduced_motion", &reduced_motion.to_variant());
        out.insert("progress", &0.0.to_variant());
        out
    }

    /// Shader progress for an ageing flash quad.
    #[func]
    fn progress_at(age: f64, life: f64) -> f64 {
        if life <= 0.0 {
            return 1.0;
        }
        (age / life).clamp(0.0, 1.0)
    }
}

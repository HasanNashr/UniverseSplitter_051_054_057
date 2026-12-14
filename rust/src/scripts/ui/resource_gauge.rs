use godot::prelude::*;

/// Geometry for the Vector Flow resource gauge.
///
/// The ProgressBar node stays in GDScript (it owns the exported colors and
/// performs the draw calls); this helper computes the segment notch
/// positions and the diamond cap polygon from the bar size and value.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvResourceGauge {
    base: Base<RefCounted>,
}

fn v2(x: impl Into<f64>, y: impl Into<f64>) -> Vector2 {
    Vector2::new(x.into() as f32, y.into() as f32)
}

/// Godot `clampf` semantics: when min > max the min bound wins.
fn clamp_like_godot(value: f64, min: f64, max: f64) -> f64 {
    if value < min {
        min
    } else if value > max {
        max
    } else {
        value
    }
}

#[godot_api]
impl VvResourceGauge {
    /// X positions of the segment notches (segments <= 1 yields none).
    #[func]
    fn notch_positions(width: f64, segments: i64) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        if segments > 1 {
            for i in 1..segments {
                let x = (width * i as f64 / segments as f64).round();
                out.push(&x.to_variant());
            }
        }
        out
    }

    /// Diamond cap center, kept four pixels away from both edges.
    #[func]
    fn cap_x(width: f64, value: f64, max_value: f64) -> f64 {
        let ratio = clamp_like_godot(value / max_value.max(0.0001), 0.0, 1.0);
        clamp_like_godot((width * ratio).round(), 4.0, width - 4.0)
    }

    /// Diamond cap polygon around the computed cap center.
    #[func]
    fn cap_points(width: f64, height: f64, value: f64, max_value: f64) -> PackedVector2Array {
        let cap_x = Self::cap_x(width, value, max_value);
        let mid = height * 0.5;
        vec![
            v2(cap_x, mid - 4.0),
            v2(cap_x + 4.0, mid),
            v2(cap_x, mid + 4.0),
            v2(cap_x - 4.0, mid),
        ]
        .into()
    }
}

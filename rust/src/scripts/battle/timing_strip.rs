use godot::prelude::*;

/// Port of `scripts/battle/timing_strip.gd`.
///
/// Timing indicator for strike locks and enemy reactions. The node stays a
/// Control in GDScript (public vars, drawing, theme constants); this helper
/// owns the cursor/window geometry math so the drawn windows are exactly the
/// legacy ranges.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvTimingStrip {
    base: Base<RefCounted>,
}

/// Cursor position for a countdown `timer`: 0 at max_value, width at 0.
fn cursor_ratio(timer: i64, max_value: i64) -> f64 {
    let ratio = timer as f64 / max_value as f64;
    1.0 - ratio.clamp(0.0, 1.0)
}

#[godot_api]
impl VvTimingStrip {
    /// `configure()` keeps at least one tick in the strip.
    #[func]
    fn configured_max(max_v: i64) -> i64 {
        max_v.max(1)
    }

    /// `_x_for(timer)`: pixel position of a countdown value.
    #[func]
    fn x_for(timer: i64, max_value: i64, width: f64) -> f64 {
        cursor_ratio(timer, max_value) * width
    }

    /// Every rectangle/point `_draw()` needs, computed once.
    /// Keys: track, has_secondary, secondary, window, cursor_x, cursor_top,
    /// cursor_bottom, diamond, cursor_center.
    #[func]
    fn draw_metrics(
        size: Vector2,
        max_value: i64,
        value: i64,
        window_lo: i64,
        window_hi: i64,
        secondary_lo: i64,
        secondary_hi: i64,
    ) -> Dictionary<Variant, Variant> {
        let width = size.x as f64;
        let track = Rect2::new(
            Vector2::new(0.0, size.y * 0.35),
            Vector2::new(size.x, size.y * 0.3),
        );
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("track", &track.to_variant());
        let has_secondary = secondary_lo >= 0;
        out.insert("has_secondary", &has_secondary.to_variant());
        if has_secondary {
            let sx0 = cursor_ratio(secondary_hi, max_value) * width;
            let sx1 = cursor_ratio(secondary_lo, max_value) * width;
            let secondary = Rect2::new(
                Vector2::new(sx0 as real, track.position.y),
                Vector2::new((sx1 - sx0) as real, track.size.y),
            );
            out.insert("secondary", &secondary.to_variant());
        } else {
            out.insert("secondary", &Rect2::default().to_variant());
        }
        let x0 = cursor_ratio(window_hi, max_value) * width;
        let x1 = cursor_ratio(window_lo, max_value) * width;
        let window = Rect2::new(
            Vector2::new(x0 as real, track.position.y - 1.0),
            Vector2::new((x1 - x0) as real, track.size.y + 2.0),
        );
        out.insert("window", &window.to_variant());
        let cursor = cursor_ratio(value, max_value) * width;
        out.insert("cursor_x", &cursor.to_variant());
        out.insert(
            "cursor_top",
            &Vector2::new(cursor as real, 0.0).to_variant(),
        );
        out.insert(
            "cursor_bottom",
            &Vector2::new(cursor as real, size.y).to_variant(),
        );
        let half = size.y * 0.5;
        let diamond = PackedVector2Array::from([
            Vector2::new(cursor as real, half - 6.0),
            Vector2::new(cursor as real + 5.0, half),
            Vector2::new(cursor as real, half + 6.0),
            Vector2::new(cursor as real - 5.0, half),
        ]);
        out.insert("diamond", &diamond.to_variant());
        out.insert(
            "cursor_center",
            &Vector2::new(cursor as real, half).to_variant(),
        );
        out
    }
}

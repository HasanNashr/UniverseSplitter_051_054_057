use godot::prelude::*;

/// Draw data for the text and impact effects rendered above the battle art.
///
/// The Control stays a GDScript node: it owns the arena reference and makes
/// the draw_string/draw_arc/draw_line calls. This helper decides what those
/// calls receive - which downed allies get a KO label, the enemy hit-flash
/// geometry and the popup text views - so the overlay and the arena share one
/// implementation of the legacy drawing primitives.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBattleArenaOverlay {
    base: Base<RefCounted>,
}

fn to_f64(value: &Variant) -> f64 {
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value;
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value as f64;
    }
    0.0
}

fn to_bool(value: &Variant) -> bool {
    value.try_to::<bool>().unwrap_or(false)
}

#[godot_api]
impl VvBattleArenaOverlay {
    /// Ally indices that get a KO label, in the legacy paint order (1, 3, 0, 2)
    /// and only for downed allies that exist.
    #[func]
    fn ko_indexes(downed: Array<Variant>) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        for index in [1i64, 3, 0, 2] {
            let Some(flag) = downed.get(index as usize) else {
                continue;
            };
            if to_bool(&flag) {
                out.push(&index.to_variant());
            }
        }
        out
    }

    /// Enemy impact geometry: flash centre/radius, the five radial ticks and
    /// the BREAK! label anchor. `reduced` suppresses the animated flash.
    #[func]
    fn enemy_effects(
        feet: Vector2,
        height: f64,
        hit_flash: f64,
        reduced: bool,
        pulse: f64,
        break_recovery: bool,
    ) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        let flash_active = hit_flash > 0.0 && !reduced;
        let center = feet - Vector2::new(0.0, (height * 0.45) as f32);
        let radius = lerp(height * 0.42, height * 0.08, hit_flash);
        let mut ticks = Array::<Variant>::new();
        if flash_active {
            for i in 0..5 {
                let direction =
                    Vector2::from_angle((i as f64 * std::f64::consts::TAU / 5.0 + pulse) as f32);
                let mut tick: Dictionary<Variant, Variant> = Dictionary::new();
                tick.insert("from", &(center + direction * radius as f32).to_variant());
                tick.insert("to", &(center + direction * (radius + 7.0) as f32).to_variant());
                ticks.push(&tick.to_variant());
            }
        }
        out.insert("flash", &flash_active.to_variant());
        out.insert("center", &center.to_variant());
        out.insert("radius", &radius.to_variant());
        out.insert("ticks", &ticks.to_variant());
        out.insert(
            "break_label",
            &(feet - Vector2::new(28.0, (height + 7.0) as f32)).to_variant(),
        );
        out.insert("break_visible", &break_recovery.to_variant());
        out
    }

    /// Popup text views: alpha from the remaining life, the clamped screen
    /// position and the original colour/text. Drawing stays in GDScript.
    #[func]
    fn popup_views(popups: Array<Variant>) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        for popup in popups.iter_shared() {
            let Ok(entry) = popup.try_to::<Dictionary<Variant, Variant>>() else {
                continue;
            };
            let life = entry.get("life").map(|value| to_f64(&value)).unwrap_or(0.0);
            let alpha = (life / 0.8).clamp(0.0, 1.0);
            let x = entry.get("x").map(|value| to_f64(&value)).unwrap_or(0.0);
            let y = entry.get("y").map(|value| to_f64(&value)).unwrap_or(0.0);
            let mut view: Dictionary<Variant, Variant> = Dictionary::new();
            view.insert("alpha", &alpha.to_variant());
            view.insert("position", &Vector2::new((x - 32.0) as f32, y.max(18.0) as f32).to_variant());
            view.insert("text", &entry.get("text").unwrap_or_else(Variant::nil));
            view.insert("color", &entry.get("color").unwrap_or_else(Variant::nil));
            out.push(&view.to_variant());
        }
        out
    }
}

fn lerp(from: f64, to: f64, weight: f64) -> f64 {
    from + (to - from) * weight
}

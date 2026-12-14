use godot::prelude::*;

/// Pure decisions behind the Phase 4 world HUD.
///
/// The CanvasLayer stays a GDScript node: it builds the Controls, keeps the
/// toast queue and applies every value to its labels. This helper computes the
/// responsive layout numbers, the objective arrow, the weather caption, the
/// prompt verb and the toast timing, so both the Rust and the fallback path
/// share one contract.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvHud {
    base: Base<RefCounted>,
}

fn to_f64(value: &Variant) -> f64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value as f64;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value;
    }
    if let Ok(text) = value.try_to::<GString>() {
        return text.to_string().trim().parse::<f64>().unwrap_or(0.0);
    }
    0.0
}

fn to_text(value: &Variant) -> String {
    if let Ok(text) = value.try_to::<GString>() {
        return text.to_string();
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value.to_string();
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value.to_string();
    }
    String::new()
}

const ARROWS: [&str; 8] = [
    "Timur",
    "Tenggara",
    "Selatan",
    "Barat daya",
    "Barat",
    "Barat laut",
    "Utara",
    "Timur laut",
];

#[godot_api]
impl VvHud {
    /// Numbers `apply_layout` writes for the current viewport width.
    #[func]
    fn layout_state(
        view_size: Vector2,
        objective_min_width: f64,
        compact_breakpoint: f64,
        compact_width_ratio: f64,
    ) -> Dictionary<Variant, Variant> {
        let compact = (view_size.x as f64) < compact_breakpoint;
        let width = if compact {
            objective_min_width.min(view_size.x as f64 * compact_width_ratio)
        } else {
            objective_min_width
        };
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("compact", &compact.to_variant());
        out.insert("width", &width.to_variant());
        out.insert(
            "region_font",
            &(if compact { 10_i64 } else { 12_i64 }).to_variant(),
        );
        out.insert(
            "weather_font",
            &(if compact { 9_i64 } else { 11_i64 }).to_variant(),
        );
        out.insert(
            "objective_font",
            &(if compact { 13_i64 } else { 14_i64 }).to_variant(),
        );
        out.insert("help_visible", &(!compact).to_variant());
        out
    }

    /// `"%s · %d petak %s"` for a target on the current map.
    #[func]
    fn direction_text(label: GString, distance_px: f64, arrow: GString) -> GString {
        let tiles = ((distance_px / 16.0).round() as i64).max(1);
        GString::from(
            format!(
                "{} · {} petak {}",
                label.to_string(),
                tiles,
                arrow.to_string().to_lowercase()
            )
            .as_str(),
        )
    }

    /// `"%s · %s"` for a target on another map.
    #[func]
    fn direction_text_map(label: GString, where_text: GString) -> GString {
        GString::from(format!("{} · {}", label.to_string(), where_text.to_string()).as_str())
    }

    /// Compass word toward the objective, or ">>" on another map and
    /// "di dekatmu" when the target is closer than `near_distance`.
    #[func]
    fn arrow_toward(
        target_map: i64,
        state_map: i64,
        target_pos: Vector2,
        player_center: Vector2,
        near_distance: f64,
    ) -> GString {
        if target_map != state_map {
            return ">>".into();
        }
        let to_x = target_pos.x - player_center.x;
        let to_y = target_pos.y - player_center.y;
        let distance = ((to_x * to_x + to_y * to_y).sqrt()) as f64;
        if distance < near_distance {
            return "di dekatmu".into();
        }
        let angle = to_y.atan2(to_x) as f64;
        let octant = (angle / (std::f64::consts::PI / 4.0)).round() as i64;
        GString::from(ARROWS[octant.rem_euclid(8) as usize])
    }

    /// "Cuaca: <now>  ·  besok <state> <%> / ..." from the Markov odds.
    #[func]
    fn weather_text(odds: Array<Variant>, names: Array<Variant>, current: GString) -> GString {
        let mut parts: Vec<String> = Vec::new();
        let count = odds.len().min(names.len());
        for i in 0..count {
            let name = to_text(&names.get(i).unwrap_or_default());
            let value = to_f64(&odds.get(i).unwrap_or_default());
            parts.push(format!("{} {}%", name, (value * 100.0).round() as i64));
        }
        GString::from(
            format!(
                "Cuaca: {}  ·  besok {}",
                current.to_string(),
                parts.join(" / ")
            )
            .as_str(),
        )
    }

    /// Interaction verb for a target kind.
    #[func]
    fn prompt_verb(kind: GString) -> GString {
        match kind.to_string().as_str() {
            "sign" => "Baca papan".into(),
            "chest" => "Buka".into(),
            _ => "Bicara dengan".into(),
        }
    }

    /// Toast policy for `show_toast`. Actions: "ignore" (empty text),
    /// "extend" (same message still visible), "queue" (another one visible),
    /// "begin" (nothing visible). Always returns the resulting time/total.
    #[func]
    fn toast_plan(
        active_time: f64,
        total: f64,
        current_text: GString,
        new_text: GString,
        seconds: f64,
        toast_seconds: f64,
    ) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::<Variant, Variant>::new();
        if new_text.len() == 0 {
            out.insert("action", &"ignore".to_variant());
            out.insert("time", &active_time.to_variant());
            out.insert("total", &total.to_variant());
            return out;
        }
        if active_time > 0.0 && new_text == current_text {
            let duration = if seconds >= 0.0 { seconds } else { toast_seconds };
            let next_time = active_time.max(duration);
            out.insert("action", &"extend".to_variant());
            out.insert("time", &next_time.to_variant());
            out.insert("total", &total.max(next_time).to_variant());
            return out;
        }
        if active_time > 0.0 {
            out.insert("action", &"queue".to_variant());
            out.insert("time", &active_time.to_variant());
            out.insert("total", &total.to_variant());
            return out;
        }
        let duration = if seconds >= 0.0 { seconds } else { toast_seconds };
        out.insert("action", &"begin".to_variant());
        out.insert("time", &duration.to_variant());
        out.insert("total", &duration.to_variant());
        out
    }

    /// One fade step of the active toast: remaining time, alpha and rise.
    #[func]
    fn toast_fade(
        active_time: f64,
        total: f64,
        delta: f64,
        fade_seconds: f64,
    ) -> Dictionary<Variant, Variant> {
        let next_time = (active_time - delta).max(0.0);
        let elapsed = total - next_time;
        let mut alpha = (elapsed / fade_seconds).min(next_time / fade_seconds);
        alpha = if alpha < 0.0 {
            0.0
        } else if alpha > 1.0 {
            1.0
        } else {
            alpha
        };
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("time", &next_time.to_variant());
        out.insert("alpha", &alpha.to_variant());
        out.insert("rise", &((1.0 - alpha) * 4.0).to_variant());
        out.insert("expired", &(next_time <= 0.0).to_variant());
        out
    }
}

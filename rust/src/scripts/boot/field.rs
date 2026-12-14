use godot::prelude::*;

/// Pure logic for the field proof stub (scripts/boot/field.gd).
///
/// The Node2D, its world/HUD nodes and the autoload calls stay in GDScript;
/// this helper holds the arithmetic and the save-state shaping.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvField;

fn variant_to_f64(value: &Variant) -> f64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value as f64;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value;
    }
    0.0
}

fn variant_to_i64(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    0
}

#[godot_api]
impl VvField {
    /// Nearest-rank percentile over a copy of `values`; p is in [0, 1].
    #[func]
    fn percentile(values: Array<Variant>, p: f64) -> f64 {
        let mut numbers: Vec<f64> = values
            .iter_shared()
            .map(|value| variant_to_f64(&value))
            .collect();
        if numbers.is_empty() {
            return 0.0;
        }
        numbers.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
        let last = (numbers.len() - 1) as f64;
        let index = (p * last).round() as i64;
        let index = index.clamp(0, numbers.len() as i64 - 1) as usize;
        numbers[index]
    }

    /// Next zone after a portal use: (zone_index + 1) % count.
    #[func]
    fn next_zone(zone_index: i64, count: i64) -> i64 {
        if count <= 0 {
            return 0;
        }
        (zone_index + 1).rem_euclid(count)
    }

    /// Clamp a saved zone index to the spawn table.
    #[func]
    fn clamped_zone(value: i64, count: i64) -> i64 {
        if count <= 0 {
            return 0;
        }
        value.clamp(0, count - 1)
    }

    /// Values restored from a local save. `spawns` holds one Vector2 per zone.
    /// Returns {"zone", "player_x", "player_y", "portal_uses"}.
    #[func]
    fn load_values(
        data: Dictionary<Variant, Variant>,
        spawns: Array<Variant>,
    ) -> Dictionary<Variant, Variant> {
        let count = spawns.len() as i64;
        let zone = Self::clamped_zone(
            data.get("zone").map(|value| variant_to_i64(&value)).unwrap_or(0),
            count,
        );
        let spawn = spawns
            .get(zone as usize)
            .and_then(|value| value.try_to::<Vector2>().ok())
            .unwrap_or(Vector2::ZERO);
        let player_x = data
            .get("player_x")
            .map(|value| variant_to_f64(&value))
            .unwrap_or(spawn.x as f64);
        let player_y = data
            .get("player_y")
            .map(|value| variant_to_f64(&value))
            .unwrap_or(spawn.y as f64);
        let portal_uses = data
            .get("portal_uses")
            .map(|value| variant_to_i64(&value))
            .unwrap_or(0);
        let mut out = Dictionary::new();
        out.insert("zone", &zone.to_variant());
        out.insert("player_x", &player_x.to_variant());
        out.insert("player_y", &player_y.to_variant());
        out.insert("portal_uses", &portal_uses.to_variant());
        out
    }

    /// Data written to the local save.
    #[func]
    fn save_values(
        zone: i64,
        player_position: Vector2,
        portal_uses: i64,
    ) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        out.insert("zone", &zone.to_variant());
        out.insert("player_x", &(player_position.x as f64).to_variant());
        out.insert("player_y", &(player_position.y as f64).to_variant());
        out.insert("portal_uses", &portal_uses.to_variant());
        out
    }

    /// Toast line after using a portal.
    #[func]
    fn portal_toast(previous: i64, zone_index: i64, total: i64) -> GString {
        GString::from(
            format!(
                "Portal {} -> {} (total {})",
                previous + 1,
                zone_index + 1,
                total
            )
            .as_str(),
        )
    }

    /// HUD line with the player position.
    #[func]
    fn player_pos_text(player_position: Vector2) -> GString {
        GString::from(
            format!(
                "pemain: {:.0}, {:.0}",
                player_position.x, player_position.y
            )
            .as_str(),
        )
    }

    /// Viewport debug line.
    #[func]
    fn viewport_text(logical: Vector2, window: Vector2i) -> GString {
        let orientation = if window.x >= window.y {
            "landscape"
        } else {
            "portrait"
        };
        GString::from(
            format!(
                "viewport: {}x{} logis | {}x{} jendela | {}",
                logical.x as i64, logical.y as i64, window.x, window.y, orientation
            )
            .as_str(),
        )
    }
}

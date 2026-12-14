use godot::prelude::*;

/// Pure geometry behind the Phase 4 minimap.
///
/// The Control stays a GDScript node: it owns the exported tuning, the
/// ImageTexture cache and every draw call. This helper only picks the cell
/// scale for the current map/compact state and resolves entity records to
/// their pixel centre.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvMinimap {
    base: Base<RefCounted>,
}

fn v2(x: f32, y: f32) -> Vector2 {
    Vector2::new(x, y)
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

#[godot_api]
impl VvMinimap {
    /// Pixels per tile: the preferred scale when the map fits the display
    /// budget, otherwise 1x; the compact layout caps at 1x and shrinks to fit.
    #[func]
    fn cell_scale(
        tiles_max: i64,
        default_cell_scale: f64,
        max_display_px: f64,
        compact_display_px: f64,
        compact: bool,
    ) -> f64 {
        let preferred = if (tiles_max as f64) * default_cell_scale <= max_display_px {
            default_cell_scale
        } else {
            1.0
        };
        if compact {
            (1.0_f64).min(compact_display_px / tiles_max as f64)
        } else {
            preferred
        }
    }

    /// `Vector2(tiles) * scale` for the map texture size.
    #[func]
    fn display_size(tiles: Vector2i, cell_scale: f64) -> Vector2 {
        let scale = cell_scale as f32;
        v2(tiles.x as f32 * scale, tiles.y as f32 * scale)
    }

    /// Pixel centre of an entity record: an explicit "center" pair, else the
    /// "tile" pair converted through the tile size, else the origin.
    #[func]
    fn center_of(rec: Dictionary<Variant, Variant>, tile_size: i64) -> Vector2 {
        if let Some(center) = rec.get("center") {
            if let Ok(pair) = center.try_to::<Array<Variant>>() {
                return v2(
                    to_f64(&pair.get(0).unwrap_or_default()) as f32,
                    to_f64(&pair.get(1).unwrap_or_default()) as f32,
                );
            }
        }
        if let Some(tile) = rec.get("tile") {
            if let Ok(pair) = tile.try_to::<Array<Variant>>() {
                let half = tile_size as f64 * 0.5;
                return v2(
                    (to_f64(&pair.get(0).unwrap_or_default()) * tile_size as f64 + half) as f32,
                    (to_f64(&pair.get(1).unwrap_or_default()) * tile_size as f64 + half) as f32,
                );
            }
        }
        Vector2::ZERO
    }
}

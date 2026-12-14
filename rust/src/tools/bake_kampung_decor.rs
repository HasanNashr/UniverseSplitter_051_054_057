use godot::prelude::*;

/// Pure tile helpers for `tools/bake_kampung_decor.gd`.
///
/// The SceneTree script keeps the region scene, the marker traversal, the RNG
/// and the prop instancing; this helper owns the tile read, the clearance
/// footprint around entity markers and the prop anchor geometry.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBakeKampungDecor {
    base: Base<RefCounted>,
}

fn to_int(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    if let Ok(flag) = value.try_to::<bool>() {
        return i64::from(flag);
    }
    if let Ok(text) = value.try_to::<GString>() {
        return text.to_string().trim().parse::<i64>().unwrap_or(0);
    }
    0
}

#[godot_api]
impl VvBakeKampungDecor {
    /// Legacy tile id at a cell (-1 outside the map or past the tile array).
    #[func]
    fn tile_at(tiles: Array<Variant>, width: i64, cell: Vector2i) -> i64 {
        let x = cell.x as i64;
        let y = cell.y as i64;
        if x < 0 || y < 0 || x >= width || y * width + x >= tiles.len() as i64 {
            return -1;
        }
        tiles
            .get((y * width + x) as usize)
            .map(|tile| to_int(&tile))
            .unwrap_or(-1)
    }

    /// Every tile an entity marker claims (square radius around it).
    #[func]
    fn clearance_cells(center: Vector2i, radius: i64) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        for dy in -radius..=radius {
            for dx in -radius..=radius {
                out.push(&Vector2i::new(center.x + dx as i32, center.y + dy as i32).to_variant());
            }
        }
        out
    }

    /// Prop anchor: bottom-center of the cell.
    #[func]
    fn anchor(cell: Vector2i, tile: i64) -> Vector2 {
        Vector2::new(
            cell.x as f32 * tile as f32 + 8.0,
            cell.y as f32 * tile as f32 + tile as f32,
        )
    }
}

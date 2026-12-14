use godot::prelude::*;

/// Pure atlas/frame math for tools/build_vol2_resources.gd.
///
/// The SceneTree script loads textures and saves the TileSet/SpriteFrames
/// resources; this helper only reads the pack metadata and computes atlas
/// cells, frame regions and idle animation names. TERRAIN, SOURCE_IDS, CELL,
/// FEET, IDLE_FPS and ROWS stay in the GDScript file as constants.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBuildVol2Resources {
    base: Base<RefCounted>,
}

fn to_i64(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    if let Ok(text) = value.try_to::<GString>() {
        return text.to_string().trim().parse().unwrap_or(0);
    }
    0
}

#[godot_api]
impl VvBuildVol2Resources {
    /// Atlas cells that carry art, read from the pack metadata (never
    /// assumed). Without a `tiles` list every cell of the grid is used;
    /// duplicate atlas entries keep their first occurrence.
    #[func]
    fn populated_cells(
        meta: Dictionary<Variant, Variant>,
        columns: i64,
        rows: i64,
    ) -> Array<Variant> {
        let mut cells = Array::<Variant>::new();
        let mut seen: Dictionary<Variant, Variant> = Dictionary::new();
        let tiles = meta
            .get("tiles")
            .and_then(|value| value.try_to::<Array<Variant>>().ok());
        if let Some(tiles) = tiles {
            for entry in tiles.iter_shared() {
                let Ok(entry) = entry.try_to::<Dictionary<Variant, Variant>>() else {
                    continue;
                };
                let Some(atlas_value) = entry.get("atlas") else {
                    continue;
                };
                let Ok(atlas) = atlas_value.try_to::<Array<Variant>>() else {
                    continue;
                };
                if atlas.len() != 2 {
                    continue;
                }
                let x = atlas.get(0).map(|value| to_i64(&value)).unwrap_or(0);
                let y = atlas.get(1).map(|value| to_i64(&value)).unwrap_or(0);
                let cell = Vector2i::new(x as i32, y as i32);
                let key = cell.to_variant();
                if !seen.contains_key(&key) {
                    seen.insert(&key, &true.to_variant());
                    cells.push(&key);
                }
            }
        } else {
            for row in 0..rows {
                for col in 0..columns {
                    cells.push(&Vector2i::new(col as i32, row as i32).to_variant());
                }
            }
        }
        cells
    }

    /// AtlasTexture region for one breathing-idle cell.
    #[func]
    fn cell_region(col: i64, row: i64, cell: Vector2i, feet: i64) -> Rect2 {
        Rect2::new(
            Vector2::new((col * cell.x as i64) as f32, (row * cell.y as i64) as f32),
            Vector2::new(cell.x as f32, feet as f32),
        )
    }

    /// Idle animation names in row order: `idle_<row>`.
    #[func]
    fn idle_animation_names(rows: Array<Variant>) -> Array<Variant> {
        rows.iter_shared()
            .map(|row| {
                GString::from(format!("idle_{}", row.stringify()).as_str()).to_variant()
            })
            .collect::<Array<Variant>>()
    }
}

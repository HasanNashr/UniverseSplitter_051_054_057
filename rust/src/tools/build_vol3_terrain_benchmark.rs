use godot::prelude::*;

/// Pure mask/gallery geometry for tools/build_vol3_terrain_benchmark.gd.
///
/// The SceneTree script builds the TileSet, paints the terrain layer and
/// saves the scenes; this helper maps the pack's mask table to atlas cells,
/// decides peering bits and lists the painted shape cells. PACK, TILE,
/// FAMILIES, MASK_* and the TileSet neighbor constants stay in the GDScript
/// file as constants.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBuildVol3TerrainBenchmark {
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
impl VvBuildVol3TerrainBenchmark {
    /// mask -> Vector2i atlas cell, preserving the metadata order.
    #[func]
    fn mask_cells(mask_to_cell: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        let mut cells: Dictionary<Variant, Variant> = Dictionary::new();
        for (key, value) in mask_to_cell.iter_shared() {
            let mask = to_i64(&key);
            let Ok(atlas) = value.try_to::<Array<Variant>>() else {
                continue;
            };
            if atlas.len() != 2 {
                continue;
            }
            let x = atlas.get(0).map(|value| to_i64(&value)).unwrap_or(0);
            let y = atlas.get(1).map(|value| to_i64(&value)).unwrap_or(0);
            cells.insert(
                &mask.to_variant(),
                &Vector2i::new(x as i32, y as i32).to_variant(),
            );
        }
        cells
    }

    /// True when the mask contains the given cardinal/corner bit.
    #[func]
    fn mask_has(mask: i64, flag: i64) -> bool {
        mask & flag != 0
    }

    /// Terrain-painted shape: blob with a hole, a 1-tile path and a diagonal
    /// contact.
    #[func]
    fn shape_cells() -> Array<Variant> {
        let mut shape = Array::<Variant>::new();
        for y in 2..9 {
            for x in 2..12 {
                if x >= 5 && x <= 8 && y >= 4 && y <= 6 {
                    continue;
                }
                shape.push(&Vector2i::new(x, y).to_variant());
            }
        }
        for x in 12..18 {
            shape.push(&Vector2i::new(x, 5).to_variant());
        }
        shape.push(&Vector2i::new(14, 6).to_variant());
        shape.push(&Vector2i::new(15, 7).to_variant());
        shape
    }

    /// Benchmark camera centre for the given tile size, at half scale.
    #[func]
    fn camera_position(tile: i64) -> Vector2 {
        Vector2::new((9 * tile) as f32, (9 * tile) as f32) * 0.5
    }
}

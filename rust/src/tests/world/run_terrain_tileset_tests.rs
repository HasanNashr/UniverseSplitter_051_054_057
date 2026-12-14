use godot::prelude::*;

/// Pure helpers behind `tests/world/run_terrain_tileset_tests.gd`.
///
/// The runner keeps the TileSet/resource checks; this class only does the
/// small arithmetic over the atlas constants and the map tile ids that the
/// checks compare against. WorldArt stays the owner of the constants: they are
/// passed in, never duplicated here.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunTerrainTilesetTests {
    base: Base<RefCounted>,
}

fn to_int(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    0
}

#[godot_api]
impl VvRunTerrainTilesetTests {
    /// Base terrain columns: the atlas width minus the animated water frames.
    #[func]
    fn base_columns(columns: i64, water_frames: i64) -> i64 {
        columns - water_frames
    }

    /// Highest tile id a map asks for (0 when the list is empty).
    #[func]
    fn max_tile_id(values: Array<Variant>) -> i64 {
        let mut max_id = 0;
        for value in values.iter_shared() {
            let id = to_int(&value);
            if id > max_id {
                max_id = id;
            }
        }
        max_id
    }

    /// Last shade row a map can use: map_index * 8 + 7.
    #[func]
    fn shade_max_row(map_index: i64) -> i64 {
        map_index * 8 + 7
    }

    /// Atlas coordinate of the animated water base tile for one row.
    #[func]
    fn water_base_tile(row: i64, column: i64) -> Vector2i {
        Vector2i::new(column as i32, row as i32)
    }
}

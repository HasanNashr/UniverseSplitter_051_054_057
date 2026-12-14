use godot::prelude::*;

/// Pure cell plan for the region terrain bake.
///
/// bake_region_terrain.gd stays a SceneTree tool: it loads the region scenes,
/// creates the Terrain/Water TileMapLayer nodes and saves them. This helper
/// owns the legacy map contract math only: the atlas tile per cell and the
/// shade row from the same hash world_view.gd used at runtime, so a fresh bake
/// reproduces the previous visuals exactly.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBakeRegionTerrain {
    base: Base<RefCounted>,
}

const WATER_ID: i64 = 6;
const SHADE_ROWS: u32 = 8;

/// `hash(cell)` in GDScript: the engine's own Variant hash (same murmur3 path
/// world_view.gd relies on at runtime).
fn hash_cell(cell: Vector2i) -> u32 {
    cell.to_variant().hash_u32()
}

fn cell_shade_row(cell: Vector2i, map_index: i64) -> i64 {
    map_index * i64::from(SHADE_ROWS) + i64::from(hash_cell(cell) % SHADE_ROWS)
}

fn to_i64(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    0
}

#[godot_api]
impl VvBakeRegionTerrain {
    /// Shade row for one cell: `map_index * 8 + posmod(hash(cell), 8)`.
    #[func]
    fn shade_row(cell: Vector2i, map_index: i64) -> i64 {
        cell_shade_row(cell, map_index)
    }

    /// Per-cell plan for one region:
    /// {"terrain": {Vector2i: Vector2i}, "water": {Vector2i: Vector2i},
    ///  "water_cells": int}.
    /// `water_column` is `WorldArt.water_column(0)`; it stays authored in
    /// GDScript.
    #[func]
    fn plan(
        tiles: Array<Variant>,
        width: i64,
        height: i64,
        map_index: i64,
        water_column: i64,
    ) -> Dictionary<Variant, Variant> {
        let mut terrain: Dictionary<Variant, Variant> = Dictionary::new();
        let mut water: Dictionary<Variant, Variant> = Dictionary::new();
        let mut water_cells = 0i64;
        if width > 0 && height > 0 && tiles.len() as i64 == width * height {
            for ty in 0..height {
                for tx in 0..width {
                    let cell = Vector2i::new(tx as i32, ty as i32);
                    let id = tiles
                        .get((ty * width + tx) as usize)
                        .map(|value| to_i64(&value))
                        .unwrap_or(0);
                    let row = cell_shade_row(cell, map_index) as i32;
                    if id == WATER_ID {
                        water.insert(
                            &cell.to_variant(),
                            &Vector2i::new(water_column as i32, row).to_variant(),
                        );
                        water_cells += 1;
                    } else {
                        terrain.insert(
                            &cell.to_variant(),
                            &Vector2i::new(id as i32, row).to_variant(),
                        );
                    }
                }
            }
        }
        let mut out = Dictionary::new();
        out.insert("terrain", &terrain.to_variant());
        out.insert("water", &water.to_variant());
        out.insert("water_cells", &water_cells.to_variant());
        out
    }
}

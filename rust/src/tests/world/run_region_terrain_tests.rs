use godot::prelude::*;

/// Pure cell scan behind `tests/world/run_region_terrain_tests.gd`.
///
/// The runner keeps every check (one per cell and condition, exactly as
/// before), the TileSet/scene loading and the failure messages. This class only
/// computes, per painted cell, the booleans those checks consume: uniqueness
/// across both layers, map bounds, atlas bounds and the base/water column rule.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunRegionTerrainTests {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvRunRegionTerrainTests {
    /// Scan one TileMapLayer's cells. `seen` is the shared uniqueness set (it
    /// spans Terrain and Water); the returned dictionary carries the per-cell
    /// results and the updated set.
    #[func]
    fn scan_layer(
        cells: Array<Variant>,
        atlases: Array<Variant>,
        mut seen: Dictionary<Variant, Variant>,
        width: i64,
        height: i64,
        grid: Vector2i,
        base_columns: i64,
        is_water: bool,
    ) -> Dictionary<Variant, Variant> {
        let mut results = Array::<Variant>::new();
        for (index, cell_value) in cells.iter_shared().enumerate() {
            let cell = cell_value.try_to::<Vector2i>().unwrap_or_default();
            let atlas = atlases
                .get(index)
                .and_then(|value| value.try_to::<Vector2i>().ok())
                .unwrap_or_default();
            let key = cell.to_variant();
            let unique = !seen.contains_key(&key);
            seen.insert(&key, &true.to_variant());
            let inside = cell.x >= 0
                && cell.y >= 0
                && (cell.x as i64) < width
                && (cell.y as i64) < height;
            let in_grid =
                atlas.x >= 0 && atlas.y >= 0 && atlas.x < grid.x && atlas.y < grid.y;
            let column_ok = if is_water {
                atlas.x as i64 == base_columns
            } else {
                (atlas.x as i64) < base_columns
            };
            let mut entry = Dictionary::<Variant, Variant>::new();
            entry.insert("cell", &cell.to_variant());
            entry.insert("atlas", &atlas.to_variant());
            entry.insert("unique", &unique.to_variant());
            entry.insert("inside", &inside.to_variant());
            entry.insert("in_grid", &in_grid.to_variant());
            entry.insert("column_ok", &column_ok.to_variant());
            results.push(&entry.to_variant());
        }
        let mut out = Dictionary::new();
        out.insert("results", &results.to_variant());
        out.insert("seen", &seen.to_variant());
        out
    }
}

use godot::prelude::*;

/// Pure shore-target computation for the water shore bake.
///
/// bake_water_shores.gd stays a SceneTree tool: it loads each region scene,
/// repaints the terrain layer and saves it. This helper decides which cells
/// become sand: every orthogonally adjacent cell of a water cell that is in
/// bounds, not water, not solid and still grassy ground. Collision never
/// changes because every repainted cell was already walkable.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBakeWaterShores {
    base: Base<RefCounted>,
}

fn contains_id(ids: &Array<Variant>, id: i64) -> bool {
    ids.iter_shared().any(|value| {
        if let Ok(int_value) = value.try_to::<i64>() {
            return int_value == id;
        }
        if let Ok(float_value) = value.try_to::<f64>() {
            return float_value as i64 == id;
        }
        false
    })
}

#[godot_api]
impl VvBakeWaterShores {
    /// Map of cell -> shade row that must be repainted as sand.
    ///
    /// `terrain_cells` maps Vector2i -> Vector2i atlas coords for every used
    /// terrain cell (source id != -1). `solid_ids` are never repainted and
    /// only `shore_ids` (grassy ground) becomes shore; paths, ice, cave floor
    /// and existing sand keep their identity. First target wins, in water-cell
    /// order and offset order right/left/down/up, exactly like the original
    /// dictionary loop.
    #[func]
    fn shore_targets(
        water_cells: Array<Variant>,
        terrain_cells: Dictionary<Variant, Variant>,
        solid_ids: Array<Variant>,
        shore_ids: Array<Variant>,
    ) -> Dictionary<Variant, Variant> {
        let offsets = [
            Vector2i::new(1, 0),
            Vector2i::new(-1, 0),
            Vector2i::new(0, 1),
            Vector2i::new(0, -1),
        ];
        let mut water: Dictionary<Variant, Variant> = Dictionary::new();
        for cell in water_cells.iter_shared() {
            water.insert(&cell, &true.to_variant());
        }
        let mut targets: Dictionary<Variant, Variant> = Dictionary::new();
        for cell in water_cells.iter_shared() {
            let Ok(base) = cell.try_to::<Vector2i>() else {
                continue;
            };
            for offset in offsets {
                let neighbour = base + offset;
                let key = neighbour.to_variant();
                if water.contains_key(&key) || targets.contains_key(&key) {
                    continue;
                }
                let Some(atlas_value) = terrain_cells.get(&key) else {
                    continue;
                };
                let Ok(atlas) = atlas_value.try_to::<Vector2i>() else {
                    continue;
                };
                if contains_id(&solid_ids, atlas.x as i64) {
                    continue;
                }
                if !contains_id(&shore_ids, atlas.x as i64) {
                    continue;
                }
                targets.insert(&key, &atlas.y.to_variant());
            }
        }
        targets
    }
}

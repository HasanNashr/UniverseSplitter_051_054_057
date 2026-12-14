use godot::prelude::*;

use crate::core::rpg::result::variant_str;

/// Port of `scripts/world/region_layout.gd`: authored entity placement for the
/// world regions.
///
/// The script keeps the loaded templates, the per-map dictionaries and every
/// Node/ResourceLoader operation. This helper owns the pure lookups over the
/// collected dictionaries: the region path table, the flattened collision
/// tiles, anchors, counts and ids.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRegionLayout {
    base: Base<RefCounted>,
}

fn dict_field(source: &Dictionary<Variant, Variant>, key: &str) -> Dictionary<Variant, Variant> {
    source
        .get(key)
        .and_then(|value| value.try_to::<Dictionary<Variant, Variant>>().ok())
        .unwrap_or_default()
}

#[godot_api]
impl VvRegionLayout {
    /// `REGION_SCENES.get(map_index, "")`; the constant stays in GDScript and
    /// is passed in.
    #[func]
    fn region_path(scenes: Dictionary<Variant, Variant>, map_index: i64) -> GString {
        scenes
            .get(&map_index.to_variant())
            .map(|value| variant_str(&value))
            .unwrap_or_default()
    }

    /// Flattened tile ids for collision, in maps.json order. Returns null when
    /// the scene does not cover the whole authored map (w x h).
    #[func]
    fn tiles(layers: Dictionary<Variant, Variant>, width: i64, height: i64) -> Variant {
        if width <= 0 || height <= 0 {
            return Variant::nil();
        }
        let terrain = dict_field(&layers, "terrain");
        let water = dict_field(&layers, "water");
        let total = width * height;
        let mut out = vec![0_i64; total as usize];
        let mut covered = 0_i64;
        for (key, value) in terrain.iter_shared() {
            let cell = key.try_to::<Vector2i>().unwrap_or_default();
            if cell.x < 0 || cell.y < 0 || cell.x as i64 >= width || cell.y as i64 >= height {
                return Variant::nil();
            }
            let atlas = value.try_to::<Vector2i>().unwrap_or_default();
            out[(cell.y as i64 * width + cell.x as i64) as usize] = atlas.x as i64;
            covered += 1;
        }
        for (key, _value) in water.iter_shared() {
            let cell = key.try_to::<Vector2i>().unwrap_or_default();
            if cell.x < 0 || cell.y < 0 || cell.x as i64 >= width || cell.y as i64 >= height {
                return Variant::nil();
            }
            out[(cell.y as i64 * width + cell.x as i64) as usize] = 6;
            covered += 1;
        }
        if covered != total {
            return Variant::nil();
        }
        let mut arr = Array::<Variant>::new();
        for value in out {
            arr.push(&value.to_variant());
        }
        arr.to_variant()
    }

    /// The authored anchor for one entity, or null when the kind/id has no
    /// marker (the caller then keeps the legacy contract value).
    #[func]
    fn anchor(
        anchors: Dictionary<Variant, Variant>,
        kind: GString,
        stable_id: GString,
    ) -> Variant {
        let per_kind = dict_field(&anchors, &kind.to_string());
        per_kind
            .get(&stable_id.to_variant())
            .unwrap_or_else(|| Variant::nil())
    }

    /// Total anchors across every kind for one map.
    #[func]
    fn count(anchors: Dictionary<Variant, Variant>) -> i64 {
        let mut total = 0;
        for (_kind, value) in anchors.iter_shared() {
            if let Ok(per_kind) = value.try_to::<Dictionary<Variant, Variant>>() {
                total += per_kind.len() as i64;
            }
        }
        total
    }

    /// Stable ids of one entity kind, in authoring order.
    #[func]
    fn ids(anchors: Dictionary<Variant, Variant>, kind: GString) -> Array<Variant> {
        dict_field(&anchors, &kind.to_string()).keys_array()
    }

    /// True when the region scene has a painted Terrain TileMapLayer.
    #[func]
    fn has_terrain(layers: Dictionary<Variant, Variant>) -> bool {
        !dict_field(&layers, "terrain").is_empty()
    }
}

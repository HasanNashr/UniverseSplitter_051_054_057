use godot::prelude::*;

/// Pure lookup logic behind FootstepSurfaceSet.
///
/// The GDScript Resource keeps the exported `surfaces` array and
/// `default_surface`; this helper picks which surface index answers a tile id
/// (first match wins, unknown tiles fall back to the default-named profile,
/// then to the first profile). The shim maps the index back to the resource,
/// so Rust never needs to hold Godot objects.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvFootstepSurfaceSet {
    base: Base<RefCounted>,
}

fn contains_tile(tile_ids: &Array<Variant>, tile_id: i64) -> bool {
    for id in tile_ids.iter_shared() {
        if let Ok(int_value) = id.try_to::<i64>() {
            if int_value == tile_id {
                return true;
            }
        } else if let Ok(float_value) = id.try_to::<f64>() {
            if float_value as i64 == tile_id {
                return true;
            }
        }
    }
    false
}

fn matching_index(tile_ids_per_surface: &Array<Variant>, tile_id: i64) -> i64 {
    for (index, entry) in tile_ids_per_surface.iter_shared().enumerate() {
        let Ok(tile_ids) = entry.try_to::<Array<Variant>>() else {
            continue;
        };
        if contains_tile(&tile_ids, tile_id) {
            return index as i64;
        }
    }
    -1
}

fn default_index(surface_names: &Array<Variant>, default_surface: &GString) -> i64 {
    for (index, entry) in surface_names.iter_shared().enumerate() {
        let Ok(name) = entry.try_to::<GString>() else {
            continue;
        };
        if name == *default_surface {
            return index as i64;
        }
    }
    if let Some(first) = surface_names.get(0) {
        if !first.is_nil() {
            return 0;
        }
    }
    -1
}

#[godot_api]
impl VvFootstepSurfaceSet {
    /// First surface whose tile list contains `tile_id`, or -1.
    #[func]
    fn find_index(tile_ids_per_surface: Array<Variant>, tile_id: i64) -> i64 {
        matching_index(&tile_ids_per_surface, tile_id)
    }

    /// Index of the default-named surface, else the first non-null one, else -1.
    #[func]
    fn fallback_index(surface_names: Array<Variant>, default_surface: GString) -> i64 {
        default_index(&surface_names, &default_surface)
    }

    /// Resolved surface name for a tile: match, then fallback, then the name
    /// of a fresh FootstepSurface (passed in so the default stays in GDScript).
    #[func]
    fn surface_name(
        tile_ids_per_surface: Array<Variant>,
        surface_names: Array<Variant>,
        default_surface: GString,
        tile_id: i64,
        missing_name: GString,
    ) -> GString {
        let mut index = matching_index(&tile_ids_per_surface, tile_id);
        if index < 0 {
            index = default_index(&surface_names, &default_surface);
        }
        if index < 0 {
            return missing_name;
        }
        surface_names
            .get(index as usize)
            .and_then(|name| name.try_to::<GString>().ok())
            .unwrap_or(missing_name)
    }
}

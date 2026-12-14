use godot::prelude::*;

use crate::core::rpg::result::{variant_bool, variant_i64};

/// Port of `scripts/ui/v2/vf_map_v2.gd`: the Vector Flow V2 map page.
///
/// The script stays a VBoxContainer node (chips, preview, route drawing) and
/// keeps every RpgSession read. This helper owns the pure decisions: visited
/// regions, exploration status, route-resize state, the region detail line and
/// the journal entry lookup.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfMapV2 {
    base: Base<RefCounted>,
}

fn int_at(source: &Dictionary<Variant, Variant>, key: &str, default: i64) -> i64 {
    source
        .get(key)
        .map(|value| variant_i64(&value))
        .unwrap_or(default)
}

fn discovered(region: i64, map_id: i64, explored: &Array<Variant>) -> bool {
    if region == map_id {
        return true;
    }
    if region < 0 {
        return false;
    }
    explored
        .get(region as usize)
        .map(|value| variant_bool(&value))
        .unwrap_or(false)
}

#[godot_api]
impl VvVfMapV2 {
    /// `_is_discovered`: the current map always counts, else the journal flag.
    #[func]
    fn is_discovered(region: i64, map_id: i64, explored: Array<Variant>) -> bool {
        discovered(region, map_id, &explored)
    }

    /// `_exploration_status`: current / visited / not visited.
    #[func]
    fn exploration_status(region: i64, map_id: i64, explored: Array<Variant>) -> GString {
        if region == map_id {
            return GString::from("Lokasi saat ini");
        }
        if discovered(region, map_id, &explored) {
            GString::from("Dikunjungi")
        } else {
            GString::from("Belum dikunjungi")
        }
    }

    /// `"<region name>  ·  <status>"` header line.
    #[func]
    fn name_text(map_name: GString, status: GString) -> GString {
        GString::from(format!("{}  ·  {}", map_name, status).as_str())
    }

    /// `_resize_routes`: `{compact, min_height}` for the route slot.
    #[func]
    fn resize_state(
        width: f64,
        breakpoint: i64,
        compact_route_height: i64,
        route_height: f64,
    ) -> Dictionary<Variant, Variant> {
        let compact = width < breakpoint as f64;
        let min_height = if compact {
            (compact_route_height as f64).min(route_height)
        } else {
            route_height
        };
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("compact", &compact.to_variant());
        out.insert("min_height", &min_height.to_variant());
        out
    }

    /// Region detail line: live counters when visited, else the hint.
    #[func]
    fn detail_text(entry: Dictionary<Variant, Variant>, visited: bool) -> GString {
        if visited {
            GString::from(
                format!(
                    "Musuh dikalahkan {}/{}  ·  Pengawas {}/{}",
                    int_at(&entry, "enemies_cleared", 0),
                    int_at(&entry, "enemies_total", 0),
                    int_at(&entry, "trainers_cleared", 0),
                    int_at(&entry, "trainers_total", 0)
                )
                .as_str(),
            )
        } else {
            GString::from("Pratinjau lokal terbuka setelah wilayah dikunjungi.")
        }
    }

    /// `_entry_for`: the journal map entry whose index matches, else empty.
    #[func]
    fn entry_for(
        entries: Array<Variant>,
        map: i64,
    ) -> Dictionary<Variant, Variant> {
        for entry in entries.iter_shared() {
            if let Ok(dict) = entry.try_to::<Dictionary<Variant, Variant>>() {
                if int_at(&dict, "index", -1) == map {
                    return dict;
                }
            }
        }
        Dictionary::new()
    }
}

use godot::prelude::*;

/// Pure terrain-mask and layout geometry for tools/build_vol2_test_scenes.gd.
///
/// The SceneTree script still composes, paints and saves the scenes; this
/// helper computes blob masks, pattern foregrounds, procedural blobs/lanes,
/// the benchmark layout and the metadata lookups. MAP_W, MAP_H, TEST_PATTERN,
/// FAMILY_SOURCES and the source ids stay in the GDScript file as constants.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBuildVol2TestScenes {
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

fn cell_key(x: i64, y: i64) -> Variant {
    Vector2i::new(x as i32, y as i32).to_variant()
}

fn has_cell(foreground: &Dictionary<Variant, Variant>, x: i64, y: i64) -> bool {
    foreground.contains_key(&cell_key(x, y))
}

fn blob_into(
    center: Vector2,
    radii: Vector2,
    wobble: f64,
    phase: f64,
    map_w: i64,
    map_h: i64,
    into: &mut Dictionary<Variant, Variant>,
) {
    let center_x = center.x as f64;
    let center_y = center.y as f64;
    let radius_x = radii.x as f64;
    let radius_y = radii.y as f64;
    for y in (center_y - radius_y - 2.0) as i64..(center_y + radius_y + 3.0) as i64 {
        for x in (center_x - radius_x - 2.0) as i64..(center_x + radius_x + 3.0) as i64 {
            if x < 0 || y < 0 || x >= map_w || y >= map_h {
                continue;
            }
            let dx = (x as f64 + 0.5 - center_x) / radius_x;
            let dy = (y as f64 + 0.5 - center_y) / radius_y;
            let angle = dy.atan2(dx);
            let limit =
                1.0 + wobble * (angle * 3.0 + phase).sin() + 0.06 * (angle * 7.0 - phase).sin();
            if Vector2::new(dx as f32, dy as f32).length() as f64 <= limit {
                into.insert(&cell_key(x, y), &true.to_variant());
            }
        }
    }
}

fn lane_into(
    from: Vector2,
    to: Vector2,
    width: f64,
    map_w: i64,
    map_h: i64,
    into: &mut Dictionary<Variant, Variant>,
) {
    let steps = (from.distance_to(to) as f64 * 3.0) as i64 + 1;
    for i in 0..=steps {
        let weight = i as f64 / steps as f64;
        let point = from.lerp(to, weight as f32);
        for y in (point.y as f64 - width) as i64..=(point.y as f64 + width) as i64 {
            for x in (point.x as f64 - width) as i64..=(point.x as f64 + width) as i64 {
                if x < 0 || y < 0 || x >= map_w || y >= map_h {
                    continue;
                }
                let probe = Vector2::new(x as f32 + 0.5, y as f32 + 0.5);
                if probe.distance_to(point) as f64 <= width {
                    into.insert(&cell_key(x, y), &true.to_variant());
                }
            }
        }
    }
}

#[godot_api]
impl VvBuildVol2TestScenes {
    /// 8-neighbor blob mask; diagonals only count when both adjacent
    /// cardinals do.
    #[func]
    fn mask(x: i64, y: i64, foreground: Dictionary<Variant, Variant>) -> i64 {
        let n = has_cell(&foreground, x, y - 1);
        let e = has_cell(&foreground, x + 1, y);
        let s = has_cell(&foreground, x, y + 1);
        let w = has_cell(&foreground, x - 1, y);
        let ne = n && e && has_cell(&foreground, x + 1, y - 1);
        let se = e && s && has_cell(&foreground, x + 1, y + 1);
        let sw = s && w && has_cell(&foreground, x - 1, y + 1);
        let nw = w && n && has_cell(&foreground, x - 1, y - 1);
        let mut mask: i64 = 0;
        if n {
            mask |= 1;
        }
        if ne {
            mask |= 2;
        }
        if e {
            mask |= 4;
        }
        if se {
            mask |= 8;
        }
        if s {
            mask |= 16;
        }
        if sw {
            mask |= 32;
        }
        if w {
            mask |= 64;
        }
        if nw {
            mask |= 128;
        }
        mask
    }

    /// Foreground cells of an ASCII pattern (`1` = foreground).
    #[func]
    fn pattern_foreground(pattern: Array<Variant>) -> Dictionary<Variant, Variant> {
        let mut foreground: Dictionary<Variant, Variant> = Dictionary::new();
        for (y, row) in pattern.iter_shared().enumerate() {
            let Ok(row) = row.try_to::<GString>() else {
                continue;
            };
            for (x, ch) in row.to_string().chars().enumerate() {
                if ch == '1' {
                    foreground.insert(&cell_key(x as i64, y as i64), &true.to_variant());
                }
            }
        }
        foreground
    }

    /// Wobbling ellipse of cells, clipped to the map.
    #[func]
    fn blob(
        center: Vector2,
        radii: Vector2,
        wobble: f64,
        phase: f64,
        map_w: i64,
        map_h: i64,
    ) -> Dictionary<Variant, Variant> {
        let mut into: Dictionary<Variant, Variant> = Dictionary::new();
        blob_into(center, radii, wobble, phase, map_w, map_h, &mut into);
        into
    }

    /// Thick line of cells between two points, clipped to the map.
    #[func]
    fn lane(
        from: Vector2,
        to: Vector2,
        width: f64,
        map_w: i64,
        map_h: i64,
    ) -> Dictionary<Variant, Variant> {
        let mut into: Dictionary<Variant, Variant> = Dictionary::new();
        lane_into(from, to, width, map_w, map_h, &mut into);
        into
    }

    /// Benchmark layout: path, plaza and water cell sets, keyed
    /// "path"/"plaza"/"water".
    #[func]
    fn layout(map_w: i64, map_h: i64) -> Dictionary<Variant, Variant> {
        let mut path: Dictionary<Variant, Variant> = Dictionary::new();
        let mut plaza: Dictionary<Variant, Variant> = Dictionary::new();
        let mut water: Dictionary<Variant, Variant> = Dictionary::new();
        for x in 0..map_w {
            let center = 19.0 + (x as f64 * 0.22).sin() * 1.1;
            let half = 1.4 + (x as f64 * 0.13 + 1.0).sin() * 0.5;
            let start = (center - half).round() as i64;
            let end = (center + half).round() as i64;
            for y in start..=end {
                path.insert(&cell_key(x, y), &true.to_variant());
            }
        }
        blob_into(
            Vector2::new(25.5, 19.0),
            Vector2::new(7.5, 6.3),
            0.10,
            0.7,
            map_w,
            map_h,
            &mut plaza,
        );
        for cell in plaza.keys_shared() {
            path.insert(&cell, &true.to_variant());
        }
        lane_into(
            Vector2::new(23.0, 24.0),
            Vector2::new(16.0, 29.5),
            1.6,
            map_w,
            map_h,
            &mut path,
        );
        lane_into(
            Vector2::new(9.5, 14.0),
            Vector2::new(9.5, 18.5),
            1.2,
            map_w,
            map_h,
            &mut path,
        );
        lane_into(
            Vector2::new(38.0, 13.5),
            Vector2::new(38.0, 18.5),
            1.2,
            map_w,
            map_h,
            &mut path,
        );
        blob_into(
            Vector2::new(9.0, 29.5),
            Vector2::new(5.4, 4.2),
            0.12,
            2.1,
            map_w,
            map_h,
            &mut water,
        );
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("path", &path.to_variant());
        out.insert("plaza", &plaza.to_variant());
        out.insert("water", &water.to_variant());
        out
    }

    /// mask -> [Vector2i, ...] index built from the pack metadata.
    #[func]
    fn mask_lookup(meta: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        let mut by_mask: Dictionary<Variant, Variant> = Dictionary::new();
        let Some(tiles_value) = meta.get("tiles") else {
            return by_mask;
        };
        let Ok(tiles) = tiles_value.try_to::<Array<Variant>>() else {
            return by_mask;
        };
        for entry in tiles.iter_shared() {
            let Ok(entry) = entry.try_to::<Dictionary<Variant, Variant>>() else {
                continue;
            };
            let Some(mask_value) = entry.get("mask") else {
                continue;
            };
            let mask = to_i64(&mask_value);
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
            let mut list: Array<Variant> = by_mask
                .get(&mask.to_variant())
                .and_then(|value| value.try_to::<Array<Variant>>().ok())
                .unwrap_or_default();
            list.push(&cell.to_variant());
            by_mask.insert(&mask.to_variant(), &list.to_variant());
        }
        by_mask
    }

    /// Every atlas cell listed in the pack metadata, in file order.
    #[func]
    fn atlas_cells(meta: Dictionary<Variant, Variant>) -> Array<Variant> {
        let mut cells = Array::<Variant>::new();
        let Some(tiles_value) = meta.get("tiles") else {
            return cells;
        };
        let Ok(tiles) = tiles_value.try_to::<Array<Variant>>() else {
            return cells;
        };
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
            cells.push(&Vector2i::new(x as i32, y as i32).to_variant());
        }
        cells
    }

    /// Deterministic variant index: `absi(hash(cell)) % count`.
    #[func]
    fn variant_index(cell: Vector2i, variant_count: i64) -> i64 {
        if variant_count <= 0 {
            return 0;
        }
        let cell_hash = cell.to_variant().hash_u32() as i64;
        cell_hash.wrapping_abs() % variant_count
    }
}

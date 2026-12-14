use godot::prelude::*;

/// Pure helpers behind `tests/world/run_region_layout_tests.gd`.
///
/// The runner keeps the scene/Node walking and every check; this class only
/// owns the value utilities: the tolerant recursive compare used by the
/// identity checks, the independent legacy anchor formula and the small
/// record accessors. TILE stays in the GDScript file and is passed in.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunRegionLayoutTests {
    base: Base<RefCounted>,
}

fn to_float(value: &Variant) -> f64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value as f64;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value;
    }
    0.0
}

fn plain_array(value: &Variant) -> Array<Variant> {
    value.try_to::<Array<Variant>>().unwrap_or_default()
}

fn array_float(values: &Array<Variant>, index: i64) -> f64 {
    values
        .get(index as usize)
        .map(|value| to_float(&value))
        .unwrap_or(0.0)
}

/// Recursive value compare with float tolerance: legacy JSON mixes ints and
/// floats for the same field.
fn same_value(a: &Variant, b: &Variant) -> bool {
    let type_a = a.get_type();
    let type_b = b.get_type();
    if type_a == VariantType::DICTIONARY && type_b == VariantType::DICTIONARY {
        let dict_a = a
            .try_to::<Dictionary<Variant, Variant>>()
            .unwrap_or_default();
        let dict_b = b
            .try_to::<Dictionary<Variant, Variant>>()
            .unwrap_or_default();
        if dict_a.len() != dict_b.len() {
            return false;
        }
        for (key, value) in dict_a.iter_shared() {
            match dict_b.get(&key) {
                Some(other) => {
                    if !same_value(&value, &other) {
                        return false;
                    }
                }
                None => return false,
            }
        }
        return true;
    }
    if type_a == VariantType::ARRAY && type_b == VariantType::ARRAY {
        let arr_a = plain_array(a);
        let arr_b = plain_array(b);
        if arr_a.len() != arr_b.len() {
            return false;
        }
        for index in 0..arr_a.len() {
            let left = arr_a.get(index).unwrap_or_default();
            let right = arr_b.get(index).unwrap_or_default();
            if !same_value(&left, &right) {
                return false;
            }
        }
        return true;
    }
    let numeric_a = type_a == VariantType::INT || type_a == VariantType::FLOAT;
    let numeric_b = type_b == VariantType::INT || type_b == VariantType::FLOAT;
    if numeric_a && numeric_b {
        return (to_float(a) - to_float(b)).abs() <= 0.0001;
    }
    a == b
}

/// The legacy anchor for a record, written independently of world_defs.gd so a
/// wrong anchor formula cannot agree with itself.
fn legacy_anchor_value(kind: &str, rec: &Dictionary<Variant, Variant>, tile_px: f64) -> Vector2 {
    match kind {
        "npcs" => {
            let position = plain_array(&rec.get("position").unwrap_or_default());
            Vector2::new(
                (array_float(&position, 0) + 8.0) as f32,
                (array_float(&position, 1) + 8.0) as f32,
            )
        }
        "signs" | "chests" | "plates" => {
            let tile = plain_array(&rec.get("tile").unwrap_or_default());
            Vector2::new(
                (array_float(&tile, 0) * tile_px + 8.0) as f32,
                (array_float(&tile, 1) * tile_px + 8.0) as f32,
            )
        }
        "portals" => {
            let rect = plain_array(&rec.get("rect").unwrap_or_default());
            Vector2::new(
                (array_float(&rect, 0) + array_float(&rect, 2) * 0.5) as f32,
                (array_float(&rect, 1) + array_float(&rect, 3) * 0.5) as f32,
            )
        }
        "gates" => {
            let rect = plain_array(&rec.get("rect_px").unwrap_or_default());
            Vector2::new(
                (array_float(&rect, 0) + array_float(&rect, 2) * 0.5) as f32,
                (array_float(&rect, 1) + array_float(&rect, 3)) as f32,
            )
        }
        "enemies" => {
            let center = plain_array(&rec.get("center").unwrap_or_default());
            Vector2::new(
                array_float(&center, 0) as f32,
                array_float(&center, 1) as f32,
            )
        }
        "trainers" => {
            let patrol = rec
                .get("patrol")
                .and_then(|value| value.try_to::<Dictionary<Variant, Variant>>().ok())
                .unwrap_or_default();
            let a = plain_array(&patrol.get("a").unwrap_or_default());
            Vector2::new(
                (array_float(&a, 0) + 8.0) as f32,
                (array_float(&a, 1) + 8.0) as f32,
            )
        }
        _ => Vector2::ZERO,
    }
}

#[godot_api]
impl VvRunRegionLayoutTests {
    #[func]
    fn same(a: Variant, b: Variant) -> bool {
        same_value(&a, &b)
    }

    /// Legacy anchor; `tile_px` is the GDScript TILE constant.
    #[func]
    fn legacy_anchor(
        kind: GString,
        rec: Dictionary<Variant, Variant>,
        tile_px: f64,
    ) -> Vector2 {
        legacy_anchor_value(&kind.to_string(), &rec, tile_px)
    }

    /// First two components of `rec[key]` as a Vector2.
    #[func]
    fn pair(rec: Dictionary<Variant, Variant>, key: GString) -> Vector2 {
        let values = rec
            .get(&key.to_variant())
            .map(|value| plain_array(&value))
            .unwrap_or_default();
        Vector2::new(
            array_float(&values, 0) as f32,
            array_float(&values, 1) as f32,
        )
    }

    /// First two components of `rec[key]` as a Vector2i.
    #[func]
    fn tile(rec: Dictionary<Variant, Variant>, key: GString) -> Vector2i {
        let values = rec
            .get(&key.to_variant())
            .map(|value| plain_array(&value))
            .unwrap_or_default();
        Vector2i::new(
            array_float(&values, 0) as i32,
            array_float(&values, 1) as i32,
        )
    }
}

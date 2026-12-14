use std::collections::BTreeSet;

use godot::prelude::*;

/// Pure helpers for the save-continuity runner (tests/ui/run_save_continuity.gd).
///
/// The runner, its checks and its golden values stay in GDScript (the oracle);
/// only the snapshot diffing helpers are mirrored here. `collect_diff` appends
/// one human readable line per mismatch, exactly like the GDScript original.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunSaveContinuity {
    base: Base<RefCounted>,
}

/// Godot's CMP_EPSILON: `is_equal_approx` tolerance floor.
const CMP_EPSILON: f64 = 0.00001;

/// Mirror of Godot's `is_equal_approx` for two floats.
fn is_equal_approx(left: f64, right: f64) -> bool {
    if left == right {
        return true;
    }
    let mut tolerance = CMP_EPSILON * left.abs();
    if tolerance < CMP_EPSILON {
        tolerance = CMP_EPSILON;
    }
    (left - right).abs() < tolerance
}

/// Numeric Variant to f64: int first, then float (JSON loads ints).
fn to_f64(value: &Variant) -> Option<f64> {
    if let Ok(int_value) = value.try_to::<i64>() {
        return Some(int_value as f64);
    }
    value.try_to::<f64>().ok()
}

/// Mirror of GDScript `int(value)` for the keys the runner sees.
fn variant_to_int(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    if let Ok(text) = value.try_to::<GString>() {
        return text.to_string().trim().parse::<i64>().unwrap_or(0);
    }
    if let Ok(flag) = value.try_to::<bool>() {
        return i64::from(flag);
    }
    0
}

fn is_number(value: &Variant) -> bool {
    matches!(value.get_type(), VariantType::INT | VariantType::FLOAT)
}

/// Mirror of `_find_key`: first dictionary entry whose `str(key)` matches.
fn find_key_in(data: &Dictionary<Variant, Variant>, key: &str) -> Variant {
    for (candidate, value) in data.iter_shared() {
        if candidate.to_string() == key {
            return value;
        }
    }
    Variant::nil()
}

fn push_line(out: &mut Array<Variant>, line: String) {
    out.push(&GString::from(line.as_str()).to_variant());
}

fn collect_diff_into(path: &str, a: &Variant, b: &Variant, out: &mut Array<Variant>) {
    if let (Ok(dict_a), Ok(dict_b)) = (
        a.try_to::<Dictionary<Variant, Variant>>(),
        b.try_to::<Dictionary<Variant, Variant>>(),
    ) {
        // Union of both key sets, compared as strings and sorted.
        let mut keys: BTreeSet<String> = BTreeSet::new();
        for (key, _) in dict_a.iter_shared() {
            keys.insert(key.to_string());
        }
        for (key, _) in dict_b.iter_shared() {
            keys.insert(key.to_string());
        }
        for key in keys {
            let left = find_key_in(&dict_a, &key);
            let right = find_key_in(&dict_b, &key);
            collect_diff_into(&format!("{path}.{key}"), &left, &right, out);
        }
        return;
    }
    if let (Ok(array_a), Ok(array_b)) = (a.try_to::<Array<Variant>>(), b.try_to::<Array<Variant>>())
    {
        if array_a.len() != array_b.len() {
            push_line(
                out,
                format!("{path} size {} != {}", array_a.len(), array_b.len()),
            );
            return;
        }
        for index in 0..array_a.len() {
            let left = array_a.get(index).unwrap_or_else(Variant::nil);
            let right = array_b.get(index).unwrap_or_else(Variant::nil);
            collect_diff_into(&format!("{path}[{index}]"), &left, &right, out);
        }
        return;
    }
    if is_number(a) && is_number(b) {
        let left = to_f64(a).unwrap_or(0.0);
        let right = to_f64(b).unwrap_or(0.0);
        if !is_equal_approx(left, right) {
            push_line(out, format!("{path} {a} != {b}"));
        }
        return;
    }
    if a != b {
        push_line(out, format!("{path} {a} != {b}"));
    }
}

#[godot_api]
impl VvRunSaveContinuity {
    /// Mirror of `_collect_diff`: one line per mismatch, appended to `out`.
    #[func]
    fn collect_diff(path: GString, a: Variant, b: Variant, mut out: Array<Variant>) {
        collect_diff_into(&path.to_string(), &a, &b, &mut out);
    }

    /// Mirror of `_find_key`: lookup by `str(key)`, null when absent.
    #[func]
    fn find_key(data: Dictionary<Variant, Variant>, key: GString) -> Variant {
        find_key_in(&data, &key.to_string())
    }

    /// Mirror of `_sorted_string_keys`.
    #[func]
    fn sorted_string_keys(data: Dictionary<Variant, Variant>) -> Array<Variant> {
        let mut keys: Vec<String> = data.keys_shared().map(|key| key.to_string()).collect();
        keys.sort();
        keys.iter()
            .map(|key| GString::from(key.as_str()).to_variant())
            .collect()
    }

    /// Mirror of `_sorted_int_keys`.
    #[func]
    fn sorted_int_keys(data: Dictionary<Variant, Variant>) -> Array<Variant> {
        let mut keys: Vec<i64> = data.keys_shared().map(|key| variant_to_int(&key)).collect();
        keys.sort();
        keys.iter().map(|key| key.to_variant()).collect()
    }

    /// Report line only; the runner decides the exit code from its own counters.
    #[func]
    fn summary(checks: i64, failures: i64) -> GString {
        GString::from(format!("== SAVE CONTINUITY: {checks} checks, {failures} failures").as_str())
    }
}

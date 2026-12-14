use godot::prelude::*;

/// Port of `core/rpg/result.gd`: uniform command result `{ok, reason, ...extra}`.
/// Rules never mutate on a failed result, and every disabled control can quote
/// `reason` verbatim.
///
/// This module also hosts the small Variant-conversion helpers shared by the
/// other rpg ports (catalog, inventory_state, journal_state, party_state), so
/// every module does not duplicate the same GDScript-coercion rules.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvResult {
    base: Base<RefCounted>,
}

/// GDScript `int(value)` for the shapes the legacy data can hold: int, float,
/// bool and string. A string keeps its numeric prefix (`int("12abc") == 12`)
/// and falls back to 0, exactly like the engine.
pub(crate) fn variant_i64(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    if let Ok(flag) = value.try_to::<bool>() {
        return i64::from(flag);
    }
    if let Ok(text) = value.try_to::<GString>() {
        return parse_int_prefix(text.to_string().as_str());
    }
    0
}

/// GDScript `float(value)` for int, float, bool and string values.
pub(crate) fn variant_f64(value: &Variant) -> f64 {
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value;
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value as f64;
    }
    if let Ok(flag) = value.try_to::<bool>() {
        return if flag { 1.0 } else { 0.0 };
    }
    if let Ok(text) = value.try_to::<GString>() {
        return text
            .to_string()
            .trim()
            .parse::<f64>()
            .unwrap_or(0.0);
    }
    0.0
}

/// GDScript `bool(value)`.
pub(crate) fn variant_bool(value: &Variant) -> bool {
    if let Ok(flag) = value.try_to::<bool>() {
        return flag;
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value != 0;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value != 0.0;
    }
    if let Ok(text) = value.try_to::<GString>() {
        return !text.is_empty();
    }
    false
}

/// GDScript `str(value)` (nil renders as `<null>`, like the engine).
pub(crate) fn variant_str(value: &Variant) -> GString {
    value.stringify()
}

/// Any Array Variant (typed or not) as a plain `Array<Variant>`.
///
/// A typed GDScript array (`Array[String]`, `Array[bool]`, ...) is rejected by
/// a direct `try_to::<Array<Variant>>()`; iterating it as an `AnyArray` keeps
/// the values without changing the element type.
pub(crate) fn variant_array(value: &Variant) -> Array<Variant> {
    if let Ok(array) = value.try_to::<Array<Variant>>() {
        return array;
    }
    if let Ok(any) = value.try_to::<AnyArray>() {
        let mut out = Array::<Variant>::new();
        for index in 0..any.len() {
            if let Some(item) = any.get(index) {
                out.push(&item);
            }
        }
        return out;
    }
    Array::new()
}

/// Dictionary entry as an Array (missing or wrong type -> empty).
pub(crate) fn dict_array(dict: &Dictionary<Variant, Variant>, key: &str) -> Array<Variant> {
    dict.get(key)
        .map(|value| variant_array(&value))
        .unwrap_or_default()
}

/// Dictionary entry as a Dictionary (missing or wrong type -> empty).
pub(crate) fn dict_dict(
    dict: &Dictionary<Variant, Variant>,
    key: &str,
) -> Dictionary<Variant, Variant> {
    dict.get(key)
        .and_then(|value| value.try_to::<Dictionary<Variant, Variant>>().ok())
        .unwrap_or_default()
}

/// Element of an Array as a Dictionary (missing or wrong type -> empty).
pub(crate) fn array_dict(array: &Array<Variant>, index: usize) -> Dictionary<Variant, Variant> {
    array
        .get(index)
        .and_then(|value| value.try_to::<Dictionary<Variant, Variant>>().ok())
        .unwrap_or_default()
}

fn parse_int_prefix(text: &str) -> i64 {
    let trimmed = text.trim();
    let mut end = 0;
    let mut seen_digit = false;
    for (index, ch) in trimmed.char_indices() {
        if index == 0 && (ch == '+' || ch == '-') {
            end = ch.len_utf8();
            continue;
        }
        if ch.is_ascii_digit() {
            end = index + ch.len_utf8();
            seen_digit = true;
        } else {
            break;
        }
    }
    if !seen_digit {
        return 0;
    }
    trimmed[..end].parse::<i64>().unwrap_or(0)
}

#[godot_api]
impl VvResult {
    #[func]
    pub(crate) fn ok(fields: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("ok", &true.to_variant());
        out.insert("reason", &GString::new().to_variant());
        out.extend_dictionary(&fields, true);
        out
    }

    #[func]
    pub(crate) fn fail(
        reason: GString,
        fields: Dictionary<Variant, Variant>,
    ) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("ok", &false.to_variant());
        out.insert("reason", &reason.to_variant());
        out.extend_dictionary(&fields, true);
        out
    }
}

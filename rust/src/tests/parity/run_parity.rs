use godot::prelude::*;

/// Pure helpers for `tests/parity/run_parity.gd`.
///
/// The harness, the checks and the golden comparisons stay in GDScript: they
/// are the oracle that compares the Godot result against the frozen legacy v1
/// contract. This class only owns engine-free normalization helpers, so the
/// comparator itself is never ported.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunParity {
    base: Base<RefCounted>,
}

/// GDScript `int(value)` for the value kinds the codec JSON produces.
fn to_i64(value: &Variant) -> i64 {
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

/// GDScript `str(value)` for the value kinds the codec JSON produces.
fn to_text(value: &Variant) -> GString {
    if let Ok(text) = value.try_to::<GString>() {
        return text;
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return GString::from(int_value.to_string().as_str());
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return GString::from(float_value.to_string().as_str());
    }
    if let Ok(flag) = value.try_to::<bool>() {
        return GString::from(if flag { "true" } else { "false" });
    }
    GString::new()
}

fn plain_array(value: &Variant) -> Array<Variant> {
    value.try_to::<Array<Variant>>().unwrap_or_default()
}

fn plain_dict(value: &Variant) -> Dictionary<Variant, Variant> {
    value
        .try_to::<Dictionary<Variant, Variant>>()
        .unwrap_or_default()
}

#[godot_api]
impl VvRunParity {
    /// JSON numbers arrive as floats; the matrix comparator works on ints.
    #[func]
    fn int_matrix(rows: Variant) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        for row in plain_array(&rows).iter_shared() {
            let mut out_row = Array::<Variant>::new();
            for cell in plain_array(&row).iter_shared() {
                out_row.push(&to_i64(&cell).to_variant());
            }
            out.push(&out_row.to_variant());
        }
        out
    }

    /// Raw legacy JSON of the `v2-valid` job-progress case ("" when absent).
    #[func]
    fn job_v2_input(codec: Dictionary<Variant, Variant>) -> GString {
        let cases = codec
            .get("job_progress")
            .map(|entry| plain_dict(&entry))
            .and_then(|entry| entry.get("cases"))
            .map(|cases| plain_array(&cases))
            .unwrap_or_default();
        for entry in cases.iter_shared() {
            let entry = plain_dict(&entry);
            if to_text(&entry.get("id").unwrap_or_default()).to_string() == "v2-valid" {
                return to_text(&entry.get("input").unwrap_or_default());
            }
        }
        GString::new()
    }
}

use godot::classes::{FileAccess, Json};
use godot::prelude::*;

/// Golden replay of `data/legacy/v1/traces/battle.seed7.json` against the
/// combat core.
///
/// The trace stores one row per legacy engine frame:
///   [frame, input_mask, phase, actor, enemy_hp, ap, bp, boost, break_gauge, ally_hp]
/// Replaying feeds `input_mask` into BattleState.step() and compares every
/// sampled field after the update. BattleState is still a GDScript class, so
/// the Rust replay drives it through dynamic calls instead of owning a copy.
///
/// TRACE_PATH, ENEMY_KIND and ENEMY_WORLD_HP stay in battle_replay.gd, as does
/// `make_battle` (it constructs a GDScript object).
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBattleReplay {
    base: Base<RefCounted>,
}

/// Godot's CMP_EPSILON, used by is_equal_approx.
const CMP_EPSILON: f64 = 0.00001;

/// GDScript `is_equal_approx(a, b)`.
fn is_equal_approx(a: f64, b: f64) -> bool {
    if a == b {
        return true;
    }
    let tolerance = CMP_EPSILON * a.abs();
    (a - b).abs() < tolerance.max(CMP_EPSILON)
}

/// GDScript `int(value)`: ints first, then floats, bools and numeric text.
fn to_i64(value: &Variant) -> i64 {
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
        return text.to_string().trim().parse::<i64>().unwrap_or(0);
    }
    0
}

/// Reads an Array of any element type as a plain Variant array.
fn plain_array(value: &Variant) -> Array<Variant> {
    if let Ok(array) = value.try_to::<Array<Variant>>() {
        return array;
    }
    let mut out = Array::<Variant>::new();
    if let Ok(any) = value.try_to::<AnyArray>() {
        for entry in any.iter_shared() {
            out.push(&entry);
        }
    }
    out
}

/// `row.slice(2)`: everything after the first two fields.
fn slice_from(row: &Array<Variant>, begin: usize) -> Array<Variant> {
    let mut out = Array::<Variant>::new();
    for index in begin..row.len() {
        if let Some(value) = row.get(index) {
            out.push(&value);
        }
    }
    out
}

fn ally_hp_of(state: &Gd<Object>) -> Array<Variant> {
    let mut out = Array::<Variant>::new();
    let allies = plain_array(&state.get("allies"));
    for ally in allies.iter_shared() {
        if let Ok(object) = ally.try_to::<Gd<Object>>() {
            out.push(&object.get("hp"));
        }
    }
    out
}

#[godot_api]
impl VvBattleReplay {
    #[func]
    fn load_trace(path: GString) -> Dictionary<Variant, Variant> {
        if !FileAccess::file_exists(&path) {
            return Dictionary::new();
        }
        let text = FileAccess::get_file_as_string(&path);
        Json::parse_string(&text)
            .try_to::<Dictionary<Variant, Variant>>()
            .unwrap_or_default()
    }

    /// JSON numbers load as floats; integral floats are folded back to int so
    /// the trace's integers compare exactly (no fractional value is expected).
    #[func]
    fn normalize(value: Variant) -> Variant {
        match value.get_type() {
            VariantType::FLOAT => {
                let number = value.to::<f64>();
                let rounded = number.round();
                if is_equal_approx(number, rounded) {
                    (rounded as i64).to_variant()
                } else {
                    number.to_variant()
                }
            }
            VariantType::ARRAY => {
                let array = plain_array(&value);
                let mut out = Array::<Variant>::new();
                for entry in array.iter_shared() {
                    out.push(&Self::normalize(entry));
                }
                out.to_variant()
            }
            VariantType::DICTIONARY => {
                let dict = value
                    .try_to::<Dictionary<Variant, Variant>>()
                    .unwrap_or_default();
                let mut out = Dictionary::<Variant, Variant>::new();
                for (key, entry) in dict.iter_shared() {
                    out.insert(&key, &Self::normalize(entry));
                }
                out.to_variant()
            }
            _ => value,
        }
    }

    #[func]
    fn replay(
        trace: Dictionary<Variant, Variant>,
        state: Variant,
    ) -> Dictionary<Variant, Variant> {
        let mut state_object = match state.try_to::<Gd<Object>>() {
            Ok(object) => object,
            Err(_) => return Dictionary::new(),
        };
        let rows = trace
            .get("frames")
            .map(|value| plain_array(&value))
            .unwrap_or_default();
        let mut mismatches = Array::<Variant>::new();
        let mut first_mismatch: Dictionary<Variant, Variant> = Dictionary::new();
        for raw in rows.iter_shared() {
            let row = plain_array(&raw);
            let frame = row.get(0).map(|value| to_i64(&value)).unwrap_or(0);
            let mask = row.get(1).map(|value| to_i64(&value)).unwrap_or(0);
            state_object.call("step", &[mask.to_variant()]);
            let actual = Self::normalize(state_object.call("replay_row", &[]));
            let expected = Self::normalize(slice_from(&row, 2).to_variant());
            if actual != expected {
                let mut entry = Dictionary::<Variant, Variant>::new();
                entry.insert("frame", &frame.to_variant());
                entry.insert("mask", &mask.to_variant());
                entry.insert("expected", &expected);
                entry.insert("actual", &actual);
                mismatches.push(&entry.to_variant());
                if first_mismatch.is_empty() {
                    first_mismatch = entry;
                }
            }
        }
        let final_row = if rows.is_empty() {
            Array::<Variant>::new()
        } else {
            plain_array(&rows.get(rows.len() - 1).unwrap_or_default())
        };
        let expected_outcome = if final_row.len() > 2 {
            final_row.get(2).map(|value| value.stringify()).unwrap_or_default()
        } else {
            GString::new()
        };
        let enemy_hp = to_i64(&state_object.get("enemy_hp")).max(0);
        let reward = state_object
            .get("reward_pending")
            .try_to::<Dictionary<Variant, Variant>>()
            .map(|dict| dict.duplicate_shallow())
            .unwrap_or_default();
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("ok", &mismatches.is_empty().to_variant());
        out.insert("frames", &(rows.len() as i64).to_variant());
        out.insert("mismatches", &(mismatches.len() as i64).to_variant());
        out.insert("first_mismatch", &first_mismatch.to_variant());
        out.insert("outcome", &state_object.get("outcome"));
        out.insert("expected_outcome", &expected_outcome.to_variant());
        out.insert("enemy_hp", &enemy_hp.to_variant());
        out.insert("ally_hp", &ally_hp_of(&state_object).to_variant());
        out.insert("reward", &reward.to_variant());
        out.insert("reward_taken", &state_object.get("reward_taken"));
        out
    }

    #[func]
    fn ally_hp(state: Variant) -> Array<Variant> {
        match state.try_to::<Gd<Object>>() {
            Ok(object) => ally_hp_of(&object),
            Err(_) => Array::new(),
        }
    }
}

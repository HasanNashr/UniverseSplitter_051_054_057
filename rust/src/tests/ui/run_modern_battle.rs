use godot::prelude::*;

/// Pure request-building helper behind the modern battle integration runner.
///
/// The runner stays a GDScript Node: every `check` assertion and every golden
/// value (equipment bonus, AP, JP, reward) live in
/// `tests/ui/run_modern_battle.gd`.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunModernBattle {
    base: Base<RefCounted>,
}

/// `int(variant)`: integers first, then floats.
fn as_int(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    0
}

#[godot_api]
impl VvRunModernBattle {
    /// Battle request built from an enemy definition. The hp override is a
    /// fixture and stays at the call site in the runner.
    #[func]
    fn encounter_request(
        enemy: Dictionary<Variant, Variant>,
        hp: i64,
    ) -> Dictionary<Variant, Variant> {
        let kind = enemy.get("kind").map(|value| as_int(&value)).unwrap_or(0);
        let stable_id = enemy
            .get("stable_id")
            .map(|value| value.stringify())
            .unwrap_or_else(GString::new);
        let mut request = Dictionary::new();
        request.insert("kind", &kind.to_variant());
        request.insert("hp", &hp.to_variant());
        request.insert("stable_id", &stable_id.to_variant());
        request.insert("trainer", &false.to_variant());
        request
    }
}

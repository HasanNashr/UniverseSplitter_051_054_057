use godot::prelude::*;

/// Pure helpers behind tests/math/run_tests.gd.
///
/// The runner, its `_check`/`_check_eq`/`_check_near` assertions and every
/// golden value stay in GDScript: they are the oracle for the math port.
/// Only the value-comparison and payload-introspection helpers below are
/// shared with the Rust path.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvMathRunTests {
    base: Base<RefCounted>,
}

/// Mirror of the GDScript `_has_forbidden_key` recursion: dictionary keys are
/// compared by their text form, values and array items recurse.
fn forbidden_in(value: &Variant, forbidden: &[String]) -> bool {
    match value.get_type() {
        VariantType::DICTIONARY => {
            let dict = value.to::<AnyDictionary>();
            for (key, item) in dict.iter_shared() {
                let key_text = key.to_string();
                if forbidden.iter().any(|entry| entry == &key_text) {
                    return true;
                }
                if forbidden_in(&item, forbidden) {
                    return true;
                }
            }
            false
        }
        VariantType::ARRAY => {
            let array = value.to::<AnyArray>();
            array
                .iter_shared()
                .any(|item| forbidden_in(&item, forbidden))
        }
        _ => false,
    }
}

#[godot_api]
impl VvMathRunTests {
    /// Deep equality used by `_check_eq`: arrays compare element by element,
    /// everything else uses Godot's own `==`.
    #[func]
    fn same(a: Variant, b: Variant) -> bool {
        if a.get_type() == VariantType::ARRAY && b.get_type() == VariantType::ARRAY {
            let left = a.to::<AnyArray>();
            let right = b.to::<AnyArray>();
            if left.len() != right.len() {
                return false;
            }
            return (0..left.len()).all(|index| Self::same(left.at(index), right.at(index)));
        }
        a == b
    }

    /// Recursive search for a forbidden answer key in a diagram payload.
    #[func]
    fn has_forbidden_key(value: Variant, forbidden: Array<Variant>) -> bool {
        let forbidden: Vec<String> = forbidden
            .iter_shared()
            .map(|entry| entry.to_string())
            .collect();
        forbidden_in(&value, &forbidden)
    }

    /// True when every dictionary value is text or a boolean - the feedback
    /// payloads must never leak a number (the expected answer).
    #[func]
    fn values_are_text_or_bool(data: Dictionary<Variant, Variant>) -> bool {
        data.iter_shared().all(|(_, value)| {
            matches!(
                value.get_type(),
                VariantType::STRING | VariantType::BOOL
            )
        })
    }

    /// Sorted dictionary keys, matching `Dictionary.keys(); Array.sort()`.
    #[func]
    fn sorted_keys(data: Dictionary<Variant, Variant>) -> Array<Variant> {
        let mut keys = data.keys_array().upcast_any_array();
        keys.sort_unstable();
        match keys.try_cast_var_array() {
            Ok(array) => array,
            Err(_) => Array::new(),
        }
    }
}

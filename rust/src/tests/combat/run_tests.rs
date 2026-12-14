use godot::prelude::*;

/// Pure helpers behind tests/combat/run_tests.gd.
///
/// The runner, its `check`/`eq` assertions and every golden value stay in
/// GDScript: they are the oracle for the combat port. Only the value
/// comparison and the distinct-value count are shared with the Rust path.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvCombatRunTests {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvCombatRunTests {
    /// Deep equality used by `eq`: arrays compare element by element,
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

    /// Number of distinct values, using Dictionary key semantics like
    /// `var unique := {}; for value in values: unique[value] = true`.
    #[func]
    fn unique_count(values: Array<Variant>) -> i64 {
        let mut unique: Dictionary<Variant, Variant> = Dictionary::new();
        for value in values.iter_shared() {
            unique.insert(&value, &true.to_variant());
        }
        unique.len() as i64
    }
}

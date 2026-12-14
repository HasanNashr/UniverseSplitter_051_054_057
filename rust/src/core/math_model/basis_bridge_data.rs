use godot::prelude::*;

/// Authored data for the Bab 4 basis bridge puzzle (Jembatan Vektor).
///
/// The @export fields stay on the GDScript Resource (the .tres points at the
/// script); this Rust class only provides the derived values. `letters` is
/// mirrored here because the GDScript static must stay callable.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBasisBridgeData {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvBasisBridgeData {
    /// The four candidates in A-D order (index 0 = A ... 3 = D).
    #[func]
    fn vectors(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> Array<Variant> {
        [a, b, c, d].iter().map(|value| value.to_variant()).collect()
    }

    #[func]
    pub(crate) fn letters() -> Array<Variant> {
        ["A", "B", "C", "D"]
            .iter()
            .map(|letter| GString::from(*letter).to_variant())
            .collect()
    }
}

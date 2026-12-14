use godot::prelude::*;

/// Pure geometry predicate behind the modern save integration runner.
///
/// The runner stays a GDScript Node: every `check` assertion, the slot golden
/// values and the world driving live in `tests/ui/run_modern_save.gd`.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunModernSave {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvRunModernSave {
    /// `player_pos.distance_to(target) < tolerance`, kept separate so the
    /// runner owns the target and the tolerance.
    #[func]
    fn within(pos: Vector2, target: Vector2, tolerance: f64) -> bool {
        (pos.distance_to(target) as f64) < tolerance
    }
}

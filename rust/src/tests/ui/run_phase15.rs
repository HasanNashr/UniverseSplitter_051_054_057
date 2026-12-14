use godot::prelude::*;

/// Pure helpers for the phase 15 puzzle/art runner (tests/ui/run_phase15.gd).
///
/// The runner stays a GDScript Node scene: every check, the world/puzzle
/// interaction and the exit code remain in GDScript (the oracle). Only the
/// report line is mirrored here.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunPhase15 {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvRunPhase15 {
    #[func]
    fn summary(checks: i64, failures: i64) -> GString {
        GString::from(
            format!("PHASE 15 PUZZLES AND ART: {checks} checks, {failures} failures").as_str(),
        )
    }
}

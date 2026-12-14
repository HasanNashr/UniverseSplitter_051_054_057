use godot::prelude::*;

/// Pure helpers for the phase 5 UI runner (tests/ui/run_tests.gd).
///
/// The runner stays a GDScript Node scene: `check`, `eq`, the golden values
/// and the exit code remain in GDScript (the oracle). Only the report line is
/// mirrored here.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunTests {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvRunTests {
    #[func]
    fn summary(checks: i64, failures: i64) -> GString {
        GString::from(format!("== {checks} checks, {failures} failures ==").as_str())
    }
}

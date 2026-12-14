use godot::prelude::*;

/// Pure helpers for the modern story integration runner
/// (tests/ui/run_modern_story.gd).
///
/// The runner stays a GDScript Node scene: every check, the world interaction
/// and the exit code remain in GDScript (the oracle). Only the report line is
/// mirrored here.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunModernStory {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvRunModernStory {
    #[func]
    fn summary(checks: i64, failures: i64) -> GString {
        GString::from(
            format!("MODERN STORY INTEGRATION: {checks} checks, {failures} failures").as_str(),
        )
    }
}

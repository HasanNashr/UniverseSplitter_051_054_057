use godot::prelude::*;

/// Pure helpers for the V2 readiness runner (tests/ui/run_v2_readiness.gd).
///
/// The runner stays a GDScript Node scene: every `_check`, the UI driving and
/// the exit code remain in GDScript (the oracle). Only the save-root guard and
/// the report line are mirrored here.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunV2Readiness {
    base: Base<RefCounted>,
}

/// Mirror of Godot's `String.is_absolute_path()`.
fn is_absolute_path(path: &str) -> bool {
    if path.starts_with("res://") || path.starts_with("user://") {
        return true;
    }
    let bytes = path.as_bytes();
    if bytes.is_empty() {
        return false;
    }
    if bytes[0] == b'/' || bytes[0] == b'\\' {
        return true;
    }
    bytes.len() > 1 && bytes[1] == b':' && bytes[0].is_ascii_alphabetic()
}

#[godot_api]
impl VvRunV2Readiness {
    /// Mirror of the GDScript guard: a new absolute native QA directory
    /// (`root.is_empty() or not root.is_absolute_path() or root.begins_with("user://")`).
    #[func]
    fn save_root_is_valid(root: GString) -> bool {
        let path = root.to_string();
        !path.is_empty() && !path.starts_with("user://") && is_absolute_path(&path)
    }

    #[func]
    fn summary(checks: i64, failures: i64) -> GString {
        GString::from(format!("V2 READINESS: {checks} checks, {failures} failures").as_str())
    }
}

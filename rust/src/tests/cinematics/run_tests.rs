use godot::prelude::*;

/// Pure helpers behind `tests/cinematics/run_tests.gd`.
///
/// The data runner keeps every check and the resource loading; this class only
/// owns the string/state utilities: the QA ledger path, the audio asset path
/// and the in-memory host flag behaviour used by the FakeHost test double.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvCinematicsRunTests {
    base: Base<RefCounted>,
}

/// `base.path_join(child)`: empty parts are skipped, a trailing separator is
/// not doubled.
fn path_join(base: &GString, child: &GString) -> GString {
    let base_text = base.to_string();
    let child_text = child.to_string();
    if child_text.is_empty() {
        return GString::from(base_text.as_str());
    }
    if base_text.is_empty() {
        return GString::from(child_text.as_str());
    }
    if base_text.ends_with('/') || base_text.ends_with('\\') {
        return GString::from(format!("{}{}", base_text, child_text).as_str());
    }
    GString::from(format!("{}/{}", base_text, child_text).as_str())
}

#[godot_api]
impl VvCinematicsRunTests {
    /// QA ledger path: under VV_QA_SAVE_ROOT when set, else the user:// path.
    #[func]
    fn ledger_path(test_root: GString, fallback: GString) -> GString {
        if test_root.is_empty() {
            return fallback;
        }
        path_join(&test_root, &GString::from("ledger_qa_test.json"))
    }

    /// `"res://assets/audio/" + relative`.
    #[func]
    fn audio_path(relative: GString) -> GString {
        GString::from(format!("res://assets/audio/{}", relative).as_str())
    }

    /// FakeHost.has_flag_name: a missing flag is false.
    #[func]
    fn host_has_flag(flags: Dictionary<Variant, Variant>, flag_name: GString) -> bool {
        flags
            .get(&flag_name.to_variant())
            .and_then(|value| value.try_to::<bool>().ok())
            .unwrap_or(false)
    }

    /// FakeHost.set_flag_name: mark once. Returns {"changed", "flags"}.
    #[func]
    fn host_set_flag(
        mut flags: Dictionary<Variant, Variant>,
        flag_name: GString,
    ) -> Dictionary<Variant, Variant> {
        let key = flag_name.to_variant();
        let already = flags
            .get(&key)
            .and_then(|value| value.try_to::<bool>().ok())
            .unwrap_or(false);
        let changed = !already;
        if changed {
            flags.insert(&key, &true.to_variant());
        }
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("changed", &changed.to_variant());
        out.insert("flags", &flags.to_variant());
        out
    }
}

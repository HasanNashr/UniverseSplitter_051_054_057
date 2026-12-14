use godot::prelude::*;

/// Pure helpers for `tests/rpg/run_tests.gd`.
///
/// The runner, the `check`/`eq` assertions and every golden value stay in
/// GDScript: they are the oracle for the RPG core. This class only owns
/// engine-free helpers used by those assertions.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRpgRunTests {
    base: Base<RefCounted>,
}

/// Godot `String.path_join`: join with one slash at the junction.
fn join_path(base: &str, path: &str) -> String {
    if base.is_empty() {
        return path.to_string();
    }
    if path.is_empty() {
        return base.to_string();
    }
    let base_has_slash = base.ends_with('/');
    let path_has_slash = path.starts_with('/');
    match (base_has_slash, path_has_slash) {
        (true, true) => format!("{}{}", base, &path[1..]),
        (false, false) => format!("{}/{}", base, path),
        _ => format!("{}{}", base, path),
    }
}

#[godot_api]
impl VvRpgRunTests {
    /// Scratch save root for the file-backend test: `base_root` (or
    /// `user://`) joined with a per-run directory name.
    #[func]
    fn test_root_dir(base_root: GString, ticks: i64) -> GString {
        let base = base_root.to_string();
        let base = if base.is_empty() {
            "user://".to_string()
        } else {
            base
        };
        let name = format!("phase8_test_{}", ticks);
        GString::from(join_path(base.as_str(), name.as_str()).as_str())
    }

    /// Number of distinct values, matching the dictionary-key dedupe used by
    /// the test (`{skill: true}` per entry).
    #[func]
    fn unique_count(values: Array<Variant>) -> i64 {
        let mut unique: Vec<Variant> = Vec::new();
        for value in values.iter_shared() {
            if !unique.iter().any(|seen| *seen == value) {
                unique.push(value);
            }
        }
        unique.len() as i64
    }
}

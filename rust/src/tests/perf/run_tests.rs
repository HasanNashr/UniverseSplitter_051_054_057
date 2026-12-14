use godot::prelude::*;

/// Pure helpers for `tests/perf/run_tests.gd`.
///
/// The perf runner itself stays in GDScript (scene loading, performance
/// monitors and awaits are engine work); only the engine-free helpers live
/// here.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvPerfRunTests {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvPerfRunTests {
    /// `"%.2f MiB" % (bytes / 1048576.0)`.
    #[func]
    fn mib(bytes: i64) -> GString {
        GString::from(format!("{:.2} MiB", bytes as f64 / 1048576.0).as_str())
    }

    /// Only `.tscn` files are staged and loaded by the perf suite.
    #[func]
    fn is_scene_file(file: GString) -> bool {
        file.to_string().ends_with(".tscn")
    }
}

use godot::prelude::*;

/// Dev-preview decision for the entry scene (scripts/boot/main.gd).
///
/// The Node stays in GDScript because it mounts the App autoload; this helper
/// only decides which interface flags an editor run should turn on.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvMain;

#[godot_api]
impl VvMain {
    /// Returns {"apply": bool, "legacy": bool}.
    /// - legacy: an editor run with the documented legacy override active
    /// - apply: an editor run that should turn the newest interfaces on
    #[func]
    fn preview_mode(
        is_editor: bool,
        is_headless: bool,
        legacy_env: bool,
        legacy_arg: bool,
    ) -> Dictionary<Variant, Variant> {
        let eligible = is_editor && !is_headless;
        let legacy = eligible && (legacy_env || legacy_arg);
        let mut out = Dictionary::new();
        out.insert("apply", &(eligible && !legacy).to_variant());
        out.insert("legacy", &legacy.to_variant());
        out
    }

    /// Project settings the preview enables (the exploration flag is an App
    /// constant and stays applied by the GDScript shim).
    #[func]
    fn preview_settings() -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        for name in [
            "vector_flow/use_v2",
            "vector_flow/use_battle_v2",
            "vector_flow/use_regional_composition",
            "vector_flow/use_hd2d_lighting",
        ] {
            out.push(&name.to_variant());
        }
        out
    }
}

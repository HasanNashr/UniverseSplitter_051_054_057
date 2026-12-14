use godot::prelude::*;

/// Pure decision behind the UI theme bake.
///
/// bake_ui_theme.gd stays a SceneTree tool: it builds the Theme through
/// VfTheme and saves it. This helper only owns the overwrite rule, so the CLI
/// behaviour is identical on both paths: an existing Theme is never
/// overwritten unless `--force` was passed.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBakeUiTheme {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvBakeUiTheme {
    /// True when the bake may write the theme: `--force`, or nothing there.
    #[func]
    fn should_bake(exists: bool, force: bool) -> bool {
        force || !exists
    }
}

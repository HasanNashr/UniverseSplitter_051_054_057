use godot::prelude::*;

/// Port of `scripts/dev/development_preview.gd`: shared switch for reversible
/// candidate-art previews.
///
/// The environment probes (`DisplayServer.get_name()`, `OS.get_environment`,
/// `OS.has_feature`, cmdline args) stay in GDScript; the shim passes the facts
/// in and this class owns the decision table so editor/qa_bridge runs show
/// candidates while headless and production exports keep approved art.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvDevelopmentPreview {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvDevelopmentPreview {
    #[func]
    fn candidates_enabled(display_name: GString, legacy: bool, editor: bool, qa: bool) -> bool {
        if display_name.to_string() == "headless" {
            return false;
        }
        if legacy {
            return false;
        }
        editor || qa
    }

    /// `VV_LEGACY_ART=1` or `--legacy-art` on the user args.
    #[func]
    fn legacy_requested(env_value: GString, args: Array<Variant>) -> bool {
        if env_value.to_string() == "1" {
            return true;
        }
        args.iter_shared().any(|arg| {
            arg.try_to::<GString>()
                .map(|text| text.to_string() == "--legacy-art")
                .unwrap_or(false)
        })
    }
}

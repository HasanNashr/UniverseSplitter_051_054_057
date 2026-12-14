use godot::prelude::*;

/// Pure planning for `tests/benchmark/run_vfx_preview.gd`.
///
/// The Node script keeps the VfxStrip scene, the ColorRect backdrop and every
/// screenshot; this helper owns the argument parsing, the fixed preview
/// geometry and the shot path naming.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunVfxPreview {
    base: Base<RefCounted>,
}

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
impl VvRunVfxPreview {
    /// Mirror of the inline loop in `_ready()`: `{"shot_dir"}`.
    #[func]
    fn parse_args(args: PackedStringArray) -> Dictionary<Variant, Variant> {
        let mut shot_dir = String::new();
        for arg in args.as_slice() {
            let text = arg.to_string();
            if let Some(rest) = text.strip_prefix("--shot-dir=") {
                shot_dir = rest.to_string();
            }
        }
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("shot_dir", &GString::from(shot_dir.as_str()).to_variant());
        out
    }

    /// Backdrop ColorRect: `Color(0.05, 0.06, 0.09)` at 1280x720.
    #[func]
    fn backdrop_spec() -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("color", &Color::from_rgba(0.05, 0.06, 0.09, 1.0).to_variant());
        out.insert("size", &Vector2::new(1280.0, 720.0).to_variant());
        out
    }

    /// Every strip is mounted at (320, 220) scaled 3x.
    #[func]
    fn strip_transform() -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("position", &Vector2::new(320.0, 220.0).to_variant());
        out.insert("scale", &Vector2::new(3.0, 3.0).to_variant());
        out
    }

    /// `shot_dir.path_join(key + ".png")`.
    #[func]
    fn shot_path(shot_dir: GString, key: GString) -> GString {
        path_join(
            &shot_dir,
            &GString::from(format!("{}.png", key.to_string()).as_str()),
        )
    }
}

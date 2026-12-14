use godot::prelude::*;

/// Pure planning behind the M7 candidate animation preview.
///
/// The Control keeps the rows, the awaits and the captures; this helper
/// resolves the shot directory and the staggered row delays.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunM7AnimationPreview {
    base: Base<RefCounted>,
}

const SHOT_DIR_PREFIX: &str = "--shot-dir=";

fn arg_text(arg: &Variant) -> String {
    arg.try_to::<GString>()
        .map(|value| value.to_string())
        .unwrap_or_default()
}

#[godot_api]
impl VvRunM7AnimationPreview {
    /// Mirror of the `--shot-dir=` scan: the last occurrence wins.
    #[func]
    fn shot_dir(args: Array<Variant>) -> GString {
        let mut dir = String::new();
        for arg in args.iter_shared() {
            let text = arg_text(&arg);
            if let Some(rest) = text.strip_prefix(SHOT_DIR_PREFIX) {
                dir = rest.to_string();
            }
        }
        GString::from(dir.as_str())
    }

    /// Staggered start delay for row `index`: `0.4 + index * 1.1` seconds.
    #[func]
    fn cycle_delay(index: i64) -> f64 {
        0.4 + index as f64 * 1.1
    }
}

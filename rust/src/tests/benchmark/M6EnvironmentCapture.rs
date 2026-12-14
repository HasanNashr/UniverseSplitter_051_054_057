use godot::prelude::*;

/// Pure planning behind the M6 living-world capture harness.
///
/// The Node keeps the world instantiation, the frame awaits and the PNG
/// writes; this helper only resolves the shot directory and the capture file
/// names. REGIONS, FRAMES and FRAME_GAP stay in GDScript.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvM6EnvironmentCapture {
    base: Base<RefCounted>,
}

const DEFAULT_SHOT_DIR: &str = "user://m6_capture";
const SHOT_DIR_PREFIX: &str = "--shot-dir=";

fn arg_text(arg: &Variant) -> String {
    arg.try_to::<GString>()
        .map(|value| value.to_string())
        .unwrap_or_default()
}

#[godot_api]
impl VvM6EnvironmentCapture {
    /// Mirror of the `--shot-dir=` scan: the last occurrence wins and an
    /// empty value falls back to `user://m6_capture`.
    #[func]
    fn shot_dir(args: Array<Variant>) -> GString {
        let mut dir = String::new();
        for arg in args.iter_shared() {
            let text = arg_text(&arg);
            if let Some(rest) = text.strip_prefix(SHOT_DIR_PREFIX) {
                dir = rest.to_string();
            }
        }
        if dir.is_empty() {
            dir = DEFAULT_SHOT_DIR.to_string();
        }
        GString::from(dir.as_str())
    }

    /// `region%d_frame%d.png`.
    #[func]
    fn region_shot_name(region: i64, frame: i64) -> GString {
        GString::from(format!("region{}_frame{}.png", region, frame).as_str())
    }

    /// `kampung_env_on.png` / `kampung_env_off.png`.
    #[func]
    fn kampung_shot_name(enabled: bool) -> GString {
        GString::from(if enabled {
            "kampung_env_on.png"
        } else {
            "kampung_env_off.png"
        })
    }
}

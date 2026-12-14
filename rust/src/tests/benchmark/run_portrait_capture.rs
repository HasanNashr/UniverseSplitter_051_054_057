use godot::prelude::*;

/// Pure planning for `tests/benchmark/run_portrait_capture.gd`.
///
/// The Node script keeps the real menu scene, the portrait node inspection
/// and the screenshots; this helper owns the argument parsing, the ordered
/// shot plan and the shot file naming.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunPortraitCapture {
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
impl VvRunPortraitCapture {
    /// Mirror of the inline argument loop in `_ready()`.
    #[func]
    fn parse_args(args: PackedStringArray) -> Dictionary<Variant, Variant> {
        let mut shot_dir = String::new();
        let mut page = String::from("party");
        for arg in args.as_slice() {
            let text = arg.to_string();
            if let Some(rest) = text.strip_prefix("--shot-dir=") {
                shot_dir = rest.to_string();
            } else if let Some(rest) = text.strip_prefix("--page=") {
                page = rest.to_string();
            }
        }
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("shot_dir", &GString::from(shot_dir.as_str()).to_variant());
        out.insert("page", &GString::from(page.as_str()).to_variant());
        out
    }

    /// Ordered shots: a single page shot, or the default member followed by
    /// Sari (index 3) on the party page.
    #[func]
    fn shot_plan(page: GString) -> Array<Variant> {
        let page_text = page.to_string();
        let keys: Vec<String> = if page_text == "party" {
            vec!["party_default".to_string(), "party_sari".to_string()]
        } else {
            vec![page_text]
        };
        let mut out = Array::<Variant>::new();
        for key in keys {
            out.push(&GString::from(key.as_str()).to_variant());
        }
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

use godot::prelude::*;

/// Pure planning for `tests/benchmark/run_menu_capture.gd`.
///
/// The Node script opens the real MenuHub, walks the pages, presses the real
/// buttons and saves shots; this helper owns argument parsing, shot key
/// formatting and the inventory report line.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunMenuCapture {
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
impl VvRunMenuCapture {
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

    /// `"switch_frame_%d" % step`.
    #[func]
    fn switch_frame_key(step: i64) -> GString {
        GString::from(format!("switch_frame_{}", step).as_str())
    }

    /// `"%s_%d_%s" % [page, index, ally_name.to_lower()]`.
    #[func]
    fn party_shot_key(page: GString, index: i64, ally_name: GString) -> GString {
        GString::from(
            format!(
                "{}_{}_{}",
                page.to_string(),
                index,
                ally_name.to_string().to_lowercase()
            )
            .as_str(),
        )
    }

    /// `"INVENTORY use: tonik %d -> %d, catatan=%s"`.
    #[func]
    fn inventory_report(tonics_before: i64, tonics_after: i64, note_text: GString) -> GString {
        GString::from(
            format!(
                "INVENTORY use: tonik {} -> {}, catatan={}",
                tonics_before,
                tonics_after,
                note_text.to_string()
            )
            .as_str(),
        )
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

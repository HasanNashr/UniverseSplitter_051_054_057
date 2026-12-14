use godot::prelude::*;

/// Pure planning for `tests/benchmark/run_v2_capture.gd`.
///
/// The Node script keeps the real VectorFlowMenuV2, the input pipeline and the
/// screenshots; this helper owns argument parsing, shot key naming, layout
/// thresholds and the scroll/report lines.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunV2Capture {
    base: Base<RefCounted>,
}

/// Mirror of GDScript `int(text)`: optional sign then decimal digits.
fn parse_int_prefix(text: &str) -> i64 {
    let trimmed = text.trim_start();
    let mut chars = trimmed.chars().peekable();
    let mut sign = 1_i64;
    if let Some(&first) = chars.peek() {
        if first == '+' || first == '-' {
            if first == '-' {
                sign = -1;
            }
            chars.next();
        }
    }
    let mut digits = String::new();
    while let Some(&c) = chars.peek() {
        if c.is_ascii_digit() {
            digits.push(c);
            chars.next();
        } else {
            break;
        }
    }
    if digits.is_empty() {
        return 0;
    }
    sign * digits.parse::<i64>().unwrap_or(0)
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
impl VvRunV2Capture {
    /// Mirror of the inline argument loop in `_ready()`.
    #[func]
    fn parse_args(args: PackedStringArray) -> Dictionary<Variant, Variant> {
        let mut shot_dir = String::new();
        let mut page = String::from("party");
        let mut logical = Vector2i::ZERO;
        for arg in args.as_slice() {
            let text = arg.to_string();
            if let Some(rest) = text.strip_prefix("--shot-dir=") {
                shot_dir = rest.to_string();
            } else if let Some(rest) = text.strip_prefix("--page=") {
                page = rest.to_string();
            } else if let Some(rest) = text.strip_prefix("--logical=") {
                let parts: Vec<&str> = rest.split('x').collect();
                if parts.len() == 2 {
                    logical = Vector2i::new(
                        parse_int_prefix(parts[0]) as i32,
                        parse_int_prefix(parts[1]) as i32,
                    );
                }
            }
        }
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("shot_dir", &GString::from(shot_dir.as_str()).to_variant());
        out.insert("page", &GString::from(page.as_str()).to_variant());
        out.insert("logical", &logical.to_variant());
        out
    }

    /// `"%s_page" % page`.
    #[func]
    fn page_shot_key(page: GString) -> GString {
        GString::from(format!("{}_page", page.to_string()).as_str())
    }

    /// `"party_%d_%s_settled" % [index, ally_name.to_lower()]`.
    #[func]
    fn party_settled_key(index: i64, ally_name: GString) -> GString {
        GString::from(
            format!(
                "party_{}_{}_settled",
                index,
                ally_name.to_string().to_lowercase()
            )
            .as_str(),
        )
    }

    /// `"switch_burst_%d" % step`.
    #[func]
    fn switch_burst_key(step: i64) -> GString {
        GString::from(format!("switch_burst_{}", step).as_str())
    }

    /// `shot_dir.path_join(key + ".png")`.
    #[func]
    fn shot_path(shot_dir: GString, key: GString) -> GString {
        path_join(
            &shot_dir,
            &GString::from(format!("{}.png", key.to_string()).as_str()),
        )
    }

    /// The nav label is clipped when the measured text exceeds the button
    /// width minus the 8 px padding.
    #[func]
    fn nav_clipped(text_width: f64, button_width: f64) -> bool {
        text_width > button_width - 8.0
    }

    /// `int(bar.max_value - bar.page)`.
    #[func]
    fn scroll_max(max_value: f64, bar_page: f64) -> i64 {
        (max_value - bar_page) as i64
    }

    /// `"SCROLL content_h=%d viewport_h=%d max_scroll=%d"`.
    #[func]
    fn scroll_report(content_h: i64, viewport_h: i64, max_scroll: i64) -> GString {
        GString::from(
            format!(
                "SCROLL content_h={} viewport_h={} max_scroll={}",
                content_h, viewport_h, max_scroll
            )
            .as_str(),
        )
    }

    /// `"SCROLL after wheel: %d -> %d"`.
    #[func]
    fn scroll_after_report(before: i64, after: i64) -> GString {
        GString::from(format!("SCROLL after wheel: {} -> {}", before, after).as_str())
    }

    /// `"INVENTORY use: tonik %d -> %d, HP %d -> %d, catatan=%s"`.
    #[func]
    fn inventory_report(
        tonics_before: i64,
        tonics_after: i64,
        hp_before: i64,
        hp_after: i64,
        note_text: GString,
    ) -> GString {
        GString::from(
            format!(
                "INVENTORY use: tonik {} -> {}, HP {} -> {}, catatan={}",
                tonics_before,
                tonics_after,
                hp_before,
                hp_after,
                note_text.to_string()
            )
            .as_str(),
        )
    }

    /// `"SETTINGS reduced motion: %s -> %s"`.
    #[func]
    fn settings_report(before: bool, after: bool) -> GString {
        GString::from(format!("SETTINGS reduced motion: {} -> {}", before, after).as_str())
    }

    /// `"RAPID INPUT: selected=%d art_progress=%s"`.
    #[func]
    fn rapid_report(selected: i64, art_progress: GString) -> GString {
        GString::from(
            format!("RAPID INPUT: selected={} art_progress={}", selected, art_progress.to_string())
                .as_str(),
        )
    }

    /// `"REDUCED MOTION: art_progress=%s"`.
    #[func]
    fn reduced_motion_report(art_progress: GString) -> GString {
        GString::from(format!("REDUCED MOTION: art_progress={}", art_progress.to_string()).as_str())
    }

    /// `"CLOSE during transition: visible=%s"`.
    #[func]
    fn close_report(visible: bool) -> GString {
        GString::from(format!("CLOSE during transition: visible={}", visible).as_str())
    }

    /// `"REOPEN: visible=%s"`.
    #[func]
    fn reopen_report(visible: bool) -> GString {
        GString::from(format!("REOPEN: visible={}", visible).as_str())
    }
}

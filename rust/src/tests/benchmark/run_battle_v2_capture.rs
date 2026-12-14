use godot::prelude::*;

/// Pure argument parsing behind the Battle V2 presentation capture.
///
/// The Node keeps the BattleScene, the UI signals and the PNG writes; this
/// helper only resolves the command line into the QA override values.
/// BATTLE stays in GDScript.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunBattleV2Capture {
    base: Base<RefCounted>,
}

fn arg_text(arg: &Variant) -> String {
    arg.try_to::<GString>()
        .map(|value| value.to_string())
        .unwrap_or_default()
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

/// Mirror of GDScript `float(text)` for the numeric arguments: the longest
/// leading number (sign, digits, optional fraction and exponent).
fn parse_float_prefix(text: &str) -> f64 {
    let trimmed = text.trim_start();
    let chars: Vec<char> = trimmed.chars().collect();
    let mut index = 0;
    if index < chars.len() && (chars[index] == '+' || chars[index] == '-') {
        index += 1;
    }
    let mut seen_digit = false;
    let mut seen_dot = false;
    while index < chars.len() {
        let c = chars[index];
        if c.is_ascii_digit() {
            seen_digit = true;
            index += 1;
        } else if c == '.' && !seen_dot {
            seen_dot = true;
            index += 1;
        } else {
            break;
        }
    }
    if seen_digit && index < chars.len() && (chars[index] == 'e' || chars[index] == 'E') {
        let mut exponent = index + 1;
        if exponent < chars.len() && (chars[exponent] == '+' || chars[exponent] == '-') {
            exponent += 1;
        }
        if exponent < chars.len() && chars[exponent].is_ascii_digit() {
            while exponent < chars.len() && chars[exponent].is_ascii_digit() {
                exponent += 1;
            }
            index = exponent;
        }
    }
    if !seen_digit {
        return 0.0;
    }
    chars[..index]
        .iter()
        .collect::<String>()
        .parse::<f64>()
        .unwrap_or(0.0)
}

#[godot_api]
impl VvRunBattleV2Capture {
    /// Mirror of the `_ready()` scan. `current_text_scale` seeds the text
    /// scale like `VfTheme.session_text_scale` does; `text_scale_changed`
    /// says whether any argument set it (last one wins, like the GDScript).
    #[func]
    fn parse_args(
        args: Array<Variant>,
        current_text_scale: f64,
    ) -> Dictionary<Variant, Variant> {
        let mut shot_dir = String::new();
        let mut kind = 3_i64;
        let mut hp = 50_i64;
        let mut window = Vector2i::ZERO;
        let mut region = 0_i64;
        let mut text_scale = current_text_scale;
        let mut text_scale_changed = false;
        let mut guides = false;
        let mut representative = false;
        let mut bg_filter = String::new();
        let mut bg_legacy = false;
        let mut lighting9 = false;
        for arg in args.iter_shared() {
            let text = arg_text(&arg);
            if let Some(rest) = text.strip_prefix("--shot-dir=") {
                shot_dir = rest.to_string();
            } else if let Some(rest) = text.strip_prefix("--kind=") {
                kind = parse_int_prefix(rest);
            } else if let Some(rest) = text.strip_prefix("--hp=") {
                hp = parse_int_prefix(rest);
            } else if let Some(rest) = text.strip_prefix("--window=") {
                let parts: Vec<&str> = rest.split('x').collect();
                if parts.len() == 2 {
                    window = Vector2i::new(
                        parse_int_prefix(parts[0]) as i32,
                        parse_int_prefix(parts[1]) as i32,
                    );
                }
            } else if let Some(rest) = text.strip_prefix("--region=") {
                region = parse_int_prefix(rest);
            } else if let Some(rest) = text.strip_prefix("--text-scale=") {
                text_scale = parse_float_prefix(rest);
                text_scale_changed = true;
            } else if text == "--guides" {
                guides = true;
            } else if text == "--representative" {
                representative = true;
            } else if let Some(rest) = text.strip_prefix("--bg-filter=") {
                bg_filter = rest.to_string();
            } else if text == "--bg-legacy" {
                bg_legacy = true;
            } else if text == "--large-text" {
                text_scale = 1.5;
                text_scale_changed = true;
            } else if text == "--lighting9" {
                lighting9 = true;
            }
        }
        let mut out = Dictionary::new();
        out.insert("shot_dir", &GString::from(shot_dir.as_str()).to_variant());
        out.insert("kind", &kind.to_variant());
        out.insert("hp", &hp.to_variant());
        out.insert("window", &window.to_variant());
        out.insert("region", &region.to_variant());
        out.insert("text_scale", &text_scale.to_variant());
        out.insert("text_scale_changed", &text_scale_changed.to_variant());
        out.insert("guides", &guides.to_variant());
        out.insert("representative", &representative.to_variant());
        out.insert("bg_filter", &GString::from(bg_filter.as_str()).to_variant());
        out.insert("bg_legacy", &bg_legacy.to_variant());
        out.insert("lighting9", &lighting9.to_variant());
        out
    }

    /// Screenshot file name: `"%s-%d.png" % [name, kind]`.
    #[func]
    fn capture_file(name: GString, kind: i64) -> GString {
        GString::from(format!("{}-{}.png", name.to_string(), kind).as_str())
    }
}

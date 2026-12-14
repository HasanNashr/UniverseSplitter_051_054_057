use godot::prelude::*;

/// Pure argument parsing and camera framing plan behind the benchmark
/// capture harness.
///
/// The Node keeps the scene, the camera and the PNG writes; this helper
/// holds the command line plan and the framing table. BENCHMARK stays in
/// GDScript as the default scene path.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunCapture {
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

/// Mirror of GDScript `float(text)` for the numeric arguments.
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
impl VvRunCapture {
    /// Mirror of the `_ready()` scan:
    /// `{"shot_dir", "hidden", "scene", "burst", "burst_gap", "single"}`.
    /// `--hide=` uses `split(",", false)`: empty segments are dropped.
    #[func]
    fn parse_args(
        args: Array<Variant>,
        default_scene: GString,
    ) -> Dictionary<Variant, Variant> {
        let mut shot_dir = String::new();
        let mut hidden: Vec<String> = Vec::new();
        let mut scene_path = default_scene.to_string();
        let mut burst = 0_i64;
        let mut burst_gap = 0.13_f64;
        let mut single = false;
        for arg in args.iter_shared() {
            let text = arg_text(&arg);
            if let Some(rest) = text.strip_prefix("--shot-dir=") {
                shot_dir = rest.to_string();
            } else if let Some(rest) = text.strip_prefix("--hide=") {
                hidden = rest
                    .split(',')
                    .filter(|part| !part.is_empty())
                    .map(str::to_string)
                    .collect();
            } else if let Some(rest) = text.strip_prefix("--scene=") {
                scene_path = rest.to_string();
            } else if let Some(rest) = text.strip_prefix("--burst=") {
                burst = parse_int_prefix(rest);
            } else if let Some(rest) = text.strip_prefix("--burst-gap=") {
                burst_gap = parse_float_prefix(rest);
            } else if text == "--single" {
                single = true;
            }
        }
        let hidden: Array<Variant> = hidden
            .iter()
            .map(|value| GString::from(value.as_str()).to_variant())
            .collect();
        let mut out = Dictionary::new();
        out.insert("shot_dir", &GString::from(shot_dir.as_str()).to_variant());
        out.insert("hidden", &hidden.to_variant());
        out.insert("scene", &GString::from(scene_path.as_str()).to_variant());
        out.insert("burst", &burst.to_variant());
        out.insert("burst_gap", &burst_gap.to_variant());
        out.insert("single", &single.to_variant());
        out
    }

    /// Camera framings after the overview shot: name, position and zoom.
    #[func]
    fn camera_frames() -> Array<Variant> {
        let entries: [(&str, Vector2, Vector2); 4] = [
            ("02-plaza", Vector2::new(384.0, 310.0), Vector2::new(3.0, 3.0)),
            ("03-houses", Vector2::new(380.0, 250.0), Vector2::new(2.0, 2.0)),
            ("04-pond", Vector2::new(320.0, 396.0), Vector2::new(2.0, 2.0)),
            ("05-actors", Vector2::new(386.0, 334.0), Vector2::new(4.0, 4.0)),
        ];
        let mut out = Array::<Variant>::new();
        for (name, position, zoom) in entries {
            let mut entry = Dictionary::<Variant, Variant>::new();
            entry.insert("name", &GString::from(name).to_variant());
            entry.insert("position", &position.to_variant());
            entry.insert("zoom", &zoom.to_variant());
            out.push(&entry.to_variant());
        }
        out
    }
}

use godot::prelude::*;

/// Pure planning for `tests/benchmark/run_m7_field_capture.gd`.
///
/// The Node harness still mounts the real world, drives the player through
/// `controller.external_mask`, records frames and writes PNGs. This helper
/// owns the pure pieces: command-line parsing, frame/sequence naming and
/// metadata planning, map scanning geometry and portal/actor positions.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunM7FieldCapture {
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

/// Mirror of GDScript `float(text)`: longest numeric prefix, sign included.
fn parse_float_prefix(text: &str) -> f64 {
    let trimmed = text.trim_start();
    let bytes = trimmed.as_bytes();
    let mut index = 0;
    let mut sign = 1.0;
    if index < bytes.len() && (bytes[index] == b'+' || bytes[index] == b'-') {
        if bytes[index] == b'-' {
            sign = -1.0;
        }
        index += 1;
    }
    let int_start = index;
    while index < bytes.len() && bytes[index].is_ascii_digit() {
        index += 1;
    }
    let mut value = if index > int_start {
        trimmed[int_start..index].parse::<f64>().unwrap_or(0.0)
    } else {
        0.0
    };
    if index < bytes.len() && bytes[index] == b'.' {
        index += 1;
        let frac_start = index;
        while index < bytes.len() && bytes[index].is_ascii_digit() {
            index += 1;
        }
        if index > frac_start {
            value += trimmed[frac_start..index].parse::<f64>().unwrap_or(0.0)
                / 10_f64.powi((index - frac_start) as i32);
        }
    }
    if index < bytes.len() && (bytes[index] == b'e' || bytes[index] == b'E') {
        let exp_start = index;
        index += 1;
        if index < bytes.len() && (bytes[index] == b'+' || bytes[index] == b'-') {
            index += 1;
        }
        let digits_start = index;
        while index < bytes.len() && bytes[index].is_ascii_digit() {
            index += 1;
        }
        if index > digits_start {
            let exponent: i32 = trimmed[digits_start..index].parse().unwrap_or(0);
            value *= 10_f64.powi(exponent);
        } else {
            index = exp_start;
        }
    }
    let _ = index;
    sign * value
}

fn to_number(value: &Variant) -> f64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value as f64;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value;
    }
    0.0
}

fn number_at(values: &Array<Variant>, index: usize, fallback: f64) -> f64 {
    values
        .get(index)
        .map(|value| to_number(&value))
        .unwrap_or(fallback)
}

#[godot_api]
impl VvRunM7FieldCapture {
    /// Mirror of the argument reads in `_ready()`: `{"shot_dir",
    /// "explore_v2", "probe", "map", "position", "open_puzzle",
    /// "drive_puzzle", "only_portal"}`.
    #[func]
    fn parse_args(args: PackedStringArray) -> Dictionary<Variant, Variant> {
        let mut shot_dir = String::new();
        let mut explore_v2 = false;
        let mut probe = false;
        let mut map = 0_i64;
        let mut position = Vector2::new(112.0, 24.0);
        let mut open_puzzle = false;
        let mut drive_puzzle = false;
        let mut only_portal = false;
        for arg in args.as_slice() {
            let text = arg.to_string();
            if let Some(rest) = text.strip_prefix("--shot-dir=") {
                shot_dir = rest.to_string();
            } else if text == "--explore-v2" {
                explore_v2 = true;
            } else if text == "--probe" {
                probe = true;
            } else if let Some(rest) = text.strip_prefix("--map=") {
                map = parse_int_prefix(rest);
            } else if let Some(rest) = text.strip_prefix("--pos=") {
                let parts: Vec<&str> = rest.split(',').collect();
                if parts.len() == 2 {
                    position = Vector2::new(
                        parse_float_prefix(parts[0]) as f32,
                        parse_float_prefix(parts[1]) as f32,
                    );
                }
            } else if text == "--open-puzzle" {
                open_puzzle = true;
            } else if text == "--drive-puzzle" {
                drive_puzzle = true;
            } else if text == "--only-portal" {
                only_portal = true;
            }
        }
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("shot_dir", &GString::from(shot_dir.as_str()).to_variant());
        out.insert("explore_v2", &explore_v2.to_variant());
        out.insert("probe", &probe.to_variant());
        out.insert("map", &map.to_variant());
        out.insert("position", &position.to_variant());
        out.insert("open_puzzle", &open_puzzle.to_variant());
        out.insert("drive_puzzle", &drive_puzzle.to_variant());
        out.insert("only_portal", &only_portal.to_variant());
        out
    }

    /// `"%s-%02d-%s-f%d.png" % [name, index, animation, frame]`.
    #[func]
    fn sequence_file(name: GString, index: i64, animation: GString, frame: i64) -> GString {
        GString::from(
            format!(
                "{}-{:02}-{}-f{}.png",
                name.to_string(),
                index,
                animation.to_string(),
                frame
            )
            .as_str(),
        )
    }

    /// `_save()` metadata: per-shot file names and frame durations.
    #[func]
    fn frame_plan(name: GString, shots: Array<Variant>) -> Dictionary<Variant, Variant> {
        let mut frames = Array::<Variant>::new();
        let mut previous = 0_i64;
        for (index, shot) in shots.iter_shared().enumerate() {
            let record = match shot.try_to::<Dictionary<Variant, Variant>>() {
                Ok(dict) => dict,
                Err(_) => Dictionary::new(),
            };
            let animation = record
                .get("animation")
                .and_then(|value| value.try_to::<GString>().ok())
                .unwrap_or_else(|| GString::from(""));
            let frame = record
                .get("frame")
                .and_then(|value| value.try_to::<i64>().ok())
                .unwrap_or(0);
            let ms = record
                .get("ms")
                .and_then(|value| value.try_to::<i64>().ok())
                .unwrap_or(0);
            let file = Self::sequence_file(
                name.clone(),
                index as i64,
                animation.clone(),
                frame,
            )
            .to_string();
            let mut entry = Dictionary::<Variant, Variant>::new();
            entry.insert("file", &GString::from(file.as_str()).to_variant());
            entry.insert("animation", &animation.to_variant());
            entry.insert("frame", &frame.to_variant());
            entry.insert("at_ms", &ms.to_variant());
            entry.insert("duration_ms", &(ms - previous).to_variant());
            frames.push(&entry.to_variant());
            previous = ms;
        }
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("sequence", &name.to_variant());
        out.insert("frame_count", &(frames.len() as i64).to_variant());
        out.insert("frames", &frames.to_variant());
        out
    }

    /// `_center_of()`: center, else tile*16+8, else position.
    #[func]
    fn center_of(record: Dictionary<Variant, Variant>) -> Vector2 {
        if let Some(center) = record.get("center") {
            if let Ok(values) = center.try_to::<Array<Variant>>() {
                return Vector2::new(
                    number_at(&values, 0, 0.0) as f32,
                    number_at(&values, 1, 0.0) as f32,
                );
            }
        }
        if let Some(tile) = record.get("tile") {
            if let Ok(values) = tile.try_to::<Array<Variant>>() {
                return Vector2::new(
                    (number_at(&values, 0, 0.0) * 16.0 + 8.0) as f32,
                    (number_at(&values, 1, 0.0) * 16.0 + 8.0) as f32,
                );
            }
        }
        let empty = Array::<Variant>::new();
        let position = record
            .get("position")
            .and_then(|value| value.try_to::<Array<Variant>>().ok())
            .unwrap_or(empty);
        Vector2::new(
            number_at(&position, 0, 0.0) as f32,
            number_at(&position, 1, 0.0) as f32,
        )
    }

    /// `Vector2(rect[0] + rect[2] * 0.5 - 8, rect[1] + rect[3] * 0.5 - 8)`.
    #[func]
    fn portal_entry_position(rect: Array<Variant>) -> Vector2 {
        let x = number_at(&rect, 0, 0.0);
        let y = number_at(&rect, 1, 0.0);
        let w = number_at(&rect, 2, 0.0);
        let h = number_at(&rect, 3, 0.0);
        Vector2::new((x + w * 0.5 - 8.0) as f32, (y + h * 0.5 - 8.0) as f32)
    }

    /// Every hitbox-corner sample along a walk path, in the exact order the
    /// GDScript loop visited them (4 px steps, four corners each).
    #[func]
    fn path_sample_points(spot: Vector2, direction: Vector2i, length: i64) -> Array<Variant> {
        let dir = Vector2::new(direction.x as f32, direction.y as f32);
        let corners = [
            Vector2::new(2.0, 2.0),
            Vector2::new(13.9, 2.0),
            Vector2::new(2.0, 13.9),
            Vector2::new(13.9, 13.9),
        ];
        let mut out = Array::<Variant>::new();
        let mut travel = 0.0_f64;
        let limit = length as f64 * 16.0;
        while travel <= limit {
            let step = dir * (travel as f32);
            for corner in corners {
                let point = spot + step + corner;
                out.push(&point.to_variant());
            }
            travel += 4.0;
        }
        out
    }

    /// Candidate walk spots in the same row-major order as the GDScript scan.
    #[func]
    fn open_spot_candidates(map_size: Vector2i) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        for ty in 3..(map_size.y - 3) {
            for tx in 3..(map_size.x - 3) {
                out.push(&Vector2::new((tx * 16 + 8) as f32, (ty * 16 + 8) as f32).to_variant());
            }
        }
        out
    }

    /// Candidate tiles for the blocked-walk probe, in scan order.
    #[func]
    fn blocked_candidates(map_size: Vector2i) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        for ty in 2..(map_size.y - 2) {
            for tx in 2..(map_size.x - 2) {
                out.push(&Vector2i::new(tx, ty).to_variant());
            }
        }
        out
    }

    /// `[int(screen.x), int(screen.y)]` for the saved metadata.
    #[func]
    fn screen_entry(screen: Vector2) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        out.push(&(screen.x as i64).to_variant());
        out.push(&(screen.y as i64).to_variant());
        out
    }
}

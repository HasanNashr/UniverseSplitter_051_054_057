use godot::prelude::*;

/// Pure planning for `tests/benchmark/run_m8_battle_background_capture.gd`.
///
/// The Node script keeps the real BattleScene, the background nodes, the
/// texture overrides and every screenshot; this helper owns argument parsing,
/// encounter/shot naming and the cover-scale metrics.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunM8BattleBackgroundCapture {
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

fn int_array(values: &[i64]) -> Array<Variant> {
    let mut out = Array::<Variant>::new();
    for value in values {
        out.push(&value.to_variant());
    }
    out
}

#[godot_api]
impl VvRunM8BattleBackgroundCapture {
    /// Mirror of `_parse_args()`: `{"shot_dir", "tag", "regions", "kinds",
    /// "window", "plate_overrides", "filter_choice", "attack", "resolve_only"}`.
    /// `filter_choice` is -1 when unset, 0 for nearest and 1 for linear; the
    /// CanvasItem filter constants stay in GDScript.
    #[func]
    fn parse_args(args: PackedStringArray) -> Dictionary<Variant, Variant> {
        let mut shot_dir = String::new();
        let mut tag = String::new();
        let mut regions: Vec<i64> = vec![0, 1, 2, 3, 4, 5, 6, 7];
        let mut kinds: Vec<i64> = vec![0, 4];
        let mut window = Vector2i::ZERO;
        let mut plate_overrides = Dictionary::<Variant, Variant>::new();
        let mut filter_choice = -1_i64;
        let mut attack = true;
        let mut resolve_only = false;
        for arg in args.as_slice() {
            let text = arg.to_string();
            if let Some(rest) = text.strip_prefix("--shot-dir=") {
                shot_dir = rest.to_string();
            } else if let Some(rest) = text.strip_prefix("--tag=") {
                tag = rest.to_string();
            } else if let Some(rest) = text.strip_prefix("--regions=") {
                regions = rest.split(',').map(parse_int_prefix).collect();
            } else if let Some(rest) = text.strip_prefix("--kinds=") {
                kinds = rest.split(',').map(parse_int_prefix).collect();
            } else if let Some(rest) = text.strip_prefix("--window=") {
                let parts: Vec<&str> = rest.split('x').collect();
                if parts.len() == 2 {
                    window = Vector2i::new(
                        parse_int_prefix(parts[0]) as i32,
                        parse_int_prefix(parts[1]) as i32,
                    );
                }
            } else if let Some(rest) = text.strip_prefix("--plate=") {
                if let Some(eq) = rest.find('=') {
                    if eq > 0 {
                        let region = parse_int_prefix(&rest[..eq]);
                        plate_overrides.insert(
                            &region.to_variant(),
                            &GString::from(&rest[eq + 1..]).to_variant(),
                        );
                    }
                }
            } else if let Some(rest) = text.strip_prefix("--bg-filter=") {
                filter_choice = if rest == "nearest" { 0 } else { 1 };
            } else if text == "--no-attack" {
                attack = false;
            } else if text == "--resolve-only" {
                resolve_only = true;
            }
        }
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("shot_dir", &GString::from(shot_dir.as_str()).to_variant());
        out.insert("tag", &GString::from(tag.as_str()).to_variant());
        out.insert("regions", &int_array(&regions).to_variant());
        out.insert("kinds", &int_array(&kinds).to_variant());
        out.insert("window", &window.to_variant());
        out.insert("plate_overrides", &plate_overrides.to_variant());
        out.insert("filter_choice", &filter_choice.to_variant());
        out.insert("attack", &attack.to_variant());
        out.insert("resolve_only", &resolve_only.to_variant());
        out
    }

    /// `"r%d-k%d" % [region, kind]`.
    #[func]
    fn encounter_key(region: i64, kind: i64) -> GString {
        GString::from(format!("r{}-k{}", region, kind).as_str())
    }

    /// `(_tag + "-" if not _tag.is_empty() else "") + name + ".png"`.
    #[func]
    fn capture_file(tag: GString, name: GString) -> GString {
        let prefix = if tag.is_empty() {
            String::new()
        } else {
            format!("{}-", tag.to_string())
        };
        GString::from(format!("{}{}.png", prefix, name.to_string()).as_str())
    }

    /// `{"cover", "stretch", "effective"}` for the far-layer metrics.
    #[func]
    fn cover_metrics(
        rect_size: Vector2,
        tex_size: Vector2,
        window_size: Vector2i,
        arena_size: Vector2,
    ) -> Dictionary<Variant, Variant> {
        let tex_x = tex_size.x as f64;
        let tex_y = tex_size.y as f64;
        let cover = if tex_x > 0.0 && tex_y > 0.0 {
            (rect_size.x as f64 / tex_x).max(rect_size.y as f64 / tex_y)
        } else {
            0.0
        };
        let stretch = window_size.x as f64 / (arena_size.x as f64).max(1.0);
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("cover", &cover.to_variant());
        out.insert("stretch", &stretch.to_variant());
        out.insert("effective", &(cover * stretch).to_variant());
        out
    }

    /// `(point.x / max(arena.x, 1.0), point.y / max(arena.y, 1.0))` as f64.
    #[func]
    fn normalized_xy(point: Vector2, arena_size: Vector2) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert(
            "x",
            &((point.x as f64) / (arena_size.x as f64).max(1.0)).to_variant(),
        );
        out.insert(
            "y",
            &((point.y as f64) / (arena_size.y as f64).max(1.0)).to_variant(),
        );
        out
    }

    /// The attack frame is captured only for the first requested kind.
    #[func]
    fn attack_enabled(attack: bool, kind: i64, first_kind: i64) -> bool {
        attack && kind == first_kind
    }
}

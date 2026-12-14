use godot::prelude::*;

/// Pure argument parsing behind the battle VFX capture harness.
///
/// The Node keeps the world, the battle and the screenshot work; this helper
/// only turns the command line into the QA override values and the capture
/// keys. WorldScene stays in GDScript.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunBattleCapture {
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

#[godot_api]
impl VvRunBattleCapture {
    /// Mirror of the `_ready()` argument scan:
    /// `{"shot_dir", "kind", "action", "map", "equipment", "down_ally"}`.
    /// `--equipment=` accumulates across occurrences, like the GDScript.
    #[func]
    fn parse_args(args: Array<Variant>) -> Dictionary<Variant, Variant> {
        let mut shot_dir = String::new();
        let mut kind = -1_i64;
        let mut action = "quick".to_string();
        let mut map = 1_i64;
        let mut equipment: Vec<i64> = Vec::new();
        let mut down_ally = -1_i64;
        for arg in args.iter_shared() {
            let text = arg_text(&arg);
            if let Some(rest) = text.strip_prefix("--shot-dir=") {
                shot_dir = rest.to_string();
            } else if let Some(rest) = text.strip_prefix("--kind=") {
                kind = parse_int_prefix(rest);
            } else if let Some(rest) = text.strip_prefix("--action=") {
                action = rest.to_string();
            } else if let Some(rest) = text.strip_prefix("--map=") {
                map = parse_int_prefix(rest);
            } else if let Some(rest) = text.strip_prefix("--equipment=") {
                for part in rest.split(',') {
                    equipment.push(parse_int_prefix(part));
                }
            } else if let Some(rest) = text.strip_prefix("--down-ally=") {
                down_ally = parse_int_prefix(rest);
            }
        }
        let equipment: Array<Variant> = equipment.iter().map(|value| value.to_variant()).collect();
        let mut out = Dictionary::new();
        out.insert("shot_dir", &GString::from(shot_dir.as_str()).to_variant());
        out.insert("kind", &kind.to_variant());
        out.insert("action", &GString::from(action.as_str()).to_variant());
        out.insert("map", &map.to_variant());
        out.insert("equipment", &equipment.to_variant());
        out.insert("down_ally", &down_ally.to_variant());
        out
    }

    /// `kind_override` wins when set (>= 0), else the encounter's own kind.
    #[func]
    fn enemy_kind(kind_override: i64, fallback: i64) -> i64 {
        if kind_override < 0 {
            fallback
        } else {
            kind_override
        }
    }

    /// `mini(4, size)`: at most four party slots are equipped.
    #[func]
    fn equipment_cap(size: i64) -> i64 {
        size.min(4)
    }

    /// Screenshot key for the downed-ally capture: `03-defeat-ally%d`.
    #[func]
    fn defeat_shot_key(ally: i64) -> GString {
        GString::from(format!("03-defeat-ally{}", ally).as_str())
    }
}

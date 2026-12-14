use godot::prelude::*;

use crate::scripts::vfx::vfx_tier::VvVfxTier;

/// Pure decisions behind the VfxShowcase harness.
///
/// Showcase stays a Node2D: it builds the UI tree, owns every node handle,
/// draws the actor and drives the benchmark. This helper holds the pieces that
/// are just arithmetic: command-line parsing, the responsive layout numbers,
/// the content-scale plan, the benchmark statistics, the tier chip text and
/// the rotating demo-hit placement.
///
/// Palette constants (IVORY, GOLD, ...) and MENU_ROWS stay in GDScript.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvShowcase {
    base: Base<RefCounted>,
}

const CMP_EPSILON: f64 = 0.00001;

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

/// Mirror of Godot's `is_equal_approx(a, b)`.
fn is_equal_approx(a: f64, b: f64) -> bool {
    if a == b {
        return true;
    }
    if a == 0.0 || b == 0.0 {
        return (a - b).abs() < CMP_EPSILON;
    }
    let mut tolerance = CMP_EPSILON * a.abs();
    if tolerance < CMP_EPSILON {
        tolerance = CMP_EPSILON;
    }
    (a - b).abs() < tolerance
}

/// Mirror of GDScript `float(value)` for the numbers the benchmark stores.
fn to_float(value: &Variant) -> f64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value as f64;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value;
    }
    0.0
}

#[godot_api]
impl VvShowcase {
    /// Mirror of `_parse_args()`: `{"tier", "shot_dir", "shot_size",
    /// "shot_frames", "reduced_motion", "bench"}` from the user command line.
    /// `current_tier` seeds the tier like `VfxTier.current_tier()` does.
    #[func]
    pub(crate) fn parse_args(
        args: Array<Variant>,
        current_tier: i64,
    ) -> Dictionary<Variant, Variant> {
        let mut tier = current_tier;
        let mut shot_dir = String::new();
        let mut shot_size = Vector2i::ZERO;
        let mut shot_frames = 45_i64;
        let mut reduced_motion = false;
        let mut bench = false;
        for arg in args.iter_shared() {
            let text = arg
                .try_to::<GString>()
                .map(|value| value.to_string())
                .unwrap_or_default();
            if let Some(rest) = text.strip_prefix("--tier=") {
                tier = VvVfxTier::tier_from_string(GString::from(rest));
            } else if let Some(rest) = text.strip_prefix("--shot=") {
                shot_dir = rest.to_string();
            } else if let Some(rest) = text.strip_prefix("--size=") {
                let parts: Vec<&str> = rest.split('x').collect();
                if parts.len() == 2 {
                    shot_size = Vector2i::new(
                        parse_int_prefix(parts[0]) as i32,
                        parse_int_prefix(parts[1]) as i32,
                    );
                }
            } else if let Some(rest) = text.strip_prefix("--shot-frames=") {
                shot_frames = parse_int_prefix(rest).max(1);
            } else if text == "--reduced-motion" {
                reduced_motion = true;
            } else if text == "--bench" {
                bench = true;
            }
        }
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("tier", &tier.to_variant());
        out.insert("shot_dir", &GString::from(shot_dir.as_str()).to_variant());
        out.insert("shot_size", &shot_size.to_variant());
        out.insert("shot_frames", &shot_frames.to_variant());
        out.insert("reduced_motion", &reduced_motion.to_variant());
        out.insert("bench", &bench.to_variant());
        out
    }

    /// Geometry and font decisions of `_relayout()` for a viewport size.
    #[func]
    fn layout_state(vp: Vector2) -> Dictionary<Variant, Variant> {
        let vx = vp.x as f64;
        let vy = vp.y as f64;
        let portrait = vy > vx;
        let compact = vy < 560.0 || vx < 720.0;
        let margin = if compact { 12.0 } else { 24.0 };
        let top_margin = if portrait { 32.0 } else { margin };
        let bottom_margin = if portrait { 28.0 } else { margin };
        let (world_rect, ui_rect) = if portrait {
            let world = Rect2::new(
                Vector2::new(margin as f32, top_margin as f32),
                Vector2::new((vx - margin * 2.0) as f32, (vy * 0.46) as f32),
            );
            let ui = Rect2::new(
                Vector2::new(margin as f32, (world.end().y as f64 + 10.0) as f32),
                Vector2::new(
                    (vx - margin * 2.0) as f32,
                    (vy - world.end().y as f64 - bottom_margin - top_margin) as f32,
                ),
            );
            (world, ui)
        } else {
            let world_w = vx * if compact { 0.55 } else { 0.58 };
            let world = Rect2::new(
                Vector2::new(margin as f32, margin as f32),
                Vector2::new((world_w - margin * 1.5) as f32, (vy - margin * 2.0) as f32),
            );
            let ui = Rect2::new(
                Vector2::new((world.end().x as f64 + margin * 0.5) as f32, margin as f32),
                Vector2::new(
                    (vx - world.end().x as f64 - margin * 1.5) as f32,
                    (vy - margin * 2.0) as f32,
                ),
            );
            (world, ui)
        };
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("portrait", &portrait.to_variant());
        out.insert("compact", &compact.to_variant());
        out.insert("world_rect", &world_rect.to_variant());
        out.insert("ui_rect", &ui_rect.to_variant());
        out.insert("separation", &(if compact { 6 } else { 8 }).to_variant());
        out.insert("title_font", &(if compact { 24 } else { 30 }).to_variant());
        out.insert(
            "subtitle_font",
            &(if compact { 12 } else { 13 }).to_variant(),
        );
        out.insert("footer_font", &(if compact { 10 } else { 11 }).to_variant());
        out.insert(
            "footer_text",
            &GString::from(if compact {
                "sentuh · gerak / A / B / Z / P"
            } else {
                "V toggle VFX · R reduced motion · T region"
            })
            .to_variant(),
        );
        out.insert(
            "combat_stage_height",
            &(if compact { 56 } else { 72 }).to_variant(),
        );
        out
    }

    /// `_sync_content_scale()` numbers: keeps 1 logical pixel per physical
    /// pixel on phone-sized windows. `{"factor", "changed"}`.
    #[func]
    fn content_scale_plan(
        window_size: Vector2,
        current: f64,
    ) -> Dictionary<Variant, Variant> {
        let x = window_size.x as f64;
        let y = window_size.y as f64;
        let unchanged = |factor: f64| {
            let mut out = Dictionary::<Variant, Variant>::new();
            out.insert("factor", &factor.to_variant());
            out.insert("changed", &false.to_variant());
            out
        };
        if x <= 0.0 || y <= 0.0 {
            return unchanged(current);
        }
        let natural = (x / 1280.0).min(y / 720.0);
        if natural <= 0.0 {
            return unchanged(current);
        }
        let factor = if y < 560.0 || x < 720.0 {
            1.0 / natural
        } else {
            1.0
        };
        let changed = !is_equal_approx(current, factor);
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert(
            "factor",
            &(if changed { factor } else { current }).to_variant(),
        );
        out.insert("changed", &changed.to_variant());
        out
    }

    /// Mean of the recorded frame/cpu samples (0 for an empty array).
    #[func]
    fn avg(values: Array<Variant>) -> f64 {
        if values.is_empty() {
            return 0.0;
        }
        let mut total = 0.0;
        for value in values.iter_shared() {
            total += to_float(&value);
        }
        total / values.len() as f64
    }

    /// 95th percentile of the recorded samples (0 for an empty array).
    #[func]
    fn p95(values: Array<Variant>) -> f64 {
        if values.is_empty() {
            return 0.0;
        }
        let mut sorted: Vec<f64> = values.iter_shared().map(|value| to_float(&value)).collect();
        sorted.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
        let index = ((sorted.len() as f64) * 0.95) as i64;
        sorted[index.clamp(0, sorted.len() as i64 - 1) as usize]
    }

    /// Tier chip: `"TIER · %s    MOTION · %s"`.
    #[func]
    fn chip_text(tier_name: GString, reduced_motion: bool) -> GString {
        GString::from(
            format!(
                "TIER · {}    MOTION · {}",
                tier_name.to_string().to_uppercase(),
                if reduced_motion { "REDUCED" } else { "FULL" }
            )
            .as_str(),
        )
    }

    /// Placement and payload of one rotating demo hit. The showcase applies it
    /// to CombatPolish; `stage_width` is the combat stage width in pixels.
    #[func]
    fn demo_hit_plan(demo_index: i64, stage_width: f64) -> Dictionary<Variant, Variant> {
        let width = (stage_width - 120.0).max(80.0);
        let pos = Vector2::new(
            (44.0 + (demo_index * 47) as f64 % width) as f32,
            (32.0 + (demo_index % 2) as f64 * 14.0) as f32,
        );
        let damage = 37 + (demo_index % 5) * 11;
        let mut effect = "";
        let mut element = "";
        let mut effect_pos = pos;
        if demo_index % 2 == 1 {
            effect = "weakness";
            element = ["fire", "ice", "thunder"][(demo_index % 3) as usize];
            effect_pos = pos + Vector2::new(36.0, 6.0);
        } else if demo_index % 3 == 2 {
            effect = "break";
            effect_pos = pos + Vector2::new(-30.0, 8.0);
        }
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("pos", &pos.to_variant());
        out.insert("damage", &damage.to_variant());
        out.insert("effect", &GString::from(effect).to_variant());
        out.insert("element", &GString::from(element).to_variant());
        out.insert("effect_pos", &effect_pos.to_variant());
        out
    }
}

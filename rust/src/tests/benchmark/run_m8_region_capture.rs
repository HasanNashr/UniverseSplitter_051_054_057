use godot::prelude::*;

/// Pure planning for `tests/benchmark/run_m8_region_capture.gd`.
///
/// The Node script keeps the real world scene, the composition checks and the
/// screenshots; this helper owns argument parsing, viewpoint geometry, shot
/// naming and portal placement.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunM8RegionCapture {
    base: Base<RefCounted>,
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
impl VvRunM8RegionCapture {
    /// `{"shot_dir", "upgraded", "lighting"}` from the user command line.
    #[func]
    fn parse_args(args: PackedStringArray) -> Dictionary<Variant, Variant> {
        let mut shot_dir = String::new();
        let mut upgraded = true;
        let mut lighting = false;
        for arg in args.as_slice() {
            let text = arg.to_string();
            if let Some(rest) = text.strip_prefix("--shot-dir=") {
                shot_dir = rest.to_string();
            } else if text == "--baseline" {
                upgraded = false;
            } else if text == "--lighting9" {
                lighting = true;
            }
        }
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("shot_dir", &GString::from(shot_dir.as_str()).to_variant());
        out.insert("upgraded", &upgraded.to_variant());
        out.insert("lighting", &lighting.to_variant());
        out
    }

    /// `Vector2(VIEWPOINTS[region] * 16)`.
    #[func]
    fn viewpoint_point(cell: Vector2i, tile: i64) -> Vector2 {
        Vector2::new(
            (cell.x as i64 * tile) as f32,
            (cell.y as i64 * tile) as f32,
        )
    }

    /// `"%02d.png" % region`.
    #[func]
    fn region_shot_file(region: i64) -> GString {
        GString::from(format!("{:02}.png", region).as_str())
    }

    /// `folder.path_join("%02d.png" % region)`.
    #[func]
    fn shot_path(folder: GString, region: i64) -> GString {
        path_join(&folder, &Self::region_shot_file(region))
    }

    /// `Vector2(rect[0] + 4, rect[1] - 4)` for entering the Kampung portal.
    #[func]
    fn portal_entry_position(rect: Array<Variant>) -> Vector2 {
        Vector2::new(
            (number_at(&rect, 0, 0.0) + 4.0) as f32,
            (number_at(&rect, 1, 0.0) - 4.0) as f32,
        )
    }
}

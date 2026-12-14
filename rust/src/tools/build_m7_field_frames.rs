use godot::prelude::*;

/// Pure planning for the M7.6/M7.7 Vektor field frames builder.
///
/// build_m7_field_frames.gd stays a SceneTree tool: it copies the approved
/// SpriteFrames and saves the candidate .tres. This helper owns the strip
/// contract: the 4x4 96 px atlas check, the walk/run animation names and the
/// 96x88 region of every frame (feet on the region's bottom edge).
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBuildM7FieldFrames {
    base: Base<RefCounted>,
}

fn to_f64(value: &Variant) -> f64 {
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value;
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value as f64;
    }
    0.0
}

fn to_gstring(value: &Variant) -> GString {
    value.try_to::<GString>().unwrap_or_default()
}

#[godot_api]
impl VvBuildM7FieldFrames {
    /// Plan for the delivered walk/run strips:
    /// {"ok": bool, "animations": [{"name", "fps", "rects": [Rect2]}]}.
    /// `ok` is false when a strip is not a 4x4 atlas of `cell` px cells.
    #[func]
    fn field_plan(
        width: i64,
        height: i64,
        cell: i64,
        region_height: i64,
        directions: Array<Variant>,
        cycles: Array<Variant>,
    ) -> Dictionary<Variant, Variant> {
        let ok = width == cell * 4 && height == cell * 4;
        let mut animations = Array::<Variant>::new();
        for raw_cycle in cycles.iter_shared() {
            let cycle = raw_cycle
                .try_to::<Dictionary<Variant, Variant>>()
                .unwrap_or_default();
            let state = cycle
                .get("state")
                .map(|value| to_gstring(&value))
                .unwrap_or_default();
            let fps = cycle.get("fps").map(|value| to_f64(&value)).unwrap_or(7.0);
            for (row, raw_direction) in directions.iter_shared().enumerate() {
                let direction = to_gstring(&raw_direction);
                let mut rects = Array::<Variant>::new();
                for column in 0..4i64 {
                    rects.push(
                        &Rect2::new(
                            Vector2::new((column * cell) as f32, (row as i64 * cell) as f32),
                            Vector2::new(cell as f32, region_height as f32),
                        )
                        .to_variant(),
                    );
                }
                let mut animation: Dictionary<Variant, Variant> = Dictionary::new();
                animation.insert(
                    "name",
                    &GString::from(format!("{}_{}", state, direction).as_str()).to_variant(),
                );
                animation.insert("fps", &fps.to_variant());
                animation.insert("rects", &rects.to_variant());
                animations.push(&animation.to_variant());
            }
        }
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("ok", &ok.to_variant());
        out.insert("animations", &animations.to_variant());
        out
    }
}

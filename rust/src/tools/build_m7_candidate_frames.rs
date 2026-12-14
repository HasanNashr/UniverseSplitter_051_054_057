use godot::prelude::*;

/// Pure planning for the M7.3 candidate frames builder.
///
/// build_m7_candidate_frames.gd stays a SceneTree tool: it loads the strips,
/// builds the candidate SpriteFrames and saves the .tres. This helper decides
/// what those steps need: the weapon label per character, the frame plan of
/// one delivered strip after validating the 128 px cell contract, and the
/// atlas region of each frame.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBuildM7CandidateFrames {
    base: Base<RefCounted>,
}

fn to_i64(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    0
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

#[godot_api]
impl VvBuildM7CandidateFrames {
    /// The equipment label recorded on the candidate resource.
    #[func]
    fn weapon_for(character: GString) -> GString {
        match character.to_string().as_str() {
            "vektor" => "sword".into(),
            "lina" => "bow".into(),
            "bram" => "shield+gauntlet".into(),
            "sari" => "crystal_staff".into(),
            _ => GString::new(),
        }
    }

    /// Frame plan for one delivered strip:
    /// {"ok": bool, "count": int, "fps": float, "loop": bool}.
    /// `ok` mirrors the legacy guard: positive frame count and a strip that is
    /// exactly `count` cells wide and one cell tall.
    #[func]
    fn strip_plan(
        meta: Dictionary<Variant, Variant>,
        width: i64,
        height: i64,
        cell: i64,
    ) -> Dictionary<Variant, Variant> {
        let count = meta
            .get("frame_count")
            .map(|value| to_i64(&value))
            .unwrap_or(0);
        let fps = meta.get("fps").map(|value| to_f64(&value)).unwrap_or(4.0);
        let looping = meta
            .get("loop")
            .and_then(|value| value.try_to::<bool>().ok())
            .unwrap_or(false);
        let ok = count > 0 && width == cell * count && height == cell;
        let mut out = Dictionary::new();
        out.insert("ok", &ok.to_variant());
        out.insert("count", &count.to_variant());
        out.insert("fps", &fps.to_variant());
        out.insert("loop", &looping.to_variant());
        out
    }

    /// Atlas region of one cell in a horizontal strip.
    #[func]
    fn cell_region(index: i64, cell: i64) -> Rect2 {
        Rect2::new(
            Vector2::new((index * cell) as f32, 0.0),
            Vector2::new(cell as f32, cell as f32),
        )
    }
}

use godot::prelude::*;

/// Pure planning for the M7.5 equipment overlay builder.
///
/// build_m7_equipment_visuals.gd stays a SceneTree tool: it loads the atlas,
/// builds the SpriteFrames/BattleEquipmentVisual and saves the .tres. This
/// helper turns one metadata file into the plan those steps need: identity,
/// target path, and per state the animation name, timing and atlas regions.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBuildM7EquipmentVisuals {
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

fn to_gstring(value: &Variant) -> GString {
    value.try_to::<GString>().unwrap_or_default()
}

fn plain_array(value: &Variant) -> Array<Variant> {
    value.try_to::<Array<Variant>>().unwrap_or_default()
}

#[godot_api]
impl VvBuildM7EquipmentVisuals {
    /// Plan for one equipment metadata dictionary:
    /// {"asset_id", "character", "output_path", "valid",
    ///  "states": [{"name", "fps", "loop", "frames", "regions": [Rect2], "ok"}]}.
    /// `valid` mirrors the legacy guard (id, character and a .tres target) and
    /// `ok` is false when a state asks for more regions than it delivers.
    #[func]
    fn visual_plan(data: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        let asset_id = data
            .get("asset_id")
            .map(|value| to_gstring(&value))
            .unwrap_or_default();
        let character = data
            .get("character")
            .map(|value| to_gstring(&value))
            .unwrap_or_default();
        let target = data
            .get("target_resource")
            .map(|value| to_gstring(&value))
            .unwrap_or_default();
        let output_path = GString::from(format!("res://{}", target).as_str());
        let valid = !asset_id.is_empty()
            && !character.is_empty()
            && output_path.to_string().ends_with(".tres");
        let mut states_out = Array::<Variant>::new();
        if let Some(states_value) = data.get("states") {
            for raw_state in plain_array(&states_value).iter_shared() {
                let state = raw_state
                    .try_to::<Dictionary<Variant, Variant>>()
                    .unwrap_or_default();
                let name = state
                    .get("name")
                    .map(|value| to_gstring(&value))
                    .unwrap_or_default();
                let fps = state.get("fps").map(|value| to_f64(&value)).unwrap_or(4.0);
                let looping = state
                    .get("loop")
                    .and_then(|value| value.try_to::<bool>().ok())
                    .unwrap_or(false);
                let frames = state
                    .get("frames")
                    .map(|value| to_i64(&value))
                    .unwrap_or(0);
                let raw_regions = state
                    .get("regions")
                    .map(|value| plain_array(&value))
                    .unwrap_or_default();
                let mut regions = Array::<Variant>::new();
                for raw_region in raw_regions.iter_shared() {
                    let region = plain_array(&raw_region);
                    let x = region.get(0).map(|value| to_f64(&value)).unwrap_or(0.0);
                    let y = region.get(1).map(|value| to_f64(&value)).unwrap_or(0.0);
                    let w = region.get(2).map(|value| to_f64(&value)).unwrap_or(0.0);
                    let h = region.get(3).map(|value| to_f64(&value)).unwrap_or(0.0);
                    regions.push(
                        &Rect2::new(
                            Vector2::new(x as f32, y as f32),
                            Vector2::new(w as f32, h as f32),
                        )
                        .to_variant(),
                    );
                }
                let mut state_out: Dictionary<Variant, Variant> = Dictionary::new();
                state_out.insert("name", &name.to_variant());
                state_out.insert("fps", &fps.to_variant());
                state_out.insert("loop", &looping.to_variant());
                state_out.insert("frames", &frames.to_variant());
                state_out.insert("regions", &regions.to_variant());
                state_out.insert(
                    "ok",
                    &(frames <= raw_regions.len() as i64).to_variant(),
                );
                states_out.push(&state_out.to_variant());
            }
        }
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("asset_id", &asset_id.to_variant());
        out.insert("character", &character.to_variant());
        out.insert("output_path", &output_path.to_variant());
        out.insert("valid", &valid.to_variant());
        out.insert("states", &states_out.to_variant());
        out
    }
}

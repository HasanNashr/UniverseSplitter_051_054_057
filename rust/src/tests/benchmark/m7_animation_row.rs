use godot::prelude::*;

/// Pure planning behind the M7 candidate animation row preview.
///
/// The Control keeps the BattleActorSlot handles, the awaits and the PNG
/// writes; this helper holds the text formatting, the frame durations and
/// the capture manifest. TRANSITION_STATES stays in GDScript.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvM7AnimationRow {
    base: Base<RefCounted>,
}

fn to_int(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    0
}

fn frame_values(frame_ms: &Array<Variant>) -> Vec<i64> {
    frame_ms.iter_shared().map(|value| to_int(&value)).collect()
}

/// `max(0, next - current)` per frame; the last frame gets 0.
fn durations_from(values: &[i64]) -> Vec<i64> {
    values
        .iter()
        .enumerate()
        .map(|(index, value)| {
            let next = values.get(index + 1).copied().unwrap_or(0);
            (next - value).max(0)
        })
        .collect()
}

fn int_array(values: &[i64]) -> Array<Variant> {
    values.iter().map(|value| value.to_variant()).collect()
}

/// Mirror of `[int(rect.position.x), int(rect.position.y), int(rect.size.x),
/// int(rect.size.y)]`; the components are f32, so widen to f64 before the
/// truncation GDScript `int()` performs.
fn rect_ints(rect: Rect2) -> Array<Variant> {
    int_array(&[
        rect.position.x as f64 as i64,
        rect.position.y as f64 as i64,
        rect.size.x as f64 as i64,
        rect.size.y as f64 as i64,
    ])
}

#[godot_api]
impl VvM7AnimationRow {
    /// `"%s-%s" % [character_name.to_lower(), String(animation_name)]`.
    #[func]
    fn capture_prefix(character_name: GString, animation_name: GString) -> GString {
        GString::from(
            format!(
                "{}-{}",
                character_name.to_string().to_lowercase(),
                animation_name.to_string()
            )
            .as_str(),
        )
    }

    /// Info label: `"%d frame @ %.0f fps - non-loop"` plus the anchor/cell
    /// notes and the display height.
    #[func]
    fn meta_text(frame_count: i64, fps: f64, display_height: f64) -> GString {
        GString::from(
            format!(
                "{} frame @ {:.0} fps - non-loop\nanchor 64,120 - cell 128x128\nmotion: arena lunge + idle bob\ndisplay height {:.1} px",
                frame_count, fps, display_height
            )
            .as_str(),
        )
    }

    /// Per-frame durations from the cumulative timestamps.
    #[func]
    fn frame_durations(frame_ms: Array<Variant>) -> Array<Variant> {
        int_array(&durations_from(&frame_values(&frame_ms)))
    }

    /// Manifest written next to the captures: crop rects, ground line,
    /// measured frame times and their durations.
    #[func]
    fn manifest(
        character_name: GString,
        animation_name: GString,
        fps: f64,
        hold_final: bool,
        display_height: f64,
        crop: Rect2,
        idle_crop: Rect2,
        frame_ms: Array<Variant>,
    ) -> Dictionary<Variant, Variant> {
        let mut anchor = Array::<Variant>::new();
        anchor.push(&64_i64.to_variant());
        anchor.push(&120_i64.to_variant());
        let durations = int_array(&durations_from(&frame_values(&frame_ms)));
        let mut out = Dictionary::new();
        out.insert("character", &character_name.to_variant());
        out.insert("animation", &animation_name.to_variant());
        out.insert("fps", &fps.to_variant());
        out.insert("hold_final", &hold_final.to_variant());
        out.insert("display_height", &display_height.to_variant());
        out.insert("anchor", &anchor.to_variant());
        out.insert("crop", &rect_ints(crop).to_variant());
        out.insert("idle_crop", &rect_ints(idle_crop).to_variant());
        out.insert(
            "ground_y",
            &(((crop.position.y as f64) + 220.0) as i64).to_variant(),
        );
        out.insert("frame_ms", &frame_ms.to_variant());
        out.insert("frame_durations_ms", &durations.to_variant());
        out
    }
}

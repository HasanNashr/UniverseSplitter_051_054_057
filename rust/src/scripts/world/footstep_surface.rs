use godot::prelude::*;

/// Pure logic behind one footstep "surface" profile.
///
/// FootstepSurface stays a GDScript Resource: it owns the exported tuning
/// (name, tile ids, pitch, volume, intervals) and the inspector range hints.
/// This helper only decides the values those exports imply, so the shim can
/// delegate without moving the API.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvFootstepSurface {
    base: Base<RefCounted>,
}

fn to_i64(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    if let Ok(text) = value.try_to::<GString>() {
        return text.to_string().trim().parse::<i64>().unwrap_or(0);
    }
    0
}

#[godot_api]
impl VvFootstepSurface {
    /// `tile_ids.has(tile_id)`; the shim normalizes Array[int] first.
    #[func]
    fn matches(tile_ids: Array<Variant>, tile_id: i64) -> bool {
        for id in tile_ids.iter_shared() {
            if to_i64(&id) == tile_id {
                return true;
            }
        }
        false
    }

    /// Base pitch for a step, sprint variant included, floored at 0.25.
    #[func]
    fn step_pitch(pitch: f64, sprint_pitch: f64, sprinting: bool, jitter: f64) -> f64 {
        let base = pitch * (if sprinting { sprint_pitch } else { 1.0 });
        (0.25_f64).max(base + jitter)
    }

    #[func]
    fn step_interval(walk_interval: f64, sprint_interval: f64, sprinting: bool) -> f64 {
        if sprinting {
            sprint_interval
        } else {
            walk_interval
        }
    }
}

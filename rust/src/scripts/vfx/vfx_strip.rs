use godot::prelude::*;

/// Pure decisions behind VfxStrip.
///
/// VfxStrip stays an AnimatedSprite2D node: it owns the exported `frames`
/// resource, the additive material, the `animation_finished` connection and
/// the actual `play()` call. This helper decides whether the strip may play
/// and which `speed_scale` the authored animation needs.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfxStrip {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvVfxStrip {
    /// `{"valid", "speed_scale"}`. `authored_speed` is the SpriteFrames speed
    /// of the animation (0 when the animation is missing).
    #[func]
    fn play_plan(
        has_frames: bool,
        has_animation: bool,
        fps_override: f64,
        authored_speed: f64,
    ) -> Dictionary<Variant, Variant> {
        let valid = has_frames && has_animation;
        let mut speed_scale = 1.0;
        if valid && fps_override > 0.0 && authored_speed > 0.0 {
            speed_scale = fps_override / authored_speed;
        }
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("valid", &valid.to_variant());
        out.insert("speed_scale", &speed_scale.to_variant());
        out
    }
}

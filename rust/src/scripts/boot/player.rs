use godot::prelude::*;

/// Pure movement math for the placeholder player (scripts/boot/player.gd).
///
/// The node stays in GDScript: it reads input, calls `move_and_slide()` and
/// owns the viewport bounds. This helper only holds the arithmetic so the
/// shim can delegate to it when the extension is loaded.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvPlayer;

#[godot_api]
impl VvPlayer {
    /// Velocity from an input direction (Input.get_vector) and a speed.
    #[func]
    fn velocity_for(direction: Vector2, speed: f64) -> Vector2 {
        direction * speed as f32
    }

    /// Keep the body inside `bounds` with `margin` on every side.
    /// Bounds smaller than twice the margin leave the position untouched.
    #[func]
    fn clamped_position(position: Vector2, bounds: Vector2, margin: f64) -> Vector2 {
        let margin = margin as f32;
        if bounds.x > margin * 2.0 && bounds.y > margin * 2.0 {
            let min = Vector2::new(margin, margin);
            let max = bounds - min;
            return Vector2::new(
                position.x.clamp(min.x, max.x),
                position.y.clamp(min.y, max.y),
            );
        }
        position
    }
}

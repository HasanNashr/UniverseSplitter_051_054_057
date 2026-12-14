use godot::prelude::*;

/// Pure decisions behind the four-direction PackActor.
///
/// The Node2D stays a GDScript node: it owns the AnimatedSprite2D child, the
/// SpriteFrames resource and the exported state (facing/moving/speed_scale).
/// This helper only decides the animation name, whether the resource must be
/// re-assigned, and whether the strip should (re)start or resume.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvPackActor {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvPackActor {
    /// `("walk_" if moving else "idle_") + facing`.
    #[func]
    fn anim_name(moving: bool, facing: GString) -> GString {
        let prefix = if moving { "walk_" } else { "idle_" };
        GString::from(format!("{}{}", prefix, facing).as_str())
    }

    /// Direction name for a movement vector, keeping the caller's direction
    /// when the vector is zero. Ties prefer the vertical axis, like the
    /// original `absf(x) > absf(y)` test.
    #[func]
    fn face_vector(direction: Vector2) -> GString {
        if direction.x.abs() > direction.y.abs() {
            if direction.x > 0.0 {
                "right".into()
            } else {
                "left".into()
            }
        } else if direction.y > 0.0 {
            "down".into()
        } else {
            "up".into()
        }
    }

    /// Whether `_sync` assigns the SpriteFrames resource to the sprite.
    #[func]
    fn assign_frames(frames_present: bool, frames_changed: bool) -> bool {
        frames_present && frames_changed
    }

    /// What `_sync` does once the resource is in place. `has_animation` mirrors
    /// `anim.sprite_frames != null and has_animation(anim_name)`.
    #[func]
    fn sync_plan(
        force: bool,
        has_animation: bool,
        animation_matches: bool,
        is_playing: bool,
    ) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::<Variant, Variant>::new();
        let play = has_animation && (force || !animation_matches);
        out.insert("has_animation", &has_animation.to_variant());
        out.insert("play", &play.to_variant());
        out.insert("resume", &(has_animation && !play && !is_playing).to_variant());
        out
    }
}

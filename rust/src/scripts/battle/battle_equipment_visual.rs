use godot::classes::SpriteFrames;
use godot::prelude::*;

/// Logic for the approved, character-specific battle overlays.
///
/// The Resource stays a GDScript resource (it owns the exported fields the
/// Inspector edits); this helper answers the questions ActorSlot asks about an
/// overlay: does it match the base animation set, which texture belongs to a
/// frame, and what pixel correction applies to it.
///
/// `equipment_id`, `frames`, `behind_body`, `target_frames` and
/// `frame_offsets` stay on the GDScript resource.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBattleEquipmentVisual {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvBattleEquipmentVisual {
    /// True when this overlay may be drawn on the given base animation set.
    /// An unset target accepts every base set, exactly like the legacy check.
    #[func]
    fn matches_frames(target: Option<Gd<SpriteFrames>>, base: Option<Gd<SpriteFrames>>) -> bool {
        let Some(target) = target else {
            return true;
        };
        let Some(base) = base else {
            return false;
        };
        target.instance_id() == base.instance_id()
    }

    /// Overlay texture for one base frame, or null when the overlay must stay
    /// hidden (missing animation, frame-count mismatch or out-of-range frame).
    #[func]
    fn texture_for(
        frames: Option<Gd<SpriteFrames>>,
        animation: StringName,
        frame: i64,
        base_count: i64,
    ) -> Variant {
        let Some(frames) = frames else {
            return Variant::nil();
        };
        if !frames.has_animation(&animation) {
            return Variant::nil();
        }
        let count = i64::from(frames.get_frame_count(&animation));
        if count != base_count || frame < 0 || frame >= base_count {
            return Variant::nil();
        }
        match frames.get_frame_texture(&animation, frame as i32) {
            Some(texture) => texture.to_variant(),
            None => Variant::nil(),
        }
    }

    /// Pixel correction for one base frame, keyed by animation. The offsets
    /// use base-frame pixels with positive right/down in the unflipped sprite.
    #[func]
    fn offset_for(
        frame_offsets: Dictionary<Variant, Variant>,
        animation: StringName,
        frame: i64,
    ) -> Vector2 {
        let Some(offsets) = frame_offsets
            .get(&animation.to_variant())
            .and_then(|value| value.try_to::<PackedVector2Array>().ok())
        else {
            return Vector2::ZERO;
        };
        if frame < 0 {
            return Vector2::ZERO;
        }
        offsets.get(frame as usize).unwrap_or(Vector2::ZERO)
    }
}

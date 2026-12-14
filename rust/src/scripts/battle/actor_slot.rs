use godot::prelude::*;

/// Logic for the reusable battle actor visual.
///
/// The Node2D stays a GDScript node: it owns the scene children (Anim,
/// Motion/Frames, the attachment sprites) and the @export equipment arrays.
/// This helper holds the state that legacy code kept in private fields - idle
/// phase/animation, equipped visual id, last attachment flip, motion enabled -
/// and decides what the node should do: which attachment pair shows which
/// overlay, whether the animated slot may play, and the fitted scale/offset.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvActorSlot {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvActorSlot {
    /// Index of the first authored visual whose equipment id matches the
    /// equipped one, or -1. Null entries arrive as nil and are skipped, so the
    /// returned index maps straight back onto the GDScript array.
    #[func]
    fn resolve_equipped_index(equipped_id: StringName, ids: Array<Variant>) -> i64 {
        for (index, id) in ids.iter_shared().enumerate() {
            let Ok(id) = id.try_to::<StringName>() else {
                continue;
            };
            if id == equipped_id {
                return index as i64;
            }
        }
        -1
    }

    /// Whether the animated slot must show an animation at all.
    #[func]
    fn has_frames_animation(frames_present: bool, has_animation: bool, frame_count: i64) -> bool {
        frames_present && has_animation && frame_count > 0
    }

    /// Plan for `set_frames`: hide when the animation is missing/empty, else
    /// whether the player restarts the strip from frame 0.
    #[func]
    fn frames_plan(
        frames_present: bool,
        has_animation: bool,
        frame_count: i64,
        changed_resource: bool,
        current_animation: StringName,
        animation: StringName,
        is_playing: bool,
        animation_loop: bool,
    ) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        let playable = frames_present && has_animation && frame_count > 0;
        out.insert("playable", &playable.to_variant());
        if !playable {
            out.insert("play", &false.to_variant());
            out.insert("reset", &false.to_variant());
            return out;
        }
        let restart = changed_resource
            || current_animation != animation
            || !is_playing
            || !animation_loop;
        out.insert("play", &restart.to_variant());
        out.insert("reset", &restart.to_variant());
        out
    }

    /// Whether `_refresh_attachments` clears every overlay (no frames resource,
    /// hidden slot or no sprite frames yet).
    #[func]
    fn attachments_blocked(frames_present: bool, sprite_frames_present: bool, frames_visible: bool) -> bool {
        !frames_present || !sprite_frames_present || !frames_visible
    }

    /// Which sprite of an attachment pair receives the overlay. Overlays
    /// authored for another body revision are dropped instead of floating
    /// over a mismatched sprite.
    #[func]
    fn pair_plan(visual_present: bool, visual_matches: bool, behind_body: bool) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        let usable = visual_present && visual_matches;
        out.insert("behind", &(usable && behind_body).to_variant());
        out.insert("front", &(usable && !behind_body).to_variant());
        out
    }

    /// Scale and offset that keep the feet anchor on the node origin.
    /// `margin` is the pack's anchor margin below the feet.
    #[func]
    fn fit_geometry(
        display_height: f64,
        texture_height: f64,
        margin: f64,
        current_scale: Vector2,
        current_offset: Vector2,
        last_flip: bool,
        frames_flip: bool,
    ) -> Dictionary<Variant, Variant> {
        let scale = display_height / texture_height.max(1.0);
        let desired_scale = Vector2::new(scale as f32, scale as f32);
        let desired_offset = Vector2::new(0.0, (-(texture_height * 0.5 - margin)) as f32);
        let changed = current_scale != desired_scale
            || current_offset != desired_offset
            || last_flip != frames_flip;
        let mut out = Dictionary::new();
        out.insert("scale", &desired_scale.to_variant());
        out.insert("offset", &desired_offset.to_variant());
        out.insert("changed", &changed.to_variant());
        out
    }

    /// `set_motion_enabled` only acts when the value actually changed.
    #[func]
    fn motion_changed(current: bool, value: bool) -> bool {
        current != value
    }

    /// Seek position inside the animation for an idle phase.
    #[func]
    fn idle_seek(phase: f64, animation_length: f64) -> f64 {
        if animation_length <= 0.0 {
            return phase;
        }
        phase.rem_euclid(animation_length)
    }

    #[func]
    fn can_play(motion_enabled: bool, anim_present: bool, has_animation: bool) -> bool {
        motion_enabled && anim_present && has_animation
    }
}

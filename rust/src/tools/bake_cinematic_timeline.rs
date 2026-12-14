use godot::prelude::*;

/// Pure CLI planning for `tools/bake_cinematic_timeline.gd`.
///
/// The SceneTree script keeps the scene, the AnimationPlayer and the
/// PackedScene round-trip; this helper owns the argument parsing and the
/// overwrite decision so the command line behaves exactly the same.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBakeCinematicTimeline {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvBakeCinematicTimeline {
    /// `--force` is the only user argument this tool understands.
    #[func]
    fn force_requested(args: PackedStringArray) -> bool {
        args.as_slice()
            .iter()
            .any(|arg| arg.to_string() == "--force")
    }

    /// An authored timeline is authoritative unless the caller forces it.
    #[func]
    fn should_skip(has_animation: bool, force: bool) -> bool {
        has_animation && !force
    }
}

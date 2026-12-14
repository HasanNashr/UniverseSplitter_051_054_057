use godot::prelude::*;

/// Port of `scripts/world/prop_visual.gd`: reusable village prop.
///
/// The script stays a Node2D (sprite, ground-footprint collider, Inspector
/// exports). This helper owns the one pure decision: the process mode applied
/// to the `Body` collider when `collision_enabled` changes.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvPropVisual {
    base: Base<RefCounted>,
}

/// `Node.PROCESS_MODE_INHERIT`.
const PROCESS_MODE_INHERIT: i64 = 0;
/// `Node.PROCESS_MODE_DISABLED`.
const PROCESS_MODE_DISABLED: i64 = 4;

#[godot_api]
impl VvPropVisual {
    /// Process mode for the `Body` collider: a disabled prop stops colliding
    /// and processing, an enabled one inherits the parent mode.
    #[func]
    fn body_process_mode(collision_enabled: bool) -> i64 {
        if collision_enabled {
            PROCESS_MODE_INHERIT
        } else {
            PROCESS_MODE_DISABLED
        }
    }
}

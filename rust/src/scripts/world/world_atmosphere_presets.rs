use godot::prelude::*;

/// Port of `scripts/world/world_atmosphere_presets.gd`: editable HD-2D
/// atmosphere look for the world field.
///
/// Every `@export` stays in the GDScript file and the `.tres` stays
/// authoritative; this helper owns the clamped per-region tint lookup.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvWorldAtmospherePresets {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvWorldAtmospherePresets {
    /// Top tint for one map index; white when the list is empty.
    #[func]
    fn top_tint(tints: Array<Variant>, map_index: i64) -> Color {
        if tints.is_empty() {
            return Color::WHITE;
        }
        let index = map_index.clamp(0, tints.len() as i64 - 1) as usize;
        tints
            .get(index)
            .and_then(|value| value.try_to::<Color>().ok())
            .unwrap_or(Color::WHITE)
    }
}

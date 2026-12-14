use godot::prelude::*;

/// Pure strip slicing math for tools/build_vol3_combat_resources.gd.
///
/// The SceneTree script loads textures and saves the SpriteFrames resources;
/// this helper parses the ANIMATIONS spec entries and decides which columns
/// and loop policy each animation uses. PACK, RUNTIME, OUT_PATH, VFX and the
/// ANIMATIONS table stay in the GDScript file as constants.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBuildVol3CombatResources {
    base: Base<RefCounted>,
}

fn to_i64(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    0
}

#[godot_api]
impl VvBuildVol3CombatResources {
    /// Parse one ANIMATIONS entry `[base, count, first?]`.
    #[func]
    fn spec_parts(spec: Array<Variant>) -> Dictionary<Variant, Variant> {
        let base = spec
            .get(0)
            .and_then(|value| value.try_to::<GString>().ok())
            .unwrap_or_default();
        let count = spec.get(1).map(|value| to_i64(&value)).unwrap_or(-1);
        let first = spec.get(2).map(|value| to_i64(&value)).unwrap_or(0);
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("base", &base.to_variant());
        out.insert("count", &count.to_variant());
        out.insert("first", &first.to_variant());
        out
    }

    /// Columns used by a strip: every column when count is negative.
    #[func]
    fn used_columns(columns: i64, count: i64) -> i64 {
        if count < 0 {
            columns
        } else {
            count
        }
    }

    /// Column indices of a strip slice: range(first, min(first + used, columns)).
    #[func]
    fn column_range(first: i64, used: i64, columns: i64) -> Array<Variant> {
        let end = (first + used).min(columns);
        (first..end).map(|col| col.to_variant()).collect()
    }

    /// Column indices 0..columns-1.
    #[func]
    fn column_indices(columns: i64) -> Array<Variant> {
        (0..columns).map(|col| col.to_variant()).collect()
    }

    /// Loop policy: full strips follow the metadata, partial strips are poses
    /// and only the 1-frame battle idle loops.
    #[func]
    fn animation_loop(count: i64, meta_loop: bool, animation: GString) -> bool {
        if count < 0 {
            meta_loop
        } else {
            animation.to_string() == "slime_battle_idle"
        }
    }

    /// AtlasTexture region for one frame of a horizontal strip.
    #[func]
    fn frame_region(col: i64, cell: Vector2i) -> Rect2 {
        Rect2::new(
            Vector2::new((col * cell.x as i64) as f32, 0.0),
            Vector2::new(cell.x as f32, cell.y as f32),
        )
    }

    /// `vfx_<id>` animation name.
    #[func]
    fn vfx_animation_name(id: GString) -> GString {
        GString::from(format!("vfx_{}", id.to_string()).as_str())
    }
}

use godot::prelude::*;

/// Geometry for the ground-level battle presentation layer.
///
/// The Node2D stays a GDScript node: it owns the arena reference and performs
/// the draw calls (atmosphere, contact shadows, active ring and pointer). This
/// helper only computes the active-ally indicator geometry the arena's legacy
/// self-drawn path used: a squashed ground ring plus a triangular pointer
/// above the head.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBattleGroundFx {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvBattleGroundFx {
    /// Ring radius, ring squash, pointer position and pointer polygon for one
    /// active ally, in the same pixel space as the arena's legacy indicator.
    #[func]
    fn active_indicator(feet: Vector2, height: f64) -> Dictionary<Variant, Variant> {
        let pointer = feet - Vector2::new(0.0, (height * 50.0 / 56.0 + 5.0) as f32);
        let mut polygon = PackedVector2Array::new();
        polygon.push(pointer + Vector2::new(-6.0, -7.0));
        polygon.push(pointer + Vector2::new(6.0, -7.0));
        polygon.push(pointer);
        let mut out = Dictionary::new();
        out.insert("radius", &(height * 0.35).to_variant());
        out.insert("squash", &Vector2::new(1.0, 0.24).to_variant());
        out.insert("pointer", &pointer.to_variant());
        out.insert("polygon", &polygon.to_variant());
        out
    }
}

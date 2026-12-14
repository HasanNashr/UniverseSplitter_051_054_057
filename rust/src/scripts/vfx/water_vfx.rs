use godot::prelude::*;

/// Shader-parameter math behind WaterVfx.
///
/// WaterVfx stays a Node2D: it owns the exported properties, the sprite child,
/// the ShaderMaterial and every `set_shader_parameter` call. This helper only
/// decides the values written into the material, so the low-tier reductions
/// live in one place.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvWaterVfx {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvWaterVfx {
    /// `patch_size` setter clamp: both axes stay at least 1.
    #[func]
    fn clamp_size(size: Vector2i) -> Vector2i {
        Vector2i::new(size.x.max(1), size.y.max(1))
    }

    /// Every shader parameter `_apply_params` writes, in the original order.
    /// The shader resource itself and the material stay in GDScript.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn params(
        tier: i64,
        shallow_tint: Color,
        deep_tint: Color,
        foam_color: Color,
        flow_speed: f64,
        caustic_strength: f64,
        foam_strength: f64,
        reduced_motion: bool,
        patch_mask: bool,
    ) -> Dictionary<Variant, Variant> {
        let low = tier == 0;
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("shallow_tint", &shallow_tint.to_variant());
        out.insert("deep_tint", &deep_tint.to_variant());
        out.insert("foam_color", &foam_color.to_variant());
        out.insert("flow_speed", &flow_speed.to_variant());
        // Low tier halves the per-pixel work but keeps the surface readable.
        out.insert(
            "caustic_strength",
            &(caustic_strength * if low { 0.5 } else { 1.0 }).to_variant(),
        );
        out.insert("foam_strength", &foam_strength.to_variant());
        out.insert(
            "wobble_pixels",
            &(if low { 0.0 } else { 0.35 }).to_variant(),
        );
        out.insert("reduced_motion", &reduced_motion.to_variant());
        out.insert("ellipse_mask", &patch_mask.to_variant());
        out
    }
}

use godot::prelude::*;

/// Pure geometry and shader values for the local crystal glow.
///
/// The Node2D stays in GDScript: it owns the exports, creates the glow quad
/// and the optional PointLight2D and resolves VfxTextures. This helper
/// computes the quad size/offset, the glow parameters and the point-light
/// texture scale.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvCrystalLight {
    base: Base<RefCounted>,
}

fn v2(x: f64, y: f64) -> Vector2 {
    Vector2::new(x as f32, y as f32)
}

#[godot_api]
impl VvCrystalLight {
    /// `radius` setter clamp.
    #[func]
    fn clamp_radius(value: f64) -> f64 {
        value.max(2.0)
    }

    /// Square quad covering the glow radius.
    #[func]
    fn quad_size(radius: f64) -> Vector2 {
        v2(radius * 2.0, radius * 2.0)
    }

    /// Quad offset so the glow is centered on its node.
    #[func]
    fn quad_position(radius: f64) -> Vector2 {
        -Self::quad_size(radius) * 0.5
    }

    /// Shader parameters for the glow quad.
    #[func]
    fn glow_params(
        light_color: Color,
        intensity: f64,
        falloff: f64,
        flicker: f64,
        reduced_motion: bool,
    ) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("light_color", &light_color.to_variant());
        out.insert("intensity", &intensity.to_variant());
        out.insert("falloff", &falloff.to_variant());
        out.insert("flicker", &flicker.to_variant());
        out.insert("reduced_motion", &reduced_motion.to_variant());
        out
    }

    /// PointLight2D texture scale for a glow radius (32 px base texture).
    #[func]
    fn point_scale(radius: f64) -> f64 {
        radius / 32.0
    }
}

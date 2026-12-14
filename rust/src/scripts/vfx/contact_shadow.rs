use godot::prelude::*;

/// Pure geometry for the soft elliptical contact shadow.
///
/// The Node2D stays in GDScript: it owns the exported radius/squash/
/// strength/softness, creates the ColorRect + ShaderMaterial and follows the
/// tracked actor. This helper computes the quad size/offset, the shader
/// parameters and the tracked position.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvContactShadow {
    base: Base<RefCounted>,
}

fn v2(x: f64, y: f64) -> Vector2 {
    Vector2::new(x as f32, y as f32)
}

#[godot_api]
impl VvContactShadow {
    /// Square quad covering the shadow radius.
    #[func]
    fn quad_size(radius: f64) -> Vector2 {
        v2(radius * 2.0, radius * 2.0)
    }

    /// Quad offset so the shadow is centered on its node.
    #[func]
    fn quad_position(radius: f64) -> Vector2 {
        -Self::quad_size(radius) * 0.5
    }

    /// Shader parameters for the shadow quad.
    #[func]
    fn shadow_params(squash: f64, strength: f64, softness: f64) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("squash", &squash.to_variant());
        out.insert("strength", &strength.to_variant());
        out.insert("softness", &softness.to_variant());
        out
    }

    /// `set_strength` clamp.
    #[func]
    fn clamp_strength(value: f64) -> f64 {
        value.clamp(0.0, 1.0)
    }

    /// Shadow position for a tracked actor position and offset.
    #[func]
    fn track_position(actor: Vector2, offset: Vector2) -> Vector2 {
        actor + offset
    }
}

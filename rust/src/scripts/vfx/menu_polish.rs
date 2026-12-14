use godot::prelude::*;

/// Pure geometry and shader values for the menu facet frame.
///
/// The Control stays in GDScript: it owns the exports, creates the frame
/// quad and follows the bound target. This helper resolves the focus value,
/// the shader parameters and the frame rect relative to the parent origin.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvMenuPolish {
    base: Base<RefCounted>,
}

fn v2(x: f64, y: f64) -> Vector2 {
    Vector2::new(x as f32, y as f32)
}

#[godot_api]
impl VvMenuPolish {
    /// Focus shader value: full glow when focused, dim otherwise.
    #[func]
    fn focus_value(focused: bool) -> f64 {
        if focused {
            1.0
        } else {
            0.35
        }
    }

    /// Shader parameters for the facet frame.
    #[func]
    fn shader_params(
        accent: Color,
        gold: Color,
        focused: bool,
        reduced_motion: bool,
    ) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("accent", &accent.to_variant());
        out.insert("gold", &gold.to_variant());
        out.insert("focus", &Self::focus_value(focused).to_variant());
        out.insert("reduced_motion", &reduced_motion.to_variant());
        out
    }

    /// Frame rect around the target, outset by the margin.
    #[func]
    fn frame_rect(target_position: Vector2, target_size: Vector2, margin: f64) -> Rect2 {
        let outset = v2(margin, margin);
        Rect2::new(target_position - outset, target_size + outset * 2.0)
    }

    /// Frame position relative to the parent origin. Uses the parent global
    /// transform because our own transform would feed back into the next
    /// frame and drift the frame to zero.
    #[func]
    fn frame_position(parent_xform: Transform2D, target_position: Vector2, margin: f64) -> Vector2 {
        let outset = v2(margin, margin);
        parent_xform.affine_inverse() * (target_position - outset)
    }
}

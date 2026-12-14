use godot::prelude::*;

/// Pure tier decisions behind VfxKit.
///
/// VfxKit stays a GDScript RefCounted: every hook still instantiates nodes
/// (ContactShadow, CrystalLight, AmbientParticles, Atmosphere), parents them
/// and assigns materials. This helper only answers the tier-gated choices the
/// hooks make, so the budgets stay owned by VfxTier.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfxKit {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvVfxKit {
    /// Shader parameters `attach_water` writes on the shared water material.
    #[func]
    fn water_params(tier: i64) -> Dictionary<Variant, Variant> {
        let low = tier == 0;
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("ellipse_mask", &false.to_variant());
        out.insert(
            "caustic_strength",
            &(if low { 0.18 } else { 0.35 }).to_variant(),
        );
        out.insert("wobble_pixels", &(if low { 0.0 } else { 0.35 }).to_variant());
        out
    }

    /// A crystal light only gets a real PointLight2D on High tier when the
    /// budget still allows one. `point_lights` is the tier budget.
    #[func]
    fn crystal_point_light(tier: i64, point_lights: i64) -> bool {
        point_lights > 0 && tier == 2
    }
}

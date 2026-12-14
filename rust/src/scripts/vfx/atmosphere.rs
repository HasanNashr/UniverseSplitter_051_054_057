use godot::prelude::*;

/// Pure region/shader decisions for the HD-2D atmosphere quad.
///
/// The CanvasLayer stays in GDScript: it owns the exported region and
/// strength overrides, builds the ColorRect + ShaderMaterial and applies the
/// parameters. This helper resolves the region preset and the final shader
/// values (tint, vignette, softness, dither, reduced motion).
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvAtmosphere {
    base: Base<RefCounted>,
}

fn color(r: f64, g: f64, b: f64) -> Color {
    Color::from_rgba(r as f32, g as f32, b as f32, 1.0)
}

/// Mirrors `REGIONS` in the GDScript file (kept there as the source of truth):
/// (top, bottom, tint, vignette, softness).
fn region_preset(region: &str) -> (Color, Color, f64, f64, f64) {
    match region {
        "village" => (
            color(0.10, 0.24, 0.30),
            color(0.18, 0.12, 0.10),
            0.12,
            0.28,
            0.62,
        ),
        "forest" => (
            color(0.07, 0.26, 0.22),
            color(0.10, 0.14, 0.09),
            0.15,
            0.34,
            0.58,
        ),
        "cave" => (
            color(0.12, 0.08, 0.20),
            color(0.05, 0.04, 0.10),
            0.22,
            0.45,
            0.52,
        ),
        "tower" => (
            color(0.08, 0.14, 0.26),
            color(0.10, 0.08, 0.16),
            0.16,
            0.36,
            0.56,
        ),
        "coast" => (
            color(0.10, 0.26, 0.34),
            color(0.16, 0.16, 0.12),
            0.10,
            0.24,
            0.66,
        ),
        _ => (
            color(0.05, 0.18, 0.24),
            color(0.10, 0.07, 0.12),
            0.16,
            0.35,
            0.60,
        ),
    }
}

#[godot_api]
impl VvAtmosphere {
    /// Shader parameters for the current region and overrides.
    /// `tier` is the VfxTier value (0 = LOW); low trims the vignette and the
    /// dither cost while keeping the mood.
    #[func]
    fn shader_state(
        region: GString,
        tint_strength: f64,
        vignette_strength: f64,
        tier: i64,
        reduced_motion: bool,
    ) -> Dictionary<Variant, Variant> {
        let (top, bottom, tint_default, vignette_default, softness) =
            region_preset(region.to_string().as_str());
        let tint = if tint_strength < 0.0 {
            tint_default
        } else {
            tint_strength
        };
        let mut vignette = if vignette_strength < 0.0 {
            vignette_default
        } else {
            vignette_strength
        };
        let mut dither = 0.02;
        if tier == 0 {
            vignette *= 0.7;
            dither = 0.012;
        }
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("top_tint", &top.to_variant());
        out.insert("bottom_tint", &bottom.to_variant());
        out.insert("tint_strength", &tint.to_variant());
        out.insert("vignette_strength", &vignette.to_variant());
        out.insert("vignette_softness", &softness.to_variant());
        out.insert("dither_strength", &dither.to_variant());
        out.insert("reduced_motion", &reduced_motion.to_variant());
        out
    }

    /// Region preset keys in declaration order.
    #[func]
    fn region_names() -> Array<Variant> {
        ["village", "forest", "cave", "tower", "coast", "default"]
            .iter()
            .map(|name| GString::from(*name).to_variant())
            .collect()
    }
}

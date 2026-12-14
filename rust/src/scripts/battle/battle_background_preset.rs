use godot::prelude::*;

/// Semantics for one region's three-layer battle background preset.
///
/// The preset stays a GDScript Resource: its @export fields are the authored
/// surface the Inspector edits. This helper reads those fields from the live
/// resource and answers the questions BattleBackground asks - which region a
/// preset belongs to, whether its landscape plate may show, and a plain
/// snapshot for the Rust background planner.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBattleBackgroundPreset {
    base: Base<RefCounted>,
}

/// GDScript `float(value)`: floats first, then ints.
fn to_f64(value: &Variant) -> f64 {
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value;
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value as f64;
    }
    0.0
}

fn to_bool(value: &Variant) -> bool {
    value.try_to::<bool>().unwrap_or(false)
}

fn to_gstring(value: &Variant) -> GString {
    value.try_to::<GString>().unwrap_or_default()
}

fn object_of(value: &Variant) -> Option<Gd<Object>> {
    value.try_to::<Gd<Object>>().ok()
}

/// Reads one property with a typed fallback, so a preset authored before a
/// field existed still answers with the documented default.
fn read_f64(preset: &Gd<Object>, property: &str, fallback: f64) -> f64 {
    let value = preset.get(property);
    if value.is_nil() {
        return fallback;
    }
    to_f64(&value)
}

fn read_color(preset: &Gd<Object>, property: &str, fallback: Color) -> Color {
    let value = preset.get(property);
    value.try_to::<Color>().unwrap_or(fallback)
}

#[godot_api]
impl VvBattleBackgroundPreset {
    /// Documented defaults, matching the @export initialisers on the resource.
    #[func]
    fn defaults() -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        out.insert("region_index", &0i64.to_variant());
        out.insert("region_name", &GString::new().to_variant());
        out.insert("far", &Variant::nil());
        out.insert("middle", &Variant::nil());
        out.insert("near", &Variant::nil());
        out.insert("landscape_plate", &Variant::nil());
        out.insert("landscape_plate_enabled", &true.to_variant());
        out.insert("landscape_plate_development_only", &false.to_variant());
        out.insert("landscape_middle_material", &Variant::nil());
        out.insert("landscape_crop_y", &0.5f64.to_variant());
        out.insert("horizon_haze", &Color::from_rgba(0.0, 0.0, 0.0, 0.0).to_variant());
        out.insert("far_parallax", &0.0f64.to_variant());
        out.insert("middle_parallax", &0.02f64.to_variant());
        out.insert("near_parallax", &0.04f64.to_variant());
        out.insert(
            "grade_color",
            &Color::from_rgba(0.04, 0.09, 0.12, 0.18).to_variant(),
        );
        out.insert("particle_preset", &GString::new().to_variant());
        out
    }

    /// Plain snapshot of a live preset resource. Typed values stay Variants so
    /// textures and materials cross the bridge untouched; null stays null.
    #[func]
    fn snapshot_of(preset: Variant) -> Dictionary<Variant, Variant> {
        let Some(preset) = object_of(&preset) else {
            return Dictionary::new();
        };
        let mut out = Dictionary::new();
        let region = read_f64(&preset, "region_index", 0.0) as i64;
        out.insert("region_index", &region.to_variant());
        out.insert(
            "region_name",
            &to_gstring(&preset.get("region_name")).to_variant(),
        );
        for property in [
            "far",
            "middle",
            "near",
            "landscape_plate",
            "landscape_middle_material",
        ] {
            out.insert(property, &preset.get(property));
        }
        out.insert(
            "landscape_plate_enabled",
            &to_bool(&preset.get("landscape_plate_enabled")).to_variant(),
        );
        out.insert(
            "landscape_plate_development_only",
            &to_bool(&preset.get("landscape_plate_development_only")).to_variant(),
        );
        out.insert(
            "landscape_crop_y",
            &read_f64(&preset, "landscape_crop_y", 0.5).to_variant(),
        );
        out.insert(
            "horizon_haze",
            &read_color(&preset, "horizon_haze", Color::from_rgba(0.0, 0.0, 0.0, 0.0)).to_variant(),
        );
        out.insert(
            "far_parallax",
            &read_f64(&preset, "far_parallax", 0.0).to_variant(),
        );
        out.insert(
            "middle_parallax",
            &read_f64(&preset, "middle_parallax", 0.02).to_variant(),
        );
        out.insert(
            "near_parallax",
            &read_f64(&preset, "near_parallax", 0.04).to_variant(),
        );
        out.insert(
            "grade_color",
            &read_color(
                &preset,
                "grade_color",
                Color::from_rgba(0.04, 0.09, 0.12, 0.18),
            )
            .to_variant(),
        );
        out.insert(
            "particle_preset",
            &to_gstring(&preset.get("particle_preset")).to_variant(),
        );
        out
    }

    /// True when the preset is the one authored for `region`.
    #[func]
    fn matches_region(preset: Variant, region: i64) -> bool {
        let Some(preset) = object_of(&preset) else {
            return false;
        };
        read_f64(&preset, "region_index", 0.0) as i64 == region
    }

    /// Reversible old-art override plus the development candidate gate: a
    /// development-only plate stays out of production runs.
    #[func]
    fn plate_allowed(preset: Variant, development_enabled: bool) -> bool {
        let Some(preset) = object_of(&preset) else {
            return false;
        };
        if !to_bool(&preset.get("landscape_plate_enabled")) {
            return false;
        }
        let development_only = to_bool(&preset.get("landscape_plate_development_only"));
        !development_only || development_enabled
    }
}

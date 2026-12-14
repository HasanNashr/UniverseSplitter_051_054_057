use godot::prelude::*;

/// Planner for the editable three-layer battle background.
///
/// The Control stays a GDScript node (it owns the TextureRect layers, the
/// @export tuning and the scene tree); this helper decides which textures,
/// grade, horizon tint, filter mode and parallax offsets those layers receive.
/// One instance follows one background node: `configure` stores the active
/// region/preset, and the fit/offset queries read that stored state.
///
/// `registered_landscape` and the layer nodes stay on the GDScript side.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBattleBackground {
    base: Base<RefCounted>,
    preset: Dictionary<Variant, Variant>,
    region: i64,
    registered: bool,
}

fn dict_f64(preset: &Dictionary<Variant, Variant>, key: &str, fallback: f64) -> f64 {
    let Some(value) = preset.get(key) else {
        return fallback;
    };
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value;
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value as f64;
    }
    fallback
}

fn dict_bool(preset: &Dictionary<Variant, Variant>, key: &str, fallback: bool) -> bool {
    preset
        .get(key)
        .and_then(|value| value.try_to::<bool>().ok())
        .unwrap_or(fallback)
}

fn dict_variant(preset: &Dictionary<Variant, Variant>, key: &str) -> Variant {
    preset.get(key).unwrap_or_else(Variant::nil)
}

fn dict_color(preset: &Dictionary<Variant, Variant>, key: &str, fallback: Color) -> Color {
    preset
        .get(key)
        .and_then(|value| value.try_to::<Color>().ok())
        .unwrap_or(fallback)
}

fn meaningful(value: &Variant) -> bool {
    !value.is_nil()
}

#[godot_api]
impl VvBattleBackground {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self {
            base,
            preset: Dictionary::new(),
            region: 0,
            registered: false,
        })
    }

    /// Resolve one region into a layer plan. `backdrop` is the legacy
    /// CombatArt texture the caller already resolved, so this helper never
    /// touches another script class.
    #[func]
    fn configure(
        &mut self,
        preset: Dictionary<Variant, Variant>,
        region: i64,
        registered: bool,
        development_enabled: bool,
        backdrop: Variant,
        grade_fallback: Color,
    ) -> Dictionary<Variant, Variant> {
        self.preset = preset.clone();
        self.region = region;
        self.registered = registered;
        let has_preset = !preset.is_empty();

        let mut plan = Dictionary::new();
        plan.insert("registered", &registered.to_variant());
        plan.insert("process", &(!registered).to_variant());

        let preset_far = if has_preset {
            dict_variant(&preset, "far")
        } else {
            Variant::nil()
        };
        let preset_middle = if has_preset {
            dict_variant(&preset, "middle")
        } else {
            Variant::nil()
        };
        let preset_near = if has_preset {
            dict_variant(&preset, "near")
        } else {
            Variant::nil()
        };
        let preset_grade = if has_preset {
            dict_color(
                &preset,
                "grade_color",
                Color::from_rgba(0.04, 0.09, 0.12, 0.18),
            )
        } else {
            grade_fallback
        };

        if !registered {
            let far = if meaningful(&preset_far) {
                preset_far
            } else {
                backdrop
            };
            plan.insert("far", &far);
            plan.insert("middle", &preset_middle);
            plan.insert("near", &preset_near);
            plan.insert("grade", &preset_grade.to_variant());
            plan.insert("smooth", &false.to_variant());
            plan.insert("horizon", &Color::from_rgba(0.0, 0.0, 0.0, 0.0).to_variant());
            plan.insert("horizon_visible", &false.to_variant());
            plan.insert("material", &Variant::nil());
            return plan;
        }

        // Landscape path: a plate wins over the three layers when allowed.
        let plate = if has_preset {
            dict_variant(&preset, "landscape_plate")
        } else {
            Variant::nil()
        };
        let plate_enabled = has_preset
            && dict_bool(&preset, "landscape_plate_enabled", true)
            && (!dict_bool(&preset, "landscape_plate_development_only", false)
                || development_enabled);
        let plate = if plate_enabled { plate } else { Variant::nil() };
        let plate_shown = meaningful(&plate);

        let (far, middle, near) = if plate_shown {
            (plate, Variant::nil(), Variant::nil())
        } else {
            let far = if meaningful(&preset_far) {
                preset_far
            } else {
                backdrop
            };
            (far, preset_middle, preset_near)
        };

        // A plate-only preset (or no preset) falls back to the legacy
        // backdrop, which was always drawn linear with the plain grade.
        let legacy_backdrop = !plate_shown && (!has_preset || !meaningful(&dict_variant(&preset, "far")));
        let smooth = plate_shown || legacy_backdrop;
        let grade = if legacy_backdrop {
            grade_fallback
        } else {
            preset_grade
        };
        let material = if has_preset && !legacy_backdrop {
            dict_variant(&preset, "landscape_middle_material")
        } else {
            Variant::nil()
        };
        let horizon = if has_preset && !legacy_backdrop {
            dict_color(
                &preset,
                "horizon_haze",
                Color::from_rgba(0.0, 0.0, 0.0, 0.0),
            )
        } else {
            Color::from_rgba(0.37, 0.33, 0.52, 0.10)
        };

        plan.insert("far", &far);
        plan.insert("middle", &middle);
        plan.insert("near", &near);
        plan.insert("grade", &grade.to_variant());
        plan.insert("smooth", &smooth.to_variant());
        plan.insert("horizon", &horizon.to_variant());
        plan.insert("horizon_visible", &(horizon.a > 0.0).to_variant());
        plan.insert("material", &material);
        plan
    }

    /// Cover-fit the layers to the arena: the artwork is scaled until it
    /// covers the view, then cropped around the preset's authored horizon.
    #[func]
    fn fit(&self, far_size: Vector2, view_size: Vector2) -> Dictionary<Variant, Variant> {
        let crop_y = if self.preset.is_empty() {
            0.5
        } else {
            dict_f64(&self.preset, "landscape_crop_y", 0.5)
        };
        let cover = (view_size.x / far_size.x).max(view_size.y / far_size.y);
        let frame_size = (far_size * cover).ceil();
        let frame_position = ((view_size - frame_size) * Vector2::new(0.5, crop_y as f32)).floor();
        let mut out = Dictionary::new();
        out.insert("size", &frame_size.to_variant());
        out.insert("position", &frame_position.to_variant());
        out
    }

    /// Parallax positions for the three layers from the clamped view offset.
    #[func]
    fn offset_plan(
        &self,
        offset: Vector2,
        max_offset: f64,
        far_parallax: f64,
        middle_parallax: f64,
        near_parallax: f64,
    ) -> Dictionary<Variant, Variant> {
        let clamped = offset.limit_length(Some(max_offset as f32));
        let far_factor = if self.preset.is_empty() {
            far_parallax
        } else {
            dict_f64(&self.preset, "far_parallax", far_parallax)
        };
        let middle_factor = if self.preset.is_empty() {
            middle_parallax
        } else {
            dict_f64(&self.preset, "middle_parallax", middle_parallax)
        };
        let near_factor = if self.preset.is_empty() {
            near_parallax
        } else {
            dict_f64(&self.preset, "near_parallax", near_parallax)
        };
        let mut out = Dictionary::new();
        out.insert("far", &(-clamped * far_factor as f32).to_variant());
        out.insert("middle", &(-clamped * middle_factor as f32).to_variant());
        out.insert("near", &(-clamped * near_factor as f32).to_variant());
        out
    }

    /// Gentle idle drift, skipped by the caller under reduced motion.
    #[func]
    fn drift(time: f64, speed: f64, strength: f64) -> Vector2 {
        let phase = time * speed;
        Vector2::new(
            (phase.sin() * strength) as f32,
            ((phase * 0.7).cos() * strength * 0.4) as f32,
        )
    }

    /// Region this helper was configured for (diagnostics/tests).
    #[func]
    fn region(&self) -> i64 {
        self.region
    }

    #[func]
    fn is_registered(&self) -> bool {
        self.registered
    }
}

use godot::prelude::*;

/// Read-model for the party status cards of BattleStatusV2.
///
/// The node owns the controls and the "seen" cache; this helper decides which
/// cards are visible, what each card shows (name prefix, condition, HP text,
/// gauge, gear, tooltip) and whether the acting member changed. The GDScript
/// file keeps the node tree wiring and applies the returned models.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBattleStatusV2 {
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

fn to_bool(value: &Variant) -> bool {
    value.try_to::<bool>().unwrap_or(false)
}

/// GDScript `str(value)` for the scalar values equipment names use.
fn variant_str(value: &Variant) -> String {
    if let Ok(text) = value.try_to::<GString>() {
        return text.to_string();
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value.to_string();
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value.to_string();
    }
    if let Ok(flag) = value.try_to::<bool>() {
        return flag.to_string();
    }
    String::new()
}

#[godot_api]
impl VvBattleStatusV2 {
    /// `"AP %d  ·  BP %d  ·  BOOST ×%d"`.
    #[func]
    fn resources_text(ap: i64, bp: i64, boost: i64) -> GString {
        GString::from(format!("AP {}  ·  BP {}  ·  BOOST ×{}", ap, bp, boost).as_str())
    }

    #[func]
    fn is_compact(width: f64, breakpoint: i64) -> bool {
        width < breakpoint as f64
    }

    /// Columns and resource visibility for the responsive party strip.
    #[func]
    fn responsive(compact: bool) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        out.insert("columns", &(if compact { 2i64 } else { 1i64 }).to_variant());
        out.insert("resources_visible", &(!compact).to_variant());
        out
    }

    /// Per-card display models plus the refreshed seen cache.
    ///
    /// `allies` entries are `{hp, max_hp, downed, guarding, name}`,
    /// `equipment` holds the equipment index per ally and `previous` the
    /// cached `Vector4i(hp, max_hp, flags, gear)` values.
    #[func]
    fn party_plan(
        active: i64,
        last_active: i64,
        defending: bool,
        compact: bool,
        allies: Array<Variant>,
        equipment: Array<Variant>,
        data_present: bool,
        data_equipment: Array<Variant>,
        child_count: i64,
        previous: Array<Variant>,
    ) -> Dictionary<Variant, Variant> {
        let previous_len = previous.len();
        let count = child_count.max(0) as usize;
        let mut displays: Vec<Vector4i> = Vec::new();
        for index in 0..previous_len.min(count) {
            displays.push(
                previous
                    .get(index)
                    .and_then(|value| value.try_to::<Vector4i>().ok())
                    .unwrap_or(Vector4i::new(0, 0, 0, 0)),
            );
        }
        while displays.len() < count {
            displays.push(Vector4i::new(0, 0, 0, 0));
        }
        let previous_display = displays.clone();

        let mut cards: Array<Variant> = Array::new();
        for index in 0..count {
            let mut model: Dictionary<Variant, Variant> = Dictionary::new();
            model.insert("index", &(index as i64).to_variant());
            let visible = index < allies.len();
            model.insert("visible", &visible.to_variant());
            if !visible {
                model.insert("changed", &false.to_variant());
                cards.push(&model.to_variant());
                continue;
            }
            let ally = allies
                .get(index)
                .and_then(|value| value.try_to::<Dictionary<Variant, Variant>>().ok())
                .unwrap_or_default();
            let hp = ally.get("hp").map(|value| to_i64(&value)).unwrap_or(0);
            let max_hp = ally
                .get("max_hp")
                .map(|value| to_i64(&value))
                .unwrap_or(0);
            let downed = ally.get("downed").map(|value| to_bool(&value)).unwrap_or(false);
            let guarding = ally
                .get("guarding")
                .map(|value| to_bool(&value))
                .unwrap_or(false);
            let name = ally
                .get("name")
                .map(|value| variant_str(&value))
                .unwrap_or_default();
            let gear = equipment
                .get(index)
                .map(|value| to_i64(&value))
                .unwrap_or(0);

            let mut flags = i64::from(downed) | (i64::from(guarding) << 1);
            if index as i64 == active {
                flags |= if defending { 8 } else { 4 };
            }
            let display = Vector4i::new(hp as i32, max_hp as i32, flags as i32, gear as i32);
            let changed = !(index < previous_len && display == previous_display[index]);
            displays[index] = display;

            let is_active = index as i64 == active && !downed;
            let frame = if downed {
                "card"
            } else if is_active {
                if defending {
                    "target"
                } else {
                    "active"
                }
            } else {
                "card"
            };
            let mut status = if guarding { "Jaga".to_string() } else { String::new() };
            if downed {
                status = "KO".to_string();
            } else if is_active {
                if defending {
                    status = if guarding {
                        "Bidik · Jaga".to_string()
                    } else {
                        "Bidik".to_string()
                    };
                } else if compact {
                    status = if guarding { "Jaga".to_string() } else { String::new() };
                } else {
                    status = "Giliran".to_string();
                }
            }
            let prefix = if is_active { "› " } else { "" };
            let hp_text = format!("{}/{}", hp, max_hp);

            let mut gear_text = String::new();
            if gear > 0 && data_present && (gear as usize) < data_equipment.len() {
                if let Some(entry) = data_equipment
                    .get(gear as usize)
                    .and_then(|value| value.try_to::<Dictionary<Variant, Variant>>().ok())
                {
                    gear_text = match entry.get("name") {
                        Some(value) => variant_str(&value),
                        None => format!("Perlengkapan {}", gear),
                    };
                }
            }
            let tooltip = if status.is_empty() {
                format!("{} · HP {}", name, hp_text)
            } else {
                format!("{} · HP {} · {}", name, hp_text, status)
            };

            model.insert("changed", &changed.to_variant());
            model.insert("display", &display.to_variant());
            model.insert("frame", &GString::from(frame).to_variant());
            model.insert("portrait_tint", &downed.to_variant());
            model.insert(
                "name_text",
                &GString::from(format!("{}{}", prefix, name).as_str()).to_variant(),
            );
            model.insert("condition_text", &GString::from(status.as_str()).to_variant());
            model.insert("hp_text", &GString::from(hp_text.as_str()).to_variant());
            model.insert("gauge_max", &1i64.max(max_hp).to_variant());
            model.insert("gauge_value", &hp.to_variant());
            model.insert("gear_text", &GString::from(gear_text.as_str()).to_variant());
            model.insert("gear_visible", &(!gear_text.is_empty()).to_variant());
            model.insert("tooltip", &GString::from(tooltip.as_str()).to_variant());
            cards.push(&model.to_variant());
        }

        let mut display_array: Array<Variant> = Array::new();
        for display in &displays {
            display_array.push(&display.to_variant());
        }
        let mut out = Dictionary::new();
        out.insert("active", &active.to_variant());
        out.insert("emphasize", &(active != last_active).to_variant());
        out.insert("displays", &display_array.to_variant());
        out.insert("cards", &cards.to_variant());
        out
    }
}

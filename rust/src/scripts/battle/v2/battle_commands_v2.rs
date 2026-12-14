use godot::prelude::*;

/// Read-model for the command deck of BattleCommandsV2.
///
/// Skill constants (`CombatTypes.SkillKind`, `Status`) stay in GDScript; the
/// node maps them to plain names before calling here. This helper owns the
/// availability rules, the initial picker selection, the compact/density
/// metrics and the per-skill row and detail text.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBattleCommandsV2 {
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

#[godot_api]
impl VvBattleCommandsV2 {
    /// `skill.cost <= ap and (kind != HEAL or someone is injured)`.
    #[func]
    fn skill_available(cost: i64, kind_is_heal: bool, ap: i64, injured_available: bool) -> bool {
        cost <= ap && (!kind_is_heal || injured_available)
    }

    /// First usable skill: the remembered menu entry when still valid, else
    /// the first available row, else -1.
    #[func]
    fn initial_pick(menu: i64, available: Array<Variant>) -> i64 {
        if menu >= 0 && (menu as usize) < available.len() && to_bool(&available.get(menu as usize).unwrap_or_default()) {
            return menu;
        }
        for index in 0..available.len() {
            if to_bool(&available.get(index).unwrap_or_default()) {
                return index as i64;
            }
        }
        -1
    }

    #[func]
    fn boost_text(boost: i64) -> GString {
        GString::from(format!("Boost ×{}", boost).as_str())
    }

    #[func]
    fn picker_title(ap: i64) -> GString {
        GString::from(format!("SKILL  ·  SISA AP {}", ap).as_str())
    }

    #[func]
    fn boost_down_disabled(boost: i64) -> bool {
        boost <= 0
    }

    #[func]
    fn boost_up_disabled(boost: i64, bp: i64, max_boost: i64) -> bool {
        boost >= bp.min(max_boost)
    }

    /// Row geometry for `set_compact`.
    #[func]
    fn compact_model(compact: bool) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        out.insert("columns", &(if compact { 3i64 } else { 1i64 }).to_variant());
        out.insert("hint_max_lines", &(if compact { 1i64 } else { -1i64 }).to_variant());
        out.insert("actor_label_visible", &(!compact).to_variant());
        out
    }

    /// Sizes and visibility for `_apply_command_density`.
    #[func]
    fn command_density(
        compact: bool,
        slim_landscape: bool,
        picker_open: bool,
    ) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        out.insert(
            "button_height",
            &(if compact || slim_landscape { 26.0 } else { 31.0 }).to_variant(),
        );
        out.insert(
            "font_size",
            &(if compact { 12i64 } else { 15i64 }).to_variant(),
        );
        out.insert("alignment_center", &compact.to_variant());
        out.insert(
            "scroll_height",
            &(if slim_landscape {
                54.0
            } else if compact {
                40.0
            } else {
                96.0
            })
            .to_variant(),
        );
        out.insert(
            "columns_vertical",
            &(compact || slim_landscape).to_variant(),
        );
        out.insert("picker_title_visible", &(!compact).to_variant());
        out.insert(
            "hint_visible",
            &(!picker_open && !slim_landscape).to_variant(),
        );
        out.insert(
            "header_visible",
            &(!(slim_landscape && picker_open)).to_variant(),
        );
        out.insert(
            "rule_visible",
            &(!(slim_landscape && picker_open)).to_variant(),
        );
        out
    }

    /// Header/rule visibility for `_update_header`.
    #[func]
    fn header_model(slim_landscape: bool, picker_open: bool) -> Dictionary<Variant, Variant> {
        let visible = !(slim_landscape && picker_open);
        let mut out = Dictionary::new();
        out.insert("header_visible", &visible.to_variant());
        out.insert("rule_visible", &visible.to_variant());
        out
    }

    /// Text, tooltip and button flags for one skill row.
    #[func]
    fn pick_model(
        index: i64,
        selected: i64,
        name: GString,
        cost: i64,
        available: bool,
        ap: i64,
        described: GString,
    ) -> Dictionary<Variant, Variant> {
        let line = format!(
            "{}{} · {} AP",
            if selected == index { "› " } else { "  " },
            name,
            cost
        );
        let mut accessible_line = line.clone();
        if !available {
            accessible_line.push_str(if cost > ap {
                " · AP kurang"
            } else {
                " · HP penuh"
            });
        }
        let tooltip = format!("{}\n{}", accessible_line, described);
        let mut out = Dictionary::new();
        out.insert("line", &GString::from(line.as_str()).to_variant());
        out.insert(
            "accessible_line",
            &GString::from(accessible_line.as_str()).to_variant(),
        );
        out.insert("tooltip", &GString::from(tooltip.as_str()).to_variant());
        out.insert("disabled", &(!available).to_variant());
        out.insert("pressed", &(selected == index).to_variant());
        out
    }

    /// Skill description. `kind` is `attack`, `heavy`, `heal` or `guard`.
    #[func]
    fn describe(
        kind: GString,
        power: i64,
        status_label: GString,
        has_status: bool,
        foe_name: GString,
        recipient_name: GString,
        recipient_present: bool,
    ) -> GString {
        match kind.to_string().as_str() {
            "heal" => {
                let label = if recipient_present {
                    recipient_name.to_string()
                } else {
                    "Tidak ada sasaran".to_string()
                };
                GString::from(format!("Pemulihan {} HP dasar · {}", power, label).as_str())
            }
            "guard" => GString::from("Sasaran diri sendiri · Bersiap menangkis."),
            other => {
                let attack = if other == "heavy" {
                    "Serangan berat"
                } else {
                    "Serangan"
                };
                let status = if has_status {
                    format!(" · {}", status_label)
                } else {
                    String::new()
                };
                GString::from(
                    format!("{} · {} daya dasar · {}{}", attack, power, foe_name, status).as_str(),
                )
            }
        }
    }

    /// Detail line under the skill list.
    #[func]
    fn detail_text(selected: i64, described: GString) -> GString {
        if selected >= 0 {
            described
        } else {
            GString::from("Tidak ada skill yang bisa digunakan.")
        }
    }
}

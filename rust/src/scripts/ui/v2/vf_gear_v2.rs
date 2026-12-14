use godot::prelude::*;

use crate::core::rpg::result::{dict_dict, variant_bool, variant_i64, variant_str};

/// Port of `scripts/ui/v2/vf_gear_v2.gd`: the Vector Flow V2 equipment page.
///
/// The script stays a VBoxContainer node (member bar, buttons, labels,
/// styleboxes) and keeps every RpgSession read/mutation. This helper owns the
/// pure text/decision work of `refresh()`: option labels, preview and confirm
/// texts, stat comparison lines and the talisman card state.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfGearV2 {
    base: Base<RefCounted>,
}

fn int_at(source: &Dictionary<Variant, Variant>, key: &str, default: i64) -> i64 {
    source
        .get(key)
        .map(|value| variant_i64(&value))
        .unwrap_or(default)
}

fn text_at(source: &Dictionary<Variant, Variant>, key: &str, default: &str) -> GString {
    source
        .get(key)
        .map(|value| variant_str(&value))
        .unwrap_or_else(|| GString::from(default))
}

fn bool_at(source: &Dictionary<Variant, Variant>, key: &str) -> bool {
    source
        .get(key)
        .map(|value| variant_bool(&value))
        .unwrap_or(false)
}

#[godot_api]
impl VvVfGearV2 {
    /// `"Terpasang pada %s: %s"` for the current equipment line.
    #[func]
    fn current_text(ally_name: GString, equipment_name: GString) -> GString {
        GString::from(
            format!("Terpasang pada {}: {}", ally_name, equipment_name).as_str(),
        )
    }

    /// One equipment option: `{text, tooltip}`.
    #[func]
    fn option_state(
        entry: Dictionary<Variant, Variant>,
        index: i64,
        current: i64,
        unavailable: GString,
    ) -> Dictionary<Variant, Variant> {
        let name = text_at(&entry, "name", format!("Perlengkapan {}", index).as_str());
        let state = if index == current {
            "Terpasang"
        } else if !unavailable.to_string().is_empty() {
            "Tidak tersedia"
        } else {
            "Tersedia"
        };
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert(
            "text",
            &GString::from(format!("{} · {}", name, state).as_str()).to_variant(),
        );
        out.insert("tooltip", &unavailable.to_variant());
        out
    }

    /// Preview and confirm card from the equipment preview model.
    #[func]
    fn gear_texts(model: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        let changed = bool_at(&model, "changed");
        let reason = text_at(&model, "reason", "");
        let item = text_at(&model, "item", "");
        let mut preview = format!("Pratinjau · {}", item);
        if changed && !reason.to_string().is_empty() {
            preview.push('\n');
            preview.push_str(&reason.to_string());
        }
        let confirm_text = if changed {
            format!("Pasang {}", item)
        } else {
            String::from("Pasang")
        };
        let confirm_tooltip = if !reason.to_string().is_empty() {
            reason.to_string()
        } else {
            String::from("Pasang perlengkapan terpilih.")
        };
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("preview_text", &GString::from(preview.as_str()).to_variant());
        out.insert(
            "confirm_text",
            &GString::from(confirm_text.as_str()).to_variant(),
        );
        out.insert(
            "confirm_disabled",
            &(!reason.to_string().is_empty()).to_variant(),
        );
        out.insert(
            "confirm_tooltip",
            &GString::from(confirm_tooltip.as_str()).to_variant(),
        );
        out
    }

    /// One comparison row: `{current, preview, delta_text, delta_state}` where
    /// delta_state is up/down/flat for the colour choice.
    #[func]
    fn stat_line(model: Dictionary<Variant, Variant>, stat: GString) -> Dictionary<Variant, Variant> {
        let now = dict_dict(&model, "now");
        let preview = dict_dict(&model, "preview");
        let delta = dict_dict(&model, "delta");
        let key = stat.to_string();
        let delta_value = int_at(&delta, key.as_str(), 0);
        let (delta_text, delta_state) = if delta_value == 0 {
            (String::from("0"), "flat")
        } else if delta_value > 0 {
            (format!("+{}", delta_value), "up")
        } else {
            (format!("{}", delta_value), "down")
        };
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("current", &text_at(&now, key.as_str(), "0").to_variant());
        out.insert("preview", &text_at(&preview, key.as_str(), "0").to_variant());
        out.insert(
            "delta_text",
            &GString::from(delta_text.as_str()).to_variant(),
        );
        out.insert("delta_state", &GString::from(delta_state).to_variant());
        out
    }

    /// Talisman card: preview lines, confirm state and the cancel rule.
    #[func]
    fn talisman_state(
        model: Dictionary<Variant, Variant>,
        current_name: GString,
        candidate: i64,
    ) -> Dictionary<Variant, Variant> {
        let changed = bool_at(&model, "changed");
        let reason = text_at(&model, "reason", "");
        let name = text_at(&model, "name", "");
        let effect = text_at(&model, "effect", "");
        let mut preview = format!("Aktif · {}", current_name);
        if changed {
            preview.push_str(&format!("\nPratinjau · {}", name));
        }
        if !effect.to_string().is_empty() {
            preview.push('\n');
            preview.push_str(&effect.to_string());
        }
        if changed && !reason.to_string().is_empty() {
            preview.push('\n');
            preview.push_str(&reason.to_string());
        }
        let confirm_text = if changed {
            format!("Pasang {}", name)
        } else {
            String::from("Pasang talisman")
        };
        let confirm_tooltip = if !reason.to_string().is_empty() {
            reason.to_string()
        } else {
            String::from("Pasang talisman terpilih.")
        };
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("preview_text", &GString::from(preview.as_str()).to_variant());
        out.insert(
            "confirm_text",
            &GString::from(confirm_text.as_str()).to_variant(),
        );
        out.insert(
            "confirm_disabled",
            &(!reason.to_string().is_empty()).to_variant(),
        );
        out.insert(
            "confirm_tooltip",
            &GString::from(confirm_tooltip.as_str()).to_variant(),
        );
        out.insert(
            "cancel_disabled",
            &((!changed) && candidate < 0).to_variant(),
        );
        out
    }
}

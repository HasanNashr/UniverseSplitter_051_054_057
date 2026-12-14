use godot::prelude::*;

use crate::core::rpg::result::{dict_dict, variant_bool, variant_i64, variant_str};

/// Port of `scripts/ui/vf_pages_data.gd`: the Inventori, Perlengkapan and
/// Skill & Job pages.
///
/// Every page stays a VfPage node; this helper owns the pure text/decision
/// logic they run on refresh (target previews, shop state, equipment
/// comparison lines, job summaries and the skill reason text). The session
/// reads and every control mutation stay in GDScript.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfPagesData {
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
impl VvVfPagesData {
    // --- Inventori -----------------------------------------------------

    #[func]
    fn inventory_count_text(tonics: i64) -> GString {
        GString::from(format!("Tonik ×{}", tonics).as_str())
    }

    #[func]
    fn inventory_purse_text(
        coins: i64,
        tonics: i64,
        max_tonics: i64,
        map_name: GString,
    ) -> GString {
        GString::from(
            format!(
                "Koin {} · Tonik {}/{} · Peta {}",
                coins,
                tonics,
                max_tonics,
                map_name.to_string()
            )
            .as_str(),
        )
    }

    /// Target card branch of `InventoryPage.refresh`:
    /// `{text, bar_max, bar_value}`.
    #[func]
    fn inventory_target_state(preview: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        let target = int_at(&preview, "target", 0);
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        if target >= 0 {
            let before = int_at(&preview, "before", 0);
            let max_hp = int_at(&preview, "max", 0);
            out.insert(
                "text",
                &GString::from(
                    format!(
                        "Penerima: {} · HP {}/{} > {} (+{})",
                        text_at(&preview, "target_name", "").to_string(),
                        before,
                        max_hp,
                        int_at(&preview, "after", 0),
                        int_at(&preview, "heal", 0)
                    )
                    .as_str(),
                )
                .to_variant(),
            );
            out.insert("bar_max", &max_hp.max(1).to_variant());
            out.insert("bar_value", &before.to_variant());
        } else {
            out.insert(
                "text",
                &GString::from("Penerima: tidak ada · semua anggota ber-HP penuh.").to_variant(),
            );
            out.insert("bar_max", &1.to_variant());
            out.insert("bar_value", &1.to_variant());
        }
        out
    }

    /// `{disabled, tooltip}` for the "Pakai tonik" button.
    #[func]
    fn inventory_use_state(preview: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        let reason = text_at(&preview, "use_reason", "");
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("disabled", &(!reason.to_string().is_empty()).to_variant());
        out.insert(
            "tooltip",
            &if reason.to_string().is_empty() {
                GString::from("Pakai tonik pada anggota paling terluka.").to_variant()
            } else {
                reason.to_variant()
            },
        );
        out
    }

    /// `{buy_disabled, buy_tooltip, shop_text}` for the shop card.
    #[func]
    fn inventory_shop_state(
        shop: Dictionary<Variant, Variant>,
        max_tonics: i64,
    ) -> Dictionary<Variant, Variant> {
        let reason = text_at(&shop, "buy_reason", "");
        let price = int_at(&shop, "price", 0);
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert(
            "buy_disabled",
            &(!bool_at(&shop, "can_buy")).to_variant(),
        );
        out.insert(
            "buy_tooltip",
            &if reason.to_string().is_empty() {
                GString::from(format!("Beli tonik seharga {} koin.", price).as_str()).to_variant()
            } else {
                reason.to_variant()
            },
        );
        out.insert(
            "shop_text",
            &if reason.to_string().is_empty() {
                GString::from(
                    format!(
                        "Pedagang siap · harga {} koin · koin {} · tonik {}/{}.",
                        price,
                        int_at(&shop, "coins", 0),
                        int_at(&shop, "tonics", 0),
                        max_tonics
                    )
                    .as_str(),
                )
                .to_variant()
            } else {
                reason.to_variant()
            },
        );
        out
    }

    // --- Perlengkapan --------------------------------------------------

    #[func]
    fn gear_current_text(ally_name: GString, equipment_name: GString) -> GString {
        GString::from(
            format!(
                "Terpasang pada {}: {}",
                ally_name.to_string(),
                equipment_name.to_string()
            )
            .as_str(),
        )
    }

    /// Option label: entry name (or `Perlengkapan <index>`) plus stat bonuses.
    #[func]
    fn gear_option_text(index: i64, entry: Dictionary<Variant, Variant>) -> GString {
        let name = text_at(&entry, "name", format!("Perlengkapan {}", index).as_str());
        let mut bonus = String::new();
        let atk = int_at(&entry, "atk_bonus", 0);
        if atk != 0 {
            bonus.push_str(format!(" · +{} ATK", atk).as_str());
        }
        let def = int_at(&entry, "def_bonus", 0);
        if def != 0 {
            bonus.push_str(format!(" · +{} DEF", def).as_str());
        }
        GString::from(format!("{}{}", name.to_string(), bonus).as_str())
    }

    /// Comparison line; a pending change is explained when nothing differs.
    #[func]
    fn gear_preview_text(model: Dictionary<Variant, Variant>) -> GString {
        let delta = dict_dict(&model, "delta");
        let now = dict_dict(&model, "now");
        let preview = dict_dict(&model, "preview");
        let delta_atk = int_at(&delta, "atk", 0);
        let delta_def = int_at(&delta, "def", 0);
        let mut text = format!(
            "Pratinjau {}: ATK {} > {} ({}{}) · DEF {} > {} ({}{})",
            text_at(&model, "item", "").to_string(),
            int_at(&now, "atk", 0),
            int_at(&preview, "atk", 0),
            if delta_atk >= 0 { "+" } else { "" },
            delta_atk,
            int_at(&now, "def", 0),
            int_at(&preview, "def", 0),
            if delta_def >= 0 { "+" } else { "" },
            delta_def
        );
        if !bool_at(&model, "changed") {
            text.push_str(" Pilih item lain untuk membandingkan.");
        }
        GString::from(text.as_str())
    }

    #[func]
    fn gear_confirm_text(model: Dictionary<Variant, Variant>) -> GString {
        if bool_at(&model, "changed") {
            GString::from(
                format!("Pasang {}", text_at(&model, "item", "").to_string()).as_str(),
            )
        } else {
            GString::from("Pasang")
        }
    }

    #[func]
    fn talisman_current_text(model: Dictionary<Variant, Variant>) -> GString {
        GString::from(
            format!(
                "Terpasang: {} · {}",
                text_at(&model, "name", "").to_string(),
                text_at(&model, "effect", "").to_string()
            )
            .as_str(),
        )
    }

    /// `"Pratinjau: %s · %s %s"` - the reason keeps its leading `· `, and the
    /// empty case keeps the trailing space exactly like GDScript.
    #[func]
    fn talisman_preview_text(model: Dictionary<Variant, Variant>) -> GString {
        let reason = text_at(&model, "reason", "");
        let suffix = if reason.to_string().is_empty() {
            String::new()
        } else {
            format!("· {}", reason.to_string())
        };
        GString::from(
            format!(
                "Pratinjau: {} · {} {}",
                text_at(&model, "name", "").to_string(),
                text_at(&model, "effect", "").to_string(),
                suffix
            )
            .as_str(),
        )
    }

    #[func]
    fn talisman_confirm_text(model: Dictionary<Variant, Variant>) -> GString {
        if bool_at(&model, "changed") {
            GString::from(
                format!("Pasang {}", text_at(&model, "name", "").to_string()).as_str(),
            )
        } else {
            GString::from("Pasang talisman")
        }
    }

    // --- Skill & Job ---------------------------------------------------

    #[func]
    fn jobs_summary_text(
        job_name: GString,
        level: i64,
        jp: i64,
        max_jp: i64,
        spent: i64,
        available: i64,
    ) -> GString {
        GString::from(
            format!(
                "Utama: {} · Lv {} · JP {}/{} · terpakai {} · tersisa {}",
                job_name.to_string(),
                level,
                jp,
                max_jp,
                spent,
                available
            )
            .as_str(),
        )
    }

    #[func]
    fn jobs_secondary_text(job_name: GString, has_secondary: bool) -> GString {
        if has_secondary {
            GString::from(format!("Sekunder: {}", job_name.to_string()).as_str())
        } else {
            GString::from("Sekunder: tidak ada")
        }
    }

    #[func]
    fn jobs_mastery_text(
        job_name: GString,
        threshold: i64,
        mastery_name: GString,
        mastered: bool,
        jp: i64,
    ) -> GString {
        let suffix = if mastered {
            " · terbuka".to_string()
        } else {
            format!(" · {} JP lagi", (threshold - jp).max(0))
        };
        GString::from(
            format!(
                "Mastery {} pada {} JP: {}{}",
                job_name.to_string(),
                threshold,
                mastery_name.to_string(),
                suffix
            )
            .as_str(),
        )
    }

    /// `JobsPage._reason_text`: why a skill can or cannot be learned.
    #[func]
    fn reason_text(state: Dictionary<Variant, Variant>) -> GString {
        if bool_at(&state, "learned") {
            return GString::from("Sudah dipelajari.");
        }
        let cost = int_at(&state, "cost", 0);
        match text_at(&state, "reason", "").to_string().as_str() {
            "requires" => {
                let requires = text_at(&state, "requires_name", "");
                if requires.to_string().is_empty() {
                    GString::from("Terkunci: prasyarat belum dipelajari.")
                } else {
                    GString::from(format!("Terkunci: butuh {}.", requires.to_string()).as_str())
                }
            }
            "jp" => GString::from(format!("JP kurang: butuh {} JP.", cost).as_str()),
            "ok" => GString::from(format!("Siap dipelajari · {} JP.", cost).as_str()),
            _ => GString::from(format!("Terkunci · {} JP.", cost).as_str()),
        }
    }

    /// Detail line for the selected skill; inaccessible jobs explain instead.
    #[func]
    fn jobs_skill_detail(state: Dictionary<Variant, Variant>, accessible: bool) -> GString {
        let reason = Self::reason_text(state.clone());
        let explanation = if accessible {
            reason
        } else {
            GString::from("Job ini bukan job utama/sekolah: hanya bisa dilihat.")
        };
        GString::from(
            format!(
                "Terpilih: {} · {} · {} AP · daya {}. {}",
                text_at(&state, "name", "").to_string(),
                text_at(&state, "kind", "").to_string(),
                int_at(&state, "ap_cost", 0),
                int_at(&state, "power", 0),
                explanation.to_string()
            )
            .as_str(),
        )
    }

    #[func]
    fn jobs_learn_text(state: Dictionary<Variant, Variant>) -> GString {
        GString::from(format!("Pelajari {}", text_at(&state, "name", "").to_string()).as_str())
    }

    #[func]
    fn jobs_learn_tooltip(state: Dictionary<Variant, Variant>, accessible: bool) -> GString {
        if accessible {
            Self::reason_text(state)
        } else {
            GString::from("Job ini bukan job utama/sekolah.")
        }
    }

    /// Secondary-job confirm label.
    #[func]
    fn jobs_confirm_text(target_name: GString, changed: bool, no_job: bool) -> GString {
        if !changed {
            return GString::from("Pasang job sekunder");
        }
        if no_job {
            return GString::from("Lepas job sekunder");
        }
        GString::from(format!("Pasang {}", target_name.to_string()).as_str())
    }

    #[func]
    fn jobs_job_hint(confirm_disabled: bool) -> GString {
        if confirm_disabled {
            GString::from("Pilih job lain di atas untuk memasang.")
        } else {
            GString::new()
        }
    }
}

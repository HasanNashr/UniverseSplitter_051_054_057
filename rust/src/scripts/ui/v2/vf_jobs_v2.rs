use godot::prelude::*;

use crate::core::rpg::result::{variant_bool, variant_i64, variant_str};

/// Port of `scripts/ui/v2/vf_jobs_v2.gd`: the Vector Flow V2 skill & job page.
///
/// The script stays a VBoxContainer node (member bar, chips, skill rows,
/// buttons) and keeps every RpgSession read/mutation. This helper owns the
/// pure text/decision work of `refresh()`: summary, mastery, reason and status
/// texts, skill detail/tooltip lines and the secondary-job confirm state.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfJobsV2 {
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
impl VvVfJobsV2 {
    /// `"<job> · Lv <n>\n<jp> JP tersedia · <spent> terpakai"`.
    #[func]
    fn summary_text(
        job_name: GString,
        level: i64,
        available_jp: i64,
        spent_jp: i64,
    ) -> GString {
        GString::from(
            format!(
                "{} · Lv {}\n{} JP tersedia · {} terpakai",
                job_name, level, available_jp, spent_jp
            )
            .as_str(),
        )
    }

    #[func]
    fn secondary_text(job_name: GString, has_secondary: bool) -> GString {
        if has_secondary {
            GString::from(format!("Sekunder: {}", job_name).as_str())
        } else {
            GString::from("Sekunder: tidak ada")
        }
    }

    /// `"Mastery · <name> · Terbuka"` or `"Mastery · <name> · <jp>/<target> JP"`.
    #[func]
    fn mastery_text(mastery_name: GString, mastered: bool, jp: i64, target: i64) -> GString {
        let suffix = if mastered {
            String::from("Terbuka")
        } else {
            format!("{}/{} JP", jp, target)
        };
        GString::from(format!("Mastery · {} · {}", mastery_name, suffix).as_str())
    }

    /// `_reason_text`: why a skill can or cannot be learned.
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
                    GString::from(format!("Terkunci: butuh {}.", requires).as_str())
                }
            }
            "jp" => GString::from(format!("JP kurang: butuh {} JP.", cost).as_str()),
            "ok" => GString::from(format!("Siap dipelajari · {} JP.", cost).as_str()),
            _ => GString::from(format!("Terkunci · {} JP.", cost).as_str()),
        }
    }

    /// `_skill_status`: row badge for one skill state.
    #[func]
    fn skill_status(state: Dictionary<Variant, Variant>, accessible: bool) -> GString {
        if bool_at(&state, "learned") {
            return GString::from("Dipelajari");
        }
        if !accessible {
            return GString::from("Lihat saja");
        }
        match text_at(&state, "reason", "").to_string().as_str() {
            "jp" => GString::from("JP kurang"),
            "ok" => GString::from("Siap dipelajari"),
            _ => GString::from("Terkunci"),
        }
    }

    /// Detail line for the selected skill; inaccessible jobs explain instead.
    #[func]
    fn skill_detail_text(state: Dictionary<Variant, Variant>, accessible: bool) -> GString {
        let reason = Self::reason_text(state.clone());
        let explanation = if accessible {
            reason
        } else {
            GString::from(
                "Job ini hanya bisa dilihat. Pasang sebagai job sekunder untuk belajar.",
            )
        };
        GString::from(
            format!(
                "{} · {} · {} AP · daya {}\n{}",
                text_at(&state, "name", ""),
                text_at(&state, "kind", ""),
                int_at(&state, "ap_cost", 0),
                int_at(&state, "power", 0),
                explanation
            )
            .as_str(),
        )
    }

    /// `{disabled, accessibility, tooltip}` for the learn button.
    #[func]
    fn learn_state(
        state: Dictionary<Variant, Variant>,
        accessible: bool,
    ) -> Dictionary<Variant, Variant> {
        let disabled = !(bool_at(&state, "available") && accessible);
        let accessibility = format!("Pelajari {}", text_at(&state, "name", ""));
        let tooltip = if accessible {
            Self::reason_text(state)
        } else {
            GString::from("Pasang sebagai job sekunder untuk belajar.")
        };
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("disabled", &disabled.to_variant());
        out.insert(
            "accessibility",
            &GString::from(accessibility.as_str()).to_variant(),
        );
        out.insert("tooltip", &tooltip.to_variant());
        out
    }

    /// `{name, status, cost, tone, accessibility, tooltip}` for one skill row
    /// (tone teal/muted drives the state colour).
    #[func]
    fn skill_row_state(
        state: Dictionary<Variant, Variant>,
        accessible: bool,
    ) -> Dictionary<Variant, Variant> {
        let name = text_at(&state, "name", "—");
        let status = Self::skill_status(state.clone(), accessible);
        let cost = format!("{} JP", int_at(&state, "cost", 0));
        let learned = bool_at(&state, "learned");
        let available = bool_at(&state, "available");
        let tone = if learned || (accessible && available) {
            "teal"
        } else {
            "muted"
        };
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("name", &name.to_variant());
        out.insert("status", &status.to_variant());
        out.insert("cost", &GString::from(cost.as_str()).to_variant());
        out.insert("tone", &GString::from(tone).to_variant());
        out.insert(
            "accessibility",
            &GString::from(format!("{}, {}, {}", name, status, cost).as_str()).to_variant(),
        );
        out.insert(
            "tooltip",
            &GString::from(
                format!(
                    "{} · {} AP · daya {}\n{}",
                    text_at(&state, "kind", ""),
                    int_at(&state, "ap_cost", 0),
                    int_at(&state, "power", 0),
                    Self::reason_text(state)
                )
                .as_str(),
            )
            .to_variant(),
        );
        out
    }

    /// `{disabled, text, accessibility, hint}` for the secondary-job button.
    #[func]
    fn job_confirm_state(
        target: i64,
        current_secondary: i64,
        no_job: bool,
        target_name: GString,
    ) -> Dictionary<Variant, Variant> {
        let disabled = target == current_secondary;
        let (text, accessibility) = if target != current_secondary {
            if no_job {
                (String::from("Lepas job"), String::from("Lepas job sekunder"))
            } else {
                (
                    String::from("Pasang job"),
                    format!("Pasang {} sebagai job sekunder", target_name),
                )
            }
        } else {
            (
                String::from("Pasang job"),
                String::from("Pasang job sekunder"),
            )
        };
        let hint = if disabled {
            "Pilih job lain di atas untuk memasang."
        } else {
            ""
        };
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("disabled", &disabled.to_variant());
        out.insert("text", &GString::from(text.as_str()).to_variant());
        out.insert(
            "accessibility",
            &GString::from(accessibility.as_str()).to_variant(),
        );
        out.insert("hint", &GString::from(hint).to_variant());
        out
    }

    /// Note after a successful/failed learn.
    #[func]
    fn learn_note(result: Dictionary<Variant, Variant>) -> GString {
        if bool_at(&result, "ok") {
            GString::from(
                format!(
                    "{} dipelajari · sisa {} JP.",
                    text_at(&result, "name", ""),
                    int_at(&result, "remaining", 0)
                )
                .as_str(),
            )
        } else {
            text_at(&result, "reason", "Tidak bisa mempelajari skill.")
        }
    }

    /// Note after a successful/failed secondary-job change.
    #[func]
    fn job_note(ally_name: GString, result: Dictionary<Variant, Variant>) -> GString {
        if bool_at(&result, "ok") {
            GString::from(
                format!("{} memakai job sekunder {}.", ally_name, text_at(&result, "name", ""))
                    .as_str(),
            )
        } else {
            text_at(&result, "reason", "Tidak bisa memasang job.")
        }
    }
}

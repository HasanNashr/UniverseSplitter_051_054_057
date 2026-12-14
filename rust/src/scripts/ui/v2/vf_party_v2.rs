use godot::prelude::*;

use crate::core::rpg::result::{dict_array, variant_bool, variant_i64, variant_str};

/// Port of `scripts/ui/v2/vf_party_v2.gd`: the V2 party page.
///
/// The script stays a Control node (member buttons, gauges, job rows). This
/// helper owns the pure decisions: the index clamp, the line formats and the
/// `_fill` payload that turns one character snapshot into display strings.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfPartyV2 {
    base: Base<RefCounted>,
}

fn value_or(source: &Dictionary<Variant, Variant>, key: &str, default: Variant) -> Variant {
    source.get(key).unwrap_or(default)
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

#[godot_api]
impl VvVfPartyV2 {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self { base })
    }

    /// `clampi(index, 0, maxi(0, count - 1))`.
    #[func]
    fn clamp_index(index: i64, count: i64) -> i64 {
        index.clamp(0, (count - 1).max(0))
    }

    /// `"Sekunder: %s"` unless the secondary job is the 255 sentinel.
    #[func]
    fn secondary_text(job_name: GString, secondary: i64) -> GString {
        if secondary != 255 {
            GString::from(format!("Sekunder: {}", job_name.to_string()).as_str())
        } else {
            GString::new()
        }
    }

    /// `"Lv %d" % [1 + jp / per_level]`.
    #[func]
    fn level_text(jp: i64, per_level: i64) -> GString {
        GString::from(format!("Lv {}", 1 + jp / per_level.max(1)).as_str())
    }

    /// `"%d JP · Mastery %d JP"`.
    #[func]
    fn jp_line(jp: i64, mastery: i64) -> GString {
        GString::from(format!("{} JP · Mastery {} JP", jp, mastery).as_str())
    }

    /// One skill row: `"%s  ·  %s  ·  %d AP"`.
    #[func]
    fn skill_line(name: GString, kind: GString, ap_cost: i64) -> GString {
        GString::from(
            format!("{}  ·  {}  ·  {} AP", name.to_string(), kind.to_string(), ap_cost).as_str(),
        )
    }

    /// Formats one `_fill` payload; the shim writes the labels and rows.
    /// `values` carries name, role, secondary, level, jp_line, hp, hp_max, atk,
    /// def, spd, equip, talisman, skills and jobs.
    #[func]
    fn fill_state(values: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        let hp = int_at(&values, "hp", 0);
        let hp_max = int_at(&values, "hp_max", 1);
        let secondary = text_at(&values, "secondary", "");
        let skills = dict_array(&values, "skills");
        let skill_lines: Vec<String> = skills
            .iter_shared()
            .map(|value| variant_str(&value).to_string())
            .collect();
        let jobs = dict_array(&values, "jobs");
        let mut job_rows = Array::<Variant>::new();
        for entry in jobs.iter_shared() {
            let row: Dictionary<Variant, Variant> = entry.try_to().unwrap_or_default();
            let active = variant_bool(&value_or(&row, "active", false.to_variant()));
            let name = text_at(&row, "name", "—");
            let caption = if active {
                format!("{} · Utama", name.to_string())
            } else {
                name.to_string()
            };
            let mut out_row: Dictionary<Variant, Variant> = Dictionary::new();
            out_row.insert("caption", &GString::from(caption.as_str()).to_variant());
            out_row.insert(
                "jp",
                &GString::from(format!("{} JP", int_at(&row, "jp", 0)).as_str()).to_variant(),
            );
            out_row.insert("active", &active.to_variant());
            job_rows.push(&out_row.to_variant());
        }
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("name", &text_at(&values, "name", "").to_variant());
        out.insert("role", &text_at(&values, "role", "").to_variant());
        out.insert("secondary", &secondary.to_variant());
        out.insert("secondary_visible", &(!secondary.is_empty()).to_variant());
        out.insert("level", &text_at(&values, "level", "").to_variant());
        out.insert(
            "hp_text",
            &GString::from(format!("HP {}/{}", hp, hp_max).as_str()).to_variant(),
        );
        out.insert(
            "jp_text",
            &variant_str(&value_or(&values, "jp_line", GString::new().to_variant())).to_variant(),
        );
        out.insert(
            "atk_text",
            &variant_str(&value_or(&values, "atk", 0.to_variant())).to_variant(),
        );
        out.insert(
            "def_text",
            &variant_str(&value_or(&values, "def", 0.to_variant())).to_variant(),
        );
        out.insert(
            "spd_text",
            &variant_str(&value_or(&values, "spd", 0.to_variant())).to_variant(),
        );
        out.insert(
            "equip_text",
            &GString::from(
                format!(
                    "Perlengkapan · {}",
                    variant_str(&value_or(&values, "equip", "—".to_variant())).to_string()
                )
                .as_str(),
            )
            .to_variant(),
        );
        out.insert(
            "talisman_text",
            &GString::from(
                format!(
                    "Talisman · {}",
                    variant_str(&value_or(&values, "talisman", "—".to_variant())).to_string()
                )
                .as_str(),
            )
            .to_variant(),
        );
        out.insert(
            "skills_text",
            &GString::from(skill_lines.join("\n").as_str()).to_variant(),
        );
        out.insert("jobs", &job_rows.to_variant());
        out.insert("gauge_max", &hp_max.max(1).to_variant());
        out.insert("gauge_value", &hp.to_variant());
        out
    }
}

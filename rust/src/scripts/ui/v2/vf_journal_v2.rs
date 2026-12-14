use godot::prelude::*;

use crate::core::rpg::result::{variant_array, variant_bool, variant_i64, variant_str};

/// Port of `scripts/ui/v2/vf_journal_v2.gd`: the Vector Flow V2 journal page.
///
/// The script stays a VBoxContainer node (rows, labels, styleboxes) and keeps
/// every RpgSession read. This helper owns the pure text decisions: quest
/// column breakpoint, main/side status lines, bestiary lines, the stage label
/// and the discovered-region counter.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfJournalV2 {
    base: Base<RefCounted>,
}

fn int_at(source: &Dictionary<Variant, Variant>, key: &str, default: i64) -> i64 {
    source
        .get(key)
        .map(|value| variant_i64(&value))
        .unwrap_or(default)
}

#[godot_api]
impl VvVfJournalV2 {
    /// `_resize_quests`: stack the quest columns below the breakpoint.
    #[func]
    fn quests_vertical(width: f64, breakpoint: i64) -> bool {
        width < breakpoint as f64
    }

    /// Main-quest badge: `{text, tone}` (tone teal/gold picks the theme colour).
    #[func]
    fn main_status(done: bool) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert(
            "text",
            &GString::from(if done {
                "MISI UTAMA  ·  SELESAI"
            } else {
                "MISI UTAMA  ·  AKTIF"
            })
            .to_variant(),
        );
        out.insert(
            "tone",
            &GString::from(if done { "teal" } else { "gold" }).to_variant(),
        );
        out
    }

    /// Side-quest badge: stage label in capitals.
    #[func]
    fn side_status(stage: GString) -> GString {
        GString::from(Self::stage_label(stage).to_string().to_uppercase().as_str())
    }

    /// `_stage_label`: legacy stage key -> Indonesian label.
    #[func]
    fn stage_label(stage: GString) -> GString {
        let label = match stage.to_string().as_str() {
            "none" => "belum aktif",
            "active" => "aktif",
            "boss_down" => "bos tumbang",
            "done" => "selesai",
            other => return GString::from(other),
        };
        GString::from(label)
    }

    /// `"Dilihat <seen>/<total>  ·  Dikalahkan <defeated>"`.
    #[func]
    fn bestiary_progress(entry: Dictionary<Variant, Variant>) -> GString {
        GString::from(
            format!(
                "Dilihat {}/{}  ·  Dikalahkan {}",
                int_at(&entry, "seen", 0),
                int_at(&entry, "total", 0),
                int_at(&entry, "defeated", 0)
            )
            .as_str(),
        )
    }

    /// `"HP <min>–<max>  ·  <maps joined>"`.
    #[func]
    fn bestiary_details(entry: Dictionary<Variant, Variant>) -> GString {
        let maps = entry
            .get("maps")
            .map(|value| variant_array(&value))
            .unwrap_or_default();
        let joined = maps
            .iter_shared()
            .map(|value| variant_str(&value).to_string())
            .collect::<Vec<String>>()
            .join(", ");
        GString::from(
            format!(
                "HP {}–{}  ·  {}",
                int_at(&entry, "hp_min", 0),
                int_at(&entry, "hp_max", 0),
                joined
            )
            .as_str(),
        )
    }

    /// Discovered-map counter over the journal entries: `Wilayah dikunjungi n/m`.
    #[func]
    fn discovery_text(entries: Array<Variant>, map_count: i64) -> GString {
        let mut discovered = 0;
        for entry in entries.iter_shared() {
            let ok = entry
                .try_to::<Dictionary<Variant, Variant>>()
                .map(|dict| {
                    dict.get("discovered")
                        .map(|value| variant_bool(&value))
                        .unwrap_or(false)
                })
                .unwrap_or(false);
            if ok {
                discovered += 1;
            }
        }
        GString::from(format!("Wilayah dikunjungi {}/{}", discovered, map_count).as_str())
    }
}

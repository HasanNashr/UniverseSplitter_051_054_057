use godot::prelude::*;

use crate::core::rpg::result::{variant_bool, variant_i64, variant_str};

/// Port of `scripts/ui/v2/vf_save_v2.gd`: the V2 save page.
///
/// The script stays a VBoxContainer node (chips, dialog, focus). This helper
/// owns the pure text decisions: chip captions, the slot card lines, the local
/// note and the action banners. RpgSession reads and writes stay in GDScript.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfSaveV2 {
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
impl VvVfSaveV2 {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self { base })
    }

    /// Chip caption: the selected slot carries the diamond marker.
    #[func]
    fn slot_chip_text(slot: i64, selected: bool) -> GString {
        if selected {
            GString::from(format!("◆  Slot {}", slot).as_str())
        } else {
            GString::from(format!("Slot {}", slot).as_str())
        }
    }

    /// Slot card lines for the selected slot. `progress_text` is only
    /// meaningful when `progress_visible` is true (same as the script).
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn slot_card(
        slot: i64,
        exists: bool,
        ok: bool,
        map_name: GString,
        coins: i64,
        tonics: i64,
        revision: i64,
        saved_at: GString,
        reason: GString,
    ) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        if exists && ok {
            out.insert(
                "state_text",
                &GString::from(format!("Slot {}  ·  TERSIMPAN", slot).as_str()).to_variant(),
            );
            out.insert("slot_text", &map_name.to_variant());
            out.insert(
                "progress_text",
                &GString::from(
                    format!(
                        "{} koin  ·  {} tonik  ·  Revisi {}\n{}",
                        coins,
                        tonics,
                        revision,
                        saved_at.to_string().replace('T', "  ·  ")
                    )
                    .as_str(),
                )
                .to_variant(),
            );
            out.insert("progress_visible", &true.to_variant());
        } else if exists {
            out.insert(
                "state_text",
                &GString::from(format!("Slot {}  ·  RUSAK", slot).as_str()).to_variant(),
            );
            out.insert(
                "slot_text",
                &GString::from("Simpanan tidak terbaca").to_variant(),
            );
            out.insert("progress_text", &reason.to_variant());
            out.insert("progress_visible", &true.to_variant());
        } else {
            out.insert(
                "state_text",
                &GString::from(format!("Slot {}  ·  KOSONG", slot).as_str()).to_variant(),
            );
            out.insert(
                "slot_text",
                &GString::from("Belum ada simpanan").to_variant(),
            );
            out.insert("progress_text", &GString::new().to_variant());
            out.insert("progress_visible", &false.to_variant());
        }
        out
    }

    /// Local note line (same text as the legacy save page).
    #[func]
    fn local_text(ok: bool, member_count: i64, discovered: i64, reason: GString) -> GString {
        if ok {
            GString::from(
                format!(
                    "Catatan terakhir · {} anggota · {} wilayah ditemukan",
                    member_count, discovered
                )
                .as_str(),
            )
        } else {
            reason
        }
    }

    /// `{text, ok}` for the save banner.
    #[func]
    fn save_result_text(result: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        let ok = bool_at(&result, "ok");
        let text = if ok {
            format!(
                "Tersimpan · slot {} revisi {}.",
                int_at(&result, "slot", 0),
                int_at(&result, "revision", 0)
            )
        } else {
            format!(
                "Gagal: {}",
                text_at(&result, "reason", "tidak diketahui").to_string()
            )
        };
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("text", &GString::from(text.as_str()).to_variant());
        out.insert("ok", &ok.to_variant());
        out
    }

    /// `{text, ok}` for the load banner (keeps the local note suffix).
    #[func]
    fn load_result_text(result: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        let ok = bool_at(&result, "ok");
        let text = if ok {
            let mut text = format!(
                "Dimuat · slot {} revisi {}.",
                int_at(&result, "slot", 0),
                int_at(&result, "revision", 0)
            );
            let note = text_at(&result, "local_note", "");
            if !note.is_empty() {
                text.push(' ');
                text.push_str(note.to_string().as_str());
            }
            text
        } else {
            format!(
                "Gagal: {}",
                text_at(&result, "reason", "tidak diketahui").to_string()
            )
        };
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("text", &GString::from(text.as_str()).to_variant());
        out.insert("ok", &ok.to_variant());
        out
    }

    /// `{text, ok}` for the clear banner (names the removed slot).
    #[func]
    fn clear_result_text(
        result: Dictionary<Variant, Variant>,
        slot: i64,
    ) -> Dictionary<Variant, Variant> {
        let ok = bool_at(&result, "ok");
        let text = if ok {
            format!("Slot {} dihapus.", slot)
        } else {
            format!(
                "Gagal menghapus: {}",
                text_at(&result, "reason", "tidak diketahui").to_string()
            )
        };
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("text", &GString::from(text.as_str()).to_variant());
        out.insert("ok", &ok.to_variant());
        out
    }

    #[func]
    fn profile_text(profile_ref: GString) -> GString {
        GString::from(format!("Profil: {}", profile_ref.to_string()).as_str())
    }

    /// Overwrite confirmation body.
    #[func]
    fn overwrite_message(slot: i64) -> GString {
        GString::from(
            format!(
                "Progres Slot {} akan diganti dengan perjalanan sekarang. Slot lain tetap aman.",
                slot
            )
            .as_str(),
        )
    }

    /// Delete confirmation body.
    #[func]
    fn delete_message(slot: i64) -> GString {
        GString::from(
            format!(
                "Slot {} akan dihapus. Tindakan ini tidak mengubah slot lain.",
                slot
            )
            .as_str(),
        )
    }
}

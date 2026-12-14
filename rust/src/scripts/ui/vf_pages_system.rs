use godot::prelude::*;

use crate::core::rpg::result::{variant_bool, variant_i64, variant_str};

/// Port of `scripts/ui/vf_pages_system.gd`: Setelan and Simpan.
///
/// Both pages stay VfPage nodes; this helper owns the pure text decisions
/// they run on refresh (slot card state, local note, result banners) and the
/// small settings conversions. SaveService/RpgSession reads, dialogs and every
/// control mutation stay in GDScript.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfPagesSystem {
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
impl VvVfPagesSystem {
    // --- Simpan --------------------------------------------------------

    /// Slot card: `{text, color}` where color is ivory/danger/muted (the shim
    /// maps it to VfTheme). `map_name` and `coins`/`tonics` are already
    /// decoded by the page from the session.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn save_slot_state(
        slot: i64,
        exists: bool,
        ok: bool,
        saved_at: GString,
        map_name: GString,
        coins: i64,
        tonics: i64,
        reason: GString,
    ) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        if exists && ok {
            out.insert(
                "text",
                &GString::from(
                    format!(
                        "Slot {}  |  {}\n{}  ·  {} koin  ·  {} tonik",
                        slot,
                        saved_at.to_string(),
                        map_name.to_string(),
                        coins,
                        tonics
                    )
                    .as_str(),
                )
                .to_variant(),
            );
            out.insert("color", &"ivory".to_variant());
        } else if exists {
            out.insert(
                "text",
                &GString::from(
                    format!("Slot {} rusak: {}", slot, reason.to_string()).as_str(),
                )
                .to_variant(),
            );
            out.insert("color", &"danger".to_variant());
        } else {
            out.insert(
                "text",
                &GString::from(format!("Slot {} kosong.", slot).as_str()).to_variant(),
            );
            out.insert("color", &"muted".to_variant());
        }
        out
    }

    #[func]
    fn save_local_text(
        ok: bool,
        member_count: i64,
        discovered_count: i64,
        reason: GString,
    ) -> GString {
        if ok {
            GString::from(
                format!(
                    "Catatan terakhir · {} anggota · {} wilayah ditemukan",
                    member_count, discovered_count
                )
                .as_str(),
            )
        } else if reason.to_string().is_empty() {
            GString::new()
        } else {
            reason
        }
    }

    #[func]
    fn save_load_disabled(exists: bool, ok: bool) -> bool {
        !(exists && ok)
    }

    #[func]
    fn save_clear_disabled(exists: bool) -> bool {
        !exists
    }

    /// `{text, ok}` for the save action banner.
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

    /// `{text, ok}` for the load action banner (keeps the local note suffix).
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
            if !note.to_string().is_empty() {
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

    /// `{text, ok}` for the clear action banner (names the selected slot).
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

    // --- Setelan -------------------------------------------------------

    /// `clampf(value, -40, 0)` for the volume sliders.
    #[func]
    fn settings_volume_value(value: f64) -> f64 {
        value.clamp(-40.0, 0.0)
    }

    #[func]
    fn settings_volume_action(title: GString) -> GString {
        GString::from(format!("settings.volume.{}", title.to_string()).as_str())
    }

    /// Text scale chip value (`option / 100.0`).
    #[func]
    fn settings_scale_value(option: i64) -> f64 {
        option as f64 / 100.0
    }
}

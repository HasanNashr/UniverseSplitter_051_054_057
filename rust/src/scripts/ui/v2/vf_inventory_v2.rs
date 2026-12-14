use godot::prelude::*;

use crate::core::rpg::result::{variant_bool, variant_i64, variant_str};

/// Port of `scripts/ui/v2/vf_inventory_v2.gd`: the Vector Flow V2 inventory
/// page.
///
/// The script stays a VBoxContainer node (party rows, gauges, buttons) and
/// keeps every RpgSession service call. This helper owns the pure text and
/// gauge decisions of `refresh()` plus the action notes.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfInventoryV2 {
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

fn note(ok: bool, text: String) -> Dictionary<Variant, Variant> {
    let mut out: Dictionary<Variant, Variant> = Dictionary::new();
    out.insert("text", &GString::from(text.as_str()).to_variant());
    out.insert("ok", &ok.to_variant());
    out
}

#[godot_api]
impl VvVfInventoryV2 {
    /// `"<tonics> / <capacity>"` stock badge.
    #[func]
    fn count_text(tonics: i64, max_tonics: i64) -> GString {
        GString::from(format!("{} / {}", tonics, max_tonics).as_str())
    }

    /// `"<coins> koin  ·  <map>"` purse line.
    #[func]
    fn purse_text(coins: i64, map_name: GString) -> GString {
        GString::from(format!("{} koin  ·  {}", coins, map_name).as_str())
    }

    /// Target card branch of `refresh()`:
    /// `{target_text, target_max, target_value, current_max, current_value,
    /// rule_visible}`.
    #[func]
    fn target_state(preview: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        let target = int_at(&preview, "target", -1);
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        if target >= 0 {
            let before = int_at(&preview, "before", 0);
            let max_hp = int_at(&preview, "max", 0);
            out.insert(
                "target_text",
                &GString::from(
                    format!(
                        "{}  ·  {} → {}/{} HP  (+{})",
                        text_at(&preview, "target_name", ""),
                        before,
                        int_at(&preview, "after", 0),
                        max_hp,
                        int_at(&preview, "heal", 0)
                    )
                    .as_str(),
                )
                .to_variant(),
            );
            out.insert("target_max", &max_hp.max(1).to_variant());
            out.insert(
                "target_value",
                &int_at(&preview, "after", 0).to_variant(),
            );
            out.insert("current_max", &max_hp.max(1).to_variant());
            out.insert("current_value", &before.to_variant());
        } else {
            out.insert(
                "target_text",
                &GString::from("Semua anggota ber-HP penuh.").to_variant(),
            );
            out.insert("target_max", &1.to_variant());
            out.insert("target_value", &1.to_variant());
            out.insert("current_max", &1.to_variant());
            out.insert("current_value", &1.to_variant());
        }
        out.insert("rule_visible", &(target >= 0).to_variant());
        out
    }

    /// `{disabled, tooltip}` for the "Pakai tonik" button.
    #[func]
    fn use_state(preview: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        let reason = text_at(&preview, "use_reason", "");
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert(
            "disabled",
            &(!reason.to_string().is_empty()).to_variant(),
        );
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

    /// `{buy_disabled, buy_tooltip, shop_text}` for the merchant card.
    #[func]
    fn shop_state(shop: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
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
                GString::from(format!("Pedagang siap  ·  {} koin per tonik", price).as_str())
                    .to_variant()
            } else {
                reason.to_variant()
            },
        );
        out
    }

    /// Note after "Pakai": `{text, ok}` (ok drives the colour).
    #[func]
    fn use_note(result: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        let ok = bool_at(&result, "ok");
        if ok {
            note(
                true,
                format!(
                    "+{} HP untuk {}.",
                    int_at(&result, "heal", 0),
                    text_at(&result, "target_name", "")
                ),
            )
        } else {
            note(
                false,
                text_at(&result, "reason", "Tidak bisa memakai tonik.").to_string(),
            )
        }
    }

    /// Note after "Beli": `{text, ok}`.
    #[func]
    fn buy_note(result: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        let ok = bool_at(&result, "ok");
        if ok {
            note(
                true,
                format!("Tonik dibeli · {} koin tersisa.", int_at(&result, "coins", 0)),
            )
        } else {
            note(
                false,
                text_at(&result, "reason", "Tidak bisa membeli.").to_string(),
            )
        }
    }
}

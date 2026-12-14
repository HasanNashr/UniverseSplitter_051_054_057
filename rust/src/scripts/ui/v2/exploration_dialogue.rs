use godot::prelude::*;

use crate::core::rpg::result::variant_str;

/// Port of `scripts/ui/v2/exploration_dialogue.gd`: the active dialogue page.
///
/// The script stays a Control node (signals, tweens, labels, portrait
/// assignment). This helper owns the pure decisions it runs on layout and
/// refresh: the responsive gutter and sizes, the page counter and next label,
/// the clamped body page and the provisional-portrait source.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvExplorationDialogue {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvExplorationDialogue {
    /// `_layout()`: side gutter, compact flag, body height and portrait size.
    #[func]
    fn layout_state(
        width: f64,
        side_gutter: f64,
        max_panel_width: f64,
        compact_width: f64,
        body_height: f64,
        compact_body_height: f64,
    ) -> Dictionary<Variant, Variant> {
        let gutter = side_gutter.max((width - max_panel_width) * 0.5).round() as i64;
        let compact = width < compact_width;
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("gutter", &gutter.to_variant());
        out.insert("compact", &compact.to_variant());
        out.insert(
            "body_min_height",
            &(if compact { compact_body_height } else { body_height }).to_variant(),
        );
        out.insert(
            "portrait_size",
            &(if compact {
                Vector2::new(47.0, 47.0)
            } else {
                Vector2::new(76.0, 76.0)
            })
            .to_variant(),
        );
        out
    }

    /// `refresh()`: position counter, next-button label and the shop line.
    #[func]
    fn page_texts(
        page: i64,
        page_count: i64,
        tonic_price: i64,
        shop_visible: bool,
    ) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert(
            "position",
            &GString::from(format!("{} / {}", page + 1, page_count).as_str()).to_variant(),
        );
        out.insert(
            "next",
            &GString::from(if page + 1 < page_count {
                "Lanjut ›"
            } else {
                "Selesai"
            })
            .to_variant(),
        );
        let shop = if shop_visible {
            format!(
                "Tonik · {} koin · buka Inventori setelah percakapan",
                tonic_price
            )
        } else {
            String::new()
        };
        out.insert("shop", &GString::from(shop.as_str()).to_variant());
        out
    }

    /// `controller.dialogue_pages[clampi(page, 0, page_count - 1)]` as text.
    #[func]
    fn body_page(pages: Array<Variant>, page: i64) -> GString {
        let count = pages.len() as i64;
        let index = if page < 0 {
            0
        } else if page > count - 1 {
            count - 1
        } else {
            page
        };
        pages
            .get(index as usize)
            .map(|value| variant_str(&value))
            .unwrap_or_else(GString::new)
    }

    /// `portrait_for`: provisional portraits win only while the development
    /// art gate is on and a candidate exists; otherwise the approved map.
    #[func]
    fn portrait_source(
        approved: Dictionary<Variant, Variant>,
        candidates: Dictionary<Variant, Variant>,
        speaker: GString,
        candidates_enabled: bool,
    ) -> Variant {
        if candidates_enabled {
            let candidate = candidates.get_or_nil(&speaker);
            if !candidate.is_nil() {
                return candidate;
            }
        }
        approved.get_or_nil(&speaker)
    }
}

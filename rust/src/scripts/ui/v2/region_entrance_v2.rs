use godot::prelude::*;

/// Port of `scripts/ui/v2/region_entrance_v2.gd`: one-shot region entry
/// presentation.
///
/// The script stays a Control node (tween, labels, stylebox, visibility).
/// This helper owns the pure `_apply_layout` decisions: compact flag, band
/// offset, name font size and the card width.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRegionEntranceV2 {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvRegionEntranceV2 {
    /// `_apply_layout()`: `{compact, band_top, name_font, card_width}`.
    #[func]
    fn layout_state(
        size_x: f64,
        compact_width: f64,
        compact_top: f64,
        wide_top: f64,
        max_card_width: f64,
        compact_card_width: f64,
    ) -> Dictionary<Variant, Variant> {
        let compact = size_x < compact_width;
        let band_top = if compact { compact_top } else { wide_top };
        let name_font: i64 = if compact { 17 } else { 25 };
        let available = size_x - 28.0;
        let card_width = if compact {
            compact_card_width.min(available)
        } else {
            max_card_width.min(available).max(0.0)
        };
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("compact", &compact.to_variant());
        out.insert("band_top", &band_top.to_variant());
        out.insert("name_font", &name_font.to_variant());
        out.insert("card_width", &card_width.to_variant());
        out
    }
}

use godot::prelude::*;

use crate::core::rpg::result::variant_str;

/// Port of `scripts/ui/v2/vf_navigation_v2.gd`: the artistic navigation rail.
///
/// The script stays a Control node (button construction, focus, wedge tween).
/// This helper owns the pure decisions: the label fallback, the unavailable
/// entry state, the compact metrics and the wedge target geometry.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfNavigationV2 {
    base: Base<RefCounted>,
}

fn has_text(array: &Array<Variant>, needle: &str) -> bool {
    array.iter_shared().any(|value| {
        value
            .try_to::<GString>()
            .map(|text| text.to_string() == needle)
            .unwrap_or(false)
    })
}

/// `String.capitalize()`: underscores become spaces, everything is lowered and
/// each word starts upper-case.
fn capitalize(text: &str) -> String {
    let lowered = text.replace('_', " ").to_lowercase();
    let mut out = String::with_capacity(lowered.len());
    let mut capitalize_next = true;
    for ch in lowered.chars() {
        if capitalize_next && ch.is_alphanumeric() {
            out.extend(ch.to_uppercase());
            capitalize_next = false;
        } else {
            out.push(ch);
            if !ch.is_alphanumeric() {
                capitalize_next = true;
            }
        }
    }
    out
}

#[godot_api]
impl VvVfNavigationV2 {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self { base })
    }

    /// `page_labels.get(page_name, page_name.capitalize())`.
    #[func]
    fn page_label(page_name: GString, labels: Dictionary<Variant, Variant>) -> GString {
        let page = page_name.to_string();
        if let Some(value) = labels.get(page.as_str()) {
            return variant_str(&value);
        }
        GString::from(capitalize(page.as_str()).as_str())
    }

    /// Entry text and disabled state for one page id. `unavailable` is the
    /// exported list, already normalized to a plain array by the shim.
    #[func]
    fn entry_state(
        page_name: GString,
        labels: Dictionary<Variant, Variant>,
        unavailable: Array<Variant>,
    ) -> Dictionary<Variant, Variant> {
        let page = page_name.to_string();
        let missing = has_text(&unavailable, page.as_str());
        let label = Self::page_label(page_name, labels);
        let text = if missing {
            GString::from(format!("{}  -", label.to_string()).as_str())
        } else {
            label
        };
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("text", &text.to_variant());
        out.insert("disabled", &missing.to_variant());
        out
    }

    /// `set_compact`: entries columns, label size, button height and wedge
    /// thickness. `label_size` is the exported size.
    #[func]
    fn compact_state(compact: bool, narrow: bool, label_size: i64) -> Dictionary<Variant, Variant> {
        let font_size = if compact {
            if narrow {
                14
            } else {
                17
            }
        } else {
            label_size
        };
        let button_height = if narrow {
            31
        } else if compact {
            24
        } else {
            42
        };
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("columns", &(if narrow { 2 } else { 1 }).to_variant());
        out.insert("font_size", &font_size.to_variant());
        out.insert(
            "button_min",
            &Vector2::new(0.0, button_height as f32).to_variant(),
        );
        out.insert(
            "wedge_height",
            &(if compact { 22.0 } else { 46.0 }).to_variant(),
        );
        out
    }

    /// `_update_wedge` geometry: new wedge width, target position and whether
    /// the move animates (the caller already folded in reduced motion).
    #[func]
    fn wedge_target(
        button_position: Vector2,
        button_size: Vector2,
        wedge_height: f64,
        reduced: bool,
    ) -> Dictionary<Variant, Variant> {
        let target = button_position
            + Vector2::new(0.0, ((button_size.y as f64 - wedge_height) * 0.5) as f32);
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("size_x", &button_size.x.to_variant());
        out.insert("target", &target.to_variant());
        out.insert("animate", &(!reduced).to_variant());
        out
    }
}

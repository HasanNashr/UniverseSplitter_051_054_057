use godot::prelude::*;

/// Port of `scripts/cinematics/cinematic_demo.gd`: the dialogue paging of the
/// Phase 10 host harness. The Control keeps the UI, field and flow; this
/// helper decides what a dialogue page shows and what advancing does.
///
/// The page list is normalised by the shim (`RustBridge.plain`) because
/// `dialogue_pages` is a typed `Array[String]`.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvCinematicDemo {
    base: Base<RefCounted>,
}

/// GDScript `str(value)` for the page entries (always strings here).
fn to_text(value: &Variant) -> GString {
    if let Ok(text) = value.try_to::<GString>() {
        return text;
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return GString::from(int_value.to_string().as_str());
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return GString::from(float_value.to_string().as_str());
    }
    GString::from("")
}

#[godot_api]
impl VvCinematicDemo {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self { base })
    }

    /// `"E / klik untuk lanjut (%d/%d)"` - 1-based page number.
    #[func]
    fn hint_text(index: i64, total: i64) -> GString {
        GString::from(format!("E / klik untuk lanjut ({}/{})", index, total).as_str())
    }

    /// Opens a page list. Returns `{active, text, hint}`; `active` is false
    /// for an empty list (the host then skips straight to `_after_dialogue`).
    #[func]
    fn start_dialogue(pages: Array<Variant>) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        let total = pages.len() as i64;
        if total <= 0 {
            out.insert("active", &false.to_variant());
            out.insert("text", &GString::from("").to_variant());
            out.insert("hint", &GString::from("").to_variant());
            return out;
        }
        let text = to_text(&pages.get(0).unwrap_or_default());
        out.insert("active", &true.to_variant());
        out.insert("text", &text.to_variant());
        out.insert("hint", &Self::hint_text(1, total).to_variant());
        out
    }

    /// Advances one page. Returns `{done, index, hint}`; `done` means the list
    /// is exhausted and the host closes the panel.
    #[func]
    fn advance_dialogue(index: i64, total: i64) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        let next = index + 1;
        out.insert("index", &next.to_variant());
        if next >= total {
            out.insert("done", &true.to_variant());
            out.insert("hint", &GString::from("").to_variant());
            return out;
        }
        out.insert("done", &false.to_variant());
        out.insert("hint", &Self::hint_text(next + 1, total).to_variant());
        out
    }
}

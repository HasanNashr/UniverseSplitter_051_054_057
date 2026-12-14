use godot::prelude::*;

/// Port of `scripts/ui/v2/vf_preview_v2.gd`: the isolated editor preview.
///
/// The script stays a Control node that resolves the Party and Navigation
/// children. This helper owns the pure decision of what the preview sets:
/// the party page is filled with sample data and the rail marks "party".
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfPreviewV2 {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvVfPreviewV2 {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self { base })
    }

    /// Preview targets; absent nodes are skipped by the shim. The preview
    /// never instantiates VfData/RpgSession, so nothing here reads real state.
    #[func]
    fn preview_state(has_party: bool, has_nav: bool) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("party_sample", &has_party.to_variant());
        out.insert("nav_active", &has_nav.to_variant());
        out.insert("nav_page", &"party".to_variant());
        out
    }
}

use godot::prelude::*;

/// Port of `scripts/ui/v2/vf_menu_v2.gd`: the independent V2 menu shell.
///
/// The script stays a Control node (scene binding, page instances, tweens,
/// audio and the QA bridge). This helper owns the pure decisions: the
/// responsive layout numbers of `_apply_layout`, the cue -> audio mapping and
/// the header meta formats. Every control mutation stays in GDScript.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfMenuV2 {
    base: Base<RefCounted>,
}

const COMPACT_WIDTH: f64 = 900.0;
const NARROW_WIDTH: f64 = 560.0;
const VERY_NARROW_WIDTH: f64 = 320.0;

fn has_text(array: &Array<Variant>, needle: &str) -> bool {
    array.iter_shared().any(|value| {
        value
            .try_to::<GString>()
            .map(|text| text.to_string() == needle)
            .unwrap_or(false)
    })
}

#[godot_api]
impl VvVfMenuV2 {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self { base })
    }

    /// Decisions of `_apply_layout`; the shim applies them to the controls.
    /// `pages` is the current page-id list, `character_pages`/`hybrid_pages`
    /// are the exported splits, already normalized to plain arrays by the shim.
    #[func]
    fn layout_state(
        width: f64,
        page: GString,
        pages: Array<Variant>,
        character_pages: Array<Variant>,
        hybrid_pages: Array<Variant>,
        character_split: f64,
        hybrid_split: f64,
    ) -> Dictionary<Variant, Variant> {
        let page = page.to_string();
        let compact = width < COMPACT_WIDTH;
        let narrow = width < NARROW_WIDTH;
        let very_narrow = width < VERY_NARROW_WIDTH;
        let character_layout =
            has_text(&character_pages, page.as_str()) || !has_text(&pages, page.as_str());
        let hybrid_layout = has_text(&hybrid_pages, page.as_str());
        let split = if compact {
            1.0
        } else if character_layout {
            character_split
        } else if hybrid_layout {
            hybrid_split
        } else {
            1.0
        };
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("compact", &compact.to_variant());
        out.insert("narrow", &narrow.to_variant());
        out.insert("very_narrow", &very_narrow.to_variant());
        out.insert("character_layout", &character_layout.to_variant());
        out.insert("hybrid_layout", &hybrid_layout.to_variant());
        out.insert("split", &split.to_variant());
        out.insert("art_visible", &(split < 1.0).to_variant());
        out.insert(
            "art_offset_top",
            &(if character_layout { 112.0 } else { 176.0 }).to_variant(),
        );
        out.insert(
            "art_alpha",
            &(if character_layout { 1.0 } else { 0.62 }).to_variant(),
        );
        out.insert("caption_visible", &character_layout.to_variant());
        out.insert(
            "nav_offset_left",
            &(if narrow {
                12.0
            } else if compact {
                16.0
            } else {
                40.0
            })
            .to_variant(),
        );
        out.insert(
            "nav_offset_right",
            &(if narrow {
                width - 12.0
            } else if compact {
                226.0
            } else {
                270.0
            })
            .to_variant(),
        );
        out.insert(
            "nav_offset_top",
            &(if narrow {
                78.0
            } else if compact {
                96.0
            } else {
                128.0
            })
            .to_variant(),
        );
        out.insert(
            "nav_anchor_bottom",
            &(if narrow { 0.0 } else { 1.0 }).to_variant(),
        );
        out.insert(
            "nav_offset_bottom",
            &(if narrow { 218.0 } else { -70.0 }).to_variant(),
        );
        out.insert(
            "content_offset_left",
            &(if narrow {
                12.0
            } else if compact {
                250.0
            } else {
                300.0
            })
            .to_variant(),
        );
        out.insert(
            "content_offset_top",
            &(if narrow {
                228.0
            } else if compact {
                96.0
            } else {
                128.0
            })
            .to_variant(),
        );
        out.insert("content_anchor_right", &split.to_variant());
        out.insert(
            "content_offset_right",
            &(if narrow { -12.0 } else { -24.0 }).to_variant(),
        );
        out.insert(
            "content_offset_bottom",
            &(if narrow { -12.0 } else { -60.0 }).to_variant(),
        );
        out.insert("rail_divider_visible", &(!narrow).to_variant());
        out.insert(
            "rail_divider_left",
            &(if compact { 238.0 } else { 286.0 }).to_variant(),
        );
        out.insert(
            "header_divider_top",
            &(if narrow {
                72.0
            } else if compact {
                84.0
            } else {
                112.0
            })
            .to_variant(),
        );
        out.insert(
            "brand_font",
            &(if very_narrow {
                18
            } else if compact {
                24
            } else {
                34
            })
            .to_variant(),
        );
        out.insert(
            "close_offset_left",
            &(if very_narrow { -82.0 } else { -104.0 }).to_variant(),
        );
        out.insert(
            "meta_offset_left",
            &(if narrow {
                12.0 - width
            } else if compact {
                -405.0
            } else {
                -565.0
            })
            .to_variant(),
        );
        out.insert(
            "meta_offset_right",
            &(if narrow { -12.0 } else { -121.0 }).to_variant(),
        );
        out.insert(
            "meta_offset_top",
            &(if narrow { 56.0 } else { 20.0 }).to_variant(),
        );
        out.insert(
            "meta_offset_bottom",
            &(if narrow { 78.0 } else { 42.0 }).to_variant(),
        );
        out.insert("meta_alignment_begin", &narrow.to_variant());
        out.insert(
            "brand_offset_left",
            &(if narrow { 12.0 } else { 40.0 }).to_variant(),
        );
        out.insert("brand_sub_visible", &(!very_narrow).to_variant());
        out.insert("meta_slot_visible", &(!compact).to_variant());
        out.insert("hints_visible", &(!narrow).to_variant());
        out.insert(
            "page_title_font",
            &(if very_narrow {
                28
            } else if narrow {
                34
            } else {
                46
            })
            .to_variant(),
        );
        out
    }

    /// Semantic cue -> AudioService sound name (`cue` keeps the fallback).
    #[func]
    fn cue_audio(kind: GString) -> GString {
        match kind.to_string().as_str() {
            "open" => "menu_open".into(),
            "back" => "menu_cancel".into(),
            "confirm" => "menu_confirm".into(),
            "select" => "menu_move".into(),
            _ => "click".into(),
        }
    }

    /// `_refresh_meta` texts: location upper-cased, slot and supplies formatted.
    #[func]
    fn meta_texts(
        map_name: GString,
        slot: i64,
        coins: i64,
        tonics: i64,
    ) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert(
            "location",
            &GString::from(map_name.to_string().to_uppercase().as_str()).to_variant(),
        );
        out.insert(
            "slot",
            &GString::from(format!("SLOT {}", slot).as_str()).to_variant(),
        );
        out.insert(
            "supplies",
            &GString::from(format!("{} KOIN  ·  {} TONIK", coins, tonics).as_str()).to_variant(),
        );
        out
    }

    /// Hub party row HP caption.
    #[func]
    fn hub_hp_text(hp: i64, max_hp: i64) -> GString {
        GString::from(format!("HP {}/{}", hp, max_hp).as_str())
    }
}

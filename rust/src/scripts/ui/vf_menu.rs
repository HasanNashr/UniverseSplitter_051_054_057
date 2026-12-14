use godot::prelude::*;

/// Port of `scripts/ui/vf_menu.gd`: the Vector Flow menu shell.
///
/// The script stays a CanvasLayer node (scene binding, focus history, tweens,
/// audio and QA bridge). This helper owns the pure decisions: page direction,
/// hint texts, the responsive layout state, the cue -> audio mapping and the
/// QA command parser.
///
/// PAGE_ORDER stays in GDScript (it is also the nav contract); the Rust
/// direction helper mirrors it privately, like the vector gate mirrors
/// PROGRESS_KEY.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfMenu {
    base: Base<RefCounted>,
}

const PAGE_ORDER: [&str; 8] = [
    "journal",
    "map",
    "inventory",
    "gear",
    "jobs",
    "party",
    "settings",
    "save",
];
const LEVEL_PAGE: i64 = 1;
const SHORT_HEIGHT: f64 = 560.0;
const NARROW_WIDTH: f64 = 720.0;
const SUPPLIES_MIN_WIDTH: f64 = 520.0;

fn page_index(page_name: &str) -> i64 {
    PAGE_ORDER
        .iter()
        .position(|entry| *entry == page_name)
        .map(|index| index as i64)
        .unwrap_or(-1)
}

#[godot_api]
impl VvVfMenu {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self { base })
    }

    /// `_direction(previous, next)`: +1 forward (or from the hub), -1 back.
    #[func]
    fn direction(previous: GString, next: GString) -> i64 {
        let previous = previous.to_string();
        if previous.is_empty() {
            return 1;
        }
        let a = page_index(previous.as_str());
        let b = page_index(next.to_string().as_str());
        if b >= a {
            1
        } else {
            -1
        }
    }

    /// `_refresh_hints` for the current Esc level.
    #[func]
    fn hints(level: i64, narrow: bool) -> Dictionary<Variant, Variant> {
        let (text, back) = if level == LEVEL_PAGE {
            if narrow {
                ("Enter konfirmasi · Esc kembali", "‹ Kembali")
            } else {
                (
                    "WASD/arah pilih · Enter konfirmasi · Esc kembali",
                    "‹ Kembali (Esc)",
                )
            }
        } else if narrow {
            ("Enter buka · Esc tutup", "Tutup")
        } else {
            ("WASD/arah pilih · Enter buka · Esc tutup", "Tutup (Esc)")
        };
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("text", &GString::from(text).to_variant());
        out.insert("back_text", &GString::from(back).to_variant());
        out
    }

    /// Decisions of `_apply_layout`. `size` is the root control size (may be
    /// zero: then `viewport` is used, exactly like the script).
    #[func]
    fn layout_state(
        size: Vector2,
        viewport: Vector2,
        nav_count: i64,
    ) -> Dictionary<Variant, Variant> {
        let s = if size.x <= 0.0 || size.y <= 0.0 {
            viewport
        } else {
            size
        };
        let short = (s.y as f64) < SHORT_HEIGHT;
        let narrow = (s.x as f64) < NARROW_WIDTH;
        let compact = short || narrow;
        let nav_columns: i64 = if !compact {
            1
        } else if short && !narrow {
            4
        } else {
            2
        };
        let button_height: i64 = if short { 30 } else { 40 };
        let rows = ((nav_count as f64) / ((nav_columns.max(1)) as f64)).ceil() as i64;
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("short", &short.to_variant());
        out.insert("narrow", &narrow.to_variant());
        out.insert("compact", &compact.to_variant());
        out.insert(
            "body_columns",
            &(if compact { 1 } else { 2 }).to_variant(),
        );
        out.insert("nav_columns", &nav_columns.to_variant());
        out.insert(
            "rail_min",
            &(if compact {
                Vector2::ZERO
            } else {
                Vector2::new(210.0, 0.0)
            })
            .to_variant(),
        );
        out.insert("rail_shrink", &compact.to_variant());
        out.insert("rail_title_visible", &(!compact).to_variant());
        out.insert(
            "brand_title_font",
            &(if short { 14 } else { 18 }).to_variant(),
        );
        out.insert("brand_sub_visible", &(!short).to_variant());
        out.insert("meta_font", &(if short { 10 } else { 12 }).to_variant());
        out.insert("meta_slot_visible", &(!narrow).to_variant());
        out.insert(
            "meta_supplies_visible",
            &((s.x as f64) >= SUPPLIES_MIN_WIDTH).to_variant(),
        );
        out.insert("hints_font", &(if short { 10 } else { 12 }).to_variant());
        out.insert("back_font", &(if short { 11 } else { 13 }).to_variant());
        out.insert("nav_font", &(if short { 11 } else { 14 }).to_variant());
        out.insert("nav_button_height", &button_height.to_variant());
        out.insert(
            "status_min",
            &(if narrow {
                Vector2::ZERO
            } else {
                Vector2::new(160.0, 0.0)
            })
            .to_variant(),
        );
        if compact {
            out.insert(
                "nav_scroll_min",
                &Vector2::new(0.0, (rows * (button_height + 3)) as f32).to_variant(),
            );
        } else {
            out.insert("nav_scroll_min", &Vector2::ZERO.to_variant());
        }
        out.insert("nav_scroll_shrink", &compact.to_variant());
        out.insert("nav_scroll_disabled", &compact.to_variant());
        out.insert("header_pad", &(if short { 8 } else { 18 }).to_variant());
        out.insert("footer_pad", &(if short { 8 } else { 18 }).to_variant());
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

    /// `_qa_command` parse. `kind` is page/back/close/hub/reduced/member or "".
    #[func]
    fn qa_action(command: GString) -> Dictionary<Variant, Variant> {
        let command = command.to_string();
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        let (kind, value) = if let Some(page) = command.strip_prefix("page:") {
            ("page", GString::from(page))
        } else if command == "back" {
            ("back", GString::new())
        } else if command == "close" {
            ("close", GString::new())
        } else if command == "hub" {
            ("hub", GString::new())
        } else if command.starts_with("reduced:") {
            (
                "reduced",
                GString::from(if command == "reduced:1" { "1" } else { "0" }),
            )
        } else if let Some(member) = command.strip_prefix("member:") {
            ("member", GString::from(member))
        } else {
            ("", GString::new())
        };
        out.insert("kind", &GString::from(kind).to_variant());
        out.insert("value", &value.to_variant());
        out
    }
}

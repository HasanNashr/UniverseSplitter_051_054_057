use godot::prelude::*;

/// Port of `scripts/ui/vf_hub.gd`: the expedition hub.
///
/// The script stays a VBoxContainer node (scene binding, child reconciliation,
/// tweens). This helper owns the pure decisions: the responsive layout state,
/// the shortcut table and the small text/action-id formats the hub writes.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfHub {
    base: Base<RefCounted>,
}

const NARROW_WIDTH: f64 = 760.0;
const SHORT_HEIGHT: f64 = 420.0;

#[godot_api]
impl VvVfHub {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self { base })
    }

    /// Decisions of `_apply_layout`; the shim applies them to the controls.
    #[func]
    fn layout_state(width: f64, height: f64) -> Dictionary<Variant, Variant> {
        let narrow = width < NARROW_WIDTH;
        let short = height < SHORT_HEIGHT;
        let stacked = narrow || short;
        let row_height: i64 = if short { 36 } else { 56 };
        let roster_height = 2 * (row_height + 5) - 5;
        let roster_scroll_min = if short {
            Vector2::new(0.0, roster_height as f32)
        } else {
            Vector2::ZERO
        };
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("narrow", &narrow.to_variant());
        out.insert("short", &short.to_variant());
        out.insert("stacked", &stacked.to_variant());
        out.insert("art_visible", &(!stacked).to_variant());
        out.insert(
            "columns_separation",
            &(if stacked { 0 } else { 20 }).to_variant(),
        );
        out.insert(
            "copy_separation",
            &(if stacked {
                if short {
                    4
                } else {
                    8
                }
            } else {
                10
            })
            .to_variant(),
        );
        out.insert("quick_visible", &(!short).to_variant());
        out.insert("eyebrow_visible", &(!short).to_variant());
        out.insert(
            "title_font_size",
            &(if short { 20 } else { 33 }).to_variant(),
        );
        out.insert("row_height", &row_height.to_variant());
        out.insert("roster_scroll_min", &roster_scroll_min.to_variant());
        out.insert("copy_min", &Vector2::ZERO.to_variant());
        out
    }

    /// The three shortcut chips: [label, page id] pairs, in build order.
    #[func]
    fn quick_entries() -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        for (label, page) in [
            ("Inventori", "inventory"),
            ("Perlengkapan", "gear"),
            ("Skill & Job", "jobs"),
        ] {
            let mut pair = Array::<Variant>::new();
            pair.push(&GString::from(label).to_variant());
            pair.push(&GString::from(page).to_variant());
            out.push(&pair.to_variant());
        }
        out
    }

    #[func]
    fn hp_text(hp: i64, max_hp: i64) -> GString {
        GString::from(format!("{}/{}", hp, max_hp).as_str())
    }

    /// Nameplate role line: `"%s  /  LV %02d"`.
    #[func]
    fn identity_text(role: GString, level: i64) -> GString {
        GString::from(format!("{}  /  LV {:02}", role.to_string(), level).as_str())
    }

    #[func]
    fn member_action(index: i64) -> GString {
        GString::from(format!("hub.member.{}", index).as_str())
    }

    #[func]
    fn quick_action(target: GString) -> GString {
        GString::from(format!("hub.quick.{}", target.to_string()).as_str())
    }

    #[func]
    fn animate_selection(last_selected: i64, selected: i64) -> bool {
        selected != last_selected
    }
}

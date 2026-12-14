use godot::prelude::*;

use crate::core::rpg::result::variant_i64;

/// Port of `scripts/ui/vf_page.gd`: the shared base of every Vector Flow page.
///
/// The script stays a VBoxContainer node (it builds and binds controls and
/// walks the tree). This helper owns the pure decisions it repeats: character
/// stage visibility, compact metrics, the focusability predicate and the
/// character stat line.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfPage {
    base: Base<RefCounted>,
}

const STAGE_MIN_WIDTH: f64 = 730.0;
const STAGE_MIN_HEIGHT: f64 = 370.0;
const FOCUS_NONE: i64 = 0;

#[godot_api]
impl VvVfPage {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self { base })
    }

    /// Supporting line under the big stage name.
    #[func]
    fn character_stats_text(
        role: GString,
        hp: i64,
        stats: Dictionary<Variant, Variant>,
    ) -> GString {
        let max_hp = stats
            .get("max_hp")
            .map(|value| variant_i64(&value))
            .unwrap_or(1);
        let atk = stats
            .get("atk")
            .map(|value| variant_i64(&value))
            .unwrap_or(0);
        let def = stats
            .get("def")
            .map(|value| variant_i64(&value))
            .unwrap_or(0);
        GString::from(
            format!(
                "{}  |  HP {}/{}\nATK {}  /  DEF {}",
                role.to_string(),
                hp,
                max_hp,
                atk,
                def
            )
            .as_str(),
        )
    }

    #[func]
    fn stage_visible(compact: bool, width: f64, height: f64) -> bool {
        !compact && width >= STAGE_MIN_WIDTH && height >= STAGE_MIN_HEIGHT
    }

    /// A control is a focus target when it opted in, is visible and enabled.
    #[func]
    fn is_focusable(
        focus_mode: i64,
        visible_in_tree: bool,
        has_focus_meta: bool,
        disabled: bool,
    ) -> bool {
        focus_mode != FOCUS_NONE && visible_in_tree && has_focus_meta && !disabled
    }

    #[func]
    fn member_columns(compact: bool) -> i64 {
        if compact {
            2
        } else {
            4
        }
    }

    #[func]
    fn separation(compact: bool) -> i64 {
        if compact {
            6
        } else {
            10
        }
    }

    #[func]
    fn head_title_font_size(compact: bool) -> i64 {
        if compact {
            19
        } else {
            24
        }
    }

    #[func]
    fn member_action(index: i64) -> GString {
        GString::from(format!("member.{}", index).as_str())
    }

    /// `VfWidgets.ICON_DIR + icon_name + ".png"`; the dir stays in GDScript.
    #[func]
    fn icon_path(icon_dir: GString, icon_name: GString) -> GString {
        GString::from(format!("{}{}.png", icon_dir.to_string(), icon_name.to_string()).as_str())
    }
}

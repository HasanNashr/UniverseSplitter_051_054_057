use godot::prelude::*;

/// Pure layout logic for the menu hub (scripts/boot/menu_hub.gd).
///
/// The CanvasLayer and its controls stay in GDScript; this helper only picks
/// the grid column count and the detail text.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvMenuHub;

const NARROW_WIDTH: f64 = 720.0;

#[godot_api]
impl VvMenuHub {
    /// Window width wins; a zero/unknown window width falls back to the
    /// viewport width. The grid is 2 columns below 720 px, 4 above.
    #[func]
    fn columns_for(window_width: f64, viewport_width: f64) -> i64 {
        let mut width = window_width;
        if width <= 0.0 {
            width = viewport_width;
        }
        if width < NARROW_WIDTH {
            2
        } else {
            4
        }
    }

    /// Detail line for one category button.
    #[func]
    fn detail_for(category: GString) -> GString {
        GString::from(
            format!(
                "{} - halaman placeholder. Konten domain datang dari data migrasi.",
                category.to_string()
            )
            .as_str(),
        )
    }
}

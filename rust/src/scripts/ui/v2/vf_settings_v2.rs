use godot::prelude::*;

/// Port of `scripts/ui/v2/vf_settings_v2.gd`: the V2 settings page.
///
/// The script stays a VBoxContainer node (chips, sliders, signal wiring).
/// This helper owns the pure decisions: the section stacking breakpoint, the
/// text scale chip values and the volume caption format.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfSettingsV2 {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvVfSettingsV2 {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self { base })
    }

    /// `_resize_sections`: stack the cards below the column breakpoint.
    #[func]
    fn sections_vertical(width: f64, breakpoint: i64) -> bool {
        width < breakpoint as f64
    }

    /// Text scale chip value (`option / 100.0`).
    #[func]
    fn scale_value(option: i64) -> f64 {
        option as f64 / 100.0
    }

    /// Chip pressed state: `is_equal_approx(scale, current)`.
    #[func]
    fn scale_selected(option: i64, current: f64) -> bool {
        let scale = option as f64 / 100.0;
        if scale == current {
            return true;
        }
        let tolerance = 1e-5 * scale.abs();
        let tolerance = if tolerance < 1e-5 { 1e-5 } else { tolerance };
        (scale - current).abs() < tolerance
    }

    /// Volume caption `"%d dB" % roundi(value)`.
    #[func]
    fn volume_label(value: f64) -> GString {
        GString::from(format!("{} dB", value.round() as i64).as_str())
    }
}

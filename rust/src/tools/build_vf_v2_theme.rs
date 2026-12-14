use godot::prelude::*;

/// Pure StyleBoxFlat specifications for tools/build_vf_v2_theme.gd.
///
/// The SceneTree script owns the Theme resource and applies these specs; the
/// palette constants stay in the GDScript file and are passed in as Colors.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBuildVfV2Theme {
    base: Base<RefCounted>,
}

fn spec(entries: &[(&str, Variant)]) -> Dictionary<Variant, Variant> {
    let mut out = Dictionary::new();
    for (key, value) in entries {
        out.insert(*key, value);
    }
    out
}

#[godot_api]
impl VvBuildVfV2Theme {
    /// Scrollbar grabber: tinted bar with thin side margins.
    #[func]
    fn grabber_style(color: Color) -> Dictionary<Variant, Variant> {
        spec(&[
            ("bg_color", color.with_alpha(0.7).to_variant()),
            ("content_margin_left", 3.0.to_variant()),
            ("content_margin_right", 3.0.to_variant()),
        ])
    }

    /// Scrollbar track: quiet tint.
    #[func]
    fn scroll_style(color: Color) -> Dictionary<Variant, Variant> {
        spec(&[
            ("bg_color", color.with_alpha(0.25).to_variant()),
            ("content_margin_left", 2.0.to_variant()),
            ("content_margin_right", 2.0.to_variant()),
        ])
    }

    /// Button states: flat normal/pressed, teal underline on hover, ivory
    /// underline on focus.
    #[func]
    fn button_styles(teal: Color, ivory: Color) -> Dictionary<Variant, Variant> {
        let normal = spec(&[("bg_color", Color::from_rgba(0.0, 0.0, 0.0, 0.0).to_variant())]);
        let hover = spec(&[
            ("bg_color", teal.with_alpha(0.06).to_variant()),
            ("border_width_left", 2_i64.to_variant()),
            ("border_color", teal.with_alpha(0.3).to_variant()),
        ]);
        let pressed = spec(&[("bg_color", Color::from_rgba(0.0, 0.0, 0.0, 0.0).to_variant())]);
        let focus = spec(&[
            ("draw_center", false.to_variant()),
            ("border_width_bottom", 2_i64.to_variant()),
            ("border_color", ivory.with_alpha(0.7).to_variant()),
        ]);
        spec(&[
            ("normal", normal.to_variant()),
            ("hover", hover.to_variant()),
            ("pressed", pressed.to_variant()),
            ("focus", focus.to_variant()),
        ])
    }

    /// Panel surface: translucent deep navy with a gold hairline on top.
    #[func]
    fn panel_style(deep: Color, gold: Color) -> Dictionary<Variant, Variant> {
        spec(&[
            ("bg_color", deep.with_alpha(0.55).to_variant()),
            ("border_width_top", 1_i64.to_variant()),
            ("border_color", gold.with_alpha(0.16).to_variant()),
        ])
    }
}

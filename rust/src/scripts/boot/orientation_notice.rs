use godot::prelude::*;

/// Pure eligibility/sizing logic for the orientation hint
/// (scripts/boot/orientation_notice.gd).
///
/// The CanvasLayer and its labels stay in GDScript; this helper decides when
/// the hint is visible and how large its text/panel should be.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvOrientationNotice;

const MIN_DENSITY: f64 = 0.01;
const MIN_FACTOR: f64 = 0.5;
const MAX_FACTOR: f64 = 4.0;

#[godot_api]
impl VvOrientationNotice {
    /// Portrait viewport on an eligible platform (web, mobile, QA force or
    /// the VV_FORCE_ORIENTATION_NOTICE override).
    #[func]
    fn should_show(
        viewport: Vector2,
        force_for_qa: bool,
        is_web: bool,
        is_mobile: bool,
        env_force: bool,
    ) -> bool {
        let portrait = viewport.y > viewport.x;
        let eligible = force_for_qa || is_web || is_mobile || env_force;
        portrait && eligible
    }

    /// Metrics for the hint, sized in physical pixels rather than trusting
    /// the logical font size. Returns {"valid", "title_size", "hint_size",
    /// "panel_width"}; valid is false when the viewport/window is degenerate.
    #[func]
    fn rescale_metrics(viewport: Vector2, physical: Vector2) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        if physical.x <= 0.0 || viewport.x <= 0.0 {
            out.insert("valid", &false.to_variant());
            return out;
        }
        let density = physical.x as f64 / viewport.x as f64;
        let factor = (1.0 / density.max(MIN_DENSITY)).clamp(MIN_FACTOR, MAX_FACTOR);
        let title_size = ((18.0 * factor).round() as i64).max(10);
        let hint_size = ((13.0 * factor).round() as i64).max(9);
        let panel_width = (300.0 * factor).round();
        out.insert("valid", &true.to_variant());
        out.insert("title_size", &title_size.to_variant());
        out.insert("hint_size", &hint_size.to_variant());
        out.insert("panel_width", &panel_width.to_variant());
        out
    }
}

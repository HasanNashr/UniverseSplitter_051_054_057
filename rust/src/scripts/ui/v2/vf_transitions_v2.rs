use godot::prelude::*;

/// Port of `scripts/ui/v2/vf_transitions_v2.gd`: the diagonal wipe overlay.
///
/// The script stays a Control node that owns the ShaderMaterial and the Tween.
/// This helper owns the pure decision of `_animate`: reduced motion snaps to
/// the target progress, otherwise the tween runs from -> to over the duration.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfTransitionsV2 {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvVfTransitionsV2 {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self { base })
    }

    /// `{snap, progress, from, to, duration}` for one wipe animation. The
    /// caller already folded in `VfMotion.prefers_reduced_motion()`.
    #[func]
    fn animate_plan(
        from_value: f64,
        to_value: f64,
        duration: f64,
        reduced: bool,
    ) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("snap", &reduced.to_variant());
        out.insert(
            "progress",
            &(if reduced { to_value } else { from_value }).to_variant(),
        );
        out.insert("from", &from_value.to_variant());
        out.insert("to", &to_value.to_variant());
        out.insert("duration", &duration.to_variant());
        out
    }
}

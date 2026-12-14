use godot::prelude::*;

/// Pure geometry helper behind the Battle V2 smoke runner.
///
/// The runner stays a GDScript Node: every `_check` assertion, the golden
/// values and the scene driving live in `tests/ui/run_battle_v2_smoke.gd`.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunBattleV2Smoke {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvRunBattleV2Smoke {
    /// `_fits`: rect containment with a half-pixel tolerance for scaled
    /// layouts (`bounds.grow(0.5).encloses(rect)`).
    #[func]
    fn fits(rect: Rect2, bounds: Rect2) -> bool {
        bounds.grow(0.5).encloses(rect)
    }
}

use godot::prelude::*;

/// Port of `scripts/world/world_phase9.gd`: Phase 9 entry scene contract.
///
/// The entry scene itself is just `world_proof.gd` extended (the complete
/// eight-region world). This helper owns the small static contract the shim
/// reads back: the phase number, the region count and the parent script. The
/// Node keeps all scene wiring; nothing here touches the tree.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvWorldPhase9 {
    base: Base<RefCounted>,
}

const PHASE: i64 = 9;
const REGIONS: i64 = 8;

#[godot_api]
impl VvWorldPhase9 {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self { base })
    }

    /// {"phase": 9, "regions": 8, "extends": "world_proof"}.
    #[func]
    fn contract() -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        out.insert("phase", &PHASE.to_variant());
        out.insert("regions", &REGIONS.to_variant());
        out.insert("extends", &"world_proof".to_variant());
        out
    }

    #[func]
    fn phase_index() -> i64 {
        PHASE
    }
}

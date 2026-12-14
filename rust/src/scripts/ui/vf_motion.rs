use godot::prelude::*;

/// Port of `scripts/ui/vf_motion.gd`: the motion budget for Vector Flow.
///
/// This helper owns the budget state (reduced flag, one-shot token, recorded
/// durations) and every decision built on it. The Tween handles and the node
/// they animate stay in GDScript: creating, tracking and killing tweens is
/// scene-tree work.
///
/// The duration constants (OPEN_MS, PAGE_MS, ...) stay in the GDScript file;
/// only the values the Rust summary needs are mirrored here as private
/// values, exactly like the vector gate model.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfMotion {
    base: Base<RefCounted>,
    reduced: bool,
    token: i64,
    last: Dictionary<Variant, Variant>,
}

// Private mirrors of the GDScript constants (never exported by name).
const OPEN_MS: i64 = 220;
const PAGE_MS: i64 = 140;
const PORTRAIT_MS: i64 = 120;
const CLOSE_MS: i64 = 180;
const SELECT_MS: i64 = 70;
const FEEDBACK_MS: i64 = 50;
const REDUCED_CAP_MS: i64 = 80;

#[godot_api]
impl VvVfMotion {
    #[func]
    fn create(prefer_reduced: bool) -> Gd<Self> {
        Gd::from_init_fn(|base| Self {
            base,
            reduced: prefer_reduced,
            token: 0,
            last: Dictionary::new(),
        })
    }

    #[func]
    fn set_reduced(&mut self, value: bool) {
        self.reduced = value;
    }

    #[func]
    fn is_reduced(&self) -> bool {
        self.reduced
    }

    /// `mini(base_ms, REDUCED_CAP_MS)` when reduced motion is on.
    #[func]
    fn duration(&self, base_ms: i64) -> i64 {
        if self.reduced {
            base_ms.min(REDUCED_CAP_MS)
        } else {
            base_ms
        }
    }

    /// Next one-shot token. Cancelling the tracked tweens stays in GDScript.
    #[func]
    fn begin(&mut self) -> i64 {
        self.token += 1;
        self.token
    }

    #[func]
    fn is_current(&self, token: i64) -> bool {
        token == self.token
    }

    #[func]
    fn record(&mut self, kind: GString, target_ms: i64, actual_ms: i64, wall_ms: i64) {
        let mut entry: Dictionary<Variant, Variant> = Dictionary::new();
        entry.insert("target_ms", &target_ms.to_variant());
        entry.insert("actual_ms", &actual_ms.to_variant());
        entry.insert("wall_ms", &wall_ms.to_variant());
        entry.insert("reduced", &self.reduced.to_variant());
        let key = kind.to_string();
        self.last.insert(key.as_str(), &entry.to_variant());
    }

    #[func]
    fn summary(&self) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("reduced", &self.reduced.to_variant());
        out.insert("open_ms", &self.duration(OPEN_MS).to_variant());
        out.insert("page_ms", &self.duration(PAGE_MS).to_variant());
        out.insert("portrait_ms", &self.duration(PORTRAIT_MS).to_variant());
        out.insert("close_ms", &self.duration(CLOSE_MS).to_variant());
        out.insert("selection_ms", &self.duration(SELECT_MS).to_variant());
        out.insert("feedback_ms", &self.duration(FEEDBACK_MS).to_variant());
        out.insert("last", &self.last.duplicate_deep().to_variant());
        out
    }
}

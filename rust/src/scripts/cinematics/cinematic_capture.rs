use godot::prelude::*;

/// Port of `scripts/cinematics/cinematic_capture.gd`: the deterministic
/// frame-capture harness. The Control keeps the scene instantiation, the
/// await and the quit; this helper owns the wait computation.
///
/// The capture waits for the whole timeline plus a margin so the last frame
/// is written before the scene quits.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvCinematicCapture {
    base: Base<RefCounted>,
}

const QUIT_MARGIN_SECONDS: f64 = 0.5;

#[godot_api]
impl VvCinematicCapture {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self { base })
    }

    /// Seconds to wait after starting the cinematic: `duration() + 0.5`.
    #[func]
    fn wait_seconds(duration: f64) -> f64 {
        duration + QUIT_MARGIN_SECONDS
    }
}

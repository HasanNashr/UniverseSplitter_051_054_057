use godot::prelude::*;

/// Frame bookkeeping for the four-frame crystal mark.
///
/// The TextureRect node stays in GDScript (it loads the textures, owns the
/// Timer and writes `texture`); this helper only computes the frame path and
/// the cyclic frame index.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfCrystalIdle {
    base: Base<RefCounted>,
}

const FRAME_COUNT: i64 = 4;

#[godot_api]
impl VvVfCrystalIdle {
    /// Resource path of frame `index` (1-based file names).
    #[func]
    fn frame_path(index: i64) -> GString {
        GString::from(format!("res://assets/ui/icons/crystal-idle-{}.png", index).as_str())
    }

    /// Number of frames the idle strip tries to load.
    #[func]
    fn frame_count() -> i64 {
        FRAME_COUNT
    }

    /// Next frame index, wrapping around `count` frames.
    #[func]
    fn next_index(index: i64, count: i64) -> i64 {
        if count <= 0 {
            return 0;
        }
        (index + 1) % count
    }
}

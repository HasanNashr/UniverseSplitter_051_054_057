use godot::classes::{Image, SpriteFrames};
use godot::prelude::*;

/// Pure helpers behind tests/assets/run_m7_candidate_tests.gd.
///
/// The runner, its `_check` assertions and every golden value (frame counts,
/// fps, preserved hashes, baselines) stay in GDScript. Only the image and
/// resource scans below are shared with the Rust path.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvM7CandidateRunTests {
    base: Base<RefCounted>,
}

/// Mirror of the inline path fragment the GDScript check looks for.
const CANDIDATE_DIR_FRAGMENT: &str = "vol4a_candidates";

/// Mirror of Godot's `Color.a8`: the 8-bit alpha channel.
fn alpha8(color: Color) -> i64 {
    (color.a as f64 * 255.0).round() as i64
}

#[godot_api]
impl VvM7CandidateRunTests {
    /// Lowest row holding an opaque pixel (0 for a fully transparent image).
    #[func]
    fn bottom_pixel(image: Gd<Image>) -> i64 {
        let mut bottom = 0i64;
        for y in 0..image.get_height() {
            for x in 0..image.get_width() {
                if alpha8(image.get_pixel(x, y)) > 0 {
                    bottom = bottom.max(i64::from(y));
                }
            }
        }
        bottom
    }

    /// One strip scan: `binary` is false when an opaque pixel is not fully
    /// opaque, `boundary` is true when content touches a cell edge.
    #[func]
    fn strip_alpha(image: Gd<Image>, cell: i64) -> Dictionary<Variant, Variant> {
        let cell = cell.max(1) as i32;
        let mut binary = true;
        let mut boundary = false;
        for y in 0..image.get_height() {
            for x in 0..image.get_width() {
                let alpha = alpha8(image.get_pixel(x, y));
                if alpha == 0 {
                    continue;
                }
                if alpha != 255 {
                    binary = false;
                }
                if x % cell == 0 || x % cell == cell - 1 || y == 0 || y == cell - 1 {
                    boundary = true;
                }
            }
        }
        let mut out = Dictionary::new();
        out.insert("binary", &binary.to_variant());
        out.insert("boundary", &boundary.to_variant());
        out
    }

    /// True when any frame texture of the set comes from the candidate dir.
    #[func]
    fn references_candidate(frames: Gd<SpriteFrames>) -> bool {
        for name in frames.get_animation_names().as_slice() {
            let animation = StringName::from(name);
            for index in 0..frames.get_frame_count(&animation) {
                let Some(texture) = frames.get_frame_texture(&animation, index) else {
                    continue;
                };
                if texture
                    .upcast::<Resource>()
                    .get_path()
                    .contains(CANDIDATE_DIR_FRAGMENT)
                {
                    return true;
                }
            }
        }
        false
    }
}

use godot::classes::Texture2D;
use godot::prelude::*;

/// Pure helpers behind tests/assets/run_pack_asset_tests.gd.
///
/// The runner, its `_check` assertions and every golden value (cell size,
/// frame counts, tile ids) stay in GDScript. Only the pixel measurement of a
/// character texture is shared with the Rust path.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvPackAssetRunTests {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvPackAssetRunTests {
    /// Feet baseline of a character texture: the bottom edge of its used
    /// rect, or -1 when the image is missing or empty.
    #[func]
    fn feet_baseline(texture: Gd<Texture2D>) -> i64 {
        let Some(image) = texture.get_image() else {
            return -1;
        };
        let used = image.get_used_rect();
        if used.size == Vector2i::ZERO {
            return -1;
        }
        i64::from(used.position.y + used.size.y)
    }
}

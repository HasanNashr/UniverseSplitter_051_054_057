use godot::prelude::*;

/// Pure helpers for `tests/vfx/run_tests.gd`.
///
/// The VFX runner stays in GDScript (shaders, scenes, particles and nodes are
/// engine work); this class only owns engine-free geometry predicates used by
/// the touch-target checks.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfxRunTests {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvVfxRunTests {
    /// Touch target origin: the rect must start inside the viewport.
    #[func]
    fn rect_origin_ok(rect: Rect2) -> bool {
        rect.position.x >= 0.0 && rect.position.y >= 0.0
    }

    /// Touch target bounds: the rect must end inside the viewport.
    #[func]
    fn rect_fits(rect: Rect2, viewport: Vector2) -> bool {
        let end = rect.end();
        end.x <= viewport.x && end.y <= viewport.y
    }
}

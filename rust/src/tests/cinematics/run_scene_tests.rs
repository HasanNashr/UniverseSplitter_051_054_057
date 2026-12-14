use godot::prelude::*;

/// Pure geometry behind `tests/cinematics/run_scene_tests.gd`.
///
/// The scene runner keeps every Node interaction, await and check; this class
/// only owns the two rectangle computations the checks feed on (button centre
/// for the simulated click, and the on-screen enclosure test).
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunSceneTests {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvRunSceneTests {
    /// Centre of a rect (Godot Rect2.get_center).
    #[func]
    fn rect_center(rect: Rect2) -> Vector2 {
        rect.position + rect.size * 0.5
    }

    /// True when `outer` fully encloses `inner` (Godot Rect2.encloses).
    #[func]
    fn rect_encloses(outer: Rect2, inner: Rect2) -> bool {
        let outer_end = outer.position + outer.size;
        let inner_end = inner.position + inner.size;
        inner.position.x >= outer.position.x
            && inner.position.y >= outer.position.y
            && inner_end.x <= outer_end.x
            && inner_end.y <= outer_end.y
    }
}

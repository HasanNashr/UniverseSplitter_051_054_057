use godot::prelude::*;

/// Pure layout math behind ShowcaseWorld.
///
/// ShowcaseWorld stays a Node2D: it owns `rect`/`time` and every draw call of
/// the layered vignette. This helper derives the anchor points (pond rect,
/// crystal, house door, walking actor) from the rect and the clock, so the
/// drawing code never hard-codes coordinates.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvShowcaseWorld {
    base: Base<RefCounted>,
}

fn lerp(from: f64, to: f64, weight: f64) -> f64 {
    from + (to - from) * weight
}

#[godot_api]
impl VvShowcaseWorld {
    /// Mirror of `_recompute()`: `{"pond_rect", "crystal_pos", "house_door",
    /// "actor_pos"}` for the current rect and time.
    #[func]
    fn layout(rect: Rect2, time: f64) -> Dictionary<Variant, Variant> {
        let w = rect.size;
        let wx = w.x as f64;
        let wy = w.y as f64;
        let horizon = wy * 0.56;
        let pond = Rect2::new(
            Vector2::new((wx * 0.08) as f32, (horizon + wy * 0.10) as f32),
            Vector2::new((wx * 0.28) as f32, (wy * 0.17) as f32),
        );
        let crystal = Vector2::new((wx * 0.42) as f32, (horizon + wy * 0.14) as f32);
        let door = Vector2::new((wx * 0.78) as f32, (horizon + wy * 0.24) as f32);
        let walk = 0.5 + 0.5 * (time * 0.35).sin();
        let actor = Vector2::new(
            lerp(wx * 0.40, wx * 0.66, walk) as f32,
            (horizon + wy * 0.28 + (time * 2.2).sin() * 2.0) as f32,
        );
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("pond_rect", &pond.to_variant());
        out.insert("crystal_pos", &crystal.to_variant());
        out.insert("house_door", &door.to_variant());
        out.insert("actor_pos", &actor.to_variant());
        out
    }
}

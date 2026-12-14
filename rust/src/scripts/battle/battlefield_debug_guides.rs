use godot::prelude::*;

/// Port of `scripts/battle/battlefield_debug_guides.gd`.
///
/// Development-only overlay for BattlefieldProfile tuning. The Node2D stays
/// in GDScript (drawing calls, arena binding); this helper owns the
/// stage-normalized geometry so the guides always match the profile math.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBattlefieldDebugGuides {
    base: Base<RefCounted>,
}

/// One point per ally slot, in ally index order.
fn party_points(anchor: Vector2, offsets: &Array<Variant>, stage: Vector2) -> Array<Variant> {
    let mut points: Array<Variant> = Array::new();
    for index in 0..offsets.len().min(4) {
        let offset = offsets
            .get(index)
            .and_then(|value| value.try_to::<Vector2>().ok())
            .unwrap_or(Vector2::ZERO);
        let point: Vector2 = (anchor + offset) * stage;
        points.push(&point.to_variant());
    }
    points
}

#[godot_api]
impl VvBattlefieldDebugGuides {
    /// Stage-pixel geometry for `_draw()`.
    /// Keys: horizon_y, feet_back_y, feet_front_y, safe_rect, party_points,
    /// foe_point.
    #[func]
    fn layout(
        ground_horizon: f64,
        ground_depth: Vector2,
        party_anchor: Vector2,
        party_offsets: Array<Variant>,
        enemy_anchor: Vector2,
        actor_safe_rect: Rect2,
        stage: Vector2,
    ) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert(
            "horizon_y",
            &(ground_horizon * stage.y as f64).to_variant(),
        );
        out.insert(
            "feet_back_y",
            &(ground_depth.x as f64 * stage.y as f64).to_variant(),
        );
        out.insert(
            "feet_front_y",
            &(ground_depth.y as f64 * stage.y as f64).to_variant(),
        );
        let safe = Rect2::new(actor_safe_rect.position * stage, actor_safe_rect.size * stage);
        out.insert("safe_rect", &safe.to_variant());
        out.insert(
            "party_points",
            &party_points(party_anchor, &party_offsets, stage).to_variant(),
        );
        out.insert("foe_point", &(enemy_anchor * stage).to_variant());
        out
    }
}

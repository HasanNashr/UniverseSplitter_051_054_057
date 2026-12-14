use godot::prelude::*;

/// Pure layout for the safe-area aware touch controls.
///
/// The Control stays in GDScript: it builds the Buttons, owns the signal and
/// applies positions. This helper computes the safe-area insets and the
/// button rect for every action spec.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvMobilePolish {
    base: Base<RefCounted>,
}

fn v2(x: f64, y: f64) -> Vector2 {
    Vector2::new(x as f32, y as f32)
}

#[godot_api]
impl VvMobilePolish {
    /// Safe-area insets capped to 40 px. Browsers expose CSS safe-area env()
    /// to the page, not to Godot, so only native mobile reports them.
    #[func]
    fn safe_insets(
        mobile: bool,
        safe_position: Vector2i,
        safe_size: Vector2i,
        screen_size: Vector2i,
    ) -> Vector2 {
        if !mobile {
            return Vector2::ZERO;
        }
        let left = (safe_position.x as f64).clamp(0.0, 40.0);
        let bottom = ((screen_size.y - (safe_position.y + safe_size.y)) as f64).clamp(0.0, 40.0);
        v2(left, bottom)
    }

    /// Button position/size for each action spec. `specs` entries carry
    /// `action`, `cluster` and `cell`; the result keeps the same order.
    #[func]
    fn layout(
        specs: Array<Variant>,
        viewport: Vector2,
        inset: Vector2,
        button: f64,
        gap: f64,
        margin: f64,
    ) -> Array<Variant> {
        let margin_v = v2(margin, margin) + inset;
        let cluster = v2(button * 3.0 + gap * 2.0, button * 2.0 + gap);
        let move_origin = v2(
            margin_v.x as f64,
            viewport.y as f64 - margin_v.y as f64 - cluster.y as f64,
        );
        let act_origin = v2(
            viewport.x as f64 - margin_v.x as f64 - (button * 2.0 + gap),
            viewport.y as f64 - margin_v.y as f64 - cluster.y as f64,
        );
        let mut out = Array::<Variant>::new();
        for spec in specs.iter_shared() {
            let spec = spec
                .try_to::<Dictionary<Variant, Variant>>()
                .unwrap_or_default();
            let action = spec.get("action").unwrap_or_default();
            let cell = spec
                .get("cell")
                .and_then(|value| value.try_to::<Vector2i>().ok())
                .unwrap_or(Vector2i::ZERO);
            let is_move = spec
                .get("cluster")
                .and_then(|value| value.try_to::<GString>().ok())
                .map(|cluster| cluster.to_string() == "move")
                .unwrap_or(false);
            let origin = if is_move { move_origin } else { act_origin };
            let position = origin
                + v2(
                    (cell.x as f64) * (button + gap),
                    (cell.y as f64) * (button + gap),
                );
            let mut entry = Dictionary::<Variant, Variant>::new();
            entry.insert("action", &action);
            entry.insert("position", &position.to_variant());
            entry.insert("size", &v2(button, button).to_variant());
            out.push(&entry.to_variant());
        }
        out
    }
}

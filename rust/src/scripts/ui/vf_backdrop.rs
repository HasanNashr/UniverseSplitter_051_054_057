use godot::prelude::*;

/// Layout math for the decorative crystal-plane backdrop.
///
/// The Control node stays in GDScript: it owns the `accent`/`unit` members and
/// performs every draw call. This helper turns the widget size and palette
/// into the polygons, frame polyline, shards and direction line to draw.
///
/// The design tokens (accent, gold) are passed in from the GDScript file so
/// VfTheme stays the single source of truth.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfBackdrop {
    base: Base<RefCounted>,
}

fn with_alpha(color: Color, alpha: f64) -> Color {
    Color::from_rgba(color.r, color.g, color.b, alpha as f32)
}

fn v2(x: f64, y: f64) -> Vector2 {
    Vector2::new(x as f32, y as f32)
}

fn shard_points(at: Vector2, size_px: f64) -> PackedVector2Array {
    let h = size_px;
    let w = size_px * 0.48;
    vec![
        at + v2(0.0, -h * 0.5),
        at + v2(w * 0.5, -h * 0.1),
        at + v2(0.0, h * 0.5),
        at + v2(-w * 0.5, -h * 0.1),
    ]
    .into()
}

fn shard(at: Vector2, size_px: f64, color: Color) -> Dictionary<Variant, Variant> {
    let mut entry = Dictionary::<Variant, Variant>::new();
    entry.insert("points", &shard_points(at, size_px).to_variant());
    entry.insert("color", &color.to_variant());
    entry
}

#[godot_api]
impl VvVfBackdrop {
    /// Everything `_draw` needs for one frame. Returns an empty dictionary
    /// when the widget has no area yet.
    #[func]
    fn layout(size: Vector2, accent: Color, gold: Color) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::<Variant, Variant>::new();
        if size.x <= 0.0 || size.y <= 0.0 {
            return out;
        }
        let sx = size.x as f64;
        let sy = size.y as f64;
        let unit = sx.min(sy);

        let plane: PackedVector2Array = vec![
            v2(sx * 0.52, 0.0),
            v2(sx, 0.0),
            v2(sx, sy),
            v2(sx * 0.18, sy),
        ]
        .into();

        let mid: PackedVector2Array = vec![
            v2(sx * 0.8, 0.0),
            v2(sx, 0.0),
            v2(sx, sy * 0.42),
        ]
        .into();

        let inset = 10.0;
        let cut = 26.0_f64.min(unit * 0.06);
        let frame: PackedVector2Array = vec![
            v2(inset + cut, inset),
            v2(sx - inset, inset),
            v2(sx - inset, sy - inset - cut),
            v2(sx - inset - cut, sy - inset),
            v2(inset, sy - inset),
            v2(inset, inset + cut),
            v2(inset + cut, inset),
        ]
        .into();

        let shard_size = 64.0_f64.min(unit * 0.16);
        let mut shards = Array::<Variant>::new();
        shards.push(
            &shard(
                v2(inset + shard_size * 0.7, sy - inset - shard_size * 2.4),
                shard_size,
                with_alpha(accent, 0.16),
            )
            .to_variant(),
        );
        shards.push(
            &shard(
                v2(sx - inset - shard_size * 1.6, inset + shard_size * 0.8),
                shard_size * 0.62,
                gold,
            )
            .to_variant(),
        );
        shards.push(
            &shard(
                v2(sx - inset - shard_size * 2.2, sy - inset - shard_size * 1.1),
                shard_size * 0.4,
                with_alpha(accent, 0.12),
            )
            .to_variant(),
        );

        out.insert("unit", &unit.to_variant());
        out.insert("plane", &plane.to_variant());
        out.insert("plane_color", &with_alpha(accent, 0.06).to_variant());
        out.insert("mid", &mid.to_variant());
        out.insert("mid_color", &with_alpha(accent, 0.10).to_variant());
        out.insert("frame", &frame.to_variant());
        out.insert("frame_color", &with_alpha(gold, 0.35).to_variant());
        out.insert("shards", &shards.to_variant());
        out.insert(
            "line_from",
            &v2(inset + shard_size * 1.1, sy - inset - shard_size * 2.2).to_variant(),
        );
        out.insert(
            "line_to",
            &v2(sx * 0.46, sy * 0.58).to_variant(),
        );
        out.insert("line_color", &with_alpha(accent, 0.20).to_variant());
        out
    }
}

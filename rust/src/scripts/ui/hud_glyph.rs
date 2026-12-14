use godot::prelude::*;

/// Geometry for the font-independent HUD icon.
///
/// The Control itself stays a GDScript node (it owns the exported shape,
/// color and extent ratio and performs the draw calls); this helper only
/// computes the polygon that `_draw` feeds to `draw_colored_polygon`.
///
/// The `Shape` enum and its numeric values stay in the GDScript file; they
/// are mirrored here as private values.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvHudGlyph {
    base: Base<RefCounted>,
}

const SHAPE_UP: i64 = 0;
const SHAPE_LEFT: i64 = 1;
const SHAPE_DOWN: i64 = 2;
const SHAPE_RIGHT: i64 = 3;
const SHAPE_DIAMOND: i64 = 4;

fn v2(x: impl Into<f64>, y: impl Into<f64>) -> Vector2 {
    Vector2::new(x.into() as f32, y.into() as f32)
}

fn facing_vector(shape: i64) -> Vector2 {
    match shape {
        SHAPE_UP => v2(0.0, -1.0),
        SHAPE_LEFT => v2(-1.0, 0.0),
        SHAPE_DOWN => v2(0.0, 1.0),
        SHAPE_RIGHT => v2(1.0, 0.0),
        _ => v2(0.0, -1.0),
    }
}

#[godot_api]
impl VvHudGlyph {
    /// Polygon for the icon at `size`; identical for the diamond and arrow
    /// shapes because both are a single filled triangle/quad.
    #[func]
    fn polygon(size: Vector2, shape: i64, extent_ratio: f64) -> PackedVector2Array {
        let extent = (size.x.min(size.y) as f64 * extent_ratio) as f32;
        let center: Vector2 = size * 0.5;
        if shape == SHAPE_DIAMOND {
            return vec![
                center + v2(0.0, -extent as f64),
                center + v2(extent as f64, 0.0),
                center + v2(0.0, extent as f64),
                center + v2(-extent as f64, 0.0),
            ]
            .into();
        }
        let facing = facing_vector(shape);
        let wing = facing.orthogonal();
        vec![
            center + facing * extent,
            center - facing * extent * 0.72 + wing * extent * 0.82,
            center - facing * extent * 0.72 - wing * extent * 0.82,
        ]
        .into()
    }
}

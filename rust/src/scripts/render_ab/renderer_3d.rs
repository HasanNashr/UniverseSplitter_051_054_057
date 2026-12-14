use godot::prelude::*;

use crate::core::rpg::result::variant_i64;

/// Port of `scripts/render_ab/renderer_3d.gd`: renderer B, isolated Node3D
/// world with an orthographic camera.
///
/// Meshes, materials and the node tree stay in GDScript; this helper owns the
/// pure maths: neighbour-aware wall exposure, the tilted orthographic camera
/// position, deterministic tree jitter, canopy fade and the per-map wall
/// palette.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRenderer3D {
    base: Base<RefCounted>,
}

const CANOPY_NEAR_X: f64 = 40.0;
const CANOPY_NEAR_Y: f64 = 32.0;
const FADE_SPEED: f64 = 8.0;
const ALPHA_NEAR: f64 = 0.30;
const ALPHA_FAR: f64 = 1.0;

#[godot_api]
impl VvRenderer3D {
    /// Tile id with out-of-bounds treated as solid (1).
    #[func]
    fn tile_or_solid(tx: i64, ty: i64, w: i64, h: i64, tiles: Array<Variant>) -> i64 {
        if tx < 0 || ty < 0 || tx >= w || ty >= h {
            return 1;
        }
        tiles
            .get((ty * w + tx) as usize)
            .map(|value| variant_i64(&value))
            .unwrap_or(0)
    }

    /// Camera pivot for the tilted orthographic view mapped to XZ.
    #[func]
    fn camera_position(target: Vector2, tilt_deg: f64, cam_dist: f64) -> Vector3 {
        let rad = tilt_deg.to_radians();
        Vector3::new(
            target.x,
            (rad.sin() * cam_dist) as real,
            (target.y as f64 + rad.cos() * cam_dist) as real,
        )
    }

    /// Deterministic per-tree offset used by the shared multimesh transforms.
    #[func]
    fn tree_jitter(index: i64) -> Vector2 {
        let i = index as f64;
        Vector2::new(((i * 12.9).sin() * 10.0) as real, ((i * 7.7).cos() * 8.0) as real)
    }

    #[func]
    fn canopy_near(target: Vector2, center: Vector2) -> bool {
        (target.x as f64 - center.x as f64).abs() < CANOPY_NEAR_X
            && (target.y as f64 - (center.y as f64 - 8.0)).abs() < CANOPY_NEAR_Y
    }

    #[func]
    fn canopy_target_alpha(near: bool) -> f64 {
        if near {
            ALPHA_NEAR
        } else {
            ALPHA_FAR
        }
    }

    #[func]
    fn fade_alpha(current: f64, target: f64, delta: f64) -> f64 {
        current + (target - current) * (delta * FADE_SPEED).clamp(0.0, 1.0)
    }

    /// Wall height and palette: warm village walls on map 0, forest green
    /// elsewhere.
    #[func]
    fn wall_style(map_index: i64) -> Dictionary<Variant, Variant> {
        let village = map_index == 0;
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("height", &(if village { 22.0 } else { 26.0 }).to_variant());
        out.insert(
            "side",
            &Color::from_html(if village { "#a8906a" } else { "#243f2a" })
                .unwrap_or(Color::WHITE)
                .to_variant(),
        );
        out.insert(
            "top",
            &Color::from_html(if village { "#8a3a34" } else { "#35603c" })
                .unwrap_or(Color::WHITE)
                .to_variant(),
        );
        out
    }
}

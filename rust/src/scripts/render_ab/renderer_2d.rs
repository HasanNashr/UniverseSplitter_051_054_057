use godot::prelude::*;

/// Port of `scripts/render_ab/renderer_2d.gd`: renderer A, layered 2D.
///
/// The node tree (TileMapLayers, y-sorted props/actors, canopy sprites, camera)
/// stays in GDScript; this helper owns the pure layout maths shared with the
/// 3D renderer: water/ground layer split, feet anchors, canopy proximity fade
/// and portal centres.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRenderer2D {
    base: Base<RefCounted>,
}

const WATER_TILE: i64 = 6;
const GROUND_LAYER: i64 = 0;
const WATER_LAYER: i64 = 1;
const CANOPY_NEAR_X: f64 = 40.0;
const CANOPY_NEAR_Y: f64 = 32.0;
const FADE_SPEED: f64 = 8.0;
const ALPHA_NEAR: f64 = 0.30;
const ALPHA_FAR: f64 = 1.0;

#[godot_api]
impl VvRenderer2D {
    /// 1 when the tile belongs to the animated water layer, else 0 (ground).
    #[func]
    fn tile_layer(id: i64) -> i64 {
        if id == WATER_TILE {
            WATER_LAYER
        } else {
            GROUND_LAYER
        }
    }

    /// Feet pivot of an actor: cell center + 8 on Y.
    #[func]
    fn actor_anchor(center: Vector2) -> Vector2 {
        Vector2::new(center.x, center.y + 8.0)
    }

    /// Same rule for the player node.
    #[func]
    fn player_anchor(center: Vector2) -> Vector2 {
        Vector2::new(center.x, center.y + 8.0)
    }

    /// Canopy fades when the player center is close (40 px on X, 32 px on Y
    /// around center - 8).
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

    /// `lerpf(current, target, clampf(delta * 8, 0, 1))`.
    #[func]
    fn fade_alpha(current: f64, target: f64, delta: f64) -> f64 {
        current + (target - current) * (delta * FADE_SPEED).clamp(0.0, 1.0)
    }

    #[func]
    fn portal_center(rect: Rect2) -> Vector2 {
        Vector2::new(
            rect.position.x + rect.size.x * 0.5,
            rect.position.y + rect.size.y * 0.5,
        )
    }
}

use godot::prelude::*;

const TAU: f64 = std::f64::consts::TAU;
const CRYSTAL_SIZE: f64 = 32.0;

/// Pure presentation math for ShotStage (the three-panel "Kristal di Timur"
/// world). The Node2D stays in GDScript because the scene instantiates it;
/// this helper only owns the time-based motion, light colors, primitive point
/// generation and the procedural crystal pixels that the shim applies to nodes.
///
/// PANEL and the @export properties stay in shot_stage.gd.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvShotStage {
    base: Base<RefCounted>,
}

/// GDScript `fposmod` for a positive modulus.
fn fposmod(value: f64, modulus: f64) -> f64 {
    value.rem_euclid(modulus)
}

#[godot_api]
impl VvShotStage {
    // --- Motion ---------------------------------------------------------

    #[func]
    fn cloud_position(time: f64, index: i64, home: Vector2) -> Vector2 {
        let i = index as f64;
        let x = home.x as f64 + fposmod(time * (6.0 + i * 2.0), 140.0) - 70.0;
        let y = home.y as f64 + (time * 0.4 + i).sin() * 6.0;
        Vector2::new(x as f32, y as f32)
    }

    #[func]
    fn head_rotation(time: f64) -> f64 {
        ((time * 0.7).sin() * 2.5).to_radians() + (1.5f64).to_radians()
    }

    #[func]
    fn wind_x(time: f64, index: i64) -> f64 {
        let i = index as f64;
        200.0 + fposmod(time * (90.0 + i * 30.0) + i * 180.0, 900.0)
    }

    #[func]
    fn wind_alpha(time: f64, index: i64) -> f64 {
        0.18 + 0.22 * (time * 2.0 + index as f64).sin()
    }

    #[func]
    fn leaf_position(time: f64, index: i64) -> Vector2 {
        let i = index as f64;
        let x = 520.0 + i * 90.0 + (time * 1.2 + i).sin() * 22.0;
        let y = 420.0 + fposmod(time * 26.0 + i * 60.0, 180.0);
        Vector2::new(x as f32, y as f32)
    }

    #[func]
    fn leaf_rotation(time: f64, index: i64) -> f64 {
        time * (0.8 + index as f64 * 0.2)
    }

    #[func]
    fn sparkle_alpha(time: f64, index: i64, crystal_light: f64) -> f64 {
        let wave = (time * 1.6 + index as f64 * 1.7).sin().max(0.0);
        (0.25 + 0.75 * wave * wave) * crystal_light.clamp(0.0, 1.0)
    }

    #[func]
    fn crystal_rays_rotation(time: f64) -> f64 {
        time * 0.12
    }

    // --- Light ----------------------------------------------------------

    #[func]
    fn modern_crystal_color(level: f64) -> Color {
        Color::from_rgba(
            (0.65 + 0.35 * level) as f32,
            (0.72 + 0.28 * level) as f32,
            (0.82 + 0.18 * level) as f32,
            1.0,
        )
    }

    #[func]
    fn glow_alpha(level: f64, motion_enabled: bool, time: f64) -> f64 {
        let pulse = if !motion_enabled {
            0.9
        } else {
            0.85 + 0.15 * (time * 1.4).sin()
        };
        level * pulse
    }

    #[func]
    fn rays_alpha(level: f64) -> f64 {
        level * 0.7
    }

    #[func]
    fn crystal_tint(level: f64) -> Color {
        Color::from_rgba(1.0, 1.0, 1.0, (0.55 + 0.45 * level) as f32)
    }

    // --- Primitive points ------------------------------------------------

    #[func]
    fn circle_points(center: Vector2, radius: f64, segments: i64) -> PackedVector2Array {
        let count = segments.max(1);
        let mut points = Vec::with_capacity(count as usize);
        for i in 0..count {
            let angle = TAU * i as f64 / count as f64;
            let offset = Vector2::new(angle.cos() as f32, angle.sin() as f32) * radius as f32;
            points.push(center + offset);
        }
        PackedVector2Array::from(points)
    }

    #[func]
    fn ellipse_points(center: Vector2, radius: Vector2, segments: i64) -> PackedVector2Array {
        let count = segments.max(1);
        let mut points = Vec::with_capacity(count as usize);
        for i in 0..count {
            let angle = TAU * i as f64 / count as f64;
            points.push(
                center + Vector2::new(angle.cos() as f32 * radius.x, angle.sin() as f32 * radius.y),
            );
        }
        PackedVector2Array::from(points)
    }

    #[func]
    fn diamond_points(center: Vector2, size: f64) -> PackedVector2Array {
        let size = size as f32;
        PackedVector2Array::from(vec![
            center + Vector2::new(0.0, -size),
            center + Vector2::new(size * 0.6, 0.0),
            center + Vector2::new(0.0, size),
            center + Vector2::new(-size * 0.6, 0.0),
        ])
    }

    #[func]
    fn line_points(from: Vector2, to: Vector2, width: f64) -> PackedVector2Array {
        let dir = (to - from).normalized();
        let side = Vector2::new(-dir.y, dir.x) * width as f32 * 0.5;
        PackedVector2Array::from(vec![from + side, to + side, to - side, from - side])
    }

    #[func]
    fn rect_points(rect: Rect2) -> PackedVector2Array {
        let position = rect.position;
        let size = rect.size;
        PackedVector2Array::from(vec![
            position,
            position + Vector2::new(size.x, 0.0),
            position + size,
            position + Vector2::new(0.0, size.y),
        ])
    }

    // --- Procedural crystal ---------------------------------------------

    /// One RGBA pixel of the 32x32 procedural crystal frame.
    #[func]
    fn crystal_pixel(x: i64, y: i64, frame: i64) -> Color {
        let half = CRYSTAL_SIZE * 0.5;
        let shimmer = 0.75 + frame as f64 * 0.06;
        let dx = (x as f64 - half).abs() / (6.0 + (y as f64 - half).abs() * 0.28);
        let dy = (y as f64 - half).abs() / 14.0;
        if dx + dy < 1.0 {
            let edge = (1.0 - (dx + dy)).clamp(0.0, 1.0);
            return Color::from_rgba(
                (0.55 + 0.3 * edge) as f32,
                (0.95 * shimmer) as f32,
                (0.92 * shimmer) as f32,
                (0.65 + 0.35 * edge) as f32,
            );
        }
        Color::from_rgba(0.0, 0.0, 0.0, 0.0)
    }
}

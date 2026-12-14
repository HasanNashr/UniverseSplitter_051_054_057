use godot::classes::image::Format;
use godot::classes::{Image, ImageTexture};
use godot::prelude::*;

/// Procedural pixel math behind VfxTextures.
///
/// VfxTextures stays a GDScript RefCounted: it owns the static cache and the
/// `_cached` helper, so the same texture instance is reused for the same key.
/// This helper only generates the tiny RGBA8 images (3-32 px); the cache key
/// and the caching policy remain in GDScript.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfxTextures {
    base: Base<RefCounted>,
}

/// Mirror of Godot's `smoothstep(from, to, x)` builtin.
fn smoothstep(from: f64, to: f64, x: f64) -> f64 {
    if (from - to).abs() < f64::EPSILON {
        return if from < x { 1.0 } else { 0.0 };
    }
    let t = ((x - from) / (to - from)).clamp(0.0, 1.0);
    t * t * (3.0 - 2.0 * t)
}

fn empty_image(width: i32, height: i32) -> Option<Gd<Image>> {
    Image::create(width, height, false, Format::RGBA8)
}

fn texture_from(image: &Gd<Image>) -> Gd<ImageTexture> {
    ImageTexture::create_from_image(image).unwrap_or_else(ImageTexture::new_gd)
}

fn radial_soft_image(size: i64, color: Color, power: f64, core: f64) -> Gd<ImageTexture> {
    let size = size.max(1) as i32;
    let Some(mut image) = empty_image(size, size) else {
        return ImageTexture::new_gd();
    };
    let center = (size - 1) as f64 * 0.5;
    for y in 0..size {
        for x in 0..size {
            let dx = x as f64 - center;
            let dy = y as f64 - center;
            let d = (dx * dx + dy * dy).sqrt() / center.max(1.0);
            let mut a = (1.0 - d).clamp(0.0, 1.0).powf(power);
            a = a.max(core * (1.0 - smoothstep(0.0, 0.6, d)));
            image.set_pixel(
                x,
                y,
                Color::from_rgba(color.r, color.g, color.b, (color.a as f64 * a) as f32),
            );
        }
    }
    texture_from(&image)
}

fn leaf_image(size: i64) -> Gd<ImageTexture> {
    let size = size.max(1) as i32;
    let Some(mut image) = empty_image(size, size) else {
        return ImageTexture::new_gd();
    };
    let center = (size - 1) as f64 * 0.5;
    for y in 0..size {
        for x in 0..size {
            let px = x as f64 - center;
            let py = y as f64 - center;
            // Rotated ellipse: thin, pointed leaf.
            let qx = px * 0.55 + py * 0.35;
            let qy = py * 1.25 - px * 0.15;
            let d = (qx * qx + qy * qy).sqrt() / center.max(1.0);
            let a = (1.0 - d).clamp(0.0, 1.0);
            if a <= 0.05 {
                continue;
            }
            let tone = 0.55 + 0.45 * (1.0 - qx.abs() / center.max(1.0)).clamp(0.0, 1.0);
            image.set_pixel(
                x,
                y,
                Color::from_rgba(
                    (0.55 * tone + 0.12) as f32,
                    (0.62 * tone + 0.10) as f32,
                    0.22,
                    a as f32,
                ),
            );
        }
    }
    texture_from(&image)
}

fn water_tile_image(width: i64, height: i64) -> Gd<ImageTexture> {
    let width = width.max(1) as i32;
    let height = height.max(1) as i32;
    let Some(mut image) = empty_image(width, height) else {
        return ImageTexture::new_gd();
    };
    let deep = Color::from_rgba(0.06, 0.24, 0.34, 1.0);
    let shallow = Color::from_rgba(0.22, 0.52, 0.52, 1.0);
    let foam = Color::from_rgba(0.72, 0.90, 0.86, 1.0);
    for y in 0..height {
        for x in 0..width {
            let u = x as f64 / width as f64;
            let v = y as f64 / height as f64;
            let wave = 0.5 + 0.5 * (std::f64::consts::TAU * (u * 2.0 + v)).sin();
            let ripple = 0.5 + 0.5 * (std::f64::consts::TAU * (u * 3.0 - v * 2.0)).sin();
            let mut color = deep.lerp(shallow, wave * 0.5 + ripple * 0.2);
            color = color.lerp(foam, ripple.powf(8.0) * 0.35);
            image.set_pixel(x, y, color);
        }
    }
    texture_from(&image)
}

fn crystal_facet_image(size: i64, color: Color) -> Gd<ImageTexture> {
    let size = size.max(1) as i32;
    let Some(mut image) = empty_image(size, size) else {
        return ImageTexture::new_gd();
    };
    let center = (size - 1) as f64 * 0.5;
    for y in 0..size {
        for x in 0..size {
            let px = x as f64 - center;
            let py = y as f64 - center;
            let diamond = px.abs() + py.abs() * 1.35;
            let a = (1.0 - diamond / center).clamp(0.0, 1.0);
            let edge = smoothstep(0.55, 0.95, 1.0 - diamond / center);
            let facet = color.lerp(Color::WHITE, edge * 0.5);
            image.set_pixel(
                x,
                y,
                Color::from_rgba(facet.r, facet.g, facet.b, (a * 0.9) as f32),
            );
        }
    }
    texture_from(&image)
}

#[godot_api]
impl VvVfxTextures {
    /// Soft radial glow, used for fireflies, dust and PointLight2D textures.
    #[func]
    fn radial_soft(size: i64, color: Color, power: f64, core: f64) -> Gd<ImageTexture> {
        radial_soft_image(size, color, power, core)
    }

    /// Small diamond leaf; two colours so it reads on both dark and light ground.
    #[func]
    fn leaf(size: i64) -> Gd<ImageTexture> {
        leaf_image(size)
    }

    /// Seamless water tile: two periodic wave bands plus foam crests.
    #[func]
    fn water_tile(width: i64, height: i64) -> Gd<ImageTexture> {
        water_tile_image(width, height)
    }

    /// Cut-gem diamond used by the menu frame and reward toasts.
    #[func]
    fn crystal_facet(size: i64, color: Color) -> Gd<ImageTexture> {
        crystal_facet_image(size, color)
    }
}

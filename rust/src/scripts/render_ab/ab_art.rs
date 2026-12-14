use godot::prelude::*;

/// Port of `scripts/render_ab/ab_art.gd`: deterministic pixel-art textures
/// shared by both renderers of the Phase 3 renderer A/B proof.
///
/// The textures are painted into plain RGBA8 buffers here and returned as
/// `PackedByteArray`; the GDScript side keeps the static texture cache and
/// turns the bytes into `Image`/`ImageTexture`. That keeps every pixel rule in
/// one place without moving engine objects into the helper.
///
/// The palette constants stay in the GDScript file; they are mirrored here as
/// private values (same convention as vector_gate).
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvAbArt {
    base: Base<RefCounted>,
}

const TILE: i64 = 16;
const TILE_COUNT: i64 = 12;
const WATER_FRAMES: i64 = 4;
const ATLAS_COLS: i64 = TILE_COUNT + WATER_FRAMES;

fn hex(value: &str) -> Color {
    Color::from_html(value).unwrap_or(Color::WHITE)
}

fn ivory() -> Color {
    hex("#f1e9d8")
}

fn navy() -> Color {
    hex("#081725")
}

fn gold() -> Color {
    hex("#d8b478")
}

fn teal() -> Color {
    hex("#37cdbc")
}

fn water() -> Color {
    hex("#1e4d78")
}

fn water_mid() -> Color {
    hex("#2f6da3")
}

fn water_light() -> Color {
    hex("#6fb3d9")
}

/// RGBA8 pixel buffer mirroring `Image` + the `_rect`/`_dots`/`_ellipse`
/// helpers of the GDScript file.
struct Canvas {
    width: i64,
    height: i64,
    data: Vec<u8>,
}

impl Canvas {
    fn new(width: i64, height: i64) -> Self {
        Self {
            width,
            height,
            data: vec![0; (width * height * 4) as usize],
        }
    }

    fn set(&mut self, x: i64, y: i64, color: Color) {
        if x < 0 || y < 0 || x >= self.width || y >= self.height {
            return;
        }
        let index = ((y * self.width + x) * 4) as usize;
        let channel =
            |value: real| (value as f64 * 255.0).round().clamp(0.0, 255.0) as u8;
        self.data[index] = channel(color.r);
        self.data[index + 1] = channel(color.g);
        self.data[index + 2] = channel(color.b);
        self.data[index + 3] = channel(color.a);
    }

    fn rect(&mut self, x: i64, y: i64, w: i64, h: i64, color: Color) {
        for yy in y..y + h {
            for xx in x..x + w {
                self.set(xx, yy, color);
            }
        }
    }

    fn dots(&mut self, x0: i64, y0: i64, w: i64, h: i64, color: Color, step: i64, phase: i64) {
        for yy in y0..y0 + h {
            for xx in x0..x0 + w {
                if (xx + yy * 3 + phase) % step == 0 {
                    self.set(xx, yy, color);
                }
            }
        }
    }

    fn ellipse(&mut self, cx: i64, cy: i64, rx: i64, ry: i64, color: Color) {
        for yy in cy - ry..cy + ry + 1 {
            for xx in cx - rx..cx + rx + 1 {
                let dx = (xx - cx) as f64 / rx.max(1) as f64;
                let dy = (yy - cy) as f64 / ry.max(1) as f64;
                if dx * dx + dy * dy <= 1.0 {
                    self.set(xx, yy, color);
                }
            }
        }
    }

    fn to_packed(&self) -> PackedByteArray {
        PackedByteArray::from(&self.data[..])
    }
}

fn paint_tile(canvas: &mut Canvas, col: i64, id: i64) {
    let x0 = col * TILE;
    match id {
        0 => {
            canvas.rect(x0, 0, TILE, TILE, hex("#2e6b3c"));
            canvas.dots(x0, 0, TILE, TILE, hex("#3a7d48"), 5, 1);
            canvas.dots(x0, 0, TILE, TILE, hex("#245530"), 7, 3);
        }
        1 => {
            canvas.rect(x0, 0, TILE, TILE, hex("#1d3a26"));
            canvas.ellipse(x0 + 5, 6, 5, 4, hex("#12251a"));
            canvas.ellipse(x0 + 11, 10, 5, 4, hex("#12251a"));
            canvas.ellipse(x0 + 8, 3, 3, 2, hex("#2c5233"));
            canvas.dots(x0, 0, TILE, TILE, hex("#2c5233"), 6, 2);
        }
        2 => {
            canvas.rect(x0, 0, TILE, TILE, hex("#a8d8e8"));
            for i in (0..16).step_by(4) {
                canvas.rect(x0 + i, 0, 1, TILE, hex("#cfeef7"));
            }
        }
        3 => {
            canvas.rect(x0, 0, TILE, TILE, hex("#b8d8c4"));
            for y in (2..16).step_by(4) {
                canvas.rect(x0 + 2, y, 12, 1, hex("#e0f0e4"));
            }
        }
        4 => {
            canvas.rect(x0, 0, TILE, TILE, hex("#3f7a46"));
            for i in (1..16).step_by(3) {
                canvas.rect(x0 + i, 4, 1, 12, hex("#2c5a34"));
                canvas.rect(x0 + i + 1, 6, 1, 8, hex("#4f8f56"));
            }
        }
        5 => {
            canvas.rect(x0, 0, TILE, TILE, hex("#8a6a46"));
            canvas.dots(x0, 0, TILE, TILE, hex("#9c7c54"), 4, 1);
            canvas.dots(x0, 0, TILE, TILE, hex("#6f5436"), 6, 4);
        }
        6 => {
            canvas.rect(x0, 0, TILE, TILE, water());
            canvas.rect(x0 + 2, 4, 12, 1, water_mid());
            canvas.rect(x0 + 1, 10, 10, 1, water_mid());
        }
        7 => {
            canvas.rect(x0, 0, TILE, TILE, hex("#2e6b3c"));
            canvas.dots(x0, 0, TILE, TILE, hex("#3a7d48"), 6, 2);
            canvas.rect(x0 + 3, 4, 2, 2, hex("#e06fa8"));
            canvas.rect(x0 + 10, 7, 2, 2, hex("#f2d05a"));
            canvas.rect(x0 + 6, 12, 2, 2, hex("#e06fa8"));
        }
        8 => {
            canvas.rect(x0, 0, TILE, TILE, hex("#6a6474"));
            for i in (0..16).step_by(8) {
                canvas.rect(x0 + i, 0, 1, TILE, hex("#514c5a"));
                canvas.rect(x0, i, TILE, 1, hex("#514c5a"));
            }
        }
        9 => {
            canvas.rect(x0, 0, TILE, TILE, hex("#a05a34"));
            for y in (0..16).step_by(4) {
                canvas.rect(x0, y, TILE, 2, hex("#7a3a20"));
            }
            canvas.rect(x0 + 2, 2, 12, 3, gold());
        }
        10 => {
            canvas.rect(x0, 0, TILE, TILE, hex("#7a5a3a"));
            for y in (0..16).step_by(4) {
                canvas.rect(x0, y, TILE, 1, hex("#5a3e24"));
            }
        }
        11 => {
            canvas.rect(x0, 0, TILE, TILE, hex("#c9b985"));
            canvas.dots(x0, 0, TILE, TILE, hex("#dccf9f"), 4, 2);
            canvas.dots(x0, 0, TILE, TILE, hex("#a89860"), 7, 1);
        }
        _ => {}
    }
}

fn paint_water(canvas: &mut Canvas, col: i64, frame: i64) {
    let x0 = col * TILE;
    canvas.rect(x0, 0, TILE, TILE, water());
    let phase = frame * 4;
    for y in (2..16).step_by(5) {
        let yy = (y + phase) % TILE;
        canvas.rect(x0 + 2, yy, 10, 1, water_mid());
        canvas.rect(x0 + 8, (yy + 2) % TILE, 6, 1, water_mid());
    }
    canvas.rect(x0 + 4 + (frame % 2) * 4, (3 + phase) % TILE, 3, 1, water_light());
}

fn paint_character(canvas: &mut Canvas, hair: Color, cloth: Color, accent: Color, skin: Color) {
    // legs / boots
    canvas.rect(5, 13, 2, 3, navy());
    canvas.rect(9, 13, 2, 3, navy());
    // body
    canvas.rect(4, 7, 8, 6, cloth);
    canvas.rect(4, 7, 8, 1, cloth.lightened(0.18));
    canvas.rect(6, 9, 4, 4, cloth.darkened(0.18));
    // arms
    canvas.rect(3, 8, 2, 4, cloth);
    canvas.rect(11, 8, 2, 4, cloth);
    canvas.rect(3, 11, 2, 1, skin);
    canvas.rect(11, 11, 2, 1, skin);
    // belt
    canvas.rect(5, 12, 6, 1, accent);
    // head
    canvas.rect(5, 2, 6, 5, skin);
    canvas.rect(5, 2, 6, 2, hair);
    canvas.rect(4, 3, 1, 3, hair);
    canvas.rect(11, 3, 1, 3, hair);
    // eyes
    canvas.rect(6, 4, 1, 1, navy());
    canvas.rect(9, 4, 1, 1, navy());
    // outline feet
    canvas.rect(5, 15, 6, 1, Color::from_rgba(0.0, 0.0, 0.0, 0.25));
}

#[godot_api]
impl VvAbArt {
    /// TILE * ATLAS_COLS x TILE RGBA8 atlas: 12 terrain tiles + 4 water frames.
    #[func]
    fn atlas_pixels() -> PackedByteArray {
        let mut canvas = Canvas::new(TILE * ATLAS_COLS, TILE);
        for id in 0..TILE_COUNT {
            paint_tile(&mut canvas, id, id);
        }
        for frame in 0..WATER_FRAMES {
            paint_water(&mut canvas, TILE_COUNT + frame, frame);
        }
        canvas.to_packed()
    }

    /// 16x16 character sprite (player / NPC) from the four look colors.
    #[func]
    fn character_pixels(hair: Color, cloth: Color, accent: Color, skin: Color) -> PackedByteArray {
        let mut canvas = Canvas::new(16, 16);
        paint_character(&mut canvas, hair, cloth, accent, skin);
        canvas.to_packed()
    }

    #[func]
    fn enemy_pixels() -> PackedByteArray {
        let mut canvas = Canvas::new(16, 16);
        let body = hex("#7a4fa0");
        let dark = hex("#4a2a68");
        let light = hex("#a97ac9");
        canvas.ellipse(8, 10, 6, 5, dark);
        canvas.ellipse(8, 9, 6, 5, body);
        canvas.ellipse(6, 7, 3, 2, light);
        canvas.rect(5, 8, 2, 2, ivory());
        canvas.rect(9, 8, 2, 2, ivory());
        canvas.rect(5, 8, 1, 1, navy());
        canvas.rect(9, 8, 1, 1, navy());
        canvas.rect(6, 12, 4, 1, dark);
        canvas.to_packed()
    }

    #[func]
    fn trainer_pixels() -> PackedByteArray {
        let mut canvas = Canvas::new(16, 16);
        canvas.rect(5, 2, 6, 5, hex("#b04848"));
        canvas.rect(6, 3, 4, 3, ivory());
        canvas.rect(4, 7, 8, 6, hex("#8a2a2a"));
        canvas.rect(3, 8, 2, 4, hex("#b04848"));
        canvas.rect(11, 8, 2, 4, hex("#b04848"));
        canvas.rect(5, 13, 2, 2, navy());
        canvas.rect(9, 13, 2, 2, navy());
        canvas.rect(7, 1, 2, 2, gold());
        canvas.to_packed()
    }

    #[func]
    fn crystal_pixels() -> PackedByteArray {
        let mut canvas = Canvas::new(16, 24);
        let core = hex("#59f0e2");
        let edge = hex("#1f8f9a");
        let shine = hex("#d8fffb");
        for y in 2..22 {
            let mut half = (((y - 2) as f64 * 0.35).round() as i64) + 1;
            if y > 16 {
                half = (6 - ((y - 16) as f64 * 0.8).round() as i64).max(1);
            }
            canvas.rect(8 - half, y, half * 2, 1, edge);
            canvas.rect(8 - half + 1, y, (half * 2 - 2).max(1), 1, core);
        }
        canvas.rect(6, 6, 2, 8, shine);
        canvas.rect(9, 9, 1, 5, shine);
        canvas.to_packed()
    }

    #[func]
    fn canopy_pixels() -> PackedByteArray {
        let mut canvas = Canvas::new(48, 32);
        canvas.ellipse(24, 18, 21, 11, hex("#16301f"));
        canvas.ellipse(14, 14, 12, 9, hex("#1d3a26"));
        canvas.ellipse(33, 15, 12, 9, hex("#1d3a26"));
        canvas.ellipse(24, 10, 13, 8, hex("#244a2e"));
        canvas.ellipse(20, 9, 6, 4, hex("#31633c"));
        canvas.ellipse(31, 12, 5, 3, hex("#2c5233"));
        canvas.to_packed()
    }

    #[func]
    fn house_pixels() -> PackedByteArray {
        let mut canvas = Canvas::new(48, 40);
        canvas.rect(4, 14, 40, 24, hex("#c9b48a"));
        canvas.rect(4, 30, 40, 8, hex("#a8906a"));
        for row in 0..14 {
            let x0 = 24 - (row + 1) * 2;
            let w = (row + 1) * 4;
            let color = if row < 12 {
                hex("#8a3a34")
            } else {
                hex("#6a2a26")
            };
            canvas.rect(x0, 2 + row, w, 1, color);
        }
        canvas.rect(18, 22, 12, 16, hex("#5a3a22"));
        canvas.rect(21, 25, 6, 13, hex("#3a2414"));
        canvas.rect(8, 20, 7, 6, hex("#7ab8d0"));
        canvas.rect(33, 20, 7, 6, hex("#7ab8d0"));
        canvas.rect(22, 6, 4, 4, gold());
        canvas.to_packed()
    }

    #[func]
    fn portal_pixels() -> PackedByteArray {
        let mut canvas = Canvas::new(32, 48);
        let teal = teal();
        let gold = gold();
        for y in 6..46 {
            let t = (y - 6) as f64 / 40.0;
            let a = 0.25 + 0.55 * t;
            canvas.rect(
                6,
                y,
                20,
                1,
                Color::from_rgba(teal.r, teal.g, teal.b, (a * 0.5) as real),
            );
        }
        for i in 0..6 {
            let inset = 6 + i * 2;
            canvas.rect(
                inset,
                4 + i * 2,
                32 - inset * 2,
                44 - i * 2,
                Color::from_rgba(gold.r, gold.g, gold.b, 0.10),
            );
        }
        canvas.rect(7, 8, 3, 38, gold);
        canvas.rect(22, 8, 3, 38, gold);
        canvas.rect(7, 6, 18, 3, gold);
        canvas.rect(10, 12, 12, 3, Color::from_rgba(1.0, 1.0, 1.0, 0.6));
        canvas.to_packed()
    }

    #[func]
    fn gate_pixels() -> PackedByteArray {
        let mut canvas = Canvas::new(16, 32);
        let wood = hex("#6a4a2a");
        let wood_light = hex("#8a6a3a");
        let iron = hex("#3a3a44");
        canvas.rect(1, 0, 3, 32, wood);
        canvas.rect(12, 0, 3, 32, wood);
        canvas.rect(1, 4, 14, 3, wood_light);
        canvas.rect(1, 15, 14, 3, wood_light);
        canvas.rect(1, 26, 14, 3, wood_light);
        canvas.rect(0, 0, 16, 2, iron);
        canvas.rect(5, 7, 1, 24, wood.darkened(0.2));
        canvas.rect(10, 7, 1, 24, wood.darkened(0.2));
        canvas.to_packed()
    }

    #[func]
    fn shadow_pixels() -> PackedByteArray {
        let mut canvas = Canvas::new(16, 6);
        canvas.ellipse(8, 3, 7, 2, Color::from_rgba(0.0, 0.0, 0.0, 0.38));
        canvas.to_packed()
    }

    #[func]
    fn light_pixels() -> PackedByteArray {
        let mut canvas = Canvas::new(128, 128);
        for y in 0..128 {
            for x in 0..128 {
                let d = Vector2::new((x - 64) as real, (y - 64) as real).length() as f64 / 64.0;
                let a = (1.0 - d).clamp(0.0, 1.0);
                canvas.set(x, y, Color::from_rgba(1.0, 1.0, 1.0, (a * a) as real));
            }
        }
        canvas.to_packed()
    }

    #[func]
    fn water_pixels() -> PackedByteArray {
        let mut canvas = Canvas::new(32, 32);
        let base = water();
        let mid = water_mid();
        let light = water_light();
        canvas.rect(0, 0, 32, 32, base);
        for y in 0..32 {
            for x in 0..32 {
                let v = (x as f64 * 0.5 + y as f64 * 0.9).sin() * 0.5 + 0.5;
                let mut color = base.lerp(mid, v * 0.6);
                if (x + y * 2) % 11 == 0 && v > 0.7 {
                    color = light;
                }
                canvas.set(x, y, color);
            }
        }
        canvas.to_packed()
    }
}

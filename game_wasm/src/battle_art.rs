//! Original pixel silhouettes and effects for the battle stage.
use crate::{gfx, HEIGHT, WIDTH};

type Color = [u8; 4];
type Point = (i32, i32);

// Each row is drawn at 2×. The shapes and palettes are original to Vector Valley.
const MOSS: &[&[u8]] = &[
    b".......aa...........",
    b"......agaa..........",
    b".....agbgggaa.......",
    b"....agbbfbbgga......",
    b"...agbfbbffbgga.....",
    b"...agbbbbffbbgga....",
    b"..agbeebbbbeebgga...",
    b"..aggccbbbbccbgga...",
    b".aggcccccbbccbgga...",
    b".aggcccccbbccbbgga..",
    b"agggcccccccbbbgga...",
    b"aggccaccccccbbgga...",
    b"agccaaaccccbbggaa...",
    b".aaa..aacccggaa.....",
    b"........aaaaa.......",
];
const WISP: &[&[u8]] = &[
    b".........a..........",
    b"........afa.........",
    b".......afgba........",
    b"......afgbcba.......",
    b"..a..afgbefgba..a...",
    b".abaafbfeeeeggaaaba.",
    b"abgagfbeeffebggagba.",
    b".abaagbeeffebgaaba..",
    b"..a..agbeefbga..a...",
    b"......agbcbga.......",
    b".......agcga........",
    b"........aga.........",
    b".........a..........",
];
const BAT: &[&[u8]] = &[
    b"a.....a.....a.....a.",
    b"ab...aba...aba...ba.",
    b"agb..agaaaaaga..bga.",
    b"acgbaaaggbggaaabgca.",
    b"accgggbbfbfbbgggcca.",
    b".acccgbbebebbgccca..",
    b"..aaaaagbbbgAAAAa...",
    b".......agcga........",
    b"......aacccaa.......",
    b".....aa.ccc.aa......",
    b"........a.a.........",
];

pub struct Stage<'a>(pub &'a mut [u8]);

impl Stage<'_> {
    pub fn block(&mut self, x: i32, y: i32, w: i32, h: i32, color: Color) {
        gfx::rect(self.0, WIDTH, HEIGHT, x, y, w, h, color);
    }

    pub fn veil(&mut self, x: i32, y: i32, w: i32, h: i32, color: Color, alpha: u8) {
        gfx::rect_blend(self.0, WIDTH, HEIGHT, x, y, w, h, color, alpha);
    }

    pub fn backdrop(&mut self, map: usize, camera: i32, frame: u32) {
        let (r, g, b) = [
            (42, 55, 38), (20, 51, 45), (27, 43, 66), (43, 34, 64),
            (56, 40, 38), (32, 40, 74), (61, 47, 36), (24, 54, 61),
        ]
            .get(map)
            .copied()
            .unwrap_or((30, 48, 53));
        for y in 0..HEIGHT as i32 {
            let light = (37 - (y - 60).abs() / 2).max(0) as u8;
            self.block(
                0,
                y,
                WIDTH as i32,
                1,
                [r + light / 2, g + light, b + light, 255],
            );
        }
        let ridge = match map {
            2 => [47, 67, 101, 255],
            3 => [63, 46, 89, 255],
            4 => [96, 80, 58, 255],
            5 => [72, 88, 136, 255],
            _ => [39, 75, 68, 255],
        };
        // Low, diffuse illumination behind the scenery leaves silhouettes legible.
        let gleam = match map {
            2 | 7 => [142, 202, 222, 255],
            3 | 5 => [184, 151, 236, 255],
            _ => [226, 184, 110, 255],
        };
        for band in 0..7 {
            let elevation = 25 + band * 5;
            let extent = 17 + band * 10;
            self.veil(148 - extent + camera / 8, elevation, extent * 2, 5, gleam, 15);
        }
        for col in 0..64 {
            let slope = (col * 7 % 23 - 11_i32).abs();
            let top = 51 + slope + (col * 3 % 13) / 2;
            self.veil(col * 4 - 8 + camera / 5, top, 4, 86 - top, ridge, 140);
        }
        for i in 0..14 {
            let x = i * 23 - 30 + camera / 3;
            let h = 35 + (i * 29 % 35);
            let dark = [r, g - 11, b - 7, 255];
            let rim = [r + 6, g - 2, b + 4, 255];
            match map {
                2 => {
                    self.block(x, 73 - i % 4, 16, 13 + i % 4, dark);
                    self.veil(x + 5, 79 + i % 6, 6, 1, [131, 187, 217, 255], 170);
                }
                3 => {
                    for step in 0..7 {
                        self.block(x + step, 32, (15 - step * 2).max(1), h / 2 + step * 3, dark);
                    }
                    self.block(x + 8, 63 + i % 9, 2, 9, rim);
                }
                4..=7 => {
                    let top = 40 + i * 7 % 29;
                    self.block(x, top + 7, 19 + i % 5, 79 - top, dark);
                    self.block(x - 2, top + 3, 23, 4, rim);
                    self.block(x + 3, top, 13, 3, dark);
                    self.veil(x + 5, top + 12, 2, 66 - top, gleam, 57);
                    self.veil(x + 12, top + 16, 3, 4, gleam, 96);
                }
                _ => {
                    self.block(x + 2, 85 - h, 8 + i % 4, h, dark);
                    self.block(x + 4, 86 - h, 2, h - 10, rim);
                    self.block(x - 7, 74 - h, 26, 9, dark);
                    self.block(x - 10, 83 - h, 32, 11, dark);
                    for cluster in 0..5 {
                        let branch = (i * 17 + cluster * 19) % 25;
                        let canopy = 76 - h + (cluster * 7 + i) % 15;
                        self.veil(x - 9 + branch, canopy, 6, 2, ridge, 116);
                        self.veil(x - 8 + branch, canopy - 1, 3, 1, gleam, 37);
                    }
                }
            }
            self.veil(0, 71 + i, 240, 1, [114, 173, 165, 255], 14 + (i * 3) as u8);
        }
        for y in 86..160 {
            let fade = (y - 86) as u8 / 3;
            self.block(0, y, 240, 1, [r - 8, g - fade, b - fade, 255]);
        }
        for i in 0..13 {
            let y = 91 + i * (i + 4) / 3;
            let x = (i * 47) % 150 + camera;
            self.veil(x, y, 61 + i * 3, 1, [100, 141, 135, 255], 75);
        }
        for i in 0..25 {
            let x = i * 47 % 245 + camera / 2;
            let y = 112 + i * 13 % 45;
            self.veil(x, y, 5 + (y - 112) / 6, 1, ridge, 185);
            self.veil(x + 3, y + 1, 2, 1, [126, 155, 149, 255], 70);
        }
        for i in 0..30 {
            let x = (i * 83 + 11) % 238 + camera / 3;
            let y = 94 + (i * 37 + 9) % 62;
            self.veil(x, y, 3 + i % 3, 1, gleam, 45);
            self.veil(x + 1, y - 1, 1, 1, gleam, 52);
        }
        for i in 0..32u32 {
            let x = ((i * 59 + frame / (4 + i % 5)) % 240) as i32 + camera / 2;
            let y = ((i * 37 + 31) % 98) as i32 + 17;
            let alpha = 42 + ((i * 23 + frame / 2) % 65) as u8;
            self.veil(x, y, 1, 1, [249, 217, 152, 255], alpha);
        }
    }

    pub fn floor_shadow(&mut self, x: i32, y: i32, width: i32) {
        self.veil(x + 2, y - 2, width - 4, 5, [7, 12, 24, 255], 125);
        self.veil(x, y, width, 2, [7, 12, 24, 255], 145);
    }

    pub fn boost_aura(&mut self, (x, y): Point, tier: u8, frame: u32) {
        let colors = [
            [255, 213, 125, 255],
            [255, 146, 98, 255],
            [223, 153, 255, 255],
        ];
        let tier = i32::from(tier.min(3));
        if tier == 0 {
            return;
        }
        let color = colors[tier as usize - 1];
        let radius = 10 + tier * 3;
        self.halo((x, y + 12), radius, color, 125, true);
        for i in 0..(tier * 6) {
            let age = (frame.wrapping_add(i as u32 * 11) % 38) as i32;
            let dx = i * 29 % (radius * 2) - radius;
            let alpha = (200 - age * 4) as u8;
            let py = y + 12 - age;
            self.veil(x + dx, py, 1 + i % 2, 2 + tier, color, alpha);
            if tier > 1 && i % 3 == 0 {
                self.veil(x + dx - 1, py + 1, 3, 1, [255, 238, 210, 255], alpha);
            }
        }
    }

    pub fn boost_impact(&mut self, pos: Point, tier: u8, age: i32) {
        let tier = i32::from(tier.min(3));
        if tier == 0 || age >= 23 {
            return;
        }
        let color = if tier == 3 {
            [225, 169, 255, 255]
        } else {
            [255, 188, 107, 255]
        };
        for wave in 0..tier {
            self.halo(
                pos,
                9 + age * 2 + wave * 5,
                color,
                (205 - age * 8 - wave * 18).max(0) as u8,
                wave % 2 == 0,
            );
        }
        self.sparks(pos, age, color);
    }

    pub fn monster(&mut self, x: i32, y: i32, kind: u8, frame: u32, flash: bool) {
        let (sprite, tone) = match kind {
            1 => (
                WISP,
                [
                    [23, 48, 69],
                    [50, 149, 191],
                    [30, 103, 152],
                    [190, 253, 255],
                    [109, 230, 245],
                    [69, 176, 218],
                ],
            ),
            2 => (
                BAT,
                [
                    [28, 22, 53],
                    [94, 65, 143],
                    [55, 39, 91],
                    [255, 200, 133],
                    [195, 132, 233],
                    [137, 91, 180],
                ],
            ),
            5 => (
                WISP,
                [[16, 40, 36], [37, 133, 112], [25, 89, 81], [250, 230, 165],
                    [137, 249, 197], [65, 199, 161]],
            ),
            _ => (
                MOSS,
                [
                    [21, 41, 40],
                    [68, 128, 86],
                    [45, 80, 63],
                    [252, 214, 119],
                    [139, 193, 112],
                    [94, 155, 90],
                ],
            ),
        };
        for (row, pixels) in sprite.iter().enumerate() {
            for (col, pixel) in pixels.iter().enumerate() {
                let palette = match pixel.to_ascii_lowercase() {
                    b'a' => 0,
                    b'b' => 1,
                    b'c' => 2,
                    b'e' => 3,
                    b'f' => 4,
                    b'g' => 5,
                    _ => continue,
                };
                let [r, g, b] = tone[palette];
                let flap = if kind == 2 && !(6..=12).contains(&col) && frame / 6 % 2 == 0 {
                    -3
                } else {
                    0
                };
                let color = if flash && palette != 0 {
                    [255, 229, 192, 255]
                } else {
                    [r, g, b, 255]
                };
                self.block(x + col as i32 * 2, y + row as i32 * 2 + flap, 2, 2, color);
            }
        }
    }

    pub fn halo(&mut self, (x, y): Point, radius: i32, color: Color, alpha: u8, diamond: bool) {
        for i in 0..24 {
            let angle = i as f32 * std::f32::consts::TAU / 24.0;
            let (sin, cos) = angle.sin_cos();
            let scale = if diamond {
                (sin.abs() + cos.abs()).recip()
            } else {
                1.0
            };
            self.veil(
                x + (cos * scale * radius as f32) as i32,
                y + (sin * scale * radius as f32) as i32,
                2,
                2,
                color,
                alpha,
            );
        }
    }

    pub fn sparks(&mut self, (x, y): Point, age: i32, color: Color) {
        for i in 0..15 {
            let dx = i * 13 % 15 - 7;
            let dy = i * 9 % 17 - 8;
            let reach = 4 + age * (2 + i % 4) / 5;
            let px = x + dx * reach / 5;
            let py = y + dy * reach / 6 + age * age / 72;
            self.veil(
                px,
                py,
                1 + i % 2,
                1 + i % 3,
                color,
                (244 - age * 8).clamp(0, 244) as u8,
            );
        }
    }

    pub fn slash(&mut self, (x, y): Point, age: i32, color: Color, heavy: bool) {
        if age < 13 {
            for i in -12..=12 {
                let dy = i * i / 18 - i / 2;
                let alpha = (225 - age * 14) as u8;
                self.veil(
                    x + i * if heavy { 2 } else { 1 },
                    y + dy - age / 2,
                    3,
                    if heavy { 4 } else { 2 },
                    color,
                    alpha,
                );
                self.veil(
                    x + i * if heavy { 2 } else { 1 },
                    y + dy - age / 2 + 1,
                    2,
                    1,
                    [255, 248, 226, 255],
                    alpha,
                );
            }
        }
        self.sparks((x, y), age, color);
    }
}

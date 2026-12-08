//! Original pixel silhouettes and effects for the battle stage.
use crate::{gfx, HEIGHT, WIDTH};

type Color = [u8; 4];
type Point = (i32, i32);

/// Efek pertarungan hanya berada di panggung, bukan di strip status atas.
const ARENA_TOP: i32 = 35;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum MonsterPose { Idle, Windup, Strike, Hit, Broken }

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn trainer_neutral_matches_original_and_actions_are_distinct() {
        let mut original = vec![0; WIDTH * HEIGHT * 4];
        gfx::trainer_scaled(&mut original, WIDTH, HEIGHT, 161, 48, gfx::Facing::Left, 3);
        let render = |pose| {
            let mut pixels = vec![0; WIDTH * HEIGHT * 4];
            Stage(&mut pixels).trainer_pose(161, 48, pose);
            pixels
        };
        assert_eq!(render(MonsterPose::Idle), original);
        for pose in [MonsterPose::Windup, MonsterPose::Strike, MonsterPose::Hit, MonsterPose::Broken] {
            assert_ne!(render(pose), original);
        }
    }

    #[test]
    fn monster_idle_articulates_tips_but_break_does_not_flutter() {
        for kind in [0, 1, 2, 4, 5] {
            let render = |frame, pose| {
                let mut pixels = vec![0; WIDTH * HEIGHT * 4];
                Stage(&mut pixels).monster_pose(166, 57, kind, frame, false, pose);
                pixels
            };
            assert_ne!(render(0, MonsterPose::Idle), render(9, MonsterPose::Idle), "kind {kind}");
            assert_eq!(render(0, MonsterPose::Broken), render(9, MonsterPose::Broken));
        }
    }

    #[test]
    fn monster_poses_change_silhouette_without_touching_hud() {
        for kind in [0, 1, 2, 4, 5] {
            let render = |pose| {
                let mut pixels = vec![0; WIDTH * HEIGHT * 4];
                Stage(&mut pixels).monster_pose(166, 57, kind, 0, false, pose);
                assert!(pixels[..WIDTH * 35 * 4].iter().all(|&v| v == 0));
                pixels
            };
            let idle = render(MonsterPose::Idle);
            let poses = [MonsterPose::Windup, MonsterPose::Strike, MonsterPose::Hit, MonsterPose::Broken];
            for (i, pose) in poses.iter().enumerate() {
                let pixels = render(*pose);
                assert_ne!(pixels, idle, "kind {kind} pose {i}");
                for other in &poses[..i] {
                    assert_ne!(pixels, render(*other));
                }
            }
        }
    }

    fn effect(name: &str, age: i32, reduced: bool) -> Vec<u8> {
        let mut pixels = vec![0; WIDTH * HEIGHT * 4];
        let mut stage = Stage(&mut pixels);
        match name {
            "light" => stage.impact((120, 80), age, [255, 219, 136, 255], false, reduced),
            "heavy" => stage.impact((120, 80), age, [255, 125, 71, 255], true, reduced),
            "heal" => stage.heal_bloom((120, 80), age, reduced),
            "break" => stage.break_burst((120, 80), age, reduced),
            "victory" => stage.victory((120, 80), age, reduced),
            _ => unreachable!(),
        }
        pixels
    }

    const EFFECTS: [&str; 5] = ["light", "heavy", "heal", "break", "victory"];

    #[test]
    fn battle_effects_are_visible_and_distinct() {
        let renders: Vec<_> = EFFECTS.iter().map(|name| effect(name, 6, false)).collect();
        for (name, pixels) in EFFECTS.iter().zip(&renders) {
            assert!(pixels.chunks_exact(4).any(|p| p[3] != 0), "{name} tidak menggambar apa pun");
        }
        for i in 0..renders.len() {
            for j in i + 1..renders.len() {
                assert_ne!(renders[i], renders[j], "{} dan {} harus berbeda", EFFECTS[i], EFFECTS[j]);
            }
        }
    }

    #[test]
    fn reduced_motion_freezes_every_battle_effect() {
        for name in EFFECTS {
            assert_eq!(
                effect(name, 2, true),
                effect(name, 14, true),
                "{name} harus diam saat reduced motion"
            );
            assert_ne!(
                effect(name, 2, false),
                effect(name, 14, false),
                "{name} harus beranimasi tanpa reduced motion"
            );
        }
    }

    #[test]
    fn battle_effects_never_paint_the_status_strip() {
        // Titik dekat batas atas memaksa setiap efek memotong dirinya sendiri.
        for name in EFFECTS {
            for reduced in [false, true] {
                let mut pixels = vec![0; WIDTH * HEIGHT * 4];
                let mut stage = Stage(&mut pixels);
                match name {
                    "light" => stage.impact((120, 37), 8, [255, 219, 136, 255], false, reduced),
                    "heavy" => stage.impact((120, 37), 8, [255, 125, 71, 255], true, reduced),
                    "heal" => stage.heal_bloom((120, 37), 8, reduced),
                    "break" => stage.break_burst((120, 37), 8, reduced),
                    "victory" => stage.victory((120, 37), 8, reduced),
                    _ => unreachable!(),
                }
                for y in 0..ARENA_TOP as usize {
                    assert!(
                        pixels[y * WIDTH * 4..(y + 1) * WIDTH * 4]
                            .chunks_exact(4)
                            .all(|p| p[3] == 0),
                        "{name} menutup strip status di baris {y} (reduced: {reduced})"
                    );
                }
            }
        }
    }

    fn arena(map: usize, camera: i32, frame: u32, reduced: bool) -> Vec<u8> {
        let mut pixels = vec![0; WIDTH * HEIGHT * 4];
        Stage(&mut pixels).backdrop(map, camera, frame, reduced);
        pixels
    }

    #[test]
    fn every_region_has_its_own_arena() {
        let maps = crate::world::MAPS.len();
        let renders: Vec<Vec<u8>> = (0..maps).map(|map| arena(map, 0, 0, false)).collect();
        for (map, pixels) in renders.iter().enumerate() {
            assert!(pixels.chunks_exact(4).any(|p| p[3] != 0), "wilayah {map} kosong");
            for other in 0..map {
                assert_ne!(pixels, &renders[other], "wilayah {map} dan {other} tampil sama");
            }
        }
    }

    #[test]
    fn arena_art_never_paints_the_status_strip() {
        let strip = WIDTH * ARENA_TOP as usize * 4;
        for map in 0..crate::world::MAPS.len() {
            let mut sky = vec![0; WIDTH * HEIGHT * 4];
            Stage(&mut sky).sky(map);
            let full = arena(map, 7, 13, false);
            assert_eq!(full[..strip], sky[..strip], "wilayah {map} menutup strip status");
            assert_ne!(full[strip..], sky[strip..], "wilayah {map} tidak menggambar arena");
        }
    }

    #[test]
    fn reduced_motion_freezes_the_arena() {
        for map in 0..crate::world::MAPS.len() {
            assert_eq!(
                arena(map, 12, 40, true),
                arena(map, 0, 0, true),
                "wilayah {map} masih bergerak saat reduced motion"
            );
            assert_ne!(
                arena(map, 0, 0, false),
                arena(map, 12, 0, false),
                "wilayah {map} kehilangan parallax kamera"
            );
            assert_ne!(
                arena(map, 0, 0, false),
                arena(map, 0, 9, false),
                "wilayah {map} kehilangan kilau bergerak"
            );
        }
    }
}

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

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Region {
    Village,
    Forest,
    Lake,
    Cave,
    Ruins,
    Tower,
    Market,
    Harbor,
}

impl Region {
    /// Peta indeks mengikuti urutan `world::MAPS`; peta baru jatuh ke hutan
    /// sampai cabangnya ditambahkan di sini dan di `palette`.
    fn of(map: usize) -> Self {
        match map {
            0 => Self::Village,
            2 => Self::Lake,
            3 => Self::Cave,
            4 => Self::Ruins,
            5 => Self::Tower,
            6 => Self::Market,
            7 => Self::Harbor,
            _ => Self::Forest,
        }
    }

    /// Warna dasar langit, warna siluet, dan kilau khas tiap wilayah.
    /// Ambil dari palet peta yang sudah ada agar arena senada dengan dunia.
    fn palette(self) -> ((u8, u8, u8), Color, Color) {
        match self {
            Self::Village => ((46, 52, 38), [74, 88, 52, 255], [238, 204, 138, 255]),
            Self::Forest => ((20, 51, 45), [39, 75, 68, 255], [176, 222, 150, 255]),
            Self::Lake => ((27, 43, 66), [47, 67, 101, 255], [142, 202, 222, 255]),
            Self::Cave => ((43, 34, 64), [63, 46, 89, 255], [184, 151, 236, 255]),
            Self::Ruins => ((56, 40, 38), [96, 80, 58, 255], [226, 184, 110, 255]),
            Self::Tower => ((32, 40, 74), [72, 88, 136, 255], [184, 151, 236, 255]),
            Self::Market => ((61, 47, 36), [110, 82, 54, 255], [246, 196, 120, 255]),
            Self::Harbor => ((24, 54, 61), [52, 92, 104, 255], [158, 220, 232, 255]),
        }
    }
}

pub struct Stage<'a>(pub &'a mut [u8]);

impl Stage<'_> {
    pub fn block(&mut self, x: i32, y: i32, w: i32, h: i32, color: Color) {
        gfx::rect(self.0, WIDTH, HEIGHT, x, y, w, h, color);
    }

    pub fn veil(&mut self, x: i32, y: i32, w: i32, h: i32, color: Color, alpha: u8) {
        gfx::rect_blend(self.0, WIDTH, HEIGHT, x, y, w, h, color, alpha);
    }

    /// Efek pertarungan hanya berada di panggung, bukan di strip status atas.
    const ARENA_TOP: i32 = 35;

    /// Campur warna tetapi potong semua piksel di atas arena.
    fn arena_veil(&mut self, x: i32, y: i32, w: i32, h: i32, color: Color, alpha: u8) {
        let top = y.max(ARENA_TOP);
        let bottom = (y + h).min(HEIGHT as i32);
        if bottom <= top || w <= 0 || alpha == 0 {
            return;
        }
        self.veil(x, top, w, bottom - top, color, alpha);
    }

    /// Kilau kecil berbentuk salib: inti ditambah sayap horizontal dan vertikal.
    fn glint(&mut self, (x, y): Point, color: Color, alpha: u8, size: i32) {
        self.arena_veil(x, y, size, size, color, alpha);
        self.arena_veil(x - 1, y + size / 2, size + 2, 1, color, alpha);
        self.arena_veil(x + size / 2, y - 1, 1, size + 2, color, alpha);
    }

    fn ring(&mut self, (x, y): Point, radius: i32, color: Color, alpha: u8, diamond: bool, clip: bool) {
        for i in 0..24 {
            let angle = i as f32 * std::f32::consts::TAU / 24.0;
            let (sin, cos) = angle.sin_cos();
            let scale = if diamond {
                (sin.abs() + cos.abs()).recip()
            } else {
                1.0
            };
            let px = x + (cos * scale * radius as f32) as i32;
            let py = y + (sin * scale * radius as f32) as i32;
            if clip {
                self.arena_veil(px, py, 2, 2, color, alpha);
            } else {
                self.veil(px, py, 2, 2, color, alpha);
            }
        }
    }

    fn arena_halo(&mut self, pos: Point, radius: i32, color: Color, alpha: u8, diamond: bool) {
        self.ring(pos, radius, color, alpha, diamond, true);
    }

    /// Langit bergradasi saja; dipakai juga oleh uji untuk memastikan
    /// dekorasi arena tidak menyentuh strip status di atas.
    fn sky(&mut self, map: usize) {
        let (r, g, b) = Region::of(map).palette().0;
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
    }

    pub fn backdrop(&mut self, map: usize, camera: i32, frame: u32, reduced: bool) {
        let region = Region::of(map);
        let ((r, g, b), ridge, gleam) = region.palette();
        self.sky(map);
        // Reduced motion: arena diam, tanpa parallax dan tanpa kilau yang bergeser.
        let (camera, frame) = if reduced { (0, 0) } else { (camera, frame) };
        let dark = [r.saturating_sub(11), g.saturating_sub(11), b.saturating_sub(7), 255];
        let rim = [r.saturating_add(6), g.saturating_sub(2), b.saturating_add(4), 255];
        // Low, diffuse illumination behind the scenery leaves silhouettes legible.
        for band in 0..7 {
            let elevation = ARENA_TOP + 2 + band * 5;
            let extent = 17 + band * 10;
            self.arena_veil(148 - extent + camera / 8, elevation, extent * 2, 5, gleam, 15);
        }
        for col in 0..64 {
            let slope = (col * 7 % 23 - 11_i32).abs();
            let top = 51 + slope + (col * 3 % 13) / 2;
            self.arena_veil(col * 4 - 8 + camera / 5, top, 4, 86 - top, ridge, 140);
        }
        for i in 0..14 {
            let x = i * 23 - 30 + camera / 3;
            let h = 35 + (i * 29 % 35);
            // Siluet tengah: satu bentuk khas per wilayah, semuanya dipotong di ARENA_TOP.
            match region {
                Region::Village => {
                    let roof = 60 - i % 6;
                    self.arena_veil(x + 2, roof + 8, 15 + i % 4, 84 - roof, dark, 150);
                    for step in 0..5 {
                        self.arena_veil(x + 4 + step * 2, roof + step, 12 - step * 2, 2, ridge, 120);
                    }
                    self.arena_veil(x + 12, roof - 3, 2, 5, dark, 190);
                    self.arena_veil(x + 11, roof - 7 - i % 3, 4, 1, gleam, 34);
                    // Jendela hangat dan pagar halaman.
                    self.arena_veil(x + 6, roof + 14, 3, 3, gleam, 120);
                    self.arena_veil(x + 9, roof + 14, 3, 3, gleam, 90);
                    self.arena_veil(x - 5, 82, 28, 1, ridge, 85);
                    for post in 0..4 {
                        self.arena_veil(x - 4 + post * 7, 80, 1, 3, ridge, 100);
                    }
                }
                Region::Forest => {
                    self.arena_veil(x + 2, 85 - h, 8 + i % 4, h, dark, 140);
                    self.arena_veil(x + 4, 86 - h, 2, h - 10, rim, 140);
                    self.arena_veil(x - 7, 74 - h, 26, 9, dark, 140);
                    self.arena_veil(x - 10, 83 - h, 32, 11, dark, 140);
                    for cluster in 0..5 {
                        let branch = (i * 17 + cluster * 19) % 25;
                        let canopy = 76 - h + (cluster * 7 + i) % 15;
                        self.arena_veil(x - 9 + branch, canopy, 6, 2, ridge, 116);
                        self.arena_veil(x - 8 + branch, canopy - 1, 3, 1, gleam, 37);
                    }
                }
                Region::Lake => {
                    self.arena_veil(x, 73 - i % 4, 16, 13 + i % 4, dark, 145);
                    self.arena_veil(x + 5, 79 + i % 6, 6, 1, [131, 187, 217, 255], 170);
                    for reed in 0..3 {
                        let reed_h = 5 + (i + reed) % 8;
                        self.arena_veil(x + 1 + reed * 4, 84 - reed_h, 1, reed_h, ridge, 140);
                    }
                }
                Region::Cave => {
                    // Stalaktit menggantung tepat di bawah strip status.
                    for step in 0..6 {
                        self.arena_veil(
                            x + 3 + step,
                            ARENA_TOP + i % 4,
                            (7 - step).max(1),
                            5 + step * 4,
                            dark,
                            120,
                        );
                    }
                    self.arena_veil(x + 2, 66 + i % 8, 5 + i % 3, 20, ridge, 145);
                    self.arena_veil(x + 3, 70 + i % 7, 2, 5, gleam, 105);
                    self.arena_veil(x + 6, 74 + i % 5, 1, 8, gleam, 70);
                }
                Region::Ruins => {
                    let top = 42 + i * 7 % 25;
                    self.arena_veil(x, top + 7, 19 + i % 5, 79 - top, dark, 140);
                    self.arena_veil(x - 2, top + 3, 23, 4, ridge, 130);
                    self.arena_veil(x + 3, top, 13, 3, dark, 140);
                    self.arena_veil(x + 5, top + 12, 2, 66 - top, gleam, 57);
                    self.arena_veil(x + 12, top + 16, 3, 4, gleam, 96);
                    if i % 3 == 0 {
                        // Lengkungan rubuh yang menyambung dua pilar.
                        self.arena_veil(x - 7, top + 1, 34, 3, ridge, 95);
                    }
                }
                Region::Tower => {
                    let top = 38 + i * 5 % 22;
                    let wide = 6 + i % 4;
                    for step in 0..6 {
                        self.arena_veil(x + 6 + step, top + step * 3, (wide - step).max(1), 4, ridge, 120);
                    }
                    self.arena_veil(x + 7, top + 18, 4, 68 - top, dark, 150);
                    self.arena_veil(x + 8, top + 24, 1, 9, gleam, 150);
                    self.arena_veil(x + 9, top + 8, 2, 2, gleam, 120);
                }
                Region::Market => {
                    let top = 54 + i % 7;
                    // Lapak beratap kain bergaris.
                    for stripe in 0..5 {
                        let cloth = if stripe % 2 == 0 { ridge } else { gleam };
                        self.arena_veil(x + stripe * 4, top, 4, 3, cloth, 105);
                    }
                    self.arena_veil(x + 2, top + 3, 18, 6, dark, 150);
                    self.arena_veil(x + 4, top + 9, 14, 22, dark, 120);
                    self.arena_veil(x + 8, top + 11, 2, 2, gleam, 150);
                    self.arena_veil(x - 2, 80, 5, 5, dark, 160);
                    self.arena_veil(x + 17, 78, 4, 7, dark, 150);
                }
                Region::Harbor => {
                    let mast = 36 + i % 12;
                    self.arena_veil(x + 8, mast, 1, 78 - mast, dark, 170);
                    for row in 0..8 {
                        self.arena_veil(x + 9, mast + 3 + row * 3, 6 - row / 3, 2, ridge, 80);
                    }
                    self.arena_veil(x + 7, mast + 2, 9, 1, dark, 150);
                    self.arena_veil(x - 4, 76 + i % 3, 24, 1, gleam, 55);
                    self.arena_veil(x + 2, 80 + i % 4, 16, 1, ridge, 90);
                }
            }
            self.arena_veil(0, 71 + i, 240, 1, [114, 173, 165, 255], (14 + (i * 3) as u8).min(120));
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
        // Detail lantai mengikuti wilayah: batu jalan, ilalang, riak, kristal,
        // puing, rune, peti, atau papan dermaga.
        for i in 0..25 {
            let x = i * 47 % 245 + camera / 2;
            let y = 112 + i * 13 % 45;
            match region {
                Region::Village => self.veil(x, y, 5 + (y - 112) / 6, 1, ridge, 110),
                Region::Forest => {
                    self.veil(x, y, 5 + (y - 112) / 6, 1, ridge, 185);
                    self.veil(x + 3, y + 1, 2, 1, [126, 155, 149, 255], 70);
                }
                Region::Lake => self.veil(x, y, 9, 1, gleam, 38),
                Region::Cave => {
                    self.veil(x, y, 2, 3, gleam, 85);
                    self.veil(x + 1, y - 1, 1, 5, gleam, 55);
                }
                Region::Ruins => self.veil(x, y, 4, 2, ridge, 105),
                Region::Tower => {
                    self.veil(x, y, 3, 1, gleam, 90);
                    self.veil(x + 1, y - 2, 1, 5, gleam, 65);
                }
                Region::Market => self.veil(x, y, 4, 3, ridge, 125),
                Region::Harbor => self.veil(x, y, 8, 1, ridge, 115),
            }
        }
        for i in 0..30 {
            let x = (i * 83 + 11) % 238 + camera / 3;
            let y = 94 + (i * 37 + 9) % 62;
            self.veil(x, y, 3 + i % 3, 1, gleam, 45);
            self.veil(x + 1, y - 1, 1, 1, gleam, 52);
        }
        // Debu kilau bergeser pelan; frame dan kamera sudah dibekukan saat reduced motion.
        let spark = [
            gleam[0].saturating_add(28),
            gleam[1].saturating_add(28),
            gleam[2].saturating_add(28),
            255,
        ];
        for i in 0..32u32 {
            let x = ((i * 59 + frame / (4 + i % 5)) % 240) as i32 + camera / 2;
            let y = ((i * 37 + 31) % 98) as i32 + 17;
            let alpha = 42 + ((i * 23 + frame / 2) % 65) as u8;
            self.arena_veil(x, y, 1, 1, spark, alpha);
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


    pub fn trainer_pose(&mut self, x: i32, y: i32, pose: MonsterPose) {
        if pose == MonsterPose::Idle {
            gfx::trainer_scaled(self.0, WIDTH, HEIGHT, x, y, gfx::Facing::Left, 3);
            return;
        }
        // Keep the original trainer palette and 3x pixels; articulate torso around boots.
        // Aset 32px: sampel grid genap agar siluet 16px lama tetap sama.
        for row in 0..16 {
            for col in 0..16 {
                let pixel = crate::assets::TRAINER[2][row * 2 * 32 + col * 2];
                if pixel >> 24 == 0 { continue; }
                let color = [(pixel >> 16) as u8, (pixel >> 8) as u8, pixel as u8, 255];
                let row = row as i32;
                let top = (12 - row).max(0);
                let (dx, dy) = match pose {
                    MonsterPose::Windup => (top / 3, 2),
                    MonsterPose::Strike => (-top / 2, 0),
                    MonsterPose::Hit => (top / 2, 1),
                    MonsterPose::Broken => (top / 3, top / 2),
                    MonsterPose::Idle => (0, 0),
                };
                self.block(x + col as i32 * 3 + dx, y + row * 3 + if row < 12 { dy } else { 0 }, 3, 3, color);
            }
        }
    }

    pub fn monster_pose(&mut self, x: i32, y: i32, kind: u8, frame: u32, flash: bool, pose: MonsterPose) {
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
            crate::world::SIDE_QUEST_BOSS_KIND => (
                WISP,
                [[42, 30, 12], [138, 96, 24], [92, 62, 16], [255, 246, 200],
                    [245, 204, 96], [190, 142, 42]],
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
                // Articulate around the ground line, rather than bouncing the entire body.
                // Flying enemies fold their outer wings/flames; moss braces and leans.
                let outer = !(6..=12).contains(&col);
                let flap = if kind == 2 && outer {
                    match pose {
                        MonsterPose::Idle => if frame / 9 % 2 == 0 { -2 } else { 2 },
                        MonsterPose::Windup => -5,
                        MonsterPose::Strike => 4,
                        MonsterPose::Hit | MonsterPose::Broken => 6,
                    }
                } else if pose == MonsterPose::Idle && row < 4 && frame / 9 % 2 != 0 {
                    // Small crest/flame bend; lower body and ground contact stay still.
                    -1
                } else { 0 };
                let row = row as i32;
                let col = col as i32;
                let height = sprite.len() as i32 * 2;
                let (dx, py) = match pose {
                    MonsterPose::Idle => (0, row * 2),
                    MonsterPose::Windup => ((height - row * 2) / 7, 3 + row * (height - 3) / sprite.len() as i32),
                    MonsterPose::Strike => (-(height - row * 2) / 4, row * 2),
                    MonsterPose::Hit => ((height - row * 2) / 3, 2 + row * 2),
                    MonsterPose::Broken => ((col - 10) / 3, height / 3 + row * 4 / 3),
                };
                let color = if flash && palette != 0 {
                    [255, 229, 192, 255]
                } else {
                    [r, g, b, 255]
                };
                let color = if pose == MonsterPose::Broken && palette != 0 {
                    let gray = (u16::from(r) + u16::from(g) + u16::from(b)) / 3;
                    [((u16::from(r) + gray) / 2) as u8, ((u16::from(g) + gray) / 2) as u8, ((u16::from(b) + gray) / 2) as u8, 255]
                } else { color };
                self.block(x + col * 2 + dx, y + py + flap, 2, 2, color);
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

    /// Benturan senjata: inti terang dengan delapan duri yang memanjang.
    /// Serangan berat memakai duri lebih panjang dan cincin kedua.
    pub fn impact(&mut self, pos: Point, age: i32, color: Color, heavy: bool, reduced: bool) {
        let (x, y) = pos;
        let life = if heavy { 22 } else { 18 };
        if !reduced && !(0..life).contains(&age) {
            return;
        }
        let fade = if reduced {
            220
        } else {
            (235 - age * 10).clamp(0, 235) as u8
        };
        if fade == 0 {
            return;
        }
        let core = if heavy { 5 } else { 4 };
        self.glint((x, y), [255, 250, 232, 255], fade, core);
        let reach = if reduced {
            if heavy { 13 } else { 9 }
        } else {
            (if heavy { 5 } else { 4 }) + age * (if heavy { 3 } else { 2 }) / 3
        };
        for i in 0..8 {
            let angle = i as f32 * std::f32::consts::TAU / 8.0;
            let (sin, cos) = angle.sin_cos();
            let px = x + (cos * reach as f32) as i32;
            let py = y + (sin * reach as f32) as i32;
            self.arena_veil(
                px,
                py,
                if heavy { 2 } else { 1 },
                if heavy { 3 } else { 2 },
                color,
                fade,
            );
        }
        if heavy {
            let radius = if reduced { 16 } else { 10 + age };
            let alpha = if reduced { 140 } else { (190 - age * 6).max(0) as u8 };
            self.arena_halo((x, y), radius, color, alpha, true);
        }
    }

    /// Pemulihan: cincin hijau lembut dengan butir cahaya yang naik.
    pub fn heal_bloom(&mut self, (x, y): Point, age: i32, reduced: bool) {
        let color = [126, 255, 177, 255];
        let pale = [222, 255, 226, 255];
        if reduced {
            self.arena_halo((x, y + 6), 13, color, 120, false);
            self.arena_halo((x, y + 6), 18, color, 60, true);
            for (dx, dy) in [(-8, 2), (8, 3), (-3, -7), (4, -6), (0, 9)] {
                self.glint((x + dx, y + dy), pale, 200, 2);
            }
            return;
        }
        if !(0..26).contains(&age) {
            return;
        }
        let fade = (240 - age * 8).clamp(0, 240) as u8;
        self.arena_halo((x, y + 10 - age / 2), 11 + age / 3, color, fade, false);
        for i in 0..7 {
            let dx = i * 13 % 17 - 8;
            let rise = (age * (1 + i % 3) / 2 + i * 5) % 30;
            let alpha = (220 - rise * 6).clamp(0, 220) as u8;
            if alpha > 0 {
                self.glint(
                    (x + dx, y + 11 - rise),
                    if i % 2 == 0 { pale } else { color },
                    alpha,
                    2,
                );
            }
        }
    }

    /// Break: pecahan kristal memancar keluar dari siluet musuh.
    pub fn break_burst(&mut self, (x, y): Point, age: i32, reduced: bool) {
        let gold = [255, 219, 136, 255];
        let violet = [206, 164, 255, 255];
        if !reduced && !(0..36).contains(&age) {
            return;
        }
        let radius = if reduced { 38 } else { 34 + age / 2 };
        let fade = if reduced {
            210
        } else {
            (230 - age * 5).clamp(0, 230) as u8
        };
        for i in 0..12 {
            let angle = i as f32 * std::f32::consts::TAU / 12.0;
            let (sin, cos) = angle.sin_cos();
            let px = x + (cos * radius as f32) as i32;
            let py = y + (sin * radius as f32) as i32;
            let color = if i % 3 == 0 { violet } else { gold };
            self.arena_veil(px, py, 2, 3, color, fade);
            self.arena_veil(
                px + cos.signum() as i32,
                py + sin.signum() as i32,
                1,
                2,
                color,
                fade / 2,
            );
        }
        let ring_radius = if reduced { 30 } else { 30 + age / 3 };
        let ring_alpha = if reduced {
            90
        } else {
            (150 - age * 4).max(0) as u8
        };
        self.arena_halo((x, y), ring_radius, violet, ring_alpha, true);
    }

    /// Kemenangan: cincin keemasan yang melebar dengan pancaran cahaya.
    pub fn victory(&mut self, (x, y): Point, age: i32, reduced: bool) {
        let gold = [255, 226, 150, 255];
        let warm = [255, 190, 96, 255];
        let pale = [255, 250, 224, 255];
        if !reduced && !(0..42).contains(&age) {
            return;
        }
        let radius = if reduced { 36 } else { 28 + age / 2 };
        let inner_alpha = if reduced {
            150
        } else {
            (170 - age * 3).max(0) as u8
        };
        self.arena_halo((x, y), radius, gold, inner_alpha, true);
        let mid_alpha = if reduced {
            140
        } else {
            (220 - age * 4).clamp(0, 220) as u8
        };
        self.arena_halo((x, y), radius / 2 + 6, warm, mid_alpha, false);
        for i in 0..16 {
            let angle = i as f32 * std::f32::consts::TAU / 16.0;
            let (sin, cos) = angle.sin_cos();
            let inner = radius + 6;
            let length = if reduced { 8 } else { 6 + age / 2 };
            for step in 0..length {
                let r = inner + step;
                let px = x + (cos * r as f32) as i32;
                let py = y + (sin * r as f32) as i32;
                let alpha = if reduced {
                    120
                } else {
                    (180 - age * 3 - step * 8).clamp(0, 180) as u8
                };
                if alpha > 0 {
                    self.arena_veil(px, py, 1, 2, if i % 2 == 0 { gold } else { warm }, alpha);
                }
            }
        }
        for (i, (dx, dy)) in [(-31, -18), (27, -22), (-24, 26), (33, 20), (0, -34)]
            .iter()
            .enumerate()
        {
            let twinkle = if reduced {
                160
            } else {
                (180 + i as i32 * 12 - age * 6).clamp(0, 220) as u8
            };
            if twinkle > 0 {
                self.glint((x + dx, y + dy), pale, twinkle, 2);
            }
        }
    }
}

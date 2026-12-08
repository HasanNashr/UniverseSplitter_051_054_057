//! Efek lingkungan dari paket aset: air beranimasi, rumput bergoyang,
//! lentera berkedip, kilau kristal, dan daun jatuh.
//!
//! Semua efek hanya hidup di runtime (SCALE 2). Tes piksel lama berjalan pada
//! SCALE 1, jadi `draw_pack_effects` tidak menulis apa pun di sana. Logika
//! murni (pemilihan petak, indeks frame, posisi partikel) dipisah dari
//! penggambaran supaya bisa dites langsung tanpa bergantung pada piksel.

use crate::assets_pack::{FX_CRYSTAL, FX_GRASS, FX_LAMP, FX_LEAF, FX_WATER};
use crate::gfx;
use crate::world::{MapDef, MAPS};
use crate::{GameEngine, HEIGHT, WIDTH};

// Indeks peta mengikuti urutan MAPS di world.rs.
/// Hutan Titik: tempat daun jatuh.
const FOREST_MAP: usize = 1;
/// Gua Proyeksi: tempat bunga berkilau seperti kristal.
const CAVE_MAP: usize = 3;
/// Peta kota: Kampung Vektor, Pasar Titik, Pelabuhan Titik.
const TOWN_MAPS: [usize; 3] = [0, 6, 7];
/// Jumlah partikel daun yang melayang di Hutan.
const LEAF_COUNT: u32 = 5;

/// Jenis efek untuk satu petak.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum FxKind {
    Water,
    Grass,
    Crystal,
    Lamp,
}

/// Indeks frame animasi pada `fps` dari penghitung 60 fps.
fn anim_index(frame: u32, fps: u32, len: usize) -> usize {
    ((frame as u64 * fps as u64 / 60) % len as u64) as usize
}

/// Air: 8 fps, jadi tiap langkah berlangsung 7-8 frame pada 60 fps.
fn water_frame(frame: u32) -> usize {
    anim_index(frame, 8, FX_WATER.len())
}

/// Rumput tinggi: frame bergiliran dengan ayunan 1 px pada fase ganjil.
/// Fase diturunkan dari posisi petak supaya rumpun tidak bergoyang serempak.
fn grass_sway(frame: u32, tx: usize, ty: usize) -> (usize, i32) {
    let phase = (tx as u32 * 31 + ty as u32 * 17) as usize;
    let idx = (anim_index(frame, 6, FX_GRASS.len()) + phase) % FX_GRASS.len();
    (idx, (idx % 2) as i32)
}

/// Kilau kristal: berdenyut pelan.
fn crystal_frame(frame: u32) -> usize {
    anim_index(frame, 5, FX_CRYSTAL.len())
}

fn is_town(map: usize) -> bool {
    TOWN_MAPS.contains(&map)
}

/// Petak bersebelahan (4 arah) dengan dinding/pohon.
fn next_to_wall(map: &MapDef, tx: usize, ty: usize) -> bool {
    let (x, y) = (tx as i32, ty as i32);
    map.tile(x - 1, y) == 1
        || map.tile(x + 1, y) == 1
        || map.tile(x, y - 1) == 1
        || map.tile(x, y + 1) == 1
}

/// Efek untuk satu petak, murni dari indeks tile semantik (bukan warna).
fn tile_effect(map_idx: usize, map: &MapDef, tx: usize, ty: usize) -> Option<FxKind> {
    match map.grid[ty][tx] {
        // 6 air: overlay air beranimasi di peta mana pun.
        6 => Some(FxKind::Water),
        // 4 rumput tinggi: rumpun bergoyang.
        4 => Some(FxKind::Grass),
        // 7 bunga: hanya berkilau di Gua.
        7 if map_idx == CAVE_MAP => Some(FxKind::Crystal),
        // 5 jalan tanah: lentera hanya di kota dan hanya di dekat dinding.
        5 if is_town(map_idx) && next_to_wall(map, tx, ty) => Some(FxKind::Lamp),
        _ => None,
    }
}

/// Lentera menyala singkat dan jarang: 9 frame dari siklus 113.
/// Fase diturunkan dari posisi, jadi tiap tiang berkedip sendiri-sendiri
/// tetapi hasilnya selalu sama untuk posisi dan frame yang sama.
fn lamp_lit(frame: u32, tx: usize, ty: usize) -> bool {
    let seed = tx as u32 * 73 + ty as u32 * 151;
    (frame.wrapping_add(seed) % 113) < 9
}

/// Frame kedip lentera; tiap tiang memakai fase berbeda.
fn lamp_frame(frame: u32, tx: usize, ty: usize) -> usize {
    let seed = (tx as u32 + ty as u32) * 3;
    anim_index(frame.wrapping_add(seed), 4, FX_LAMP.len())
}

/// Posisi partikel daun ke-`i` relatif jendela kamera (koordinat logis).
/// Selalu di dalam layar dengan margin 1 px: x 0..=WIDTH-17, y 0..=HEIGHT-17.
fn leaf_offset(i: u32, frame: u32) -> (i32, i32) {
    let span_x = (WIDTH - 17) as u32;
    let span_y = (HEIGHT - 17) as u32;
    let seed = i * 61 + 7;
    // Jatuh pelan (2 frame per piksel) lalu berulang dari atas.
    let y = (frame / 2 + seed * 5) % (span_y + 1);
    // Goyang kiri-kanan saat melayang.
    let sway = ((frame / 7 + seed) % 13) as i32 - 6;
    let base = (seed * 37) % span_x;
    let x = (base as i32 + sway).clamp(0, span_x as i32);
    (x, y as i32)
}

/// Frame kepak daun; tiap partikel bergeser fase.
fn leaf_frame(i: u32, frame: u32) -> usize {
    anim_index(frame + i * 9, 6, FX_LEAF.len())
}

impl GameEngine {
    /// Gambar efek lingkungan paket ke lapisan dunia.
    pub(crate) fn draw_pack_effects(&mut self) {
        // Tes piksel lama berjalan pada SCALE 1; efek hanya untuk runtime.
        if crate::SCALE <= 1 {
            return;
        }
        self.blit_pack_effects();
    }

    /// Inti penggambaran tanpa gate skala: tes memanggilnya langsung untuk
    /// memeriksa penempatan, batas jendela kamera, dan determinisme.
    fn blit_pack_effects(&mut self) {
        // Fase animasi dibekukan saat pengguna meminta gerak berkurang.
        let f = self.anim_frame();
        let map_idx = self.map_idx;
        let map = &MAPS[map_idx];
        let (tx0, ty0, tx1, ty1) = Self::visible_tile_range(map, self.cam_x, self.cam_y);
        for ty in ty0..ty1 {
            for tx in tx0..tx1 {
                // Sprite 16x16 (plus ayunan 1 px) harus utuh di jendela kamera.
                if !Self::cell_in_view(tx, ty, self.cam_x, self.cam_y, 1) {
                    continue;
                }
                let Some(kind) = tile_effect(map_idx, map, tx, ty) else {
                    continue;
                };
                let (px, py) = (tx as i32 * 16, ty as i32 * 16);
                let (frame, dx): (&[u32; 1024], i32) = match kind {
                    FxKind::Water => (&FX_WATER[water_frame(f)], 0),
                    FxKind::Grass => {
                        let (idx, dx) = grass_sway(f, tx, ty);
                        (&FX_GRASS[idx], dx)
                    }
                    FxKind::Crystal => (&FX_CRYSTAL[crystal_frame(f)], 0),
                    FxKind::Lamp => {
                        if !lamp_lit(f, tx, ty) {
                            continue;
                        }
                        (&FX_LAMP[lamp_frame(f, tx, ty)], 0)
                    }
                };
                gfx::sprite(
                    &mut self.world_buf,
                    self.world_stride,
                    self.world_height,
                    px + dx,
                    py,
                    frame,
                );
            }
        }

        // Daun jatuh hanya di Hutan: partikel layar, selalu di dalam jendela.
        if map_idx == FOREST_MAP {
            let ox = self.cam_x.ceil() as i32;
            let oy = self.cam_y.ceil() as i32;
            for i in 0..LEAF_COUNT {
                let (dx, dy) = leaf_offset(i, f);
                gfx::sprite(
                    &mut self.world_buf,
                    self.world_stride,
                    self.world_height,
                    ox + dx,
                    oy + dy,
                    &FX_LEAF[leaf_frame(i, f)],
                );
            }
        }
    }

    /// Apakah sel petak (plus `margin` px di kanan/bawah) utuh di jendela kamera?
    fn cell_in_view(tx: usize, ty: usize, cam_x: f32, cam_y: f32, margin: i32) -> bool {
        let x = tx as f32 * 16.0;
        let y = ty as f32 * 16.0;
        x >= cam_x
            && y >= cam_y
            && x + 16.0 + margin as f32 <= cam_x + WIDTH as f32
            && y + 16.0 + margin as f32 <= cam_y + HEIGHT as f32
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::BTreeSet;

    /// Petak pertama yang memenuhi predikat, atau panic dengan pesan jelas.
    fn find_tile(map_idx: usize, pred: impl Fn(&MapDef, usize, usize) -> bool) -> (usize, usize) {
        let map = &MAPS[map_idx];
        for ty in 0..map.h {
            for tx in 0..map.w {
                if pred(map, tx, ty) {
                    return (tx, ty);
                }
            }
        }
        panic!("peta {map_idx} tidak punya petak yang dicari");
    }

    /// Kamera yang menengahkan petak target, dibatasi ukuran peta.
    fn centered_camera(map_idx: usize, tx: usize, ty: usize) -> (f32, f32) {
        let max_x = MAPS[map_idx].px_w().saturating_sub(WIDTH) as f32;
        let max_y = MAPS[map_idx].px_h().saturating_sub(HEIGHT) as f32;
        let cx = tx as f32 * 16.0 - WIDTH as f32 / 2.0 + 8.0;
        let cy = ty as f32 * 16.0 - HEIGHT as f32 / 2.0 + 8.0;
        (cx.clamp(0.0, max_x), cy.clamp(0.0, max_y))
    }

    /// Gambar efek ke world_buf kosong; hitung piksel tertulis dan pastikan
    /// semuanya berada di dalam jendela kamera.
    fn draw_and_check(map_idx: usize, cam: (f32, f32), frame: u32) -> usize {
        let mut engine = GameEngine::new(0.0, 0.0);
        engine.load_map(map_idx, MAPS[map_idx].spawn);
        engine.cam_x = cam.0;
        engine.cam_y = cam.1;
        engine.frame = frame;
        engine.world_buf.fill(0);
        engine.blit_pack_effects();

        let (stride, height) = (engine.world_stride, engine.world_height);
        let mut written = 0usize;
        for y in 0..height {
            for x in 0..stride {
                let i = (y * stride + x) * 4;
                if engine.world_buf[i..i + 4].iter().all(|&v| v == 0) {
                    continue;
                }
                written += 1;
                let (fx, fy) = (x as f32, y as f32);
                assert!(
                    fx >= cam.0 && fx < cam.0 + WIDTH as f32,
                    "map {map_idx}: piksel x={x} di luar jendela kamera"
                );
                assert!(
                    fy >= cam.1 && fy < cam.1 + HEIGHT as f32,
                    "map {map_idx}: piksel y={y} di luar jendela kamera"
                );
            }
        }
        written
    }

    #[test]
    fn tile_effects_follow_semantic_indices_only() {
        // Air dan rumput tinggi berlaku di peta mana pun.
        let (wx, wy) = find_tile(2, |m, x, y| m.grid[y][x] == 6);
        assert_eq!(tile_effect(2, &MAPS[2], wx, wy), Some(FxKind::Water));
        let (gx, gy) = find_tile(1, |m, x, y| m.grid[y][x] == 4);
        assert_eq!(tile_effect(1, &MAPS[1], gx, gy), Some(FxKind::Grass));

        // Bunga hanya berkilau di Gua, bukan di kota.
        let (cx, cy) = find_tile(CAVE_MAP, |m, x, y| m.grid[y][x] == 7);
        assert_eq!(tile_effect(CAVE_MAP, &MAPS[CAVE_MAP], cx, cy), Some(FxKind::Crystal));
        let (tx, ty) = find_tile(0, |m, x, y| m.grid[y][x] == 7);
        assert_eq!(tile_effect(0, &MAPS[0], tx, ty), None, "bunga kota tidak berkilau");

        // Lentera hanya di jalan kota yang menempel dinding.
        let (lx, ly) = find_tile(0, |m, x, y| m.grid[y][x] == 5 && next_to_wall(m, x, y));
        assert_eq!(tile_effect(0, &MAPS[0], lx, ly), Some(FxKind::Lamp));
        let (px, py) = find_tile(0, |m, x, y| m.grid[y][x] == 5 && !next_to_wall(m, x, y));
        assert_eq!(tile_effect(0, &MAPS[0], px, py), None, "jalan jauh dari dinding");

        // Dinding tidak pernah mendapat efek.
        let (hx, hy) = find_tile(0, |m, x, y| m.grid[y][x] == 1);
        assert_eq!(tile_effect(0, &MAPS[0], hx, hy), None);

        // Invarian seluruh peta: jenis efek selalu cocok dengan indeks tile-nya.
        for map_idx in 0..MAPS.len() {
            let map = &MAPS[map_idx];
            for ty in 0..map.h {
                for tx in 0..map.w {
                    let Some(kind) = tile_effect(map_idx, map, tx, ty) else {
                        continue;
                    };
                    let tile = map.grid[ty][tx];
                    match kind {
                        FxKind::Water => assert_eq!(tile, 6),
                        FxKind::Grass => assert_eq!(tile, 4),
                        FxKind::Crystal => assert!(tile == 7 && map_idx == CAVE_MAP),
                        FxKind::Lamp => {
                            assert!(tile == 5 && is_town(map_idx) && next_to_wall(map, tx, ty))
                        }
                    }
                }
            }
        }
    }

    #[test]
    fn water_animation_runs_at_eight_fps_and_repeats() {
        // Perubahan frame berjarak 7-8 frame: 60 fps dibagi 8 fps.
        let mut prev = water_frame(0);
        let mut prev_at = 0u32;
        let mut changes = 0;
        for f in 1..120u32 {
            let idx = water_frame(f);
            if idx != prev {
                let gap = f - prev_at;
                assert!(gap == 7 || gap == 8, "langkah air {gap} frame");
                prev = idx;
                prev_at = f;
                changes += 1;
            }
        }
        assert!(changes >= 12, "air harus berganti frame");
        // 45 frame tepat 6 langkah, jadi animasi berulang tiap 45 frame.
        for f in 0..90u32 {
            assert_eq!(water_frame(f), water_frame(f + 45), "fase air {f}");
        }
    }

    #[test]
    fn grass_sway_alternates_by_one_pixel() {
        let (idx, dx) = grass_sway(12, 3, 4);
        assert_eq!((idx, dx), grass_sway(12, 3, 4), "hasil harus deterministik");
        let mut seen = BTreeSet::new();
        for f in 0..40u32 {
            let (idx, dx) = grass_sway(f, 3, 4);
            assert_eq!(dx, (idx % 2) as i32);
            seen.insert(dx);
        }
        assert_eq!(seen, BTreeSet::from([0, 1]), "ayunan harus bergantian");
        // Fase beda antar rumpun: dua petak tidak selalu memakai frame sama.
        assert!((0..8u32).any(|f| grass_sway(f, 3, 4) != grass_sway(f, 5, 9)));
    }

    #[test]
    fn lanterns_blink_rarely_and_out_of_phase() {
        let lit_frames = |tx, ty| (0..113u32).filter(|&f| lamp_lit(f, tx, ty)).count();
        assert_eq!(lit_frames(5, 7), 9, "sembilan frame menyala per siklus");
        assert_eq!(lit_frames(5, 7), 9, "hasil harus deterministik");
        // Fase tiap tiang berbeda, jadi tidak menyala serempak.
        assert!((0..113u32).any(|f| lamp_lit(f, 3, 4) != lamp_lit(f, 5, 7)));
        for f in 0..113u32 {
            assert!(lamp_frame(f, 5, 7) < FX_LAMP.len());
        }
    }

    #[test]
    fn effect_frames_stay_in_range() {
        for f in 0..240u32 {
            assert!(water_frame(f) < FX_WATER.len());
            assert!(crystal_frame(f) < FX_CRYSTAL.len());
            assert!(lamp_frame(f, 4, 5) < FX_LAMP.len());
            for i in 0..LEAF_COUNT {
                assert!(leaf_frame(i, f) < FX_LEAF.len());
            }
        }
    }

    #[test]
    fn falling_leaves_stay_inside_the_window() {
        for i in 0..LEAF_COUNT {
            for f in 0..240u32 {
                let (x, y) = leaf_offset(i, f);
                assert!((0..=(WIDTH - 17) as i32).contains(&x), "daun {i} x={x}");
                assert!((0..=(HEIGHT - 17) as i32).contains(&y), "daun {i} y={y}");
            }
            assert_eq!(leaf_offset(i, 30), leaf_offset(i, 30), "harus deterministik");
        }
        assert_ne!(leaf_offset(0, 0), leaf_offset(0, 20), "daun harus bergerak");
    }

    #[test]
    fn effects_never_write_outside_the_camera_window() {
        // Air di Danau: kamera pecahan supaya pembulatan tepi ikut teruji.
        let water = find_tile(2, |m, x, y| m.grid[y][x] == 6);
        assert!(draw_and_check(2, centered_camera(2, water.0, water.1), 10) > 0);

        // Rumput + daun jatuh di Hutan (kamera di sudut barat laut peta).
        assert!(draw_and_check(1, (0.5, 0.25), 30) > 0);

        // Kristal di Gua.
        let crystal = find_tile(CAVE_MAP, |m, x, y| m.grid[y][x] == 7);
        assert!(draw_and_check(CAVE_MAP, centered_camera(CAVE_MAP, crystal.0, crystal.1), 12) > 0);

        // Lentera di kota: pilih frame saat tiang itu menyala.
        let lamp = find_tile(0, |m, x, y| m.grid[y][x] == 5 && next_to_wall(m, x, y));
        let lit = (0..113u32)
            .find(|&f| lamp_lit(f, lamp.0, lamp.1))
            .expect("lentera punya fase menyala");
        assert!(draw_and_check(0, centered_camera(0, lamp.0, lamp.1), lit) > 0);
    }

    #[test]
    fn pack_effects_are_disabled_in_pixel_tests() {
        // SCALE == 1 pada cfg(test): tidak boleh ada satu piksel pun berubah.
        let mut engine = GameEngine::new(0.0, 0.0);
        engine.load_map(2, MAPS[2].spawn);
        engine.world_buf.fill(0x5A);
        engine.draw_pack_effects();
        assert!(engine.world_buf.iter().all(|&v| v == 0x5A));
    }

    #[test]
    fn reduced_motion_freezes_pack_effects() {
        let mut engine = GameEngine::new(0.0, 0.0);
        engine.load_map(2, MAPS[2].spawn);
        engine.cam_x = 0.5;
        engine.cam_y = 0.25;
        let draw = |engine: &mut GameEngine, frame: u32| {
            engine.frame = frame;
            engine.world_buf.fill(0);
            engine.blit_pack_effects();
            engine.world_buf.clone()
        };
        assert_ne!(draw(&mut engine, 10), draw(&mut engine, 40), "air harus beranimasi");
        engine.set_reduced_battle_motion(true);
        assert_eq!(draw(&mut engine, 10), draw(&mut engine, 40), "gerak dibekukan");
        engine.set_reduced_battle_motion(false);
        assert_ne!(draw(&mut engine, 10), draw(&mut engine, 40));
    }
}

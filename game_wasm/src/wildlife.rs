//! Satwa liar ambient: kupu-kupu (siang), kunang-kunang (malam), burung.
//!
//! Murni hiasan: tidak berkelahi, tidak menabrak, tidak memengaruhi simpanan.
//! Gerak dan kemunculan deterministik (hash dari timer/fase), bukan RNG
//! sistem, supaya hasilnya bisa diulang dan logikanya mudah dites.

use crate::clock;
use crate::gfx;
use crate::world;
use crate::GameEngine;
use crate::SCALE;

/// Batas jumlah hewan yang hidup bersamaan di sekitar pemain.
pub(crate) const CRITTER_CAP: usize = 10;
/// Jarak maksimum dari pemain (piksel); di luar ini hewan dibuang.
const CRITTER_FAR: f32 = 200.0;
/// Jarak minimum saat muncul supaya tidak menempel pemain.
const SPAWN_MIN: f32 = 16.0;
/// Percobaan kemunculan tiap berapa frame.
const SPAWN_EVERY: u32 = 24;
/// Sisi satu petak logis.
const TILE: f32 = 16.0;

/// Jenis visual hewan.
pub(crate) const KIND_BUTTERFLY: u8 = 0;
pub(crate) const KIND_FIREFLY: u8 = 1;
pub(crate) const KIND_BIRD: u8 = 2;

/// Satu hewan ambient di lapisan dunia.
#[derive(Clone, Copy, Default)]
pub(crate) struct Critter {
    pub x: f32,
    pub y: f32,
    /// 0 kupu-kupu, 1 kunang-kunang, 2 burung.
    pub kind: u8,
    /// Penghitung umur/gerak.
    pub timer: u16,
    /// Fase animasi sayap/kilau.
    pub phase: u16,
}

/// Hash bilangan bulat deterministik untuk gerak dan fase.
fn hash(mut n: u32) -> u32 {
    n ^= n >> 16;
    n = n.wrapping_mul(0x7feb_352d);
    n ^= n >> 15;
    n = n.wrapping_mul(0x846c_a68b);
    n ^= n >> 16;
    n
}

/// Jenis hewan yang dominan pada jam `h` (0..24).
///
/// Burung menang di fajar (5-7) dan senja (17-19); kupu-kupu mengisi siang
/// (7-17); sisanya malam untuk kunang-kunang.
pub(crate) fn critter_kind(h: f32) -> u8 {
    if (5.0..7.0).contains(&h) || (17.0..19.0).contains(&h) {
        KIND_BIRD
    } else if (7.0..17.0).contains(&h) {
        KIND_BUTTERFLY
    } else {
        KIND_FIREFLY
    }
}

/// Posisi boleh ditempati hewan: di dalam peta dan bukan petak solid.
pub(crate) fn valid_spawn(map: &world::MapDef, x: f32, y: f32) -> bool {
    if !(x >= 0.0 && y >= 0.0 && x < map.px_w() as f32 && y < map.px_h() as f32) {
        return false;
    }
    !map.solid_at((x / TILE) as i32, (y / TILE) as i32)
}

/// Satu langkah gerak hewan. Arah berubah berkala dari hash timer dan fase,
/// dan hewan tidak pernah masuk ke petak solid.
pub(crate) fn critter_step(c: &mut Critter, map: &world::MapDef) {
    c.timer = c.timer.wrapping_add(1);
    // Kecepatan (piksel/frame) dan tempo belok (frame) per jenis.
    let (speed, turn) = match c.kind {
        KIND_BIRD => (0.55, 18),
        KIND_FIREFLY => (0.18, 48),
        _ => (0.35, 30),
    };
    let slot = (c.timer as u32 / turn) ^ ((c.phase as u32) << 9) ^ (c.kind as u32);
    let h = hash(slot);
    let ang = (h % 16) as f32 * (std::f32::consts::PI / 8.0);
    let dx = ang.cos() * speed;
    let mut dy = ang.sin() * speed;
    if c.kind == KIND_BIRD {
        dy *= 0.25; // burung lebih banyak bergerak mendatar
    }
    let (nx, ny) = (c.x + dx, c.y + dy);
    if valid_spawn(map, nx, ny) {
        c.x = nx;
        c.y = ny;
    }
}

/// Coba munculkan satu hewan di luar jendela kamera (di keliling layar),
/// supaya tidak ada sprite yang muncul mendadak di depan mata.
/// Mengembalikan true bila hewan benar-benar muncul.
pub(crate) fn try_spawn(
    critters: &mut Vec<Critter>,
    map: &world::MapDef,
    player: (f32, f32),
    cam: (f32, f32),
    kind: u8,
    seed: u32,
) -> bool {
    if critters.len() >= CRITTER_CAP {
        return false;
    }
    let h = hash(seed);
    let margin = 8.0 + ((h >> 16) % 16) as f32;
    let (left, top) = (cam.0 - margin, cam.1 - margin);
    let (right, bottom) = (
        cam.0 + crate::WIDTH as f32 + margin,
        cam.1 + crate::HEIGHT as f32 + margin,
    );
    let (bw, bh) = (right - left, bottom - top);
    let mut t = (h as f32) / (u32::MAX as f32) * (2.0 * (bw + bh));
    let (x, y) = if t < bw {
        (left + t, top)
    } else if {
        t -= bw;
        t < bh
    } {
        (right, top + t)
    } else {
        t -= bh;
        if t < bw {
            (right - t, bottom)
        } else {
            t -= bw;
            (left, bottom - t.min(bh))
        }
    };
    if !valid_spawn(map, x, y) {
        return false;
    }
    let (dx, dy) = (x - player.0, y - player.1);
    if dx * dx + dy * dy < SPAWN_MIN * SPAWN_MIN {
        return false;
    }
    critters.push(Critter {
        x,
        y,
        kind,
        timer: h as u16,
        phase: (h >> 16) as u16,
    });
    true
}

/// Hewan dipertahankan selama dekat pemain ATAU masih terlihat kamera.
/// Jadi tidak ada hewan yang hilang mendadak di layar.
pub(crate) fn keep_critter(c: &Critter, player: (f32, f32), cam: (f32, f32)) -> bool {
    let (dx, dy) = (c.x - player.0, c.y - player.1);
    if dx * dx + dy * dy <= CRITTER_FAR * CRITTER_FAR {
        return true;
    }
    const EDGE: f32 = 16.0;
    c.x >= cam.0 - EDGE
        && c.x <= cam.0 + crate::WIDTH as f32 + EDGE
        && c.y >= cam.1 - EDGE
        && c.y <= cam.1 + crate::HEIGHT as f32 + EDGE
}

impl GameEngine {
    /// Gerakkan, munculkan, dan buang satwa liar di sekitar pemain.
    pub(crate) fn update_wildlife(&mut self) {
        // Mode tes (SCALE 1) tidak memunculkan apa pun agar asersi piksel lama
        // tetap deterministik; satwa liar hanya hidup di runtime 2x.
        if SCALE <= 1 {
            return;
        }
        let map = &world::MAPS[self.map_idx];
        let kind = critter_kind(clock::hour(self.day_frame));
        let (px, py) = (self.player_pos.x, self.player_pos.y);

        // Buang hanya yang sudah jauh DAN keluar layar; hewan yang masih
        // terlihat tidak boleh hilang mendadak. Jenis lama dibiarkan hidup
        // sampai pergi sendiri saat jam berganti.
        let cam = (self.cam_x, self.cam_y);
        self.critters
            .retain(|c| keep_critter(c, (px, py), cam));

        // Gerakkan yang tersisa di atas petak berjalan.
        for c in &mut self.critters {
            critter_step(c, map);
        }

        // Satu kemunculan berkala, dengan beberapa percobaan posisi.
        if self.frame % SPAWN_EVERY == 0 {
            let cam = (self.cam_x, self.cam_y);
            for attempt in 0..4 {
                let seed = self.frame.wrapping_mul(31).wrapping_add(attempt * 97)
                    ^ ((kind as u32) << 12);
                if try_spawn(&mut self.critters, map, (px, py), cam, kind, seed) {
                    break;
                }
            }
        }
    }

    /// Gambar satwa liar ke lapisan dunia (world_buf).
    pub(crate) fn draw_wildlife(&mut self) {
        if self.world_buf.is_empty() {
            return;
        }
        // Salin dulu agar world_buf bisa dipinjam mutabel di dalam loop.
        let critters = self.critters.clone();
        let (cam_x, cam_y) = (self.cam_x, self.cam_y);
        for c in &critters {
            let x = c.x.round() as i32;
            let y = c.y.round() as i32;
            // Hanya yang masuk jendela kamera (plus margin kecil).
            if (x as f32) < cam_x - 2.0
                || (x as f32) > cam_x + crate::WIDTH as f32 + 2.0
                || (y as f32) < cam_y - 2.0
                || (y as f32) > cam_y + crate::HEIGHT as f32 + 2.0
            {
                continue;
            }
            match c.kind {
                KIND_FIREFLY => {
                    // Pendar lembut selalu terlihat; inti terang berkedip pelan
                    // jadi kunang-kunang tidak pernah "hilang" mendadak.
                    gfx::rect_blend(
                        &mut self.world_buf,
                        self.world_stride,
                        self.world_height,
                        x - 1,
                        y - 1,
                        3,
                        3,
                        [255, 240, 140, 255],
                        16,
                    );
                    if (c.timer / 5 + c.phase) % 8 < 4 {
                        gfx::rect_blend(
                            &mut self.world_buf,
                            self.world_stride,
                            self.world_height,
                            x - 2,
                            y - 2,
                            5,
                            5,
                            [255, 240, 140, 255],
                            30,
                        );
                        gfx::rect(
                            &mut self.world_buf,
                            self.world_stride,
                            self.world_height,
                            x,
                            y,
                            1,
                            1,
                            [255, 252, 190, 255],
                        );
                    }
                }
                KIND_BIRD => {
                    // 2 px: badan dan sayap yang mengepak.
                    if (c.timer / 4 + c.phase) % 2 == 0 {
                        gfx::rect(
                            &mut self.world_buf,
                            self.world_stride,
                            self.world_height,
                            x,
                            y,
                            2,
                            1,
                            [66, 60, 84, 255],
                        );
                        gfx::rect(
                            &mut self.world_buf,
                            self.world_stride,
                            self.world_height,
                            x + 2,
                            y - 1,
                            1,
                            1,
                            [120, 110, 140, 255],
                        );
                    } else {
                        gfx::rect(
                            &mut self.world_buf,
                            self.world_stride,
                            self.world_height,
                            x,
                            y,
                            1,
                            1,
                            [66, 60, 84, 255],
                        );
                        gfx::rect(
                            &mut self.world_buf,
                            self.world_stride,
                            self.world_height,
                            x + 1,
                            y + 1,
                            1,
                            1,
                            [120, 110, 140, 255],
                        );
                    }
                }
                _ => {
                    // Kupu-kupu: badan 1x2 dan dua sayap 2 px yang melebar-mengecil.
                    let flap = (c.timer / 3 + c.phase) % 2;
                    let wing = [[255, 200, 90, 255], [255, 150, 200, 255], [190, 170, 255, 255]]
                        [(c.phase as usize / 3) % 3];
                    gfx::rect(
                        &mut self.world_buf,
                        self.world_stride,
                        self.world_height,
                        x,
                        y,
                        1,
                        2,
                        [70, 50, 40, 255],
                    );
                    if flap == 0 {
                        gfx::rect(
                            &mut self.world_buf,
                            self.world_stride,
                            self.world_height,
                            x - 2,
                            y,
                            2,
                            2,
                            wing,
                        );
                        gfx::rect(
                            &mut self.world_buf,
                            self.world_stride,
                            self.world_height,
                            x + 1,
                            y,
                            2,
                            2,
                            wing,
                        );
                    } else {
                        gfx::rect(
                            &mut self.world_buf,
                            self.world_stride,
                            self.world_height,
                            x - 1,
                            y - 1,
                            2,
                            1,
                            wing,
                        );
                        gfx::rect(
                            &mut self.world_buf,
                            self.world_stride,
                            self.world_height,
                            x + 1,
                            y - 1,
                            2,
                            1,
                            wing,
                        );
                    }
                }
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Peta kampung dan titik spawn pemain yang pasti berjalan.
    fn village() -> (&'static world::MapDef, (f32, f32)) {
        (&world::MAPS[0], world::MAPS[0].spawn)
    }

    #[test]
    fn kind_follows_the_hour() {
        assert_eq!(critter_kind(8.0), KIND_BUTTERFLY);
        assert_eq!(critter_kind(12.0), KIND_BUTTERFLY);
        assert_eq!(critter_kind(6.0), KIND_BIRD);
        assert_eq!(critter_kind(18.0), KIND_BIRD);
        assert_eq!(critter_kind(22.0), KIND_FIREFLY);
        assert_eq!(critter_kind(2.0), KIND_FIREFLY);
    }

    #[test]
    fn spawn_rejects_solid_and_out_of_bounds() {
        let (map, spawn) = village();
        // Petak (0,0) kampung adalah pohon/dinding.
        assert_eq!(map.grid[0][0], 1);
        assert!(!valid_spawn(map, 8.0, 8.0), "petak solid harus ditolak");
        assert!(!valid_spawn(map, -4.0, spawn.1));
        assert!(!valid_spawn(map, map.px_w() as f32 + 1.0, spawn.1));
        assert!(!valid_spawn(map, spawn.0, map.px_h() as f32 + 1.0));
        assert!(valid_spawn(map, spawn.0, spawn.1));
    }

    #[test]
    fn step_stays_on_walkable_tiles() {
        let (map, spawn) = village();
        let mut c = Critter {
            x: spawn.0,
            y: spawn.1,
            kind: KIND_BUTTERFLY,
            timer: 0,
            phase: 7,
        };
        let (x0, y0) = (c.x, c.y);
        for _ in 0..600 {
            critter_step(&mut c, map);
            assert!(
                valid_spawn(map, c.x, c.y),
                "hewan keluar dari petak berjalan: ({}, {})",
                c.x,
                c.y
            );
        }
        assert!(c.x != x0 || c.y != y0, "hewan harus bergerak");
    }

    #[test]
    fn spawning_happens_off_screen_and_cap_is_respected() {
        let (map, spawn) = village();
        let cam = (0.0, 0.0);
        let mut critters = Vec::new();
        for seed in 0..300 {
            try_spawn(&mut critters, map, spawn, cam, KIND_BUTTERFLY, seed);
        }
        assert_eq!(critters.len(), CRITTER_CAP);
        for c in &critters {
            let on_screen = c.x >= cam.0
                && c.x <= cam.0 + crate::WIDTH as f32
                && c.y >= cam.1
                && c.y <= cam.1 + crate::HEIGHT as f32;
            assert!(!on_screen, "hewan tidak boleh muncul mendadak di layar: ({}, {})", c.x, c.y);
            assert!(valid_spawn(map, c.x, c.y));
        }
    }

    #[test]
    fn critters_are_never_removed_while_visible() {
        let (_, spawn) = village();
        let cam = (0.0, 0.0);
        let visible_far = Critter {
            x: cam.0 + 40.0,
            y: cam.1 + 40.0,
            kind: KIND_BUTTERFLY,
            timer: 0,
            phase: 0,
        };
        assert!(
            keep_critter(&visible_far, (visible_far.x - 500.0, visible_far.y), cam),
            "hewan yang masih terlihat harus dipertahankan meski jauh dari pemain"
        );
        let off_screen_far = Critter {
            x: cam.0 + crate::WIDTH as f32 + 260.0,
            y: cam.1 + 40.0,
            kind: KIND_BUTTERFLY,
            timer: 0,
            phase: 0,
        };
        assert!(!keep_critter(&off_screen_far, spawn, cam), "yang tidak terlihat dan jauh dibuang");
        let near = Critter {
            x: spawn.0 + 10.0,
            y: spawn.1,
            kind: KIND_BUTTERFLY,
            timer: 0,
            phase: 0,
        };
        assert!(keep_critter(&near, spawn, cam));
    }

    #[test]
    fn update_does_nothing_in_test_mode() {
        assert_eq!(crate::SCALE, 1, "tes berjalan pada skala 1");
        let mut engine = GameEngine::new(0.0, 0.0);
        engine.frame = SPAWN_EVERY; // tepat saat jadwal kemunculan
        engine.update_wildlife();
        assert!(engine.critters.is_empty());
    }

    #[test]
    fn draw_only_paints_inside_the_camera_window() {
        let mut engine = GameEngine::new(0.0, 0.0);
        engine.world_buf.fill(0);
        let inside = (engine.cam_x + 40.0, engine.cam_y + 40.0);
        engine.critters.push(Critter {
            x: inside.0,
            y: inside.1,
            kind: KIND_BUTTERFLY,
            timer: 0,
            phase: 0,
        });
        engine.draw_wildlife();
        assert!(
            engine.world_buf.iter().any(|b| *b != 0),
            "hewan di jendela kamera harus tergambar"
        );

        // Hewan jauh di luar jendela (masih di dalam peta) tidak digambar.
        engine.world_buf.fill(0);
        engine.critters.clear();
        engine.critters.push(Critter {
            x: engine.cam_x + crate::WIDTH as f32 + 100.0,
            y: engine.cam_y + 40.0,
            kind: KIND_BUTTERFLY,
            timer: 0,
            phase: 0,
        });
        engine.draw_wildlife();
        assert!(
            engine.world_buf.iter().all(|b| *b == 0),
            "hewan di luar jendela tidak digambar"
        );
    }
}

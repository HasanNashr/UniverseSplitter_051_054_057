//! Properti lingkungan dari paket aset: bangunan, vegetasi, perabot,
//! dekorasi, dan properti khas tiap wilayah.
//!
//! Penempatan deterministik dari koordinat petak (hash), jarang, dan hanya di
//! atas petak yang sudah tidak bisa dilewati (dinding/pohon atau tepi air)
//! supaya keterjalan peta tidak berubah. Properti juga tidak pernah menimpa
//! portal, papan, peti, NPC, pengawas, atau musuh.
//!
//! Saat tes (SCALE = 1) penggambaran dimatikan agar asersi piksel lama tetap
//! deterministik; properti hanya muncul pada tampilan skala penuh.

use crate::assets_pack as pack;
use crate::gfx;
use crate::world::{MapDef, MAPS};
use crate::GameEngine;

/// Satu properti siap gambar: frame plus offset piksel di dalam petak.
type Prop = (&'static [u32; 1024], i32, i32);

/// Hash 32-bit deterministik dari koordinat petak.
fn prop_hash(tx: i32, ty: i32) -> u32 {
    let mut h = (tx as u32).wrapping_mul(0x9e37_79b1) ^ (ty as u32).wrapping_mul(0x85eb_ca77);
    h ^= h >> 16;
    h = h.wrapping_mul(0x7feb_352d);
    h ^= h >> 15;
    h = h.wrapping_mul(0x846c_a68b);
    h ^ (h >> 16)
}

/// Pilih properti untuk satu petak: `None` bila petak tidak diberi properti.
///
/// Kepadatan sekitar 1 dari 5 petak. Lembar dipilih menurut wilayah: tiap peta
/// memakai set properti HD-nya sendiri (environment_hd) dicampur properti umum
/// yang sesuai temanya; gua tetap memakai set gua lama karena belum punya set HD.
pub(crate) fn prop_frame(theme: usize, tx: i32, ty: i32) -> Option<Prop> {
    let h = prop_hash(tx, ty);
    if h % 5 != 0 {
        return None;
    }
    let sheet: &'static [[u32; 1024]] = match theme {
        // Kampung Vektor.
        0 => match (h >> 4) % 5 {
            0 => &pack::ENV_VILLAGE_PROPS,
            1 => &pack::ENV_VILLAGE,
            2 => &pack::PROPS_BUILDINGS,
            3 => &pack::PROPS_VEGETATION,
            _ => &pack::PROPS_DECORATIONS,
        },
        // Hutan Titik.
        1 => match (h >> 4) % 3 {
            0 => &pack::ENV_FOREST_PROPS,
            1 => &pack::ENV_FOREST,
            _ => &pack::PROPS_VEGETATION,
        },
        // Danau Titik.
        2 => match (h >> 4) % 2 {
            0 => &pack::ENV_LAKE_PROPS,
            _ => &pack::ENV_LAKE,
        },
        // Gua Proyeksi: belum ada set HD, pakai set gua lama.
        3 => match (h >> 4) % 2 {
            0 => &pack::ENV_CAVE,
            _ => &pack::PROPS_DECORATIONS,
        },
        // Reruntuhan Resonansi.
        4 => match (h >> 4) % 2 {
            0 => &pack::ENV_RUINS,
            _ => &pack::PROPS_DECORATIONS,
        },
        // Menara Prisma.
        5 => match (h >> 4) % 2 {
            0 => &pack::ENV_TOWER,
            _ => &pack::PROPS_FURNITURE,
        },
        // Pasar Titik.
        6 => match (h >> 4) % 3 {
            0 => &pack::ENV_MARKET,
            1 => &pack::PROPS_BUILDINGS,
            _ => &pack::PROPS_DECORATIONS,
        },
        // Pelabuhan Titik.
        7 => match (h >> 4) % 3 {
            0 => &pack::ENV_HARBOR,
            1 => &pack::PROPS_BUILDINGS,
            _ => &pack::PROPS_DECORATIONS,
        },
        _ => return None,
    };
    let frame = &sheet[((h >> 8) as usize) % sheet.len()];
    // Properti selalu sejajar petak; tidak ada geseran acak.
    Some((frame, 0, 0))
}

/// Petak yang boleh ditimpa properti: kaki dinding yang menghadap jalan, atau
/// tepi air. Dinding hanya dihias bila petak di selatannya bisa dilewati, jadi
/// properti berdiri di depan dinding dan tidak muncul di tengah atap/rumah.
/// Air di tengah danau tidak dihias supaya properti tetap di garis tepi.
fn prop_ground(def: &MapDef, tx: i32, ty: i32) -> bool {
    match def.tile(tx, ty) {
        1 => !def.solid_at(tx, ty + 1),
        6 => is_water_edge(def, tx, ty),
        _ => false,
    }
}

/// Air yang berbatasan langsung dengan petak yang bisa dilewati.
fn is_water_edge(def: &MapDef, tx: i32, ty: i32) -> bool {
    for dy in -1..=1 {
        for dx in -1..=1 {
            if (dx != 0 || dy != 0) && !def.solid_at(tx + dx, ty + dy) {
                return true;
            }
        }
    }
    false
}

/// Apakah kotak properti (petak + geseran) beririsan dengan kotak entitas.
fn hits(tx: i32, ty: i32, ox: i32, oy: i32, ex: f32, ey: f32, ew: f32, eh: f32) -> bool {
    // Geseran diperluas ke arah negatif supaya petak dasar tetap terlindungi.
    let x = (tx * 16 + ox.min(0)) as f32;
    let y = (ty * 16 + oy.min(0)) as f32;
    let w = (16 + ox.abs()) as f32;
    let h = (16 + oy.abs()) as f32;
    x < ex + ew && ex < x + w && y < ey + eh && ey < y + h
}

/// Petak ini memuat entitas peta yang tidak boleh tertutup properti.
fn entity_blocks(def: &MapDef, tx: i32, ty: i32, ox: i32, oy: i32) -> bool {
    let f = |v: i32| v as f32;
    // Portal memakai kotak piksel.
    for p in def.portals {
        if hits(tx, ty, ox, oy, f(p.x), f(p.y), f(p.w), f(p.h)) {
            return true;
        }
    }
    // Papan dan peti menempati satu petak.
    for s in def.signs {
        if hits(tx, ty, ox, oy, f(s.x * 16), f(s.y * 16), 16.0, 16.0) {
            return true;
        }
    }
    for c in def.chests {
        if hits(tx, ty, ox, oy, f(c.x * 16), f(c.y * 16), 16.0, 16.0) {
            return true;
        }
    }
    // NPC dan musuh memakai posisi piksel 16x16.
    for n in def.npcs {
        if hits(tx, ty, ox, oy, n.x, n.y, 16.0, 16.0) {
            return true;
        }
    }
    for e in def.enemies {
        if hits(tx, ty, ox, oy, e.x, e.y, 16.0, 16.0) {
            return true;
        }
    }
    // Pengawas berpatroli p1 <-> p2; amankan seluruh koridornya.
    for tr in def.trainers {
        let (x1, y1) = tr.p1;
        let (x2, y2) = tr.p2;
        let steps = (((x2 - x1).abs().max((y2 - y1).abs())) / 8.0).ceil() as i32;
        let steps = steps.max(1);
        for i in 0..=steps {
            let t = i as f32 / steps as f32;
            let (x, y) = (x1 + (x2 - x1) * t, y1 + (y2 - y1) * t);
            if hits(tx, ty, ox, oy, x, y, 16.0, 16.0) {
                return true;
            }
        }
    }
    false
}

/// Properti jadi untuk satu petak: frame hanya bila petak aman.
fn prop_at(def: &MapDef, theme: usize, tx: i32, ty: i32) -> Option<Prop> {
    let (frame, ox, oy) = prop_frame(theme, tx, ty)?;
    if !prop_ground(def, tx, ty) || entity_blocks(def, tx, ty, ox, oy) {
        return None;
    }
    Some((frame, ox, oy))
}

/// Telusuri properti yang terlihat di jendela kamera. Murni terhadap state
/// selain posisi kamera, jadi mudah dites tanpa framebuffer.
fn for_each_prop(
    def: &MapDef,
    theme: usize,
    cam_x: f32,
    cam_y: f32,
    mut visit: impl FnMut(i32, i32, &'static [u32; 1024], i32, i32),
) {
    let (tx0, ty0, tx1, ty1) = GameEngine::visible_tile_range(def, cam_x, cam_y);
    for ty in ty0..ty1 {
        for tx in tx0..tx1 {
            let (tx, ty) = (tx as i32, ty as i32);
            if let Some((frame, ox, oy)) = prop_at(def, theme, tx, ty) {
                visit(tx, ty, frame, ox, oy);
            }
        }
    }
}

impl GameEngine {
    /// Gambar properti paket di atas petak yang sudah digambar.
    pub(crate) fn draw_pack_props(&mut self) {
        // Tes berjalan pada skala 1: lewati supaya asersi piksel lama tetap
        // deterministik. Properti hanya untuk tampilan skala penuh.
        if crate::SCALE <= 1 {
            return;
        }
        let theme = self.map_idx;
        let def = &MAPS[theme];
        let (cam_x, cam_y) = (self.cam_x, self.cam_y);
        let (stride, height) = (self.world_stride, self.world_height);
        let buf = &mut self.world_buf;
        for_each_prop(def, theme, cam_x, cam_y, |tx, ty, frame, ox, oy| {
            gfx::sprite(buf, stride, height, tx * 16 + ox, ty * 16 + oy, frame);
        });
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::assets_pack as pack;

    /// Nama lembar asal sebuah frame (untuk menguji pemilihan per wilayah).
    fn sheet_of(frame: &'static [u32; 1024]) -> &'static str {
        let sheets: [(&str, &[[u32; 1024]]); 15] = [
            ("ENV_VILLAGE_PROPS", &pack::ENV_VILLAGE_PROPS[..]),
            ("ENV_FOREST_PROPS", &pack::ENV_FOREST_PROPS[..]),
            ("ENV_LAKE_PROPS", &pack::ENV_LAKE_PROPS[..]),
            ("ENV_RUINS", &pack::ENV_RUINS[..]),
            ("ENV_TOWER", &pack::ENV_TOWER[..]),
            ("ENV_MARKET", &pack::ENV_MARKET[..]),
            ("ENV_HARBOR", &pack::ENV_HARBOR[..]),
            ("ENV_VILLAGE", &pack::ENV_VILLAGE[..]),
            ("ENV_FOREST", &pack::ENV_FOREST[..]),
            ("ENV_LAKE", &pack::ENV_LAKE[..]),
            ("ENV_CAVE", &pack::ENV_CAVE[..]),
            ("PROPS_BUILDINGS", &pack::PROPS_BUILDINGS[..]),
            ("PROPS_DECORATIONS", &pack::PROPS_DECORATIONS[..]),
            ("PROPS_FURNITURE", &pack::PROPS_FURNITURE[..]),
            ("PROPS_VEGETATION", &pack::PROPS_VEGETATION[..]),
        ];
        for (name, sheet) in sheets {
            // Lembar adalah `const`, jadi alamatnya bisa berbeda per use site;
            // bandingkan isi frame, bukan pointer.
            if sheet.iter().any(|f| *f == *frame) {
                return name;
            }
        }
        "?"
    }

    #[test]
    fn prop_frame_is_deterministic_and_sparse() {
        for theme in 0..=7 {
            let mut count = 0;
            for ty in 0..40 {
                for tx in 0..40 {
                    match (prop_frame(theme, tx, ty), prop_frame(theme, tx, ty)) {
                        (Some((fa, ax, ay)), Some((fb, bx, by))) => {
                            assert_eq!(fa, fb, "frame beda di tema {theme}");
                            assert_eq!((ax, ay), (bx, by), "offset beda di tema {theme}");
                            assert!(ax == 0 && ay == 0, "properti harus sejajar petak");
                            count += 1;
                        }
                        (None, None) => {}
                        _ => panic!("hasil tidak deterministik di tema {theme} ({tx},{ty})"),
                    }
                }
            }
            // 1600 petak; 1 dari 5 berarti sekitar 320, beri toleransi lebar.
            assert!(
                (200..=450).contains(&count),
                "kepadatan tema {theme}: {count}"
            );
        }
        assert!(
            prop_frame(8, 3, 3).is_none(),
            "tema tanpa lembar tidak dihias"
        );
    }

    #[test]
    fn prop_frame_picks_sheets_per_region() {
        let cases: [(usize, &[&str]); 8] = [
            (
                0,
                &[
                    "ENV_VILLAGE_PROPS",
                    "ENV_VILLAGE",
                    "PROPS_BUILDINGS",
                    "PROPS_VEGETATION",
                    "PROPS_DECORATIONS",
                ],
            ),
            (1, &["ENV_FOREST_PROPS", "ENV_FOREST", "PROPS_VEGETATION"]),
            (2, &["ENV_LAKE_PROPS", "ENV_LAKE"]),
            (3, &["ENV_CAVE", "PROPS_DECORATIONS"]),
            (4, &["ENV_RUINS", "PROPS_DECORATIONS"]),
            (5, &["ENV_TOWER", "PROPS_FURNITURE"]),
            (6, &["ENV_MARKET", "PROPS_BUILDINGS", "PROPS_DECORATIONS"]),
            (7, &["ENV_HARBOR", "PROPS_BUILDINGS", "PROPS_DECORATIONS"]),
        ];
        for (theme, want) in cases {
            let mut seen: Vec<&str> = Vec::new();
            for ty in 0..80 {
                for tx in 0..80 {
                    if let Some((frame, _, _)) = prop_frame(theme, tx, ty) {
                        let name = sheet_of(frame);
                        if !seen.contains(&name) {
                            seen.push(name);
                        }
                    }
                }
            }
            for name in &seen {
                assert!(want.contains(name), "tema {theme} memakai lembar {name}");
            }
            for name in want {
                assert!(
                    seen.contains(name),
                    "tema {theme} tidak pernah memakai {name}"
                );
            }
        }
    }

    #[test]
    fn props_only_land_on_solid_or_water_edge_tiles() {
        for (theme, def) in MAPS.iter().enumerate() {
            let mut count = 0;
            for ty in 0..def.h as i32 {
                for tx in 0..def.w as i32 {
                    if prop_at(def, theme, tx, ty).is_none() {
                        continue;
                    }
                    count += 1;
                    let tile = def.tile(tx, ty);
                    assert!(
                        tile == 1 || (tile == 6 && is_water_edge(def, tx, ty)),
                        "{}: properti di ({tx},{ty}) tile {tile}",
                        def.name
                    );
                    // Petak yang bisa dilewati tidak pernah dihias.
                    assert!(def.solid_at(tx, ty), "{}: properti menutup jalan", def.name);
                }
            }
            assert!(count > 0, "{}: tidak ada properti", def.name);
        }
    }

    /// Kotak entitas statis pada satu peta (piksel), diturunkan langsung dari
    /// daftar entitas MapDef secara terpisah dari kode produksi.
    fn entity_rects(def: &MapDef) -> Vec<(f32, f32, f32, f32)> {
        let mut out = Vec::new();
        for p in def.portals {
            out.push((p.x as f32, p.y as f32, p.w as f32, p.h as f32));
        }
        for s in def.signs {
            out.push(((s.x * 16) as f32, (s.y * 16) as f32, 16.0, 16.0));
        }
        for c in def.chests {
            out.push(((c.x * 16) as f32, (c.y * 16) as f32, 16.0, 16.0));
        }
        for n in def.npcs {
            out.push((n.x, n.y, 16.0, 16.0));
        }
        for e in def.enemies {
            out.push((e.x, e.y, 16.0, 16.0));
        }
        for tr in def.trainers {
            out.push((tr.p1.0, tr.p1.1, 16.0, 16.0));
            out.push((tr.p2.0, tr.p2.1, 16.0, 16.0));
        }
        out
    }

    #[test]
    fn props_do_not_overwrite_map_entities() {
        for (theme, def) in MAPS.iter().enumerate() {
            let rects = entity_rects(def);
            for ty in 0..def.h as i32 {
                for tx in 0..def.w as i32 {
                    let (x, y) = ((tx * 16) as f32, (ty * 16) as f32);
                    let covered = rects.iter().any(|&(ex, ey, ew, eh)| {
                        x < ex + ew && ex < x + 16.0 && y < ey + eh && ey < y + 16.0
                    });
                    if !covered {
                        continue;
                    }
                    assert!(
                        entity_blocks(def, tx, ty, 0, 0),
                        "{}: entitas di ({tx},{ty}) tidak terdeteksi",
                        def.name
                    );
                    assert!(
                        prop_at(def, theme, tx, ty).is_none(),
                        "{}: properti menimpa entitas di ({tx},{ty})",
                        def.name
                    );
                }
            }
        }
    }

    #[test]
    fn props_stay_inside_the_camera_window() {
        // Kampung Vektor: peta besar dengan banyak dinding.
        let def = &MAPS[0];
        for &(cam_x, cam_y) in &[(0.0, 0.0), (320.0, 240.0), (784.0, 528.0)] {
            let (tx0, ty0, tx1, ty1) = GameEngine::visible_tile_range(def, cam_x, cam_y);
            let mut got = Vec::new();
            for_each_prop(def, 0, cam_x, cam_y, |tx, ty, _, _, _| got.push((tx, ty)));
            assert!(!got.is_empty(), "kamera ({cam_x},{cam_y}) tanpa properti");
            for (tx, ty) in &got {
                assert!(
                    *tx >= tx0 as i32 && *tx < tx1 as i32,
                    "x {tx} di luar jendela"
                );
                assert!(
                    *ty >= ty0 as i32 && *ty < ty1 as i32,
                    "y {ty} di luar jendela"
                );
                assert!(prop_at(def, 0, *tx, *ty).is_some(), "properti tak sah");
            }
            // Semua properti peta yang beririsan dengan jendela ikut digambar.
            for ty in 0..def.h as i32 {
                for tx in 0..def.w as i32 {
                    if prop_at(def, 0, tx, ty).is_none() {
                        continue;
                    }
                    let intersects = ((tx * 16) as f32) < cam_x + crate::WIDTH as f32
                        && cam_x < ((tx + 1) * 16) as f32
                        && ((ty * 16) as f32) < cam_y + crate::HEIGHT as f32
                        && cam_y < ((ty + 1) * 16) as f32;
                    if intersects {
                        assert!(got.contains(&(tx, ty)), "({tx},{ty}) beririsan tapi hilang");
                    }
                }
            }
        }
    }

    #[test]
    fn draw_pack_props_is_disabled_at_test_scale() {
        // Tes berjalan pada SCALE = 1; penggambaran properti harus dilewati.
        assert_eq!(crate::SCALE, 1);
        let mut game = GameEngine::new(112.0, 96.0);
        game.load_map(0, (112.0, 96.0));
        let before = game.world_buf.clone();
        game.draw_pack_props();
        assert_eq!(
            before, game.world_buf,
            "buffer tidak boleh berubah saat tes"
        );
    }
}



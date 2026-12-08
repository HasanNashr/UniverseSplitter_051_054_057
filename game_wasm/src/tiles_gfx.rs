//! Pemetaan tile semantik ke tileset paket aset per wilayah.
//!
//! Grid peta tetap memakai indeks semantik 0..=11 (lihat world.rs). Modul ini
//! memilih frame seni yang tepat untuk indeks itu pada tiap wilayah, tanpa
//! mengubah data peta atau validator.
//!
//! Kebijakan pemilihan frame:
//! - Utamakan frame yang sepenuhnya opaque dari tileset wilayah sendiri.
//! - Bila wilayah tidak punya padanan opaque, pinjam frame opaque wilayah lain
//!   (mis. air dari tileset danau untuk peta yang tidak punya air).
//! - Bila padanannya hanya ada sebagai frame transparan dan indeks itu dipakai
//!   di peta nyata, kompositkan objek di atas tanah wilayah.
//!
//! Semua frame berasal dari `assets_pack`, jadi grading warna wilayah tidak
//! diterapkan lagi (`false`). Tileset lama hanya dipakai sebagai fallback untuk
//! tema/indeks yang tidak dikenal.

use crate::assets;
use crate::assets_pack as pack;

type Frame = [u32; 1024];

/// Tempel `top` di atas `base` saat kompilasi: piksel transparan `top` diisi
/// `base`, sehingga hasilnya tetap opaque selama `base` opaque.
const fn over(base: &Frame, top: &Frame) -> Frame {
    let mut out = [0u32; 1024];
    let mut i = 0;
    while i < out.len() {
        let t = top[i];
        out[i] = if (t >> 24) & 0xff == 0 { base[i] } else { t };
        i += 1;
    }
    out
}

// Komposit objek transparan di atas tanah wilayah.
static VILLAGE_TALL_GRASS: Frame = over(&pack::TILES_VILLAGE[0], &pack::TILES_VILLAGE[10]);
static LAKE_REEDS: Frame = over(&pack::TILES_LAKE[0], &pack::TILES_LAKE[6]);
static LAKE_LILY: Frame = over(&pack::TILES_LAKE[1], &pack::TILES_LAKE[7]);
static CAVE_GLOW_FLOWER: Frame = over(&pack::TILES_CAVE[0], &pack::TILES_CAVE[8]);

/// Frame seni untuk satu tile pada satu wilayah (`theme` = indeks peta).
/// Mengembalikan (piksel, apakah grading warna wilayah masih diterapkan).
pub(crate) fn tile_pixels(theme: u8, tile: u8) -> (&'static Frame, bool) {
    let frame = match theme {
        // Kampung, Reruntuhan, Pasar, Pelabuhan: palet kampung (pasir + bata).
        0 | 4 | 6 | 7 => village(tile),
        // Hutan: palet hutan.
        1 => forest(tile),
        // Danau: palet danau.
        2 => lake(tile),
        // Gua dan Menara Prisma: palet gua dengan kristal.
        3 | 5 => cave(tile),
        _ => None,
    };
    match frame {
        Some(f) => (f, false),
        None => {
            let idx = (tile as usize).min(assets::TILES.len() - 1);
            (&assets::TILES[idx], true)
        }
    }
}

fn village(tile: u8) -> Option<&'static Frame> {
    Some(match tile {
        0 => &pack::TILES_VILLAGE[0],  // rumput
        1 => &pack::TILES_VILLAGE[12], // dinding bata
        2 => &pack::TILES_VILLAGE[8],  // lantai batu (es)
        3 => &pack::TILES_VILLAGE[1],  // rumput berdetail (angin)
        4 => &VILLAGE_TALL_GRASS,      // semak di atas rumput
        5 => &pack::TILES_VILLAGE[3],  // jalan tanah
        6 => &pack::TILES_LAKE[1],     // air (pinjam danau)
        7 => &pack::TILES_VILLAGE[2],  // rumput berbunga
        8 => &pack::TILES_VILLAGE[8],  // lantai reruntuhan
        9 => &pack::TILES_VILLAGE[13], // lapak (fasad toko)
        10 => &pack::TILES_LAKE[9],    // dermaga (pinjam papan danau)
        11 => &pack::TILES_VILLAGE[3], // pasir
        _ => return None,
    })
}

fn forest(tile: u8) -> Option<&'static Frame> {
    Some(match tile {
        0 => &pack::TILES_FOREST[0],  // rumput hutan
        1 => &pack::TILES_FOREST[2],  // rimbun pohon (dinding)
        2 => &pack::TILES_FOREST[3],  // batu (es)
        3 => &pack::TILES_FOREST[1],  // rumput berdetail (angin)
        4 => &pack::TILES_FOREST[1],  // rumput tinggi
        5 => &pack::TILES_FOREST[4],  // jalan tanah
        6 => &pack::TILES_LAKE[1],    // air (pinjam danau)
        7 => &pack::TILES_FOREST[10], // rumput berbunga
        8 => &pack::TILES_VILLAGE[8], // lantai batu (pinjam kampung)
        9 => &pack::TILES_FOREST[9],  // lapak papan
        10 => &pack::TILES_LAKE[9],   // dermaga papan
        11 => &pack::TILES_FOREST[4], // pasir
        _ => return None,
    })
}

fn lake(tile: u8) -> Option<&'static Frame> {
    Some(match tile {
        0 => &pack::TILES_VILLAGE[0], // rumput tepi (pinjam kampung)
        1 => &pack::TILES_CAVE[3],    // tebing batu (pinjam gua)
        2 => &pack::TILES_LAKE[2],    // permukaan beku
        3 => &pack::TILES_LAKE[5],    // air tepi (angin)
        4 => &LAKE_REEDS,            // gelagah di atas pasir
        5 => &pack::TILES_LAKE[0],    // jalan pasir
        6 => &pack::TILES_LAKE[1],    // air
        7 => &LAKE_LILY,             // teratai di atas air
        8 => &pack::TILES_LAKE[9],    // lantai papan
        9 => &pack::TILES_LAKE[9],    // lapak papan
        10 => &pack::TILES_LAKE[9],   // dermaga
        11 => &pack::TILES_LAKE[11],  // pasir
        _ => return None,
    })
}

fn cave(tile: u8) -> Option<&'static Frame> {
    Some(match tile {
        0 => &pack::TILES_CAVE[0],  // lantai gua
        1 => &pack::TILES_CAVE[3],  // dinding batu berlumut
        2 => &pack::TILES_CAVE[1],  // lantai licin (es)
        3 => &pack::TILES_CAVE[0],  // angin
        4 => &pack::TILES_CAVE[7],  // jamur (rumput tinggi)
        5 => &pack::TILES_CAVE[1],  // jalan
        6 => &pack::TILES_CAVE[5],  // celah menyala (air)
        7 => &CAVE_GLOW_FLOWER,     // kristal bercahaya
        8 => &pack::TILES_CAVE[1],  // lantai reruntuhan
        9 => &pack::TILES_CAVE[10], // lapak (pilar batu)
        10 => &pack::TILES_CAVE[1], // dermaga batu
        11 => &pack::TILES_CAVE[0], // pasir
        _ => return None,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::world::MAPS;

    /// Setiap indeks semantik 0..=11 punya seni paket untuk tiap wilayah;
    /// tidak ada yang jatuh ke tileset lama bergrading.
    #[test]
    fn every_semantic_tile_has_region_art() {
        for theme in 0..=7u8 {
            for tile in 0..=11u8 {
                let (_, graded) = tile_pixels(theme, tile);
                assert!(!graded, "tema {theme} tile {tile} jatuh ke tileset lama");
            }
        }
    }

    /// Tile yang benar-benar dipakai peta harus opaque penuh: renderer tidak
    /// menggambar tanah di bawah tile, jadi piksel transparan akan berlubang.
    #[test]
    fn every_tile_used_by_a_map_is_opaque_pack_art() {
        for (theme, map) in MAPS.iter().enumerate() {
            for row in map.grid {
                for &tile in row.iter() {
                    let (frame, graded) = tile_pixels(theme as u8, tile);
                    assert!(!graded, "{} tile {tile} masih bergrading", map.name);
                    assert!(
                        frame.iter().all(|p| (p >> 24) & 0xff != 0),
                        "{} tile {tile} punya piksel transparan",
                        map.name
                    );
                }
            }
        }
    }
}

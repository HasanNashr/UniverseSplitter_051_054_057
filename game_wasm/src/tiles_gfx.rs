//! Pemetaan tile semantik ke tileset paket aset per wilayah.
//!
//! Grid peta tetap memakai indeks semantik 0..=11 (lihat world.rs). Modul ini
//! memilih frame seni yang tepat untuk indeks itu pada tiap wilayah, tanpa
//! mengubah data peta atau validator.
//!
//! Fondasi ini masih memakai tileset lama; integrasi penuh menjadi tugas agen
//! tileset.

use crate::assets;

/// Frame seni untuk satu tile pada satu wilayah (`theme` = indeks peta).
/// Mengembalikan (piksel, apakah grading warna wilayah masih diterapkan).
pub(crate) fn tile_pixels(theme: u8, tile: u8) -> (&'static [u32; 1024], bool) {
    let idx = (tile as usize).min(assets::TILES.len() - 1);
    let _ = theme;
    (&assets::TILES[idx], true)
}

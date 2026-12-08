//! Satwa liar ambient: kupu-kupu (siang), kunang-kunang (malam), burung.
//!
//! Murni hiasan: tidak berkelahi, tidak menabrak, tidak memengaruhi simpanan.
//!
//! Fondasi ini sengaja kosong; implementasi satwa liar menjadi tugas agen
//! satwa liar.

use crate::GameEngine;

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

impl GameEngine {
    /// Gerakkan, munculkan, dan buang satwa liar di sekitar pemain.
    pub(crate) fn update_wildlife(&mut self) {
        // Diisi oleh agen satwa liar.
    }

    /// Gambar satwa liar ke lapisan dunia (world_buf).
    pub(crate) fn draw_wildlife(&mut self) {
        // Diisi oleh agen satwa liar.
    }
}

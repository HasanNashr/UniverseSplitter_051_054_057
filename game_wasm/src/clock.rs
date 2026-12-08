//! Jam dunia dan siklus siang-malam.
//!
//! Satu hari penuh = `DAY_FRAMES` frame. Jam dipakai jadwal NPC dan satwa
//! liar; tint layar hanyalah lapisan presentasi (alpha 0 saat siang).
//!
//! Fondasi ini sengaja kecil; pengembangan penuh (transisi halus, tes, dan
//! tampilan HUD) menjadi tugas agen jam.

use crate::GameEngine;

/// Panjang satu hari dalam frame (8 menit nyata pada 60 fps).
pub(crate) const DAY_FRAMES: u32 = 28_800;
/// Permainan mulai pukul 08.00.
pub(crate) const START_FRAME: u32 = DAY_FRAMES * 8 / 24;

/// Jam 0..24 dari penghitung frame.
pub(crate) fn hour(day_frame: u32) -> f32 {
    (day_frame % DAY_FRAMES) as f32 / DAY_FRAMES as f32 * 24.0
}

/// Nama fase hari untuk HUD.
pub(crate) fn phase_name(h: f32) -> &'static str {
    match h as u32 {
        5..=9 => "Pagi",
        10..=14 => "Siang",
        15..=17 => "Sore",
        18..=20 => "Senja",
        _ => "Malam",
    }
}

/// Teks jam untuk HUD, mis. "08.30 · Pagi".
pub(crate) fn clock_text(day_frame: u32) -> String {
    let h = hour(day_frame);
    let minutes = ((h % 1.0) * 60.0) as u32;
    format!("{:02}.{:02} · {}", h as u32, minutes, phase_name(h))
}

/// Warna tint layar dan alpha, atau None saat terang.
pub(crate) fn tint(day_frame: u32) -> Option<([u8; 4], u8)> {
    let h = hour(day_frame);
    if !(5.0..19.0).contains(&h) {
        Some(([12, 16, 48, 255], 96))
    } else if (5.0..7.0).contains(&h) {
        Some(([255, 170, 90, 255], 30))
    } else if (17.0..19.0).contains(&h) {
        Some(([255, 140, 80, 255], 34))
    } else {
        None
    }
}

impl GameEngine {
    /// Majukan jam dunia satu frame. Dipanggil dari update() saat eksplorasi.
    pub(crate) fn tick_clock(&mut self) {
        self.day_frame = self.day_frame.wrapping_add(1);
    }
}

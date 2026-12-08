//! Jam dunia dan siklus siang-malam.
//!
//! Satu hari penuh = `DAY_FRAMES` frame. Jam dipakai jadwal NPC dan satwa
//! liar; tint layar hanyalah lapisan presentasi (alpha 0 saat siang).
//!
//! Gradasi tint memakai titik kunci per fase lalu diinterpolasi linear,
//! sehingga warna dan alpha berubah halus tanpa lompatan di batas fase.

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
    // Hitung menit dari bilangan bulat agar tidak meleset karena pembulatan f32.
    let minutes = (day_frame % DAY_FRAMES) as u64 * 24 * 60 / DAY_FRAMES as u64;
    format!(
        "{:02}.{:02} · {}",
        minutes / 60,
        minutes % 60,
        phase_name(hour(day_frame))
    )
}

/// Warna dasar tint malam.
const NIGHT_RGB: [u8; 3] = [12, 16, 48];

/// Titik kunci gradasi tint: (jam, warna RGB, alpha).
///
/// 00-05 malam penuh, 05-07 fajar memudar, 07-17 siang tanpa tint,
/// 17-19 senja menguat, 19-24 malam penuh. Alpha tetap <= 96 agar dunia
/// tetap terbaca.
const TINT_KEYS: [(f32, [u8; 3], f32); 8] = [
    (0.0, NIGHT_RGB, 96.0),
    (5.0, NIGHT_RGB, 96.0),
    (6.0, [255, 170, 90], 30.0),
    (7.0, [255, 216, 170], 0.0),
    (17.0, [255, 216, 170], 0.0),
    (18.0, [255, 140, 80], 34.0),
    (19.0, NIGHT_RGB, 96.0),
    (24.0, NIGHT_RGB, 96.0),
];

/// Interpolasi linear satu kanal warna, dibulatkan dan dijepit 0..=255.
fn lerp_channel(a: u8, b: u8, t: f32) -> u8 {
    (a as f32 + (b as f32 - a as f32) * t)
        .round()
        .clamp(0.0, 255.0) as u8
}

/// Warna tint layar dan alpha, atau None saat terang.
pub(crate) fn tint(day_frame: u32) -> Option<([u8; 4], u8)> {
    let h = hour(day_frame);
    // Cari segmen [i, i + 1] yang melingkupi jam h.
    let mut i = 0;
    while i + 2 < TINT_KEYS.len() && h >= TINT_KEYS[i + 1].0 {
        i += 1;
    }
    let (h0, c0, a0) = TINT_KEYS[i];
    let (h1, c1, a1) = TINT_KEYS[i + 1];
    let t = if h1 > h0 {
        ((h - h0) / (h1 - h0)).clamp(0.0, 1.0)
    } else {
        0.0
    };
    let alpha = (a0 + (a1 - a0) * t).round().clamp(0.0, 255.0) as u8;
    if alpha == 0 {
        return None;
    }
    Some((
        [
            lerp_channel(c0[0], c1[0], t),
            lerp_channel(c0[1], c1[1], t),
            lerp_channel(c0[2], c1[2], t),
            255,
        ],
        alpha,
    ))
}

impl GameEngine {
    /// Majukan jam dunia satu frame. Dipanggil dari update() saat eksplorasi.
    pub(crate) fn tick_clock(&mut self) {
        self.day_frame = self.day_frame.wrapping_add(1);
    }
}

// ==========================================
// UJI UNIT (Jalankan cargo test)
// ==========================================
#[cfg(test)]
mod tests {
    use super::*;

    /// Frame terdekat untuk jam tertentu, dibungkus dalam satu hari.
    fn frame_at(h: f32) -> u32 {
        (h / 24.0 * DAY_FRAMES as f32) as u32 % DAY_FRAMES
    }

    fn alpha_at(h: f32) -> u8 {
        tint(frame_at(h)).map_or(0, |(_, a)| a)
    }

    #[test]
    fn jam_membungkus_setiap_hari_penuh() {
        assert_eq!(hour(0), 0.0);
        assert!((hour(START_FRAME) - 8.0).abs() < 1e-4);
        assert_eq!(hour(DAY_FRAMES), 0.0);
        assert_eq!(hour(DAY_FRAMES + START_FRAME), hour(START_FRAME));
        assert_eq!(hour(u32::MAX), hour(u32::MAX % DAY_FRAMES));
        assert!(hour(DAY_FRAMES - 1) < 24.0);
    }

    #[test]
    fn batas_fase_nama_hari() {
        assert_eq!(phase_name(0.0), "Malam");
        assert_eq!(phase_name(4.99), "Malam");
        assert_eq!(phase_name(5.0), "Pagi");
        assert_eq!(phase_name(9.99), "Pagi");
        assert_eq!(phase_name(10.0), "Siang");
        assert_eq!(phase_name(14.99), "Siang");
        assert_eq!(phase_name(15.0), "Sore");
        assert_eq!(phase_name(17.99), "Sore");
        assert_eq!(phase_name(18.0), "Senja");
        assert_eq!(phase_name(20.99), "Senja");
        assert_eq!(phase_name(21.0), "Malam");
        assert_eq!(phase_name(24.0), "Malam");
    }

    #[test]
    fn tint_mengikuti_batas_fase() {
        // Malam penuh sebelum fajar dan sesudah senja.
        assert_eq!(alpha_at(0.0), 96);
        assert_eq!(alpha_at(4.9), 96);
        assert_eq!(alpha_at(19.0), 96);
        assert_eq!(alpha_at(23.9), 96);
        // Fajar: alpha turun bertahap menuju siang.
        let fajar_awal = alpha_at(5.0);
        let fajar_tengah = alpha_at(6.0);
        assert!(fajar_tengah < fajar_awal);
        assert!(alpha_at(6.5) < fajar_tengah);
        // Senja: tint menguat kembali.
        assert!(alpha_at(17.5) < alpha_at(18.5));
        assert!(alpha_at(18.5) < alpha_at(19.0));
    }

    #[test]
    fn tengah_hari_tanpa_tint() {
        for h in [7.0, 10.0, 12.0, 15.0, 17.0] {
            assert_eq!(
                tint(frame_at(h)).map_or(0, |(_, a)| a),
                0,
                "seharusnya tanpa tint pada jam {h}"
            );
        }
    }

    #[test]
    fn tint_deterministik() {
        for f in [
            0,
            500,
            4_800,
            8_400,
            14_400,
            20_400,
            22_800,
            27_000,
            DAY_FRAMES - 1,
        ] {
            assert_eq!(tint(f), tint(f), "tint berubah antar pemanggilan di frame {f}");
        }
    }

    #[test]
    fn tint_berubah_halus_tanpa_lompatan() {
        let mut prev = tint(0);
        for f in 1..=DAY_FRAMES {
            let cur = tint(f);
            if let (Some((c0, a0)), Some((c1, a1))) = (prev, cur) {
                assert!(a0.abs_diff(a1) <= 1, "alpha melompat di frame {f}");
                for ch in 0..3 {
                    assert!(c0[ch].abs_diff(c1[ch]) <= 2, "warna melompat di frame {f}");
                }
            }
            prev = cur;
        }
    }

    #[test]
    fn tint_alpha_tetap_rendah() {
        for f in (0..DAY_FRAMES).step_by(97) {
            if let Some((_, a)) = tint(f) {
                assert!(a <= 96, "alpha {a} terlalu pekat di frame {f}");
            }
        }
    }

    #[test]
    fn teks_jam_terformat_rapi() {
        assert_eq!(clock_text(START_FRAME), "08.00 · Pagi");
        // 30 menit = DAY_FRAMES / 48 frame.
        assert_eq!(clock_text(START_FRAME + DAY_FRAMES / 48), "08.30 · Pagi");
        assert_eq!(clock_text(0), "00.00 · Malam");
        assert_eq!(clock_text(DAY_FRAMES / 2), "12.00 · Siang");
        assert_eq!(clock_text(DAY_FRAMES - 1), "23.59 · Malam");
        assert_eq!(clock_text(DAY_FRAMES + START_FRAME), clock_text(START_FRAME));
    }
}

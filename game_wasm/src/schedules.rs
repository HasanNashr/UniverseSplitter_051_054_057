//! Jadwal harian NPC: posisi NPC mengikuti jam dunia.
//!
//! Posisi hasil jadwal disimpan di `GameEngine.npc_override` dan dibaca lewat
//! `npc_at()`; NPC tanpa jadwal tetap di posisi definisinya.
//!
//! Fondasi ini sengaja kosong; implementasi jadwal menjadi tugas agen jadwal.

use crate::GameEngine;

impl GameEngine {
    /// Hitung ulang posisi NPC untuk jam sekarang.
    /// Dipanggil tiap frame dari update() dan setelah load_map().
    pub(crate) fn sync_npc_schedule(&mut self) {
        // Diisi oleh agen jadwal: baca daftar jadwal, cocokkan jam, tulis
        // ke self.npc_override.
    }
}

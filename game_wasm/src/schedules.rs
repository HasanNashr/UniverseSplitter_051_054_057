//! Jadwal harian NPC: posisi NPC mengikuti jam dunia.
//!
//! Posisi hasil jadwal disimpan di `GameEngine.npc_override` dan dibaca lewat
//! `npc_at()`; NPC tanpa jadwal tetap di posisi definisinya.
//!
//! Satu stop berlaku pada rentang jam `[from, to)` dalam jam bulat 0..24.
//! Rentang yang melewati tengah malam ditulis `from > to` (mis. 18..5).

use crate::clock;
use crate::GameEngine;

/// Satu persinggahan harian: posisi NPC pada rentang jam `[from, to)`.
#[derive(Clone, Copy)]
pub struct ScheduleStop {
    pub from: u8,
    pub to: u8,
    pub x: f32,
    pub y: f32,
}

impl ScheduleStop {
    /// Apakah stop berlaku pada jam bulat 0..24.
    fn matches(&self, hour: u8) -> bool {
        if self.from < self.to {
            self.from <= hour && hour < self.to
        } else if self.from > self.to {
            // Rentang melewati tengah malam: 18..5 = 18-23 lalu 0-4.
            hour >= self.from || hour < self.to
        } else {
            // from == to adalah rentang kosong.
            false
        }
    }
}

/// Jadwal harian satu NPC; `npc` adalah indeks di `MAPS[map].npcs`.
#[derive(Clone, Copy)]
pub struct NpcSchedule {
    pub map: usize,
    pub npc: usize,
    pub stops: &'static [ScheduleStop],
}

/// Jam dunia sebagai jam bulat 0..24 (dibulatkan ke bawah).
pub(crate) fn hour_index(day_frame: u32) -> u8 {
    clock::hour(day_frame) as u8
}

/// Stop pertama yang berlaku pada `hour`, atau None bila tidak ada.
pub fn stop_at(stops: &[ScheduleStop], hour: u8) -> Option<&ScheduleStop> {
    stops.iter().find(|stop| stop.matches(hour))
}

/// Jadwal harian NPC di Vector Valley.
///
/// Hanya NPC wilayah perluasan yang dijadwalkan supaya NPC inti kampung tetap
/// di posisinya. Pagi hari NPC di rumah, siang pindah ke tempat kerja, dan
/// malam beristirahat di persinggahan lain; rentang malam melewati tengah
/// malam. Urutan stop menentukan prioritas bila rentang tumpang tindih.
pub static SCHEDULES: &[NpcSchedule] = &[
    // Hutan Titik (map 1): Penebang Rimba.
    NpcSchedule {
        map: 1,
        npc: 0,
        stops: &[
            // Pondok pagi (127,38).
            ScheduleStop { from: 5, to: 12, x: 2040.0, y: 616.0 },
            // Tebangan utara siang (127,35).
            ScheduleStop { from: 12, to: 18, x: 2032.0, y: 560.0 },
            // Api unggun barat daya malam (124,42).
            ScheduleStop { from: 18, to: 5, x: 1984.0, y: 672.0 },
        ],
    },
    // Danau Titik (map 2): Nelayan Es.
    NpcSchedule {
        map: 2,
        npc: 0,
        stops: &[
            // Tepi es pagi (76,29).
            ScheduleStop { from: 5, to: 12, x: 1224.0, y: 472.0 },
            // Jalan barat laut siang (72,26).
            ScheduleStop { from: 12, to: 18, x: 1152.0, y: 416.0 },
            // Lubang pancing timur malam (80,32).
            ScheduleStop { from: 18, to: 5, x: 1280.0, y: 512.0 },
        ],
    },
    // Gua Proyeksi (map 3): Penambang Hilang.
    NpcSchedule {
        map: 3,
        npc: 1,
        stops: &[
            // Mulut gua siang (58,53).
            ScheduleStop { from: 6, to: 18, x: 936.0, y: 856.0 },
            // Lorong barat malam (52,53).
            ScheduleStop { from: 18, to: 6, x: 832.0, y: 848.0 },
        ],
    },
    // Reruntuhan Resonansi (map 4): Arkeolog Gema.
    NpcSchedule {
        map: 4,
        npc: 1,
        stops: &[
            // Meja catatan pagi (67,57).
            ScheduleStop { from: 5, to: 12, x: 1080.0, y: 920.0 },
            // Lorong barat siang (64,57).
            ScheduleStop { from: 12, to: 18, x: 1024.0, y: 912.0 },
            // Serambi utara malam (67,52).
            ScheduleStop { from: 18, to: 5, x: 1072.0, y: 832.0 },
        ],
    },
    // Pasar Titik (map 6): Penjual Rempah.
    NpcSchedule {
        map: 6,
        npc: 5,
        stops: &[
            // Lapak pagi (63,58).
            ScheduleStop { from: 5, to: 12, x: 1016.0, y: 936.0 },
            // Jalan pasar siang (60,58).
            ScheduleStop { from: 12, to: 18, x: 960.0, y: 928.0 },
            // Gudang rempah malam (63,55).
            ScheduleStop { from: 18, to: 5, x: 1008.0, y: 880.0 },
        ],
    },
    // Pelabuhan Titik (map 7): Syabandar.
    NpcSchedule {
        map: 7,
        npc: 7,
        stops: &[
            // Dermaga siang (55,42).
            ScheduleStop { from: 6, to: 18, x: 888.0, y: 680.0 },
            // Jalan pelabuhan malam (55,37).
            ScheduleStop { from: 18, to: 6, x: 880.0, y: 592.0 },
        ],
    },
];

impl GameEngine {
    /// Hitung ulang posisi NPC untuk jam sekarang.
    /// Dipanggil tiap frame dari update() dan setelah load_map().
    pub(crate) fn sync_npc_schedule(&mut self) {
        self.npc_override.clear();
        let hour = hour_index(self.day_frame);
        for sched in SCHEDULES.iter().filter(|sched| sched.map == self.map_idx) {
            if let Some(stop) = stop_at(sched.stops, hour) {
                self.npc_override.push((sched.npc, stop.x, stop.y));
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::clock::DAY_FRAMES;
    use crate::world::MAPS;

    fn stop(from: u8, to: u8, x: f32, y: f32) -> ScheduleStop {
        ScheduleStop { from, to, x, y }
    }

    /// Mesin di peta `map` pada tengah jam `hour` agar aman dari pembulatan f32.
    fn engine_at(map: usize, hour: u32) -> GameEngine {
        let mut game = GameEngine::new(0.0, 0.0);
        game.load_map(map, MAPS[map].spawn);
        game.day_frame = hour * DAY_FRAMES / 24 + DAY_FRAMES / 48;
        game.sync_npc_schedule();
        game
    }

    #[test]
    fn stop_selection_handles_ranges_and_midnight() {
        let stops = [
            stop(6, 12, 1.0, 1.0),
            stop(12, 18, 2.0, 2.0),
            stop(18, 6, 3.0, 3.0),
        ];
        // from inklusif, to eksklusif.
        assert_eq!(stop_at(&stops, 6).map(|s| s.x), Some(1.0));
        assert_eq!(stop_at(&stops, 11).map(|s| s.x), Some(1.0));
        assert_eq!(stop_at(&stops, 12).map(|s| s.x), Some(2.0));
        assert_eq!(stop_at(&stops, 17).map(|s| s.x), Some(2.0));
        // Rentang malam melewati tengah malam.
        assert_eq!(stop_at(&stops, 18).map(|s| s.x), Some(3.0));
        assert_eq!(stop_at(&stops, 23).map(|s| s.x), Some(3.0));
        assert_eq!(stop_at(&stops, 0).map(|s| s.x), Some(3.0));
        assert_eq!(stop_at(&stops, 5).map(|s| s.x), Some(3.0));
        // Rentang kosong dan jam tanpa stop.
        assert!(stop_at(&[stop(9, 9, 0.0, 0.0)], 9).is_none());
        assert!(stop_at(&[stop(6, 12, 0.0, 0.0)], 12).is_none());
    }

    #[test]
    fn schedule_moves_npc_and_npc_at_reads_override() {
        // Penebang Rimba (Hutan Titik, NPC 0): pagi di pondok, siang di utara.
        let home = MAPS[1].npcs[0];
        let morning = engine_at(1, 8);
        assert_eq!((morning.npc_at(0).x, morning.npc_at(0).y), (home.x, home.y));

        let noon = engine_at(1, 13);
        let moved = noon.npc_at(0);
        assert_eq!((moved.x, moved.y), (2032.0, 560.0));
        assert_ne!((moved.x, moved.y), (home.x, home.y));
        assert_eq!(noon.npc_override.len(), 1);

        // Jam berganti: override dihitung ulang, bukan menumpuk yang lama.
        let mut game = noon;
        game.day_frame = 20 * DAY_FRAMES / 24 + DAY_FRAMES / 48;
        game.sync_npc_schedule();
        assert_eq!(game.npc_override.len(), 1);
        assert_eq!((game.npc_at(0).x, game.npc_at(0).y), (1984.0, 672.0));
    }

    #[test]
    fn npc_without_schedule_keeps_its_definition() {
        // Pengembara Daun (Hutan Titik, NPC 1) tidak dijadwalkan.
        let def = MAPS[1].npcs[1];
        let game = engine_at(1, 13);
        let npc = game.npc_at(1);
        assert_eq!((npc.x, npc.y), (def.x, def.y));
    }

    #[test]
    fn schedules_cover_each_hour_exactly_once() {
        for sched in SCHEDULES {
            for hour in 0..24 {
                let hits = sched.stops.iter().filter(|s| s.matches(hour)).count();
                assert_eq!(hits, 1, "map {} npc {} jam {}", sched.map, sched.npc, hour);
            }
        }
    }

    #[test]
    fn every_schedule_stop_is_walkable_and_clear() {
        for sched in SCHEDULES {
            assert!(sched.map < MAPS.len(), "peta {} tidak ada", sched.map);
            let map = &MAPS[sched.map];
            assert!(sched.npc < map.npcs.len(), "npc {} tidak ada di {}", sched.npc, map.name);
            assert!(!sched.stops.is_empty());

            for (i, s) in sched.stops.iter().enumerate() {
                let (tx, ty) = ((s.x / 16.0) as i32, (s.y / 16.0) as i32);
                // Di dalam peta.
                assert!(s.x >= 0.0 && s.y >= 0.0 && tx >= 0 && ty >= 0);
                assert!(s.x + 16.0 <= map.px_w() as f32, "stop {} keluar peta", i);
                assert!(s.y + 16.0 <= map.px_h() as f32, "stop {} keluar peta", i);
                // Tidak solid.
                assert!(!map.solid_at(tx, ty), "stop {} {} menabrak dinding", sched.npc, i);
                // Tidak menimpa portal.
                for p in map.portals {
                    let (pw, ph) = (p.w / 16, p.h / 16);
                    assert!(
                        !(tx >= p.x && tx < p.x + pw && ty >= p.y && ty < p.y + ph),
                        "stop {} {} menimpa portal ke {}",
                        sched.npc,
                        i,
                        p.target
                    );
                }
                // Tidak menimpa NPC lain.
                for (j, npc) in map.npcs.iter().enumerate() {
                    if j == sched.npc {
                        continue;
                    }
                    assert!(
                        (npc.x / 16.0) as i32 != tx || (npc.y / 16.0) as i32 != ty,
                        "stop {} {} menimpa NPC {}",
                        sched.npc,
                        i,
                        npc.name
                    );
                }
                // Tidak menimpa stop NPC berjadwal lain di peta yang sama.
                for other in SCHEDULES {
                    if other.map != sched.map || other.npc == sched.npc {
                        continue;
                    }
                    for os in other.stops {
                        assert!(
                            (os.x / 16.0) as i32 != tx || (os.y / 16.0) as i32 != ty,
                            "stop {} {} menimpa jadwal NPC {}",
                            sched.npc,
                            i,
                            other.npc
                        );
                    }
                }
                // Stop satu NPC saling berbeda.
                for (j, os) in sched.stops.iter().enumerate() {
                    if j <= i {
                        continue;
                    }
                    assert!(
                        (os.x / 16.0) as i32 != tx || (os.y / 16.0) as i32 != ty,
                        "stop {} {} dan {} sama",
                        sched.npc,
                        i,
                        j
                    );
                }
            }
        }
    }
}

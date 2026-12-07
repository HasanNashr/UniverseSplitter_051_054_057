//! Definisi dunia: peta, karakter, objek, portal, dan alur cerita.
//!
//! Tile: 0 rumput, 1 pohon/dinding, 2 lantai es, 3 wind zone,
//! 4 tall grass, 5 jalan tanah, 6 air, 7 bunga.

pub const MAP_W: usize = 15;
pub const MAP_H: usize = 10;

pub const FLAG_QUEST: u8 = 1;
pub const FLAG_ENDING: u8 = 2;
pub const FLAG_KEY: u8 = 4;
/// Relik dari peti di Reruntuhan Resonansi.
pub const FLAG_RELIC: u8 = 8;

#[derive(Clone, Copy)]
pub struct NpcDef {
    pub name: &'static str,
    pub x: f32,
    pub y: f32,
    pub dir_x: f32,
    pub dir_y: f32,
    /// Variasi palet sprite: 0 pemain, 1 biru, 2 hijau, 3 ungu.
    pub variant: u8,
    pub lines: &'static [&'static str],
    pub repeat_lines: &'static [&'static str],
    /// Bit flag yang dipasang setelah dialog pertama selesai (0 = tidak ada).
    pub set_flag: u8,
}

#[derive(Clone, Copy)]
pub struct TrainerDef {
    pub p1: (f32, f32),
    pub p2: (f32, f32),
    pub speed: f32,
}

#[derive(Clone, Copy)]
pub struct Portal {
    pub x: i32,
    pub y: i32,
    pub w: i32,
    pub h: i32,
    pub target: usize,
    pub spawn: (f32, f32),
}

/// Papan petunjuk yang bisa dibaca dengan tombol A.
#[derive(Clone, Copy)]
pub struct SignDef {
    pub x: i32,
    pub y: i32,
    pub text: &'static str,
}

/// Peti yang memberikan item (bit `flag`) saat dibuka.
#[derive(Clone, Copy)]
pub struct ChestDef {
    pub x: i32,
    pub y: i32,
    pub flag: u8,
    pub text: &'static str,
}

/// Peti kayu yang bisa didorong satu petak.
#[derive(Clone, Copy)]
pub struct CrateDef {
    pub x: i32,
    pub y: i32,
}

/// Lempeng batu: gerbang `gate` terbuka selama ada peti di atasnya.
#[derive(Clone, Copy)]
pub struct PlateDef {
    pub x: i32,
    pub y: i32,
    pub gate: u8,
}

/// Gerbang yang menutup jalur sampai syaratnya terpenuhi.
#[derive(Clone, Copy)]
pub struct GateDef {
    pub x: i32,
    pub y: i32,
    pub w: i32,
    pub h: i32,
    pub id: u8,
    /// Flag yang membuka gerbang ini (0 = hanya lewat lempeng).
    pub requires_flag: u8,
}

/// Musuh sederhana yang mengejar dan menyerang pemain.
#[derive(Clone, Copy)]
pub struct EnemyDef {
    pub x: f32,
    pub y: f32,
    pub hp: i32,
    pub speed: f32,
    /// Jenis visual: 0 slime, 1 wisp, 2 bat.
    pub kind: u8,
}

pub struct MapDef {
    pub name: &'static str,
    pub grid: [[u8; MAP_W]; MAP_H],
    pub spawn: (f32, f32),
    pub npcs: &'static [NpcDef],
    pub trainers: &'static [TrainerDef],
    pub portals: &'static [Portal],
    pub signs: &'static [SignDef],
    pub chests: &'static [ChestDef],
    pub crates: &'static [CrateDef],
    pub plates: &'static [PlateDef],
    pub gates: &'static [GateDef],
    pub enemies: &'static [EnemyDef],
}

static VILLAGE_NPCS: &[NpcDef] = &[
    NpcDef {
        name: "Kakek Vektor",
        x: 64.0,
        y: 64.0,
        dir_x: 0.0,
        dir_y: 1.0,
        variant: 1,
        lines: &[
            "Selamat datang di Kampung Vektor, pengembara.",
            "Kristal Proyeksi di gua timur sudah mulai redup.",
            "Hutan di selatan menyimpan peti tua berisi Kunci Danau.",
            "Bawa kunci itu, buka gerbang timur, lalu temui penjaga kristal.",
        ],
        repeat_lines: &[
            "Kunci Danau ada di peti hutan selatan. Gerbang timur hutan menunggunya.",
            "Danau Titik punya gerbang batu. Dorong peti ke lempengnya.",
        ],
        set_flag: FLAG_QUEST,
    },
    NpcDef {
        name: "Anak Vektor",
        x: 160.0,
        y: 96.0,
        dir_x: -1.0,
        dir_y: 0.0,
        variant: 2,
        lines: &[
            "Trainer di hutan berpatroli bolak-balik, lho.",
            "Arah pandang mereka vektor satuan. Kalau kena, muncul tanda seru!",
            "Tekan A atau Spasi untuk bicara, membaca papan, atau membuka peti.",
        ],
        repeat_lines: &[
            "Lantai es membuatmu meluncur. Tekan arah untuk mengubah momentum.",
        ],
        set_flag: 0,
    },
];

static FOREST_TRAINERS: &[TrainerDef] = &[
    TrainerDef {
        p1: (64.0, 64.0),
        p2: (160.0, 64.0),
        speed: 0.4,
    },
    TrainerDef {
        p1: (176.0, 32.0),
        p2: (176.0, 96.0),
        speed: 0.45,
    },
];

static LAKE_TRAINERS: &[TrainerDef] = &[TrainerDef {
    p1: (96.0, 32.0),
    p2: (160.0, 32.0),
    speed: 0.3,
}];

static CAVE_TRAINERS: &[TrainerDef] = &[TrainerDef {
    p1: (96.0, 80.0),
    p2: (96.0, 128.0),
    speed: 0.35,
}];

static CAVE_NPCS: &[NpcDef] = &[NpcDef {
    name: "Penjaga Kristal",
    x: 200.0,
    y: 112.0,
    dir_x: -1.0,
    dir_y: 0.0,
    variant: 3,
    lines: &[
        "Kau sampai juga, pengembara.",
        "Kristal Proyeksi menyala untuk mereka yang paham arah.",
        "Terimalah cahayanya.",
    ],
    repeat_lines: &["Cahaya kristal kini menyertaimu."],
    set_flag: FLAG_ENDING,
}];

static VILLAGE_PORTALS: &[Portal] = &[Portal {
    x: 160,
    y: 144,
    w: 32,
    h: 16,
    target: 1,
    spawn: (112.0, 24.0),
}];

static FOREST_PORTALS: &[Portal] = &[
    Portal {
        x: 96,
        y: 0,
        w: 32,
        h: 16,
        target: 0,
        spawn: (168.0, 128.0),
    },
    Portal {
        x: 224,
        y: 112,
        w: 16,
        h: 32,
        target: 2,
        spawn: (24.0, 48.0),
    },
];

static LAKE_PORTALS: &[Portal] = &[
    Portal {
        x: 0,
        y: 48,
        w: 16,
        h: 16,
        target: 1,
        spawn: (176.0, 120.0),
    },
    Portal {
        x: 224,
        y: 48,
        w: 16,
        h: 16,
        target: 3,
        spawn: (24.0, 48.0),
    },
];

static CAVE_PORTALS: &[Portal] = &[
    Portal {
        x: 0,
        y: 32,
        w: 16,
        h: 32,
        target: 2,
        spawn: (184.0, 48.0),
    },
    Portal {
        x: 208,
        y: 64,
        w: 16,
        h: 16,
        target: 4,
        spawn: (32.0, 80.0),
    },
];

static RUINS_PORTALS: &[Portal] = &[
    Portal {
        x: 0,
        y: 80,
        w: 16,
        h: 16,
        target: 3,
        spawn: (176.0, 64.0),
    },
    Portal {
        x: 224,
        y: 80,
        w: 16,
        h: 16,
        target: 5,
        spawn: (32.0, 80.0),
    },
];

static TOWER_PORTALS: &[Portal] = &[Portal {
    x: 0,
    y: 80,
    w: 16,
    h: 16,
    target: 4,
    spawn: (192.0, 80.0),
}];

static VILLAGE_SIGNS: &[SignDef] = &[SignDef {
    x: 5,
    y: 7,
    text: "Kolam Vektor. Air adalah dinding: vektor gerak tidak bisa menembusnya.",
}];

static FOREST_SIGNS: &[SignDef] = &[SignDef {
    x: 11,
    y: 4,
    text: "Gerbang timur terkunci. Kunci Danau tersimpan di peti tua sebelah barat.",
}];

static LAKE_SIGNS: &[SignDef] = &[SignDef {
    x: 2,
    y: 6,
    text: "Danau Titik. Dorong peti kayu ke lempeng batu agar gerbang timur terbuka.",
}];

static CAVE_SIGNS: &[SignDef] = &[SignDef {
    x: 2,
    y: 4,
    text: "Gua Proyeksi. Lantai es menyimpan momentum; angin menambah vektor kecepatan.",
}];

static FOREST_CHESTS: &[ChestDef] = &[ChestDef {
    x: 2,
    y: 7,
    flag: FLAG_KEY,
    text: "Kamu menemukan Kunci Danau!",
}];

static LAKE_CRATES: &[CrateDef] = &[CrateDef { x: 5, y: 8 }];

static LAKE_PLATES: &[PlateDef] = &[PlateDef {
    x: 8,
    y: 8,
    gate: 2,
}];

static FOREST_GATES: &[GateDef] = &[GateDef {
    x: 13,
    y: 7,
    w: 1,
    h: 2,
    id: 1,
    requires_flag: FLAG_KEY,
}];

static LAKE_GATES: &[GateDef] = &[GateDef {
    x: 13,
    y: 3,
    w: 1,
    h: 1,
    id: 2,
    requires_flag: 0,
}];

static FOREST_ENEMIES: &[EnemyDef] = &[EnemyDef {
    x: 128.0,
    y: 80.0,
    hp: 40,
    speed: 0.25,
    kind: 0,
}];

static LAKE_ENEMIES: &[EnemyDef] = &[EnemyDef {
    x: 160.0,
    y: 96.0,
    hp: 45,
    speed: 0.25,
    kind: 1,
}];

static CAVE_ENEMIES: &[EnemyDef] = &[EnemyDef {
    x: 144.0,
    y: 112.0,
    hp: 50,
    speed: 0.2,
    kind: 2,
}];

static RUINS_NPCS: &[NpcDef] = &[NpcDef {
    name: "Juru Gema",
    x: 32.0,
    y: 48.0,
    dir_x: 0.0,
    dir_y: 1.0,
    variant: 3,
    lines: &[
        "Batu di sini memantulkan setiap langkah, pengembara.",
        "Angin di lorong tengah mendorong ke timur, lalu es membuatmu meluncur.",
        "Berhenti di batu kasar sebelum tepi, atau arus melemparmu ke Menara Prisma.",
        "Peti tua di utara menyimpan relik. Jejak musuh menunggu di ruang selatan.",
    ],
    repeat_lines: &["Gema dari Menara Prisma terdengar sampai ke sini."],
    set_flag: 0,
}];

static RUINS_CHESTS: &[ChestDef] = &[ChestDef {
    x: 12,
    y: 2,
    flag: FLAG_RELIC,
    text: "Kau membuka peti tua dan menemukan Relik Gema.",
}];

static RUINS_ENEMIES: &[EnemyDef] = &[
    // Penjaga diam: menghadang lorong selatan kiri dan kanan.
    EnemyDef {
        x: 24.0,
        y: 128.0,
        hp: 45,
        speed: 0.0,
        kind: 1,
    },
    EnemyDef {
        x: 208.0,
        y: 128.0,
        hp: 45,
        speed: 0.0,
        kind: 2,
    },
];

static TOWER_ENEMIES: &[EnemyDef] = &[EnemyDef {
    x: 208.0,
    y: 80.0,
    hp: 120,
    speed: 0.4,
    kind: 4,
}];

pub static MAPS: &[MapDef] = &[
    MapDef {
        name: "Kampung Vektor",
        grid: [
            [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
            [1, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 1],
            [1, 5, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 5, 1],
            [1, 5, 0, 7, 7, 0, 0, 0, 0, 0, 0, 7, 7, 5, 1],
            [1, 5, 0, 7, 7, 0, 0, 0, 0, 0, 0, 7, 7, 5, 1],
            [1, 5, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 5, 1],
            [1, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 1],
            [1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1],
            [1, 0, 0, 6, 6, 6, 6, 6, 6, 0, 0, 0, 0, 0, 1],
            [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 5, 5, 1, 1, 1],
        ],
        spawn: (112.0, 120.0),
        npcs: VILLAGE_NPCS,
        trainers: &[],
        portals: VILLAGE_PORTALS,
        signs: VILLAGE_SIGNS,
        chests: &[],
        crates: &[],
        plates: &[],
        gates: &[],
        enemies: &[],
    },
    MapDef {
        name: "Hutan Titik",
        grid: [
            [1, 1, 1, 1, 1, 1, 5, 5, 1, 1, 1, 1, 1, 1, 1],
            [1, 4, 4, 4, 0, 0, 0, 0, 0, 0, 0, 4, 4, 4, 1],
            [1, 4, 4, 4, 0, 1, 1, 0, 0, 1, 1, 4, 4, 4, 1],
            [1, 4, 4, 0, 0, 1, 1, 0, 0, 1, 1, 0, 4, 4, 1],
            [1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1],
            [1, 0, 4, 4, 0, 0, 0, 0, 0, 0, 0, 4, 4, 0, 1],
            [1, 0, 4, 4, 0, 1, 1, 0, 1, 1, 0, 4, 4, 0, 1],
            [1, 0, 0, 0, 0, 1, 1, 0, 1, 1, 0, 0, 0, 0, 5],
            [1, 0, 6, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 5],
            [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        ],
        spawn: (112.0, 24.0),
        npcs: &[],
        trainers: FOREST_TRAINERS,
        portals: FOREST_PORTALS,
        signs: FOREST_SIGNS,
        chests: FOREST_CHESTS,
        crates: &[],
        plates: &[],
        gates: FOREST_GATES,
        enemies: FOREST_ENEMIES,
    },
    MapDef {
        name: "Danau Titik",
        grid: [
            [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
            [1, 4, 4, 2, 2, 2, 2, 2, 2, 2, 2, 2, 4, 4, 1],
            [1, 4, 0, 0, 2, 2, 2, 2, 2, 2, 2, 0, 0, 1, 1],
            [5, 0, 0, 0, 0, 2, 2, 2, 2, 2, 0, 0, 0, 0, 5],
            [1, 0, 6, 6, 6, 0, 2, 2, 2, 0, 6, 6, 6, 1, 1],
            [1, 0, 6, 6, 6, 0, 0, 2, 0, 0, 6, 6, 6, 0, 1],
            [1, 0, 0, 0, 0, 0, 2, 2, 2, 0, 0, 0, 0, 0, 1],
            [1, 2, 2, 0, 0, 2, 2, 2, 2, 2, 0, 0, 2, 2, 1],
            [1, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 2, 1],
            [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        ],
        spawn: (24.0, 48.0),
        npcs: &[],
        trainers: LAKE_TRAINERS,
        portals: LAKE_PORTALS,
        signs: LAKE_SIGNS,
        chests: &[],
        crates: LAKE_CRATES,
        plates: LAKE_PLATES,
        gates: LAKE_GATES,
        enemies: LAKE_ENEMIES,
    },
    MapDef {
        name: "Gua Proyeksi",
        grid: [
            [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
            [1, 2, 2, 2, 0, 0, 2, 2, 2, 2, 0, 0, 0, 0, 1],
            [1, 2, 2, 2, 0, 0, 2, 2, 2, 2, 0, 3, 3, 0, 1],
            [5, 2, 2, 0, 0, 0, 0, 2, 2, 0, 0, 3, 3, 0, 1],
            [1, 0, 0, 0, 1, 1, 0, 0, 0, 0, 0, 0, 0, 5, 1],
            [1, 0, 2, 2, 1, 1, 0, 2, 2, 2, 0, 0, 0, 0, 1],
            [1, 0, 2, 2, 0, 0, 0, 2, 2, 2, 0, 2, 2, 2, 1],
            [1, 0, 2, 2, 0, 0, 0, 0, 0, 0, 0, 2, 2, 2, 1],
            [1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 2, 2, 1],
            [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        ],
        spawn: (24.0, 48.0),
        npcs: CAVE_NPCS,
        trainers: CAVE_TRAINERS,
        portals: CAVE_PORTALS,
        signs: CAVE_SIGNS,
        chests: &[],
        crates: &[],
        plates: &[],
        gates: &[],
        enemies: CAVE_ENEMIES,
    },
    MapDef {
        name: "Reruntuhan Resonansi",
        grid: [
            [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
            [1, 0, 0, 7, 0, 1, 1, 1, 1, 1, 0, 7, 0, 0, 1],
            [1, 0, 5, 5, 0, 1, 6, 6, 6, 1, 0, 5, 5, 0, 1],
            [1, 0, 5, 5, 0, 1, 6, 6, 6, 1, 0, 5, 5, 0, 1],
            [1, 0, 5, 1, 1, 1, 1, 1, 1, 1, 1, 1, 5, 0, 1],
            // Lorong utama: angin ke timur, es, lalu batu untuk berhenti.
            [5, 5, 5, 5, 3, 3, 3, 2, 2, 2, 2, 5, 5, 5, 5],
            [1, 5, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 5, 1],
            [1, 5, 0, 0, 0, 1, 6, 6, 6, 1, 0, 0, 0, 5, 1],
            [1, 0, 0, 0, 7, 1, 1, 1, 1, 1, 7, 0, 0, 0, 1],
            [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        ],
        spawn: (32.0, 80.0),
        npcs: RUINS_NPCS,
        trainers: &[],
        portals: RUINS_PORTALS,
        signs: &[],
        chests: RUINS_CHESTS,
        crates: &[],
        plates: &[],
        gates: &[],
        enemies: RUINS_ENEMIES,
    },
    MapDef {
        name: "Menara Prisma",
        grid: [
            [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
            [1, 0, 0, 1, 1, 0, 0, 7, 7, 0, 0, 1, 1, 0, 1],
            [1, 0, 0, 1, 1, 0, 5, 5, 5, 5, 0, 1, 1, 0, 1],
            [1, 0, 0, 0, 0, 0, 5, 0, 0, 5, 0, 0, 0, 0, 1],
            [1, 0, 0, 1, 1, 0, 5, 0, 0, 5, 0, 1, 1, 0, 1],
            [5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 1],
            [1, 0, 0, 1, 1, 0, 5, 0, 0, 5, 0, 1, 1, 0, 1],
            [1, 0, 0, 0, 0, 0, 5, 0, 0, 5, 0, 0, 0, 0, 1],
            [1, 0, 0, 1, 1, 0, 5, 5, 5, 5, 0, 1, 1, 0, 1],
            [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        ],
        spawn: (32.0, 80.0),
        npcs: &[],
        trainers: &[],
        portals: TOWER_PORTALS,
        signs: &[],
        chests: &[],
        crates: &[],
        plates: &[],
        gates: &[],
        enemies: TOWER_ENEMIES,
    },
];

#[cfg(test)]
mod tests {
    use super::*;
    use crate::{GameEngine, BTN_A, BTN_DOWN, BTN_LEFT, BTN_RIGHT, BTN_UP};

    fn tick(game: &mut GameEngine, input: u8, frames: usize) {
        game.set_input(input);
        for _ in 0..frames {
            game.update();
        }
    }

    fn walk_to_map(game: &mut GameEngine, direction: u8, target: usize) {
        game.set_input(direction);
        for _ in 0..500 {
            game.update();
            assert!(
                game.battle.is_none(),
                "battle interrupted the main connector"
            );
            if game.get_map_index() == target {
                assert!(!game.hits_wall(game.get_pos_x(), game.get_pos_y()));
                return;
            }
        }
        panic!(
            "map {target} unreachable at ({}, {})",
            game.get_pos_x(),
            game.get_pos_y()
        );
    }

    #[test]
    fn cave_ruins_and_tower_connect_in_both_directions() {
        let mut game = GameEngine::new(0.0, 0.0);
        game.flags = FLAG_ENDING;
        game.load_map(3, (176.0, 64.0));
        walk_to_map(&mut game, BTN_RIGHT, 4);
        walk_to_map(&mut game, BTN_RIGHT, 5);
        walk_to_map(&mut game, BTN_LEFT, 4);
        walk_to_map(&mut game, BTN_LEFT, 3);
    }

    #[test]
    fn ruins_wind_carries_a_coasting_player_to_the_stone_brake() {
        let mut game = GameEngine::new(0.0, 0.0);
        game.load_map(4, (64.0, 80.0));
        tick(&mut game, 0, 200);
        assert!((168.0..169.0).contains(&game.get_pos_x()));
        assert_eq!(game.get_pos_y(), 80.0);
        assert!(game.battle.is_none());
    }

    #[test]
    fn ruins_has_a_reachable_guide_and_optional_relic() {
        let mut game = GameEngine::new(0.0, 0.0);
        game.load_map(4, (32.0, 80.0));
        tick(&mut game, BTN_UP, 34);
        tick(&mut game, BTN_A, 1);
        assert_eq!(game.dialogue.as_ref().map(|d| d.speaker), Some("Juru Gema"));

        game.load_map(4, (192.0, 80.0));
        tick(&mut game, BTN_UP, 52);
        tick(&mut game, BTN_A, 1);
        assert_eq!(game.flags, 8);
    }

    #[test]
    fn ruins_southern_detours_lead_to_encounters() {
        let mut game = GameEngine::new(0.0, 0.0);
        for (x, direction, kind) in [(32.0, BTN_LEFT, 1), (192.0, BTN_RIGHT, 2)] {
            game.load_map(4, (x, 80.0));
            tick(&mut game, direction, 18);
            tick(&mut game, BTN_DOWN, 100);
            assert_eq!(game.battle.as_ref().map(|b| b.kind), Some(kind));
        }
    }

    #[test]
    fn tower_approach_reaches_the_prism_boss() {
        let mut game = GameEngine::new(0.0, 0.0);
        game.load_map(5, MAPS.get(5).map_or((32.0, 80.0), |m| m.spawn));
        tick(&mut game, BTN_RIGHT, 300);
        assert_eq!(game.battle.as_ref().map(|b| b.kind), Some(4));
    }
}

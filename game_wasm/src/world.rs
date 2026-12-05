//! Definisi dunia: peta, karakter, portal, dan alur cerita.
//!
//! Tile: 0 rumput, 1 pohon/dinding, 2 lantai es, 3 wind zone,
//! 4 tall grass, 5 jalan tanah, 6 air, 7 bunga.

pub const MAP_W: usize = 15;
pub const MAP_H: usize = 10;

pub const FLAG_QUEST: u8 = 1;
pub const FLAG_ENDING: u8 = 2;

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

pub struct MapDef {
    pub name: &'static str,
    pub grid: [[u8; MAP_W]; MAP_H],
    pub spawn: (f32, f32),
    pub npcs: &'static [NpcDef],
    pub trainers: &'static [TrainerDef],
    pub portals: &'static [Portal],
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
            "Susuri hutan di selatan kampung, lalu gua di sisi timurnya.",
            "Bawa kembali cahayanya, ya.",
        ],
        repeat_lines: &[
            "Gua Proyeksi ada di timur hutan. Hati-hati pada lantai es.",
            "Di sana angin mendorong langkahmu. Ikuti arah vektornya.",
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
            "Tekan A atau Spasi untuk bicara dengan orang di dekatmu.",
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
        speed: 0.8,
    },
    TrainerDef {
        p1: (176.0, 32.0),
        p2: (176.0, 96.0),
        speed: 1.0,
    },
];

static CAVE_TRAINERS: &[TrainerDef] = &[TrainerDef {
    p1: (96.0, 80.0),
    p2: (96.0, 128.0),
    speed: 0.7,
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
    x: 96,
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
        spawn: (112.0, 128.0),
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

static CAVE_PORTALS: &[Portal] = &[Portal {
    x: 0,
    y: 32,
    w: 16,
    h: 32,
    target: 1,
    spawn: (208.0, 120.0),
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
            [1, 0, 0, 0, 6, 6, 6, 6, 6, 6, 0, 0, 0, 0, 1],
            [1, 1, 1, 1, 1, 1, 5, 5, 1, 1, 1, 1, 1, 1, 1],
        ],
        spawn: (112.0, 120.0),
        npcs: VILLAGE_NPCS,
        trainers: &[],
        portals: VILLAGE_PORTALS,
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
    },
    MapDef {
        name: "Gua Proyeksi",
        grid: [
            [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
            [1, 2, 2, 2, 0, 0, 2, 2, 2, 2, 0, 0, 0, 0, 1],
            [1, 2, 2, 2, 0, 0, 2, 2, 2, 2, 0, 3, 3, 0, 1],
            [5, 2, 2, 0, 0, 0, 0, 2, 2, 0, 0, 3, 3, 0, 1],
            [1, 0, 0, 0, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1],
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
    },
];

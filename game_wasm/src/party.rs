//! Definisi party pemain: statistik dasar dan kit skill tiap anggota.

#[derive(Clone, Copy, PartialEq)]
pub enum SkillKind {
    Attack,
    Heavy,
    Heal,
    Guard,
}

#[derive(Clone, Copy)]
pub struct SkillDef {
    pub name: &'static str,
    pub cost: i32,
    pub power: i32,
    pub kind: SkillKind,
}

pub struct AllyDef {
    pub name: &'static str,
    pub role: &'static str,
    pub variant: u8,
    pub max_hp: i32,
    pub atk: i32,
    pub def: i32,
    pub speed: f32,
    pub skills: &'static [SkillDef],
}

static VEKTOR_SKILLS: &[SkillDef] = &[
    SkillDef {
        name: "TEBAS",
        cost: 0,
        power: 10,
        kind: SkillKind::Attack,
    },
    SkillDef {
        name: "HANTAM",
        cost: 2,
        power: 22,
        kind: SkillKind::Heavy,
    },
    SkillDef {
        name: "TANGKIS",
        cost: 1,
        power: 0,
        kind: SkillKind::Guard,
    },
];

static LINA_SKILLS: &[SkillDef] = &[
    SkillDef {
        name: "API",
        cost: 2,
        power: 20,
        kind: SkillKind::Heavy,
    },
    SkillDef {
        name: "SEMBUH",
        cost: 2,
        power: 25,
        kind: SkillKind::Heal,
    },
];

static BRAM_SKILLS: &[SkillDef] = &[
    SkillDef {
        name: "PUKUL",
        cost: 1,
        power: 14,
        kind: SkillKind::Attack,
    },
    SkillDef {
        name: "TAMENG",
        cost: 1,
        power: 0,
        kind: SkillKind::Guard,
    },
    SkillDef {
        name: "HANTAM BESI",
        cost: 3,
        power: 28,
        kind: SkillKind::Heavy,
    },
];

static SARI_SKILLS: &[SkillDef] = &[
    SkillDef {
        name: "PULIH",
        cost: 2,
        power: 30,
        kind: SkillKind::Heal,
    },
    SkillDef {
        name: "ANGIN",
        cost: 1,
        power: 12,
        kind: SkillKind::Attack,
    },
];

pub static PARTY: &[AllyDef] = &[
    AllyDef {
        name: "Vektor",
        role: "Penebas",
        variant: 0,
        max_hp: 90,
        atk: 12,
        def: 4,
        speed: 6.0,
        skills: VEKTOR_SKILLS,
    },
    AllyDef {
        name: "Lina",
        role: "Penyihir",
        variant: 1,
        max_hp: 70,
        atk: 14,
        def: 3,
        speed: 9.0,
        skills: LINA_SKILLS,
    },
    AllyDef {
        name: "Bram",
        role: "Penjaga",
        variant: 2,
        max_hp: 120,
        atk: 10,
        def: 7,
        speed: 4.0,
        skills: BRAM_SKILLS,
    },
    AllyDef {
        name: "Sari",
        role: "Penyembuh",
        variant: 3,
        max_hp: 75,
        atk: 9,
        def: 4,
        speed: 7.0,
        skills: SARI_SKILLS,
    },
];

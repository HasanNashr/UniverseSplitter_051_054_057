//! Definisi party pemain: statistik dasar dan kit skill tiap anggota.

#[derive(Clone, Copy, PartialEq)]
pub enum SkillKind {
    Attack,
    Heavy,
    Heal,
    Guard,
}

#[derive(Clone, Copy)]
pub enum StatusEffect {
    Burn,
    Poison,
}

impl StatusEffect {
    pub fn label(self) -> &'static str {
        match self {
            Self::Burn => "Bakar",
            Self::Poison => "Racun",
        }
    }

    pub fn turns(self) -> u8 {
        match self {
            Self::Burn => 2,
            Self::Poison => 3,
        }
    }

    pub fn tick(self, turns: &mut u8) -> i32 {
        if *turns == 0 {
            return 0;
        }
        *turns -= 1;
        match self {
            Self::Burn => 4,
            Self::Poison => 3,
        }
    }
}

#[derive(Clone, Copy)]
pub struct SkillDef {
    pub name: &'static str,
    pub cost: i32,
    pub power: i32,
    pub kind: SkillKind,
    pub status: Option<StatusEffect>,
}

pub const MASTERY_SKILLS: [SkillDef; 4] = [
    SkillDef { name: "Sayatan Resultan", cost: 5, power: 24, kind: SkillKind::Attack, status: None },
    SkillDef { name: "Ledakan Resonansi", cost: 5, power: 25, kind: SkillKind::Heavy, status: Some(StatusEffect::Burn) },
    SkillDef { name: "Tumbukan Normal", cost: 5, power: 26, kind: SkillKind::Heavy, status: None },
    SkillDef { name: "Pulih Harmonik", cost: 5, power: 36, kind: SkillKind::Heal, status: None },
];

#[derive(serde::Serialize)]
pub struct EquipmentDef {
    pub name: &'static str,
    pub atk: i32,
    pub def: i32,
}

// Indeks dipakai untuk pilihan per akun; tambahkan item baru di akhir.
pub static EQUIPMENT: &[EquipmentDef] = &[
    EquipmentDef { name: "Tanpa perlengkapan", atk: 0, def: 0 },
    EquipmentDef { name: "Lencana Daya", atk: 4, def: 0 },
    EquipmentDef { name: "Jubah Pelindung", atk: 0, def: 4 },
];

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
        status: None,
        cost: 0,
        power: 10,
        kind: SkillKind::Attack,
    },
    SkillDef {
        name: "HANTAM",
        status: None,
        cost: 2,
        power: 22,
        kind: SkillKind::Heavy,
    },
    SkillDef {
        name: "TANGKIS",
        status: None,
        cost: 1,
        power: 0,
        kind: SkillKind::Guard,
    },
];

static LINA_SKILLS: &[SkillDef] = &[
    SkillDef {
        name: "API",
        status: Some(StatusEffect::Burn),
        cost: 2,
        power: 20,
        kind: SkillKind::Heavy,
    },
    SkillDef {
        name: "SEMBUH",
        status: None,
        cost: 2,
        power: 25,
        kind: SkillKind::Heal,
    },
    SkillDef {
        name: "BISA",
        status: Some(StatusEffect::Poison),
        cost: 2,
        power: 14,
        kind: SkillKind::Attack,
    },
];

static BRAM_SKILLS: &[SkillDef] = &[
    SkillDef {
        name: "PUKUL",
        status: None,
        cost: 1,
        power: 14,
        kind: SkillKind::Attack,
    },
    SkillDef {
        name: "TAMENG",
        status: None,
        cost: 1,
        power: 0,
        kind: SkillKind::Guard,
    },
    SkillDef {
        name: "HANTAM BESI",
        status: None,
        cost: 3,
        power: 28,
        kind: SkillKind::Heavy,
    },
];

static SARI_SKILLS: &[SkillDef] = &[
    SkillDef {
        name: "PULIH",
        status: None,
        cost: 2,
        power: 30,
        kind: SkillKind::Heal,
    },
    SkillDef {
        name: "ANGIN",
        status: None,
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

/// Job yang bisa dipakai sebagai job utama (bawaan) atau job sekunder.
pub struct JobDef {
    pub name: &'static str,
    /// Singkatan pendek untuk HUD/menu sempit.
    pub short: &'static str,
    pub color: [u8; 3],
    pub skills: &'static [SkillDef],
}

pub static JOBS: &[JobDef] = &[
    JobDef {
        name: "Penebas",
        short: "TBS",
        color: [230, 120, 90],
        skills: VEKTOR_SKILLS,
    },
    JobDef {
        name: "Penyihir",
        short: "SIH",
        color: [180, 110, 230],
        skills: LINA_SKILLS,
    },
    JobDef {
        name: "Penjaga",
        short: "JGA",
        color: [90, 200, 120],
        skills: BRAM_SKILLS,
    },
    JobDef {
        name: "Penyembuh",
        short: "SBH",
        color: [80, 200, 210],
        skills: SARI_SKILLS,
    },
];

/// Indeks job utama seorang anggota, diturunkan dari perannya.
pub fn base_job(ally: usize) -> usize {
    PARTY
        .get(ally)
        .and_then(|a| JOBS.iter().position(|j| j.name == a.role))
        .unwrap_or(0)
}

/// Skill job utama ditambah skill job sekunder, tanpa duplikat nama.
pub fn skills_with_secondary(ally: usize, secondary: Option<usize>) -> Vec<SkillDef> {
    let Some(def) = PARTY.get(ally) else {
        return Vec::new();
    };
    let mut out: Vec<SkillDef> = def.skills.to_vec();
    if let Some(job) = secondary {
        if job != base_job(ally) {
            for skill in JOBS.get(job).map(|j| j.skills).unwrap_or(&[]) {
                if !out.iter().any(|s| s.name == skill.name) {
                    out.push(*skill);
                }
            }
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn base_job_follows_the_party_role() {
        for (i, ally) in PARTY.iter().enumerate() {
            assert_eq!(JOBS[base_job(i)].name, ally.role);
        }
    }

    #[test]
    fn secondary_job_adds_skills_without_duplicates() {
        let base = skills_with_secondary(0, None);
        let mixed = skills_with_secondary(0, Some(1));
        assert_eq!(base.len(), VEKTOR_SKILLS.len());
        assert!(mixed.len() > base.len());
        let names: Vec<_> = mixed.iter().map(|s| s.name).collect();
        for name in ["TEBAS", "HANTAM", "TANGKIS", "API", "SEMBUH"] {
            assert_eq!(names.iter().filter(|n| **n == name).count(), 1, "{name} duplikat");
        }
    }

    #[test]
    fn same_job_as_base_is_ignored() {
        let base = skills_with_secondary(2, None);
        let same = skills_with_secondary(2, Some(base_job(2)));
        assert_eq!(base.len(), same.len());
    }
}

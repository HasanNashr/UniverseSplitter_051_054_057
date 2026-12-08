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

/// Satu skill yang bisa dipelajari dari pohon job dengan JP.
///
/// `requires` menunjuk indeks lain di pohon job yang sama. `index` di pohon
/// adalah bit stabil untuk simpanan (bitmask `learned`), jadi entri hanya boleh
/// ditambah di akhir, tidak boleh diurutkan ulang.
#[derive(Clone, Copy)]
pub struct LearnableSkill {
    pub skill: SkillDef,
    pub jp_cost: u8,
    pub requires: Option<u8>,
}

static PENEBAS_TREE: &[LearnableSkill] = &[
    LearnableSkill {
        skill: SkillDef { name: "Tebasan Silang", cost: 2, power: 20, kind: SkillKind::Attack, status: None },
        jp_cost: 5,
        requires: None,
    },
    LearnableSkill {
        skill: SkillDef { name: "Putaran Vektor", cost: 3, power: 30, kind: SkillKind::Heavy, status: None },
        jp_cost: 7,
        requires: Some(0),
    },
];

static PENYIHIR_TREE: &[LearnableSkill] = &[
    LearnableSkill {
        skill: SkillDef { name: "Nyala Membara", cost: 3, power: 24, kind: SkillKind::Heavy, status: Some(StatusEffect::Burn) },
        jp_cost: 5,
        requires: None,
    },
    LearnableSkill {
        skill: SkillDef { name: "Kabut Racun", cost: 3, power: 18, kind: SkillKind::Attack, status: Some(StatusEffect::Poison) },
        jp_cost: 7,
        requires: Some(0),
    },
];

static PENJAGA_TREE: &[LearnableSkill] = &[
    LearnableSkill {
        skill: SkillDef { name: "Benteng Baja", cost: 1, power: 0, kind: SkillKind::Guard, status: None },
        jp_cost: 5,
        requires: None,
    },
    LearnableSkill {
        skill: SkillDef { name: "Hantaman Perisai", cost: 3, power: 30, kind: SkillKind::Heavy, status: None },
        jp_cost: 7,
        requires: Some(0),
    },
];

static PENYEMBUH_TREE: &[LearnableSkill] = &[
    LearnableSkill {
        skill: SkillDef { name: "Embun Pagi", cost: 2, power: 28, kind: SkillKind::Heal, status: None },
        jp_cost: 5,
        requires: None,
    },
    LearnableSkill {
        skill: SkillDef { name: "Angin Sembuh", cost: 3, power: 36, kind: SkillKind::Heal, status: None },
        jp_cost: 7,
        requires: Some(0),
    },
];

/// Pohon skill per indeks job (sejajar dengan `JOBS`).
pub static JOB_TREES: &[&[LearnableSkill]] = &[PENEBAS_TREE, PENYIHIR_TREE, PENJAGA_TREE, PENYEMBUH_TREE];

pub fn tree(job: usize) -> &'static [LearnableSkill] {
    JOB_TREES.get(job).copied().unwrap_or(&[])
}

/// Bitmask semua entri yang ada di pohon satu job.
pub fn tree_mask(job: usize) -> u32 {
    let len = tree(job).len().min(32);
    if len == 32 { u32::MAX } else { (1u32 << len) - 1 }
}

/// Total JP yang sudah terpakai untuk bitmask `learned` pada satu job.
pub fn spent_jp(job: usize, learned: u32) -> u8 {
    tree(job)
        .iter()
        .enumerate()
        .filter(|(i, _)| learned & (1 << i) != 0)
        .map(|(_, entry)| entry.jp_cost)
        .fold(0u8, u8::saturating_add)
}

/// Bitmask valid: hanya entri yang ada dan prasyaratnya ikut terpelajari.
pub fn valid_learned(job: usize, learned: u32) -> bool {
    if learned & !tree_mask(job) != 0 {
        return false;
    }
    tree(job).iter().enumerate().all(|(i, entry)| {
        learned & (1 << i) == 0 || entry.requires.map_or(true, |req| learned & (1 << req) != 0)
    })
}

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

    #[test]
    fn job_skill_trees_are_stable_and_prerequisite_closed() {
        let existing: Vec<&str> = JOBS
            .iter()
            .flat_map(|job| job.skills.iter().map(|skill| skill.name))
            .chain(MASTERY_SKILLS.iter().map(|skill| skill.name))
            .collect();
        for job in 0..JOBS.len() {
            let tree = tree(job);
            assert!(!tree.is_empty(), "job {job} tanpa pohon skill");
            assert_eq!(tree_mask(job), (1u32 << tree.len()) - 1);
            for (i, entry) in tree.iter().enumerate() {
                assert!(entry.jp_cost > 0);
                assert!(!existing.contains(&entry.skill.name), "{} bentrok nama skill lama", entry.skill.name);
                if let Some(req) = entry.requires {
                    assert!((req as usize) < i, "prasyarat harus entri sebelumnya");
                }
                for other in &tree[i + 1..] {
                    assert_ne!(entry.skill.name, other.skill.name, "nama skill pohon duplikat");
                }
            }
            assert!(valid_learned(job, tree_mask(job)));
            assert_eq!(spent_jp(job, tree_mask(job)), tree.iter().map(|entry| entry.jp_cost).sum::<u8>());
            assert!(!valid_learned(job, 1 << tree.len()), "bit di luar pohon ditolak");
        }
    }

    #[test]
    fn learned_mask_requires_its_prerequisite() {
        let job = 0;
        assert!(!valid_learned(job, 0b10), "entri kedua butuh entri pertama");
        assert!(valid_learned(job, 0b11));
    }
}

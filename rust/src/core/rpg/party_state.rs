use godot::prelude::*;

use crate::core::rpg::result::{
    array_dict, dict_array, dict_dict, variant_f64, variant_i64, variant_str, VvResult,
};

/// Port of `core/rpg/party_state.gd`: party, jobs, equipment and talisman
/// state. Combat/progression rules are the only authority for mutation;
/// previews never touch the stored values.
/// effective atk = base atk + equipment atk (same for def), per progression.json.
///
/// Job progress (`RpgJobProgress`) is not ported yet, so the jobs-dependent
/// methods (learn_skill, mastered_skills, skill_list, grant_battle_jp) stay in
/// GDScript; everything else runs here. The catalog definitions are pushed in
/// by the shim as plain documents (`set_catalog`).
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvPartyState {
    base: Base<RefCounted>,
    hp: Array<Variant>,
    equipped: Array<Variant>,
    talisman: i64,
    secondary: Array<Variant>,
    in_battle: bool,
    catalog_present: bool,
    allies: Array<Variant>,
    equipment: Array<Variant>,
    talismans: Array<Variant>,
    job_names: Array<Variant>,
}

const NO_JOB: i64 = 255;

impl VvPartyState {
    fn ally_count(&self) -> i64 {
        self.allies.len() as i64
    }

    fn ally(&self, index: i64) -> Dictionary<Variant, Variant> {
        if index < 0 || index as usize >= self.allies.len() {
            return Dictionary::new();
        }
        array_dict(&self.allies, index as usize)
    }

    fn base_stat(&self, ally: i64, key: &str, default: i64) -> i64 {
        dict_dict(&self.ally(ally), "base_stats")
            .get(key)
            .map(|value| variant_i64(&value))
            .unwrap_or(default)
    }

    fn equipment_count(&self) -> i64 {
        self.equipment.len() as i64
    }

    fn equipment_entry(&self, index: i64) -> Dictionary<Variant, Variant> {
        if index < 0 || index as usize >= self.equipment.len() {
            return Dictionary::new();
        }
        array_dict(&self.equipment, index as usize)
    }

    fn talisman_count(&self) -> i64 {
        self.talismans.len() as i64
    }

    fn talisman_entry(&self, index: i64) -> Dictionary<Variant, Variant> {
        if index < 0 || index as usize >= self.talismans.len() {
            return Dictionary::new();
        }
        array_dict(&self.talismans, index as usize)
    }

    fn job_count(&self) -> i64 {
        self.job_names.len() as i64
    }

    fn job_name(&self, index: i64) -> GString {
        if index < 0 || index as usize >= self.job_names.len() {
            return GString::new();
        }
        self.job_names
            .get(index as usize)
            .map(|value| variant_str(&value))
            .unwrap_or_default()
    }

    fn equipped_at(&self, ally: i64) -> i64 {
        self.equipped
            .get(ally as usize)
            .map(|value| variant_i64(&value))
            .unwrap_or(0)
    }

    fn secondary_at(&self, ally: i64) -> i64 {
        self.secondary
            .get(ally as usize)
            .map(|value| variant_i64(&value))
            .unwrap_or(0)
    }

    fn hp_at(&self, ally: i64) -> i64 {
        self.hp
            .get(ally as usize)
            .map(|value| variant_i64(&value))
            .unwrap_or(0)
    }
}

#[godot_api]
impl VvPartyState {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self {
            base,
            hp: Array::new(),
            equipped: Array::new(),
            talisman: 0,
            secondary: Array::new(),
            in_battle: false,
            catalog_present: false,
            allies: Array::new(),
            equipment: Array::new(),
            talismans: Array::new(),
            job_names: Array::new(),
        })
    }

    /// Push the GDScript-side fields before every call (tests and the session
    /// write them directly).
    #[func]
    fn sync(
        &mut self,
        hp: Array<Variant>,
        equipped: Array<Variant>,
        talisman: i64,
        secondary: Array<Variant>,
        in_battle: bool,
    ) {
        self.hp = hp;
        self.equipped = equipped;
        self.talisman = talisman;
        self.secondary = secondary;
        self.in_battle = in_battle;
    }

    /// Push the catalog definitions (only when the catalog object changes).
    #[func]
    fn set_catalog(
        &mut self,
        catalog_present: bool,
        allies: Array<Variant>,
        equipment: Array<Variant>,
        talismans: Array<Variant>,
        job_names: Array<Variant>,
    ) {
        self.catalog_present = catalog_present;
        self.allies = allies;
        self.equipment = equipment;
        self.talismans = talismans;
        self.job_names = job_names;
    }

    #[func]
    fn state(&self) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("hp", &self.hp.to_variant());
        out.insert("equipped", &self.equipped.to_variant());
        out.insert("talisman", &self.talisman.to_variant());
        out.insert("secondary", &self.secondary.to_variant());
        out
    }

    #[func]
    fn reset(&mut self) -> Dictionary<Variant, Variant> {
        self.hp.clear();
        self.equipped.clear();
        self.secondary.clear();
        for index in 0..self.ally_count() {
            let stats = dict_dict(&self.ally(index), "base_stats");
            let maximum = stats
                .get("max_hp")
                .map(|value| variant_i64(&value))
                .unwrap_or(1)
                .max(1);
            self.hp.push(&maximum.to_variant());
            self.equipped.push(&0.to_variant());
            self.secondary.push(&NO_JOB.to_variant());
        }
        self.talisman = 0;
        self.state()
    }

    // --- Stats ---------------------------------------------------------

    #[func]
    fn max_hp(&self, ally: i64) -> i64 {
        if !self.catalog_present {
            return 1;
        }
        self.base_stat(ally, "max_hp", 1).max(1)
    }

    #[func]
    fn base_atk(&self, ally: i64) -> i64 {
        if !self.catalog_present {
            return 0;
        }
        self.base_stat(ally, "atk", 0)
    }

    #[func]
    fn base_def(&self, ally: i64) -> i64 {
        if !self.catalog_present {
            return 0;
        }
        self.base_stat(ally, "def", 0)
    }

    #[func]
    fn base_speed(&self, ally: i64) -> f64 {
        if !self.catalog_present {
            return 0.0;
        }
        dict_dict(&self.ally(ally), "base_stats")
            .get("speed")
            .map(|value| variant_f64(&value))
            .unwrap_or(0.0)
    }

    #[func]
    fn primary_job(&self, ally: i64) -> i64 {
        if !self.catalog_present {
            return 0;
        }
        self.ally(ally)
            .get("primary_job")
            .map(|value| variant_i64(&value))
            .unwrap_or(0)
    }

    #[func]
    fn equipment_atk(&self, index: i64) -> i64 {
        if !self.catalog_present {
            return 0;
        }
        self.equipment_entry(index)
            .get("atk_bonus")
            .map(|value| variant_i64(&value))
            .unwrap_or(0)
    }

    #[func]
    fn equipment_def(&self, index: i64) -> i64 {
        if !self.catalog_present {
            return 0;
        }
        self.equipment_entry(index)
            .get("def_bonus")
            .map(|value| variant_i64(&value))
            .unwrap_or(0)
    }

    #[func]
    fn effective_stats(&self, ally: i64) -> Dictionary<Variant, Variant> {
        let item = if ally >= 0 && (ally as usize) < self.equipped.len() {
            self.equipped_at(ally)
        } else {
            0
        };
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("atk", &(self.base_atk(ally) + self.equipment_atk(item)).to_variant());
        out.insert("def", &(self.base_def(ally) + self.equipment_def(item)).to_variant());
        out.insert("max_hp", &self.max_hp(ally).to_variant());
        out.insert("speed", &self.base_speed(ally).to_variant());
        out
    }

    #[func]
    fn most_injured(&self) -> i64 {
        let mut best = -1i64;
        let count = self.hp.len().min(self.ally_count() as usize);
        for index in 0..count {
            let maximum = self.max_hp(index as i64);
            let hit_points = self.hp_at(index as i64);
            if hit_points <= 0 || hit_points >= maximum {
                continue;
            }
            if best < 0 {
                best = index as i64;
                continue;
            }
            // Same cross-multiplication as the legacy engine: smallest hp/max_hp,
            // ties keep the first (lowest) ally index.
            if hit_points * self.max_hp(best) < self.hp_at(best) * maximum {
                best = index as i64;
            }
        }
        best
    }

    #[func]
    fn heal(&mut self, ally: i64, amount: i64) -> Dictionary<Variant, Variant> {
        if ally < 0 || ally as usize >= self.hp.len() {
            return VvResult::fail("Anggota tidak dikenal.".into(), Dictionary::new());
        }
        if amount <= 0 {
            return VvResult::fail("Jumlah pemulihan tidak valid.".into(), Dictionary::new());
        }
        let before = self.hp_at(ally);
        let after = self.max_hp(ally).min(before + amount);
        self.hp.set(ally as usize, &after.to_variant());
        let mut fields: Dictionary<Variant, Variant> = Dictionary::new();
        fields.insert("ally", &ally.to_variant());
        fields.insert("before", &before.to_variant());
        fields.insert("after", &after.to_variant());
        fields.insert("heal", &(after - before).to_variant());
        VvResult::ok(fields)
    }

    #[func]
    fn damage(&mut self, ally: i64, amount: i64) {
        if ally < 0 || ally as usize >= self.hp.len() {
            return;
        }
        let value = (self.hp_at(ally) - amount.max(0)).clamp(0, self.max_hp(ally));
        self.hp.set(ally as usize, &value.to_variant());
    }

    // --- Equipment -----------------------------------------------------

    #[func]
    fn equipment_preview(&self, ally: i64, candidate: i64) -> Dictionary<Variant, Variant> {
        if !self.catalog_present || ally < 0 || ally as usize >= self.equipped.len() {
            return Dictionary::new();
        }
        let current = self.equipped_at(ally);
        let target = if candidate >= 0 && candidate < self.equipment_count() {
            candidate
        } else {
            current
        };
        let now = self.effective_stats(ally);
        let mut preview: Dictionary<Variant, Variant> = Dictionary::new();
        preview.insert("atk", &(self.base_atk(ally) + self.equipment_atk(target)).to_variant());
        preview.insert("def", &(self.base_def(ally) + self.equipment_def(target)).to_variant());
        preview.insert("max_hp", &self.max_hp(ally).to_variant());
        preview.insert("speed", &self.base_speed(ally).to_variant());
        let mut delta: Dictionary<Variant, Variant> = Dictionary::new();
        delta.insert(
            "atk",
            &(variant_i64(&preview.get("atk").unwrap()) - variant_i64(&now.get("atk").unwrap()))
                .to_variant(),
        );
        delta.insert(
            "def",
            &(variant_i64(&preview.get("def").unwrap()) - variant_i64(&now.get("def").unwrap()))
                .to_variant(),
        );
        delta.insert(
            "max_hp",
            &(variant_i64(&preview.get("max_hp").unwrap())
                - variant_i64(&now.get("max_hp").unwrap()))
            .to_variant(),
        );
        delta.insert(
            "speed",
            &(variant_f64(&preview.get("speed").unwrap()) - variant_f64(&now.get("speed").unwrap()))
                .to_variant(),
        );
        let item = match self.equipment_entry(target).get("name") {
            Some(value) => variant_str(&value),
            None => GString::from(format!("Perlengkapan {target}").as_str()),
        };
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("current", &current.to_variant());
        out.insert("candidate", &target.to_variant());
        out.insert("changed", &(target != current).to_variant());
        out.insert("now", &now.to_variant());
        out.insert("preview", &preview.to_variant());
        out.insert("delta", &delta.to_variant());
        out.insert("item", &item.to_variant());
        out.insert("reason", &self.equipment_reason(ally, target).to_variant());
        out
    }

    #[func]
    fn equipment_reason(&self, ally: i64, candidate: i64) -> GString {
        if ally < 0 || ally as usize >= self.equipped.len() {
            return "Anggota tidak dikenal.".into();
        }
        if self.in_battle {
            return "Perlengkapan hanya bisa diganti di luar pertarungan.".into();
        }
        if !self.catalog_present || candidate < 0 || candidate >= self.equipment_count() {
            return "Perlengkapan tidak dikenal.".into();
        }
        if candidate == self.equipped_at(ally) {
            return "Sudah terpasang.".into();
        }
        GString::new()
    }

    #[func]
    fn equip(&mut self, ally: i64, candidate: i64) -> Dictionary<Variant, Variant> {
        let reason = self.equipment_reason(ally, candidate);
        if !reason.is_empty() {
            return VvResult::fail(reason, Dictionary::new());
        }
        self.equipped.set(ally as usize, &candidate.to_variant());
        let mut fields: Dictionary<Variant, Variant> = Dictionary::new();
        fields.insert("item", &candidate.to_variant());
        fields.insert("stats", &self.effective_stats(ally).to_variant());
        VvResult::ok(fields)
    }

    #[func]
    fn talisman_preview(&self, candidate: i64) -> Dictionary<Variant, Variant> {
        if !self.catalog_present {
            return Dictionary::new();
        }
        let target = if candidate >= 0 && candidate < self.talisman_count() {
            candidate
        } else {
            self.talisman
        };
        let entry = self.talisman_entry(target);
        let name = match entry.get("name") {
            Some(value) => variant_str(&value),
            None => "-".into(),
        };
        let effect = entry
            .get("effect")
            .map(|value| variant_str(&value))
            .unwrap_or_default();
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("current", &self.talisman.to_variant());
        out.insert("candidate", &target.to_variant());
        out.insert("changed", &(target != self.talisman).to_variant());
        out.insert("name", &name.to_variant());
        out.insert("effect", &effect.to_variant());
        out.insert("reason", &self.talisman_reason(target).to_variant());
        out
    }

    #[func]
    fn talisman_reason(&self, candidate: i64) -> GString {
        if self.in_battle {
            return "Talisman hanya bisa diganti di luar pertarungan.".into();
        }
        if !self.catalog_present || candidate < 0 || candidate >= self.talisman_count() {
            return "Talisman tidak dikenal.".into();
        }
        if candidate == self.talisman {
            return "Sudah terpasang.".into();
        }
        GString::new()
    }

    #[func]
    fn set_talisman(&mut self, candidate: i64) -> Dictionary<Variant, Variant> {
        let reason = self.talisman_reason(candidate);
        if !reason.is_empty() {
            return VvResult::fail(reason, Dictionary::new());
        }
        self.talisman = candidate;
        let name = match self.talisman_entry(candidate).get("name") {
            Some(value) => variant_str(&value),
            None => "-".into(),
        };
        let mut fields: Dictionary<Variant, Variant> = Dictionary::new();
        fields.insert("talisman", &candidate.to_variant());
        fields.insert("name", &name.to_variant());
        VvResult::ok(fields)
    }

    // --- Jobs and skills -----------------------------------------------

    #[func]
    fn secondary_options(&self, ally: i64) -> Array<Variant> {
        let primary = self.primary_job(ally);
        let current = self.secondary_at(ally);
        let mut options = Array::<Variant>::new();
        for job in 0..self.job_count() {
            let name = self.job_name(job);
            let label = if job == primary {
                GString::from(format!("{} (utama)", name.to_string()).as_str())
            } else {
                name.clone()
            };
            let mut row: Dictionary<Variant, Variant> = Dictionary::new();
            row.insert("index", &job.to_variant());
            row.insert("name", &name.to_variant());
            row.insert("label", &label.to_variant());
            row.insert("current", &(current == job).to_variant());
            row.insert("disabled", &(job == primary).to_variant());
            row.insert(
                "reason",
                &(if job == primary {
                    GString::from("Job utama tidak bisa dipakai sebagai job sekunder.")
                } else {
                    GString::new()
                })
                .to_variant(),
            );
            options.push(&row.to_variant());
        }
        let mut none: Dictionary<Variant, Variant> = Dictionary::new();
        none.insert("index", &NO_JOB.to_variant());
        none.insert("name", &"Tidak ada".to_variant());
        none.insert("label", &"Tidak ada".to_variant());
        none.insert("current", &(current == NO_JOB).to_variant());
        none.insert("disabled", &false.to_variant());
        none.insert("reason", &GString::new().to_variant());
        options.push(&none.to_variant());
        options
    }

    #[func]
    fn set_secondary(&mut self, ally: i64, job: i64) -> Dictionary<Variant, Variant> {
        if ally < 0 || ally as usize >= self.secondary.len() {
            return VvResult::fail("Anggota tidak dikenal.".into(), Dictionary::new());
        }
        if job != NO_JOB && (!self.catalog_present || job < 0 || job >= self.job_count()) {
            return VvResult::fail("Job tidak dikenal.".into(), Dictionary::new());
        }
        if job == self.primary_job(ally) {
            return VvResult::fail(
                "Job utama tidak bisa dipakai sebagai job sekunder.".into(),
                Dictionary::new(),
            );
        }
        if job == self.secondary_at(ally) {
            return VvResult::fail("Job sekunder tidak berubah.".into(), Dictionary::new());
        }
        self.secondary.set(ally as usize, &job.to_variant());
        let name = if job != NO_JOB {
            self.job_name(job)
        } else {
            "Tidak ada".into()
        };
        let mut fields: Dictionary<Variant, Variant> = Dictionary::new();
        fields.insert("job", &job.to_variant());
        fields.insert("name", &name.to_variant());
        VvResult::ok(fields)
    }

    #[func]
    fn accessible_jobs(&self, ally: i64) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        out.push(&self.primary_job(ally).to_variant());
        let secondary = self.secondary_at(ally);
        if secondary != NO_JOB {
            out.push(&secondary.to_variant());
        }
        out
    }

    // --- Serialization -------------------------------------------------

    #[func]
    fn to_dict(&self, job_progress: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("hp", &self.hp.duplicate_shallow().to_variant());
        out.insert("equipped", &self.equipped.duplicate_shallow().to_variant());
        out.insert("talisman", &self.talisman.to_variant());
        out.insert("secondary", &self.secondary.duplicate_shallow().to_variant());
        out.insert("job_progress", &job_progress.to_variant());
        out
    }

    #[func]
    fn from_dict(&mut self, data: Dictionary<Variant, Variant>) {
        let hp_rows = dict_array(&data, "hp");
        for index in 0..hp_rows.len().min(self.hp.len()) {
            let value = variant_i64(&hp_rows.get(index).unwrap()).clamp(0, self.max_hp(index as i64));
            self.hp.set(index, &value.to_variant());
        }
        let equipment_rows = dict_array(&data, "equipped");
        let equipment_cap = if self.catalog_present {
            self.equipment_count()
        } else {
            1
        } - 1;
        for index in 0..equipment_rows.len().min(self.equipped.len()) {
            let value =
                variant_i64(&equipment_rows.get(index).unwrap()).clamp(0, equipment_cap.max(0));
            self.equipped.set(index, &value.to_variant());
        }
        let talisman_cap = if self.catalog_present {
            self.talisman_count()
        } else {
            1
        } - 1;
        let talisman = data
            .get("talisman")
            .map(|value| variant_i64(&value))
            .unwrap_or(0);
        self.talisman = talisman.clamp(0, talisman_cap.max(0));
        let secondary_rows = dict_array(&data, "secondary");
        for index in 0..secondary_rows.len().min(self.secondary.len()) {
            let value = variant_i64(&secondary_rows.get(index).unwrap());
            self.secondary.set(index, &value.to_variant());
        }
    }
}

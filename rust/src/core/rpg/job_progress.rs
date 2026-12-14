use godot::classes::Json;
use godot::global::Error;
use godot::prelude::*;

use crate::core::rpg::result::{
    array_dict, dict_array, variant_bool, variant_i64, variant_str, VvResult,
};

/// Port of `core/rpg/job_progress.gd`: job progression exactly as documented
/// by save_codec.json#job_progress and progression.json#job_progression:
///   v1 = bare 4x4 JP matrix, v2 = {v:2, jp:4x4, learned:4x4 bitmask}
/// JP is never deducted twice: spending is derived from the learned mask.
///
/// The catalog definitions (job trees, skills, progression numbers) are
/// pushed by the shim through `set_catalog`; the JP/learned matrices stay in
/// the GDScript-visible fields and are synchronised before every call.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvJobProgress {
    base: Base<RefCounted>,
    catalog_present: bool,
    ally_count: i64,
    job_count: i64,
    job_trees: Array<Variant>,
    skills_by_id: Dictionary<Variant, Variant>,
    max_jp_value: i64,
    jp_per_level_value: i64,
    mastery_threshold_value: i64,
    battle_primary: i64,
    battle_secondary: i64,
    jp: Vec<Vec<i64>>,
    learned: Vec<Vec<i64>>,
}

const DEFAULT_SIZE: i64 = 4;
const DEFAULT_MAX_JP: i64 = 12;
const DEFAULT_JP_PER_LEVEL: i64 = 4;
const DEFAULT_MASTERY_THRESHOLD: i64 = 12;
const DEFAULT_BATTLE_PRIMARY: i64 = 2;
const DEFAULT_BATTLE_SECONDARY: i64 = 1;
const U32_MAX: i64 = 4294967295;

impl VvJobProgress {
    fn rows(&self) -> i64 {
        if self.catalog_present && self.ally_count > 0 {
            self.ally_count
        } else {
            DEFAULT_SIZE
        }
    }

    fn cols(&self) -> i64 {
        if self.catalog_present && self.job_count > 0 {
            self.job_count
        } else {
            DEFAULT_SIZE
        }
    }

    fn battle_primary_gain(&self) -> i64 {
        if self.catalog_present {
            self.battle_primary
        } else {
            DEFAULT_BATTLE_PRIMARY
        }
    }

    fn battle_secondary_gain(&self) -> i64 {
        if self.catalog_present {
            self.battle_secondary
        } else {
            DEFAULT_BATTLE_SECONDARY
        }
    }

    fn job_tree(&self, job_index: i64) -> Array<Variant> {
        if job_index < 0 || job_index as usize >= self.job_trees.len() {
            return Array::new();
        }
        match self.job_trees.get(job_index as usize) {
            Some(value) => value.try_to::<Array<Variant>>().unwrap_or_default(),
            None => Array::new(),
        }
    }

    fn tree_entry(&self, job_index: i64, tree_index: i64) -> Dictionary<Variant, Variant> {
        let tree = self.job_tree(job_index);
        if tree_index < 0 || tree_index as usize >= tree.len() {
            return Dictionary::new();
        }
        array_dict(&tree, tree_index as usize)
    }

    fn skill_by_id(&self, stable_id: &GString) -> Dictionary<Variant, Variant> {
        self.skills_by_id
            .get(stable_id)
            .and_then(|value| value.try_to::<Dictionary<Variant, Variant>>().ok())
            .unwrap_or_default()
    }

    fn zero_matrix(&self) -> Vec<Vec<i64>> {
        vec![vec![0; self.cols() as usize]; self.rows() as usize]
    }

    fn valid_cell(&self, ally: i64, job: i64) -> bool {
        ally >= 0
            && (ally as usize) < self.jp.len()
            && job >= 0
            && (job as usize) < self.jp[ally as usize].len()
    }

    fn jp_at(&self, ally: i64, job: i64) -> i64 {
        if !self.valid_cell(ally, job) {
            return 0;
        }
        self.jp[ally as usize][job as usize]
    }

    fn learned_at(&self, ally: i64, job: i64) -> i64 {
        if !self.valid_cell(ally, job) {
            return 0;
        }
        self.learned[ally as usize][job as usize]
    }

    fn set_learned(&mut self, ally: i64, job: i64, value: i64) {
        if !self.valid_cell(ally, job) {
            return;
        }
        self.learned[ally as usize][job as usize] = value;
    }

    fn set_jp(&mut self, ally: i64, job: i64, value: i64) {
        if !self.valid_cell(ally, job) {
            return;
        }
        self.jp[ally as usize][job as usize] = value;
    }

    fn read_matrix(&self, value: &Variant) -> Vec<Vec<i64>> {
        let rows = match value.try_to::<Array<Variant>>() {
            Ok(rows) => rows,
            Err(_) => return Vec::new(),
        };
        if rows.len() as i64 != self.rows() {
            return Vec::new();
        }
        let mut out = Vec::new();
        for row in rows.iter_shared() {
            let row = match row.try_to::<Array<Variant>>() {
                Ok(row) => row,
                Err(_) => return Vec::new(),
            };
            if row.len() as i64 != self.cols() {
                return Vec::new();
            }
            let mut parsed_row = Vec::new();
            for cell in row.iter_shared() {
                match as_int(&cell) {
                    Some(number) => parsed_row.push(number),
                    None => return Vec::new(),
                }
            }
            out.push(parsed_row);
        }
        out
    }

    fn invalid_learned(&self, mask_matrix: &[Vec<i64>]) -> GString {
        for ally in 0..self.rows() as usize {
            for job in 0..self.cols() as usize {
                let mask = mask_matrix[ally][job];
                if mask < 0 {
                    return "Bitmask learned tidak boleh negatif.".into();
                }
                if mask > U32_MAX {
                    return "Bitmask learned melebihi u32.".into();
                }
                let tree = self.job_tree(job as i64);
                for bit in 0..32i64 {
                    if mask & (1i64 << bit) == 0 {
                        continue;
                    }
                    if bit >= tree.len() as i64 {
                        return GString::from(
                            format!("Bit skill {} di luar pohon job {}.", bit, job).as_str(),
                        );
                    }
                    let entry = array_dict(&tree, bit as usize);
                    let requires = entry.get("requires").unwrap_or_else(Variant::nil);
                    if !is_nil(&requires) && mask & shift_one(variant_i64(&requires)) == 0 {
                        let skill_id = entry
                            .get("skill_id")
                            .map(|value| variant_str(&value))
                            .unwrap_or_default();
                        return GString::from(
                            format!("Prasyarat skill {} belum dipelajari.", skill_id).as_str(),
                        );
                    }
                }
            }
        }
        GString::new()
    }
}

fn shift_one(bit: i64) -> i64 {
    if bit < 0 {
        return 0;
    }
    match u32::try_from(bit) {
        Ok(bit) => 1i64.checked_shl(bit).unwrap_or(0),
        Err(_) => 0,
    }
}

fn is_nil(value: &Variant) -> bool {
    value.get_type() == VariantType::NIL
}

/// Godot's JSON parser may hand back floats for integral numbers; strings,
/// booleans and fractions are rejected just like serde would reject them.
fn as_int(value: &Variant) -> Option<i64> {
    match value.get_type() {
        VariantType::INT => value.try_to::<i64>().ok(),
        VariantType::FLOAT => {
            let number = value.try_to::<f64>().unwrap_or(0.0);
            if number.is_finite() && number == number.floor() && number.abs() <= 4294967295.0 {
                Some(number as i64)
            } else {
                None
            }
        }
        _ => None,
    }
}

fn matrix_from_array(values: &Array<Variant>) -> Vec<Vec<i64>> {
    let mut out = Vec::new();
    for row in values.iter_shared() {
        let row = match row.try_to::<Array<Variant>>() {
            Ok(row) => row,
            Err(_) => continue,
        };
        out.push(row.iter_shared().map(|cell| variant_i64(&cell)).collect());
    }
    out
}

fn matrix_array(matrix: &[Vec<i64>]) -> Array<Variant> {
    let mut out = Array::<Variant>::new();
    for row in matrix {
        let mut row_array = Array::<Variant>::new();
        for value in row {
            row_array.push(&value.to_variant());
        }
        out.push(&row_array.to_variant());
    }
    out
}

fn matrix_copy(matrix: &[Vec<i64>]) -> Array<Variant> {
    matrix_array(matrix)
}

#[godot_api]
impl VvJobProgress {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self {
            base,
            catalog_present: false,
            ally_count: 0,
            job_count: 0,
            job_trees: Array::new(),
            skills_by_id: Dictionary::new(),
            max_jp_value: DEFAULT_MAX_JP,
            jp_per_level_value: DEFAULT_JP_PER_LEVEL,
            mastery_threshold_value: DEFAULT_MASTERY_THRESHOLD,
            battle_primary: DEFAULT_BATTLE_PRIMARY,
            battle_secondary: DEFAULT_BATTLE_SECONDARY,
            jp: vec![vec![0; DEFAULT_SIZE as usize]; DEFAULT_SIZE as usize],
            learned: vec![vec![0; DEFAULT_SIZE as usize]; DEFAULT_SIZE as usize],
        })
    }

    /// Catalog definitions pushed by the GDScript shim.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn set_catalog(
        &mut self,
        catalog_present: bool,
        ally_count: i64,
        job_count: i64,
        job_trees: Array<Variant>,
        skills: Array<Variant>,
        max_jp: i64,
        jp_per_level: i64,
        mastery_threshold: i64,
        battle_primary: i64,
        battle_secondary: i64,
    ) {
        self.catalog_present = catalog_present;
        self.ally_count = ally_count;
        self.job_count = job_count;
        self.job_trees = job_trees;
        self.max_jp_value = max_jp;
        self.jp_per_level_value = jp_per_level;
        self.mastery_threshold_value = mastery_threshold;
        self.battle_primary = battle_primary;
        self.battle_secondary = battle_secondary;
        self.skills_by_id.clear();
        for skill in skills.iter_shared() {
            let row = match skill.try_to::<Dictionary<Variant, Variant>>() {
                Ok(row) => row,
                Err(_) => continue,
            };
            let stable_id = row
                .get("stable_id")
                .map(|value| variant_str(&value))
                .unwrap_or_default();
            self.skills_by_id.insert(&stable_id, &skill);
        }
    }

    /// Push the GDScript-visible matrices before every call.
    #[func]
    fn sync(&mut self, jp: Array<Variant>, learned: Array<Variant>) {
        self.jp = matrix_from_array(&jp);
        self.learned = matrix_from_array(&learned);
    }

    #[func]
    fn state(&self) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("jp", &matrix_array(&self.jp).to_variant());
        out.insert("learned", &matrix_array(&self.learned).to_variant());
        out
    }

    #[func]
    fn reset(&mut self) {
        self.jp = self.zero_matrix();
        self.learned = self.zero_matrix();
    }

    #[func]
    fn decode(&mut self, text: GString, in_battle: bool) -> Dictionary<Variant, Variant> {
        if in_battle {
            return VvResult::fail(
                "Job progress tidak bisa dipulihkan saat pertarungan.".into(),
                Dictionary::new(),
            );
        }
        if text.is_empty() {
            self.reset();
            let mut fields: Dictionary<Variant, Variant> = Dictionary::new();
            fields.insert("version", &1.to_variant());
            fields.insert("reset", &true.to_variant());
            return VvResult::ok(fields);
        }
        let mut parser = Json::new_gd();
        if parser.parse(&text) != Error::OK {
            return VvResult::fail(
                "Job progress bukan JSON yang valid.".into(),
                Dictionary::new(),
            );
        }
        let data = parser.get_data();
        let mut version = 1i64;
        let jp_matrix: Variant;
        let mut learned_matrix = Variant::nil();
        let mut array_input = false;
        if let Ok(rows) = data.try_to::<Array<Variant>>() {
            jp_matrix = rows.to_variant();
            array_input = true;
        } else if let Ok(dict) = data.try_to::<Dictionary<Variant, Variant>>() {
            version = dict.get("v").map(|value| variant_i64(&value)).unwrap_or(0);
            if version != 2 {
                return VvResult::fail(
                    "Versi job progress tidak dikenal (butuh v=2).".into(),
                    Dictionary::new(),
                );
            }
            jp_matrix = dict.get("jp").unwrap_or_else(Variant::nil);
            learned_matrix = dict.get("learned").unwrap_or_else(Variant::nil);
        } else {
            return VvResult::fail(
                "Job progress harus array 4x4 atau objek v2.".into(),
                Dictionary::new(),
            );
        }
        let parsed_jp = self.read_matrix(&jp_matrix);
        if parsed_jp.is_empty() {
            return VvResult::fail(
                "Matriks JP harus 4x4 bilangan bulat.".into(),
                Dictionary::new(),
            );
        }
        for row in &parsed_jp {
            for value in row {
                if *value < 0 || *value > self.max_jp() {
                    return VvResult::fail(
                        GString::from(format!("JP melebihi batas {}.", self.max_jp()).as_str()),
                        Dictionary::new(),
                    );
                }
            }
        }
        let parsed_learned;
        if is_nil(&learned_matrix) {
            if !array_input {
                return VvResult::fail(
                    "Matriks learned harus 4x4 bilangan bulat.".into(),
                    Dictionary::new(),
                );
            }
            parsed_learned = self.zero_matrix();
        } else {
            parsed_learned = self.read_matrix(&learned_matrix);
            if parsed_learned.is_empty() {
                return VvResult::fail(
                    "Matriks learned harus 4x4 bilangan bulat.".into(),
                    Dictionary::new(),
                );
            }
        }
        let invalid = self.invalid_learned(&parsed_learned);
        if !invalid.is_empty() {
            return VvResult::fail(invalid, Dictionary::new());
        }
        for ally in 0..self.rows() as usize {
            for job in 0..self.cols() as usize {
                let spent = self.spent_jp(job as i64, parsed_learned[ally][job]);
                if spent > parsed_jp[ally][job] {
                    return VvResult::fail(
                        GString::from(
                            format!(
                                "JP terpakai ({}) melebihi JP dimiliki ({}).",
                                spent, parsed_jp[ally][job]
                            )
                            .as_str(),
                        ),
                        Dictionary::new(),
                    );
                }
            }
        }
        self.jp = parsed_jp;
        self.learned = parsed_learned;
        let mut fields: Dictionary<Variant, Variant> = Dictionary::new();
        fields.insert("version", &version.to_variant());
        VvResult::ok(fields)
    }

    #[func]
    fn encode(&self) -> GString {
        let mut data: Dictionary<Variant, Variant> = Dictionary::new();
        data.insert("v", &2.to_variant());
        data.insert("jp", &matrix_copy(&self.jp).to_variant());
        data.insert("learned", &matrix_copy(&self.learned).to_variant());
        Json::stringify(&data.to_variant())
    }

    #[func]
    fn spent_jp(&self, job_index: i64, mask: i64) -> i64 {
        let mut spent = 0;
        let tree = self.job_tree(job_index);
        for index in 0..tree.len() {
            if mask & shift_one(index as i64) != 0 {
                let entry = array_dict(&tree, index);
                spent += entry
                    .get("jp_cost")
                    .map(|value| variant_i64(&value))
                    .unwrap_or(0);
            }
        }
        spent
    }

    #[func]
    fn available_jp(&self, ally: i64, job: i64) -> i64 {
        if !self.valid_cell(ally, job) {
            return 0;
        }
        (self.jp_at(ally, job) - self.spent_jp(job, self.learned_at(ally, job))).max(0)
    }

    #[func]
    fn level(&self, ally: i64, job: i64) -> i64 {
        if !self.valid_cell(ally, job) {
            return 1;
        }
        let per_level = self.jp_per_level();
        if per_level <= 0 {
            return 1;
        }
        1 + self.jp_at(ally, job) / per_level
    }

    #[func]
    fn is_mastered(&self, ally: i64, job: i64) -> bool {
        if !self.valid_cell(ally, job) {
            return false;
        }
        self.jp_at(ally, job) >= self.mastery_threshold()
    }

    #[func]
    fn max_jp(&self) -> i64 {
        if self.catalog_present {
            self.max_jp_value
        } else {
            DEFAULT_MAX_JP
        }
    }

    #[func]
    fn jp_per_level(&self) -> i64 {
        if self.catalog_present {
            self.jp_per_level_value
        } else {
            DEFAULT_JP_PER_LEVEL
        }
    }

    #[func]
    fn mastery_threshold(&self) -> i64 {
        if self.catalog_present {
            self.mastery_threshold_value
        } else {
            DEFAULT_MASTERY_THRESHOLD
        }
    }

    #[func]
    fn skill_state(
        &self,
        ally: i64,
        job: i64,
        tree_index: i64,
    ) -> Dictionary<Variant, Variant> {
        if !self.catalog_present {
            return Dictionary::new();
        }
        let entry = self.tree_entry(job, tree_index);
        if entry.is_empty() || !self.valid_cell(ally, job) {
            return Dictionary::new();
        }
        let cost = entry
            .get("jp_cost")
            .map(|value| variant_i64(&value))
            .unwrap_or(0);
        let requires = entry.get("requires").unwrap_or_else(Variant::nil);
        let mask = self.learned_at(ally, job);
        let is_learned = mask & shift_one(tree_index) != 0;
        let prereq_ok = is_nil(&requires) || mask & shift_one(variant_i64(&requires)) != 0;
        let available = self.available_jp(ally, job);
        let reason = if is_learned {
            "learned"
        } else if !prereq_ok {
            "requires"
        } else if available < cost {
            "jp"
        } else {
            "ok"
        };
        let skill = self.skill_by_id(
            &entry
                .get("skill_id")
                .map(|value| variant_str(&value))
                .unwrap_or_default(),
        );
        let mut requires_name = GString::new();
        if !is_nil(&requires) {
            let required_entry = self.tree_entry(job, variant_i64(&requires));
            let required_skill = self.skill_by_id(
                &required_entry
                    .get("skill_id")
                    .map(|value| variant_str(&value))
                    .unwrap_or_default(),
            );
            requires_name = required_skill
                .get("name")
                .map(|value| variant_str(&value))
                .unwrap_or_default();
        }
        let name = match skill.get("name") {
            Some(value) => variant_str(&value),
            None => entry
                .get("skill_id")
                .map(|value| variant_str(&value))
                .unwrap_or_else(|| "Skill".into()),
        };
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("tree_index", &tree_index.to_variant());
        out.insert("cost", &cost.to_variant());
        out.insert("requires", &requires);
        out.insert("requires_name", &requires_name.to_variant());
        out.insert("learned", &is_learned.to_variant());
        out.insert("available", &(reason == "ok").to_variant());
        out.insert("reason", &reason.to_variant());
        out.insert("skill", &skill.to_variant());
        out.insert("name", &name.to_variant());
        out.insert(
            "kind",
            &skill
                .get("kind")
                .map(|value| variant_str(&value))
                .unwrap_or_default()
                .to_variant(),
        );
        out.insert(
            "power",
            &skill
                .get("power")
                .map(|value| variant_i64(&value))
                .unwrap_or(0)
                .to_variant(),
        );
        out.insert(
            "ap_cost",
            &skill
                .get("ap_cost")
                .map(|value| variant_i64(&value))
                .unwrap_or(0)
                .to_variant(),
        );
        out
    }

    #[func]
    fn learn(&mut self, ally: i64, job: i64, tree_index: i64) -> Dictionary<Variant, Variant> {
        let state = self.skill_state(ally, job, tree_index);
        if state.is_empty() {
            return VvResult::fail("Skill tidak dikenal.".into(), Dictionary::new());
        }
        if state
            .get("learned")
            .map(|value| variant_bool(&value))
            .unwrap_or(false)
        {
            return VvResult::fail("Sudah dipelajari.".into(), Dictionary::new());
        }
        let reason = state
            .get("reason")
            .map(|value| variant_str(&value))
            .unwrap_or_default();
        if reason.to_string() == "requires" {
            let requires_name = state
                .get("requires_name")
                .map(|value| variant_str(&value))
                .unwrap_or_default();
            return if requires_name.is_empty() {
                VvResult::fail(
                    "Terkunci: prasyarat belum dipelajari.".into(),
                    Dictionary::new(),
                )
            } else {
                VvResult::fail(
                    GString::from(format!("Terkunci: butuh {}.", requires_name).as_str()),
                    Dictionary::new(),
                )
            };
        }
        if reason.to_string() == "jp" {
            let cost = state
                .get("cost")
                .map(|value| variant_i64(&value))
                .unwrap_or(0);
            return VvResult::fail(
                GString::from(format!("JP kurang: butuh {} JP.", cost).as_str()),
                Dictionary::new(),
            );
        }
        let mask = self.learned_at(ally, job) | shift_one(tree_index);
        self.set_learned(ally, job, mask);
        let mut fields: Dictionary<Variant, Variant> = Dictionary::new();
        fields.insert("name", &state.get("name").unwrap_or_else(Variant::nil));
        fields.insert(
            "cost",
            &state.get("cost").unwrap_or_else(|| 0.to_variant()),
        );
        fields.insert("remaining", &self.available_jp(ally, job).to_variant());
        VvResult::ok(fields)
    }

    /// Battle victory: +2 JP primary, +1 JP secondary, capped like the legacy
    /// engine. Returns what actually changed so the caller can report it once.
    #[func]
    fn grant_battle_jp(
        &mut self,
        ally: i64,
        primary_job: i64,
        secondary_job: i64,
    ) -> Dictionary<Variant, Variant> {
        if !self.valid_cell(ally, primary_job) {
            return VvResult::fail("Job utama tidak valid.".into(), Dictionary::new());
        }
        let cap = self.max_jp();
        let before_primary = self.jp_at(ally, primary_job);
        let after_primary = cap.min(before_primary + self.battle_primary_gain());
        self.set_jp(ally, primary_job, after_primary);
        let mut gained_secondary = 0;
        if secondary_job >= 0 && secondary_job < self.cols() && secondary_job != primary_job {
            let before_secondary = self.jp_at(ally, secondary_job);
            let after_secondary = cap.min(before_secondary + self.battle_secondary_gain());
            self.set_jp(ally, secondary_job, after_secondary);
            gained_secondary = after_secondary - before_secondary;
        }
        let mut fields: Dictionary<Variant, Variant> = Dictionary::new();
        fields.insert("primary_gain", &(after_primary - before_primary).to_variant());
        fields.insert("secondary_gain", &gained_secondary.to_variant());
        fields.insert("capped", &(after_primary >= cap).to_variant());
        VvResult::ok(fields)
    }

    #[func]
    fn to_dict(&self) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("jp", &matrix_copy(&self.jp).to_variant());
        out.insert("learned", &matrix_copy(&self.learned).to_variant());
        out
    }

    #[func]
    fn from_dict(&mut self, data: Dictionary<Variant, Variant>) {
        self.reset();
        let jp_rows = dict_array(&data, "jp");
        for i in 0..jp_rows.len().min(self.jp.len()) {
            let row = jp_rows
                .get(i)
                .map(|value| value.try_to::<Array<Variant>>().unwrap_or_default())
                .unwrap_or_default();
            for j in 0..row.len().min(self.jp[i].len()) {
                let value = row
                    .get(j)
                    .map(|cell| variant_i64(&cell))
                    .unwrap_or(0)
                    .clamp(0, self.max_jp());
                self.jp[i][j] = value;
            }
        }
        let learned_rows = dict_array(&data, "learned");
        for i in 0..learned_rows.len().min(self.learned.len()) {
            let row = learned_rows
                .get(i)
                .map(|value| value.try_to::<Array<Variant>>().unwrap_or_default())
                .unwrap_or_default();
            for j in 0..row.len().min(self.learned[i].len()) {
                self.learned[i][j] = row.get(j).map(|cell| variant_i64(&cell)).unwrap_or(0);
            }
        }
    }
}

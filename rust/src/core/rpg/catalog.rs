use godot::prelude::*;

use crate::core::rpg::result::{
    array_dict, dict_array, dict_dict, variant_i64, variant_str,
};

/// Port of `core/rpg/catalog.gd`: typed view over the frozen legacy contract
/// in `data/legacy/v1`. The module only reads definitions; mutable state lives
/// in the sibling state classes.
///
/// Document loading stays in GDScript (ResourceLoader / FileAccess /
/// LegacyContent is an IO concern): the shim loads the documents exactly like
/// the original file, fills its public fields, then hands the same values to
/// `load_documents` so every lookup below runs in Rust.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvCatalog {
    base: Base<RefCounted>,
    allies: Array<Variant>,
    jobs: Array<Variant>,
    equipment: Array<Variant>,
    talismans: Array<Variant>,
    skills: Array<Variant>,
    consumables: Array<Variant>,
    coin_reward_table: Dictionary<Variant, Variant>,
    maps: Array<Variant>,
    quests: Dictionary<Variant, Variant>,
    flags: Dictionary<Variant, Variant>,
    progression: Dictionary<Variant, Variant>,
    entities: Dictionary<Variant, Variant>,
    save_codec: Dictionary<Variant, Variant>,
    skill_by_id: Dictionary<Variant, Variant>,
}

impl VvCatalog {
    fn job_progression(&self) -> Dictionary<Variant, Variant> {
        dict_dict(&self.progression, "job_progression")
    }

    fn progression_number(&self, key: &str, default: i64) -> i64 {
        self.job_progression()
            .get(key)
            .map(|value| variant_i64(&value))
            .unwrap_or(default)
    }

    fn battle_jp_number(&self, key: &str, default: i64) -> i64 {
        dict_dict(&self.job_progression(), "battle_jp_reward")
            .get(key)
            .map(|value| variant_i64(&value))
            .unwrap_or(default)
    }

    fn tonic_number(&self, key: &str, default: i64) -> i64 {
        self.tonic_definition()
            .get(key)
            .map(|value| variant_i64(&value))
            .unwrap_or(default)
    }

    fn entries_of_map(&self, entries: &Array<Variant>, map: i64) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        for entry in entries.iter_shared() {
            let row = match entry.try_to::<Dictionary<Variant, Variant>>() {
                Ok(row) => row,
                Err(_) => continue,
            };
            let entry_map = row
                .get("map")
                .map(|value| variant_i64(&value))
                .unwrap_or(-1);
            if entry_map == map {
                out.push(&entry.to_variant());
            }
        }
        out
    }
}

#[godot_api]
impl VvCatalog {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self {
            base,
            allies: Array::new(),
            jobs: Array::new(),
            equipment: Array::new(),
            talismans: Array::new(),
            skills: Array::new(),
            consumables: Array::new(),
            coin_reward_table: Dictionary::new(),
            maps: Array::new(),
            quests: Dictionary::new(),
            flags: Dictionary::new(),
            progression: Dictionary::new(),
            entities: Dictionary::new(),
            save_codec: Dictionary::new(),
            skill_by_id: Dictionary::new(),
        })
    }

    /// Fill the catalog from the already-loaded legacy documents (see the
    /// header comment: IO stays in the GDScript shim).
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn load_documents(
        &mut self,
        allies: Array<Variant>,
        jobs: Array<Variant>,
        equipment: Array<Variant>,
        talismans: Array<Variant>,
        skills: Array<Variant>,
        consumables: Array<Variant>,
        coin_reward_table: Dictionary<Variant, Variant>,
        maps: Array<Variant>,
        quests: Dictionary<Variant, Variant>,
        flags: Dictionary<Variant, Variant>,
        progression: Dictionary<Variant, Variant>,
        entities: Dictionary<Variant, Variant>,
        save_codec: Dictionary<Variant, Variant>,
    ) {
        self.allies = allies;
        self.jobs = jobs;
        self.equipment = equipment;
        self.talismans = talismans;
        self.skills = skills;
        self.consumables = consumables;
        self.coin_reward_table = coin_reward_table;
        self.maps = maps;
        self.quests = quests;
        self.flags = flags;
        self.progression = progression;
        self.entities = entities;
        self.save_codec = save_codec;
        self.skill_by_id.clear();
        for skill in self.skills.iter_shared() {
            let row = match skill.try_to::<Dictionary<Variant, Variant>>() {
                Ok(row) => row,
                Err(_) => continue,
            };
            let stable_id = row
                .get("stable_id")
                .map(|value| variant_str(&value))
                .unwrap_or_default();
            self.skill_by_id.insert(&stable_id, &skill);
        }
    }

    // --- Party definitions ---------------------------------------------

    #[func]
    fn ally(&self, index: i64) -> Dictionary<Variant, Variant> {
        if index < 0 || index as usize >= self.allies.len() {
            return Dictionary::new();
        }
        array_dict(&self.allies, index as usize)
    }

    #[func]
    fn ally_count(&self) -> i64 {
        self.allies.len() as i64
    }

    #[func]
    fn job(&self, index: i64) -> Dictionary<Variant, Variant> {
        if index < 0 || index as usize >= self.jobs.len() {
            return Dictionary::new();
        }
        array_dict(&self.jobs, index as usize)
    }

    #[func]
    fn job_count(&self) -> i64 {
        self.jobs.len() as i64
    }

    #[func]
    fn job_name(&self, index: i64) -> GString {
        let job = self.job(index);
        if job.is_empty() {
            return "Tidak ada".into();
        }
        match job.get("name") {
            Some(value) => variant_str(&value),
            None => GString::from(format!("Job {index}").as_str()),
        }
    }

    #[func]
    fn job_tree(&self, job_index: i64) -> Array<Variant> {
        dict_array(&self.job(job_index), "tree")
    }

    #[func]
    fn tree_entry(&self, job_index: i64, tree_index: i64) -> Dictionary<Variant, Variant> {
        let tree = self.job_tree(job_index);
        if tree_index < 0 || tree_index as usize >= tree.len() {
            return Dictionary::new();
        }
        array_dict(&tree, tree_index as usize)
    }

    #[func]
    fn equipment_entry(&self, index: i64) -> Dictionary<Variant, Variant> {
        if index < 0 || index as usize >= self.equipment.len() {
            return Dictionary::new();
        }
        array_dict(&self.equipment, index as usize)
    }

    #[func]
    fn equipment_count(&self) -> i64 {
        self.equipment.len() as i64
    }

    #[func]
    fn talisman_entry(&self, index: i64) -> Dictionary<Variant, Variant> {
        if index < 0 || index as usize >= self.talismans.len() {
            return Dictionary::new();
        }
        array_dict(&self.talismans, index as usize)
    }

    #[func]
    fn talisman_count(&self) -> i64 {
        self.talismans.len() as i64
    }

    #[func]
    fn skill_by_id(&self, stable_id: GString) -> Dictionary<Variant, Variant> {
        self.skill_by_id
            .get(&stable_id)
            .and_then(|value| value.try_to::<Dictionary<Variant, Variant>>().ok())
            .unwrap_or_default()
    }

    #[func]
    fn mastery_skill_for(&self, job_index: i64) -> GString {
        let rows = dict_array(&self.job_progression(), "mastery_skill_by_job");
        for row in rows.iter_shared() {
            let row = match row.try_to::<Dictionary<Variant, Variant>>() {
                Ok(row) => row,
                Err(_) => continue,
            };
            let job = row
                .get("job")
                .map(|value| variant_i64(&value))
                .unwrap_or(-1);
            if job == job_index {
                return row
                    .get("skill_id")
                    .map(|value| variant_str(&value))
                    .unwrap_or_default();
            }
        }
        GString::new()
    }

    // --- Numbers shared with the legacy engine -------------------------

    #[func]
    fn max_jp(&self) -> i64 {
        self.progression_number("max_jp", 12)
    }

    #[func]
    fn jp_per_level(&self) -> i64 {
        self.progression_number("jp_per_level", 4)
    }

    #[func]
    fn mastery_threshold(&self) -> i64 {
        self.progression_number("mastery_threshold", 12)
    }

    #[func]
    fn battle_jp_primary(&self) -> i64 {
        self.battle_jp_number("primary_job", 2)
    }

    #[func]
    fn battle_jp_secondary(&self) -> i64 {
        self.battle_jp_number("secondary_job", 1)
    }

    #[func]
    fn battle_jp_cap(&self) -> i64 {
        self.battle_jp_number("cap", 12)
    }

    #[func]
    fn supplies_initial(&self) -> Dictionary<Variant, Variant> {
        let supplies = dict_dict(&self.progression, "supplies");
        match supplies.get("initial") {
            Some(value) if value.try_to::<Dictionary<Variant, Variant>>().is_ok() => {
                value.try_to::<Dictionary<Variant, Variant>>().unwrap()
            }
            _ => {
                let mut out: Dictionary<Variant, Variant> = Dictionary::new();
                out.insert("coins", &10.to_variant());
                out.insert("tonics", &1.to_variant());
                out
            }
        }
    }

    #[func]
    fn tonic_definition(&self) -> Dictionary<Variant, Variant> {
        if self.consumables.is_empty() {
            return Dictionary::new();
        }
        array_dict(&self.consumables, 0)
    }

    #[func]
    fn coin_rewards(&self) -> Dictionary<Variant, Variant> {
        self.coin_reward_table.clone()
    }

    #[func]
    fn tonic_heal(&self) -> i64 {
        self.tonic_number("heal_amount", 20)
    }

    #[func]
    fn tonic_price(&self) -> i64 {
        self.tonic_number("shop_price", 5)
    }

    #[func]
    fn tonic_max(&self) -> i64 {
        self.tonic_number("max_hold", 9)
    }

    // --- World definitions ---------------------------------------------

    #[func]
    fn map_count(&self) -> i64 {
        self.maps.len() as i64
    }

    #[func]
    fn map_info(&self, index: i64) -> Dictionary<Variant, Variant> {
        if index < 0 || index as usize >= self.maps.len() {
            return Dictionary::new();
        }
        array_dict(&self.maps, index as usize)
    }

    #[func]
    fn map_name(&self, index: i64) -> GString {
        let info = self.map_info(index);
        match info.get("name") {
            Some(value) => variant_str(&value),
            None => GString::from(format!("Peta {index}").as_str()),
        }
    }

    #[func]
    fn map_width(&self, index: i64) -> i64 {
        self.map_info(index)
            .get("w")
            .map(|value| variant_i64(&value))
            .unwrap_or(0)
    }

    #[func]
    fn map_height(&self, index: i64) -> i64 {
        self.map_info(index)
            .get("h")
            .map(|value| variant_i64(&value))
            .unwrap_or(0)
    }

    #[func]
    fn all_enemies(&self) -> Array<Variant> {
        dict_array(&self.entities, "enemies")
    }

    #[func]
    fn all_trainers(&self) -> Array<Variant> {
        dict_array(&self.entities, "trainers")
    }

    /// Enemy records of one map in legacy array order.
    #[func]
    fn enemies_of_map(&self, map: i64) -> Array<Variant> {
        self.entries_of_map(&self.all_enemies(), map)
    }

    #[func]
    fn trainers_of_map(&self, map: i64) -> Array<Variant> {
        self.entries_of_map(&self.all_trainers(), map)
    }

    #[func]
    fn crate_tiles_of_map(&self, map: i64) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        for crate_row in dict_array(&self.entities, "crates").iter_shared() {
            let row = match crate_row.try_to::<Dictionary<Variant, Variant>>() {
                Ok(row) => row,
                Err(_) => continue,
            };
            let crate_map = row
                .get("map")
                .map(|value| variant_i64(&value))
                .unwrap_or(-1);
            if crate_map != map {
                continue;
            }
            match row.get("tile") {
                Some(tile) => out.push(&tile),
                None => {
                    let mut fallback = Array::<Variant>::new();
                    fallback.push(&0.to_variant());
                    fallback.push(&0.to_variant());
                    out.push(&fallback.to_variant());
                }
            }
        }
        out
    }

    #[func]
    fn plate_tiles_of_map(&self, map: i64) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        for plate in dict_array(&self.entities, "plates").iter_shared() {
            let row = match plate.try_to::<Dictionary<Variant, Variant>>() {
                Ok(row) => row,
                Err(_) => continue,
            };
            let plate_map = row
                .get("map")
                .map(|value| variant_i64(&value))
                .unwrap_or(-1);
            if plate_map != map {
                continue;
            }
            match row.get("tile") {
                Some(tile) => out.push(&tile),
                None => {
                    let mut fallback = Array::<Variant>::new();
                    fallback.push(&0.to_variant());
                    fallback.push(&0.to_variant());
                    out.push(&fallback.to_variant());
                }
            }
        }
        out
    }

    // --- Story flags ---------------------------------------------------

    #[func]
    fn flag_bit(&self, flag_name: GString) -> i64 {
        for entry in dict_array(&self.flags, "story_flags").iter_shared() {
            let row = match entry.try_to::<Dictionary<Variant, Variant>>() {
                Ok(row) => row,
                Err(_) => continue,
            };
            let name = row
                .get("name")
                .map(|value| variant_str(&value))
                .unwrap_or_default();
            if name == flag_name {
                return row
                    .get("bit")
                    .map(|value| variant_i64(&value))
                    .unwrap_or(0);
            }
        }
        0
    }

    #[func]
    fn flag_mask(&self, flag_names: Array<Variant>) -> i64 {
        let mut mask = 0i64;
        for name in flag_names.iter_shared() {
            mask |= self.flag_bit(variant_str(&name));
        }
        mask
    }
}

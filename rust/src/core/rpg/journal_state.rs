use godot::prelude::*;

use crate::core::rpg::result::{
    dict_array, dict_dict, variant_bool, variant_i64, variant_str, VvResult,
};

/// Port of `core/rpg/journal_state.gd`: journal (quests), bestiary and map
/// discovery. These are browser-local profile data in the legacy client, so
/// they live outside the server-shaped slot save. Reward ids are idempotent:
/// granting the same id twice pays once.
///
/// The catalog definitions and the stage fields are pushed in by the shim as
/// plain values (`set_catalog`, stage snapshots) because `RpgStageState` is not
/// ported yet. Inventory mutations of a granted reward are applied by the shim
/// from the `_apply` payload of `grant_reward`.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvJournalState {
    base: Base<RefCounted>,
    discovered_maps: Array<Variant>,
    bestiary_seen: Dictionary<Variant, Variant>,
    bestiary_defeated: Dictionary<Variant, Variant>,
    granted_rewards: Dictionary<Variant, Variant>,
    catalog_present: bool,
    map_count: i64,
    enemies: Array<Variant>,
    trainers: Array<Variant>,
    map_names: Array<Variant>,
    quests: Dictionary<Variant, Variant>,
    coin_rewards: Dictionary<Variant, Variant>,
    story_flags: Array<Variant>,
}

impl VvJournalState {
    fn enemies_of_map(&self, map: i64) -> Array<Variant> {
        entries_of_map(&self.enemies, map)
    }

    fn trainers_of_map(&self, map: i64) -> Array<Variant> {
        entries_of_map(&self.trainers, map)
    }

    fn map_name(&self, index: i64) -> GString {
        if index < 0 || index as usize >= self.map_names.len() {
            return GString::from(format!("Peta {index}").as_str());
        }
        match self.map_names.get(index as usize) {
            Some(value) => variant_str(&value),
            None => GString::from(format!("Peta {index}").as_str()),
        }
    }

    fn flag_bit(&self, flag_name: &GString) -> i64 {
        for entry in self.story_flags.iter_shared() {
            let row = match entry.try_to::<Dictionary<Variant, Variant>>() {
                Ok(row) => row,
                Err(_) => continue,
            };
            let name = row
                .get("name")
                .map(|value| variant_str(&value))
                .unwrap_or_default();
            if &name == flag_name {
                return row.get("bit").map(|value| variant_i64(&value)).unwrap_or(0);
            }
        }
        0
    }

    fn flag_value_matches(&self, flag_value: &Variant, flags: i64) -> bool {
        let text = variant_str(flag_value);
        let mut mask = 0i64;
        for flag_name in text.to_string().split('|') {
            mask |= self.flag_bit(&GString::from(flag_name));
        }
        mask != 0 && (flags & mask) != 0
    }
}

fn entries_of_map(entries: &Array<Variant>, map: i64) -> Array<Variant> {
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
            out.push(&entry);
        }
    }
    out
}

#[godot_api]
impl VvJournalState {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self {
            base,
            discovered_maps: Array::new(),
            bestiary_seen: Dictionary::new(),
            bestiary_defeated: Dictionary::new(),
            granted_rewards: Dictionary::new(),
            catalog_present: false,
            map_count: 0,
            enemies: Array::new(),
            trainers: Array::new(),
            map_names: Array::new(),
            quests: Dictionary::new(),
            coin_rewards: Dictionary::new(),
            story_flags: Array::new(),
        })
    }

    #[func]
    fn sync(
        &mut self,
        discovered_maps: Array<Variant>,
        bestiary_seen: Dictionary<Variant, Variant>,
        bestiary_defeated: Dictionary<Variant, Variant>,
        granted_rewards: Dictionary<Variant, Variant>,
    ) {
        self.discovered_maps = discovered_maps;
        self.bestiary_seen = bestiary_seen;
        self.bestiary_defeated = bestiary_defeated;
        self.granted_rewards = granted_rewards;
    }

    #[func]
    fn set_catalog(
        &mut self,
        catalog_present: bool,
        map_count: i64,
        enemies: Array<Variant>,
        trainers: Array<Variant>,
        map_names: Array<Variant>,
        quests: Dictionary<Variant, Variant>,
        coin_rewards: Dictionary<Variant, Variant>,
        story_flags: Array<Variant>,
    ) {
        self.catalog_present = catalog_present;
        self.map_count = map_count;
        self.enemies = enemies;
        self.trainers = trainers;
        self.map_names = map_names;
        self.quests = quests;
        self.coin_rewards = coin_rewards;
        self.story_flags = story_flags;
    }

    #[func]
    fn state(&self) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("discovered_maps", &self.discovered_maps.to_variant());
        out.insert("bestiary_seen", &self.bestiary_seen.to_variant());
        out.insert("bestiary_defeated", &self.bestiary_defeated.to_variant());
        out.insert("granted_rewards", &self.granted_rewards.to_variant());
        out
    }

    #[func]
    fn reset(&mut self) -> Dictionary<Variant, Variant> {
        self.discovered_maps.clear();
        for index in 0..self.map_count {
            self.discovered_maps.push(&(index == 0).to_variant());
        }
        self.bestiary_seen.clear();
        self.bestiary_defeated.clear();
        self.granted_rewards.clear();
        self.state()
    }

    // --- Discovery -----------------------------------------------------

    #[func]
    fn visit_map(&mut self, map: i64) {
        if map < 0 || map as usize >= self.discovered_maps.len() {
            return;
        }
        self.discovered_maps.set(map as usize, &true.to_variant());
        if !self.catalog_present {
            return;
        }
        for enemy in self.enemies_of_map(map).iter_shared() {
            let row = match enemy.try_to::<Dictionary<Variant, Variant>>() {
                Ok(row) => row,
                Err(_) => continue,
            };
            let stable_id = row
                .get("stable_id")
                .map(|value| variant_str(&value))
                .unwrap_or_default();
            self.bestiary_seen.insert(&stable_id, &true.to_variant());
        }
    }

    #[func]
    fn is_map_discovered(&self, map: i64) -> bool {
        map >= 0
            && (map as usize) < self.discovered_maps.len()
            && self
                .discovered_maps
                .get(map as usize)
                .map(|value| variant_bool(&value))
                .unwrap_or(false)
    }

    #[func]
    fn mark_enemy_seen(&mut self, stable_id: GString) {
        self.bestiary_seen.insert(&stable_id, &true.to_variant());
    }

    /// Pull the cleared bits from the stage state into the bestiary.
    #[func]
    fn sync_from_stage(&mut self, cleared_ids: Array<Variant>) {
        if !self.catalog_present {
            return;
        }
        for enemy in self.enemies.iter_shared() {
            let row = match enemy.try_to::<Dictionary<Variant, Variant>>() {
                Ok(row) => row,
                Err(_) => continue,
            };
            let stable_id = row
                .get("stable_id")
                .map(|value| variant_str(&value))
                .unwrap_or_default();
            if cleared_ids.contains(&stable_id.to_variant()) {
                self.bestiary_seen.insert(&stable_id, &true.to_variant());
                self.bestiary_defeated.insert(&stable_id, &true.to_variant());
            }
        }
    }

    // --- Quest views ---------------------------------------------------

    #[func]
    fn main_quest(&self, flags: i64) -> Dictionary<Variant, Variant> {
        let quest = if self.catalog_present {
            dict_dict(&self.quests, "main_quest")
        } else {
            Dictionary::new()
        };
        let mut chosen: Dictionary<Variant, Variant> = Dictionary::new();
        for entry in dict_array(&quest, "stages").iter_shared() {
            let row = match entry.try_to::<Dictionary<Variant, Variant>>() {
                Ok(row) => row,
                Err(_) => continue,
            };
            let flag_value = row.get("flag").unwrap_or_else(Variant::nil);
            let mut matches = flag_value.get_type() == VariantType::NIL;
            if !matches && self.catalog_present {
                matches = self.flag_value_matches(&flag_value, flags);
            }
            if matches {
                chosen = row;
                break;
            }
        }
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert(
            "id",
            &match quest.get("id") {
                Some(value) => variant_str(&value),
                None => "quest:main".into(),
            }
            .to_variant(),
        );
        out.insert(
            "title",
            &match quest.get("title") {
                Some(value) => variant_str(&value),
                None => "Kristal di Timur".into(),
            }
            .to_variant(),
        );
        out.insert(
            "text",
            &match chosen.get("text") {
                Some(value) => variant_str(&value),
                None => GString::new(),
            }
            .to_variant(),
        );
        out.insert("flag", &chosen.get("flag").unwrap_or_else(Variant::nil));
        let chosen_flag = match chosen.get("flag") {
            Some(value) => variant_str(&value),
            None => GString::new(),
        };
        out.insert("done", &(chosen_flag.to_string() == "FLAG_ENDING").to_variant());
        out
    }

    #[func]
    fn side_quest(&self, sq: i64) -> Dictionary<Variant, Variant> {
        let quest = if self.catalog_present {
            dict_dict(&self.quests, "side_quest")
        } else {
            Dictionary::new()
        };
        let stages = match quest.get("stages") {
            Some(value) if value.try_to::<Array<Variant>>().is_ok() => {
                value.try_to::<Array<Variant>>().unwrap()
            }
            _ => {
                let mut fallback = Array::<Variant>::new();
                for label in ["none", "active", "boss_down", "done"] {
                    fallback.push(&label.to_variant());
                }
                fallback
            }
        };
        let index = sq.clamp(0, (stages.len() as i64 - 1).max(0));
        let label = stages
            .get(index as usize)
            .map(|value| variant_str(&value))
            .unwrap_or_default();
        let objectives = dict_dict(&quest, "objective_by_stage");
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert(
            "id",
            &match quest.get("id") {
                Some(value) => variant_str(&value),
                None => "quest:side".into(),
            }
            .to_variant(),
        );
        out.insert(
            "title",
            &match quest.get("title") {
                Some(value) => variant_str(&value),
                None => "Gema yang Hilang".into(),
            }
            .to_variant(),
        );
        out.insert("stage", &index.to_variant());
        out.insert("stage_label", &label.to_variant());
        out.insert(
            "text",
            &match objectives.get(&label) {
                Some(value) => variant_str(&value),
                None => match objectives.get("none") {
                    Some(value) => variant_str(&value),
                    None => GString::new(),
                },
            }
            .to_variant(),
        );
        out.insert(
            "reward",
            &quest.get("reward").unwrap_or_else(|| {
                let empty: Dictionary<Variant, Variant> = Dictionary::new();
                empty.to_variant()
            }),
        );
        out
    }

    #[func]
    fn puzzles(&self, vg: bool, fc: i64, chart: bool, report: bool) -> Array<Variant> {
        let mut out = Array::<Variant>::new();

        let mut vector_gate: Dictionary<Variant, Variant> = Dictionary::new();
        vector_gate.insert("id", &"vector_gate".to_variant());
        vector_gate.insert("title", &"Gerbang Vektor".to_variant());
        vector_gate.insert(
            "detail",
            &"Jumlahkan tiga arus lalu tulis resultan di Jurnal.".to_variant(),
        );
        vector_gate.insert(
            "progress",
            &(if vg { "selesai" } else { "belum" }).to_variant(),
        );
        vector_gate.insert("value", &(if vg { 1 } else { 0 }).to_variant());
        vector_gate.insert("max", &1.to_variant());
        out.push(&vector_gate.to_variant());

        let labels = ["belum baca papan", "aktif", "hadiah diambil"];
        let mut forest_current: Dictionary<Variant, Variant> = Dictionary::new();
        forest_current.insert("id", &"forest_current".to_variant());
        forest_current.insert("title", &"Arus Hutan".to_variant());
        forest_current.insert(
            "detail",
            &"Pilih dua arus di kolam rahasia Hutan Titik.".to_variant(),
        );
        forest_current.insert(
            "progress",
            &labels[fc.clamp(0, 2) as usize].to_variant(),
        );
        forest_current.insert("value", &fc.to_variant());
        forest_current.insert("max", &2.to_variant());
        out.push(&forest_current.to_variant());

        let mut harbor_chart: Dictionary<Variant, Variant> = Dictionary::new();
        harbor_chart.insert("id", &"harbor_chart".to_variant());
        harbor_chart.insert("title", &"Bagan Pelabuhan".to_variant());
        harbor_chart.insert(
            "detail",
            &"Hitung dot product dua vektor untuk Kapten Perahu.".to_variant(),
        );
        harbor_chart.insert(
            "progress",
            &(if report {
                "laporan"
            } else if chart {
                "bagan"
            } else {
                "belum"
            })
            .to_variant(),
        );
        harbor_chart.insert(
            "value",
            &(if chart {
                if report {
                    2
                } else {
                    1
                }
            } else {
                0
            })
            .to_variant(),
        );
        harbor_chart.insert("max", &2.to_variant());
        out.push(&harbor_chart.to_variant());
        out
    }

    // --- Bestiary ------------------------------------------------------

    /// Grouped per enemy kind so the bestiary reads as species, not 24 clones.
    #[func]
    fn bestiary_entries(&self) -> Array<Variant> {
        let mut groups: Dictionary<Variant, Variant> = Dictionary::new();
        let mut order = Array::<Variant>::new();
        if !self.catalog_present {
            return order;
        }
        for enemy in self.enemies.iter_shared() {
            let row = match enemy.try_to::<Dictionary<Variant, Variant>>() {
                Ok(row) => row,
                Err(_) => continue,
            };
            let kind = match row.get("visual_kind_name") {
                Some(value) => variant_str(&value),
                None => "Musuh".into(),
            };
            if !groups.contains_key(&kind) {
                let mut entry: Dictionary<Variant, Variant> = Dictionary::new();
                entry.insert("name", &kind.to_variant());
                entry.insert("total", &0.to_variant());
                entry.insert("seen", &0.to_variant());
                entry.insert("defeated", &0.to_variant());
                entry.insert("hp_min", &9999.to_variant());
                entry.insert("hp_max", &0.to_variant());
                entry.insert("maps", &Array::<Variant>::new().to_variant());
                groups.insert(&kind, &entry.to_variant());
                order.push(&kind.to_variant());
            }
            let mut entry: Dictionary<Variant, Variant> = groups
                .get(&kind)
                .and_then(|value| value.try_to::<Dictionary<Variant, Variant>>().ok())
                .unwrap_or_default();
            let stable_id = row
                .get("stable_id")
                .map(|value| variant_str(&value))
                .unwrap_or_default();
            let total = entry
                .get("total")
                .map(|value| variant_i64(&value))
                .unwrap_or(0)
                + 1;
            entry.insert("total", &total.to_variant());
            let seen = self
                .bestiary_seen
                .get(&stable_id)
                .map(|value| variant_bool(&value))
                .unwrap_or(false);
            if seen {
                let count = entry
                    .get("seen")
                    .map(|value| variant_i64(&value))
                    .unwrap_or(0)
                    + 1;
                entry.insert("seen", &count.to_variant());
            }
            let defeated = self
                .bestiary_defeated
                .get(&stable_id)
                .map(|value| variant_bool(&value))
                .unwrap_or(false);
            if defeated {
                let count = entry
                    .get("defeated")
                    .map(|value| variant_i64(&value))
                    .unwrap_or(0)
                    + 1;
                entry.insert("defeated", &count.to_variant());
            }
            let hit_points = row
                .get("hp")
                .map(|value| variant_i64(&value))
                .unwrap_or(0);
            let hp_min = entry
                .get("hp_min")
                .map(|value| variant_i64(&value))
                .unwrap_or(9999)
                .min(hit_points);
            entry.insert("hp_min", &hp_min.to_variant());
            let hp_max = entry
                .get("hp_max")
                .map(|value| variant_i64(&value))
                .unwrap_or(0)
                .max(hit_points);
            entry.insert("hp_max", &hp_max.to_variant());
            let map_name = self.map_name(
                row.get("map")
                    .map(|value| variant_i64(&value))
                    .unwrap_or(0),
            );
            let mut maps = match entry.get("maps") {
                Some(value) => value.try_to::<Array<Variant>>().unwrap_or_default(),
                None => Array::new(),
            };
            if !maps.contains(&map_name.to_variant()) {
                maps.push(&map_name.to_variant());
            }
            entry.insert("maps", &maps.to_variant());
            groups.insert(&kind, &entry.to_variant());
        }
        let mut out = Array::<Variant>::new();
        for kind in order.iter_shared() {
            if let Some(entry) = groups.get(&kind) {
                out.push(&entry);
            }
        }
        out
    }

    // --- Maps ----------------------------------------------------------

    #[func]
    fn map_entries(
        &self,
        enemies_cleared: Array<Variant>,
        trainers_cleared: Array<Variant>,
    ) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        if !self.catalog_present {
            return out;
        }
        for index in 0..self.map_count {
            let mut cleared = 0;
            for enemy in self.enemies_of_map(index).iter_shared() {
                let row = match enemy.try_to::<Dictionary<Variant, Variant>>() {
                    Ok(row) => row,
                    Err(_) => continue,
                };
                let offset = dict_dict(&row, "save_bit")
                    .get("global_offset")
                    .map(|value| variant_i64(&value))
                    .unwrap_or(-1);
                if offset >= 0
                    && (offset as usize) < enemies_cleared.len()
                    && enemies_cleared
                        .get(offset as usize)
                        .map(|value| variant_bool(&value))
                        .unwrap_or(false)
                {
                    cleared += 1;
                }
            }
            let mut trainers_done = 0;
            for trainer in self.trainers_of_map(index).iter_shared() {
                let row = match trainer.try_to::<Dictionary<Variant, Variant>>() {
                    Ok(row) => row,
                    Err(_) => continue,
                };
                let offset = dict_dict(&row, "save_bit")
                    .get("global_offset")
                    .map(|value| variant_i64(&value))
                    .unwrap_or(-1);
                if offset >= 0
                    && (offset as usize) < trainers_cleared.len()
                    && trainers_cleared
                        .get(offset as usize)
                        .map(|value| variant_bool(&value))
                        .unwrap_or(false)
                {
                    trainers_done += 1;
                }
            }
            let mut row: Dictionary<Variant, Variant> = Dictionary::new();
            row.insert("index", &index.to_variant());
            row.insert("name", &self.map_name(index).to_variant());
            row.insert("discovered", &self.is_map_discovered(index).to_variant());
            row.insert(
                "enemies_total",
                &(self.enemies_of_map(index).len() as i64).to_variant(),
            );
            row.insert("enemies_cleared", &cleared.to_variant());
            row.insert(
                "trainers_total",
                &(self.trainers_of_map(index).len() as i64).to_variant(),
            );
            row.insert("trainers_cleared", &trainers_done.to_variant());
            out.push(&row.to_variant());
        }
        out
    }

    // --- Rewards -------------------------------------------------------

    /// Returns the `RpgResult` payload; when a reward is paid for the first
    /// time the payload also carries `_apply = {coins, tonics}` so the shim can
    /// mutate the (GDScript-visible) inventory fields.
    #[func]
    fn grant_reward(
        &mut self,
        reward_id: GString,
        inventory_present: bool,
        inventory_max_tonics: i64,
        inventory_tonics: i64,
    ) -> Dictionary<Variant, Variant> {
        if !self.catalog_present || !inventory_present {
            return VvResult::fail("Hadiah tidak tersedia.".into(), Dictionary::new());
        }
        if self.granted_rewards.contains_key(&reward_id) {
            let mut fields: Dictionary<Variant, Variant> = Dictionary::new();
            fields.insert("first_time", &false.to_variant());
            fields.insert("coins", &0.to_variant());
            fields.insert("tonics", &0.to_variant());
            fields.insert("reason", &"Hadiah sudah diambil.".to_variant());
            return VvResult::ok(fields);
        }
        if !self.coin_rewards.contains_key(&reward_id) && reward_id.to_string() != "side_quest" {
            return VvResult::fail(
                GString::from(format!("Hadiah tidak dikenal: {reward_id}").as_str()),
                Dictionary::new(),
            );
        }
        let mut coins = self
            .coin_rewards
            .get(&reward_id)
            .map(|value| variant_i64(&value))
            .unwrap_or(0);
        let mut tonics = 0i64;
        let mut tonics_after = inventory_tonics;
        if reward_id.to_string() == "side_quest" {
            let reward = dict_dict(
                &dict_dict(&self.quests, "side_quest"),
                "reward",
            );
            if let Some(value) = reward.get("coins") {
                coins = variant_i64(&value);
            }
            if let Some(value) = reward.get("tonics") {
                tonics = variant_i64(&value);
            }
            tonics_after = inventory_max_tonics.min(inventory_tonics + tonics);
        }
        self.granted_rewards.insert(&reward_id, &true.to_variant());
        let mut fields: Dictionary<Variant, Variant> = Dictionary::new();
        fields.insert("first_time", &true.to_variant());
        fields.insert("coins", &coins.to_variant());
        fields.insert("tonics", &tonics.to_variant());
        let mut apply: Dictionary<Variant, Variant> = Dictionary::new();
        apply.insert("coins", &coins.to_variant());
        apply.insert("tonics", &tonics_after.to_variant());
        fields.insert("_apply", &apply.to_variant());
        VvResult::ok(fields)
    }

    #[func]
    fn is_reward_granted(&self, reward_id: GString) -> bool {
        self.granted_rewards.contains_key(&reward_id)
    }

    // --- Serialization -------------------------------------------------

    #[func]
    fn to_dict(&self) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert(
            "discovered_maps",
            &self.discovered_maps.duplicate_shallow().to_variant(),
        );
        out.insert("bestiary_seen", &self.bestiary_seen.duplicate_shallow().to_variant());
        out.insert(
            "bestiary_defeated",
            &self.bestiary_defeated.duplicate_shallow().to_variant(),
        );
        out.insert(
            "granted_rewards",
            &self.granted_rewards.duplicate_shallow().to_variant(),
        );
        out
    }

    #[func]
    fn from_dict(&mut self, data: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        let rows = dict_array(&data, "discovered_maps");
        for index in 0..rows.len().min(self.discovered_maps.len()) {
            let value = rows
                .get(index)
                .map(|value| variant_bool(&value))
                .unwrap_or(false);
            self.discovered_maps.set(index, &value.to_variant());
        }
        if let Some(value) = data.get("bestiary_seen") {
            self.bestiary_seen = value
                .try_to::<Dictionary<Variant, Variant>>()
                .unwrap_or_default();
        } else {
            self.bestiary_seen = Dictionary::new();
        }
        if let Some(value) = data.get("bestiary_defeated") {
            self.bestiary_defeated = value
                .try_to::<Dictionary<Variant, Variant>>()
                .unwrap_or_default();
        } else {
            self.bestiary_defeated = Dictionary::new();
        }
        if let Some(value) = data.get("granted_rewards") {
            self.granted_rewards = value
                .try_to::<Dictionary<Variant, Variant>>()
                .unwrap_or_default();
        } else {
            self.granted_rewards = Dictionary::new();
        }
        self.state()
    }
}

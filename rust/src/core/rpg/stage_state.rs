use godot::prelude::*;

use crate::core::rpg::result::{
    dict_array, dict_dict, variant_array, variant_bool, variant_i64, variant_str, VvResult,
};

/// Port of `core/rpg/stage_state.gd`: exact port of the legacy stage_state
/// string
///   v1|f=..|e=..|t=..|c=..|coins=..|tonics=..|chart=..|report=..|sq=..|vg=..|fc=..
///
/// Parsing follows save_codec.json literally: empty string changes nothing,
/// parts without '=' are skipped, unknown keys ignored, fields apply left to
/// right (later duplicates win), invalid numbers keep the previous value or
/// fall back to the documented default, never to an invalid value.
///
/// The catalog definitions stay GDScript-side (RpgCatalog is a shim object);
/// the shim pushes the plain documents it needs through `set_catalog`, like
/// the sibling rpg ports do.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvStageState {
    base: Base<RefCounted>,
    catalog_present: bool,
    map_count: i64,
    map_widths: Array<Variant>,
    map_heights: Array<Variant>,
    enemies_catalog: Array<Variant>,
    trainers_catalog: Array<Variant>,
    crate_tiles: Array<Variant>,
    plate_tiles: Array<Variant>,
    map_id: i64,
    flags: i64,
    enemies: Vec<bool>,
    trainers: Vec<bool>,
    crates: Vec<Vec<Vector2i>>,
    coins: i64,
    tonics: i64,
    chart: bool,
    report: bool,
    sq: i64,
    vg: bool,
    fc: i64,
}

const FORMAT_VERSION: &str = "v1";
const DEFAULT_COINS: i64 = 10;
const DEFAULT_TONICS: i64 = 1;
const MAX_TONICS: i64 = 9;
const MAX_SQ: i64 = 3;
const MAX_FC: i64 = 2;
const DEFAULT_MAP_COUNT: i64 = 8;
const DEFAULT_ENEMY_TOTAL: i64 = 24;
const DEFAULT_TRAINER_TOTAL: i64 = 9;

impl VvStageState {
    fn map_count(&self) -> i64 {
        if self.catalog_present {
            self.map_count
        } else {
            DEFAULT_MAP_COUNT
        }
    }

    fn map_width(&self, map: i64) -> i64 {
        if self.catalog_present {
            array_i64(&self.map_widths, map)
        } else {
            0
        }
    }

    fn map_height(&self, map: i64) -> i64 {
        if self.catalog_present {
            array_i64(&self.map_heights, map)
        } else {
            0
        }
    }

    fn enemy_total(&self) -> i64 {
        if self.catalog_present {
            self.enemies_catalog.len() as i64
        } else {
            DEFAULT_ENEMY_TOTAL
        }
    }

    fn trainer_total(&self) -> i64 {
        if self.catalog_present {
            self.trainers_catalog.len() as i64
        } else {
            DEFAULT_TRAINER_TOTAL
        }
    }

    fn crate_tiles_of_map(&self, map: i64) -> Array<Variant> {
        if !self.catalog_present || map < 0 {
            return Array::new();
        }
        match self.crate_tiles.get(map as usize) {
            Some(value) => variant_array(&value),
            None => Array::new(),
        }
    }

    fn plate_tiles_of_map(&self, map: i64) -> Array<Variant> {
        if !self.catalog_present || map < 0 {
            return Array::new();
        }
        match self.plate_tiles.get(map as usize) {
            Some(value) => variant_array(&value),
            None => Array::new(),
        }
    }

    fn enemies_of_map(&self, map: i64) -> Array<Variant> {
        entries_of_map(&self.enemies_catalog, map)
    }

    fn trainers_of_map(&self, map: i64) -> Array<Variant> {
        entries_of_map(&self.trainers_catalog, map)
    }

    fn apply_crates(&mut self, value: &str) {
        let groups: Vec<&str> = value.split('/').collect();
        if groups.len() > 1 {
            for index in 0..groups.len().min(self.crates.len()) {
                self.crates[index] = parse_pairs(groups[index]);
            }
        } else if self.map_id >= 0 && (self.map_id as usize) < self.crates.len() {
            self.crates[self.map_id as usize] = parse_pairs(value);
        }
        self.sanitize_crates();
    }

    /// Keep at most one pair per actual crate and clamp it into the map.
    fn sanitize_crates(&mut self) {
        for map in 0..self.crates.len() {
            let slots = self.crate_tiles_of_map(map as i64).len();
            let width = self.map_width(map as i64);
            let height = self.map_height(map as i64);
            let group = std::mem::take(&mut self.crates[map]);
            let mut clean = Vec::new();
            for pair in group.into_iter().take(slots) {
                clean.push(Vector2i::new(
                    pair.x.clamp(0, (width as i32 - 1).max(0)),
                    pair.y.clamp(0, (height as i32 - 1).max(0)),
                ));
            }
            self.crates[map] = clean;
        }
    }

    fn state_dict(&self) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("map_id", &self.map_id.to_variant());
        out.insert("flags", &self.flags.to_variant());
        out.insert("enemies", &bits_array(&self.enemies).to_variant());
        out.insert("trainers", &bits_array(&self.trainers).to_variant());
        out.insert("crates", &crates_array(&self.crates).to_variant());
        out.insert("coins", &self.coins.to_variant());
        out.insert("tonics", &self.tonics.to_variant());
        out.insert("chart", &self.chart.to_variant());
        out.insert("report", &self.report.to_variant());
        out.insert("sq", &self.sq.to_variant());
        out.insert("vg", &self.vg.to_variant());
        out.insert("fc", &self.fc.to_variant());
        out
    }
}

fn array_i64(array: &Array<Variant>, index: i64) -> i64 {
    if index < 0 {
        return 0;
    }
    array
        .get(index as usize)
        .map(|value| variant_i64(&value))
        .unwrap_or(0)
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

/// GDScript bit string apply: every existing bit is rewritten, missing
/// characters count as '0' (`_apply_bits` in the original file).
fn apply_bits(bits: &mut [bool], value: &str) {
    let bytes = value.as_bytes();
    for (index, bit) in bits.iter_mut().enumerate() {
        *bit = bytes.get(index).map(|byte| *byte == b'1').unwrap_or(false);
    }
}

fn bits_array(bits: &[bool]) -> Array<Variant> {
    bits.iter().map(|bit| bit.to_variant()).collect()
}

fn crates_array(crates: &[Vec<Vector2i>]) -> Array<Variant> {
    let mut out = Array::<Variant>::new();
    for group in crates {
        let mut row = Array::<Variant>::new();
        for pair in group {
            row.push(&pair.to_variant());
        }
        out.push(&row.to_variant());
    }
    out
}

fn parse_pairs(value: &str) -> Vec<Vector2i> {
    let mut pairs = Vec::new();
    if value.is_empty() {
        return pairs;
    }
    for raw in value.split(';') {
        let parts: Vec<&str> = raw.split(',').collect();
        if parts.len() != 2 {
            continue;
        }
        let (Some(x), Some(y)) = (parse_i32(parts[0]), parse_i32(parts[1])) else {
            continue;
        };
        pairs.push(Vector2i::new(x as i32, y as i32));
    }
    pairs
}

/// Rust u8::from_str: optional '+', decimal digits only, 0..255.
fn parse_u8(text: &str) -> i64 {
    parse_unsigned(text, 255)
}

/// Rust u16::from_str range check (the original helper is `_parse_u16`).
fn parse_u16(text: &str) -> i64 {
    parse_unsigned(text, 65535)
}

fn parse_unsigned(text: &str, limit: i64) -> i64 {
    let digits = text.strip_prefix('+').unwrap_or(text);
    if digits.is_empty() {
        return -1;
    }
    if !digits.bytes().all(|byte| byte.is_ascii_digit()) {
        return -1;
    }
    let value = match digits.parse::<i64>() {
        Ok(value) => value,
        Err(_) => return -1,
    };
    if value < 0 || value > limit {
        return -1;
    }
    value
}

/// Rust i32::from_str: optional '-', decimal digits, no spaces.
fn parse_i32(text: &str) -> Option<i64> {
    let (negative, digits) = if let Some(rest) = text.strip_prefix('-') {
        (true, rest)
    } else if let Some(rest) = text.strip_prefix('+') {
        (false, rest)
    } else {
        (false, text)
    };
    if digits.is_empty() {
        return None;
    }
    if !digits.bytes().all(|byte| byte.is_ascii_digit()) {
        return None;
    }
    let mut value = digits.parse::<i64>().unwrap_or(i64::MAX);
    if negative {
        value = -value;
    }
    if value < -2147483648 || value > 2147483647 {
        return None;
    }
    Some(value)
}

#[godot_api]
impl VvStageState {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self {
            base,
            catalog_present: false,
            map_count: 0,
            map_widths: Array::new(),
            map_heights: Array::new(),
            enemies_catalog: Array::new(),
            trainers_catalog: Array::new(),
            crate_tiles: Array::new(),
            plate_tiles: Array::new(),
            map_id: 0,
            flags: 0,
            enemies: Vec::new(),
            trainers: Vec::new(),
            crates: Vec::new(),
            coins: DEFAULT_COINS,
            tonics: DEFAULT_TONICS,
            chart: false,
            report: false,
            sq: 0,
            vg: false,
            fc: 0,
        })
    }

    /// Catalog definitions pushed by the GDScript shim (plain documents).
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn set_catalog(
        &mut self,
        catalog_present: bool,
        map_count: i64,
        map_widths: Array<Variant>,
        map_heights: Array<Variant>,
        enemies: Array<Variant>,
        trainers: Array<Variant>,
        crate_tiles: Array<Variant>,
        plate_tiles: Array<Variant>,
    ) {
        self.catalog_present = catalog_present;
        self.map_count = map_count;
        self.map_widths = map_widths;
        self.map_heights = map_heights;
        self.enemies_catalog = enemies;
        self.trainers_catalog = trainers;
        self.crate_tiles = crate_tiles;
        self.plate_tiles = plate_tiles;
    }

    /// Push the GDScript-visible fields before every call.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn sync(
        &mut self,
        map_id: i64,
        flags: i64,
        enemies: Array<Variant>,
        trainers: Array<Variant>,
        crates: Array<Variant>,
        coins: i64,
        tonics: i64,
        chart: bool,
        report: bool,
        sq: i64,
        vg: bool,
        fc: i64,
    ) {
        self.map_id = map_id;
        self.flags = flags;
        self.enemies = bools_from_array(&enemies);
        self.trainers = bools_from_array(&trainers);
        self.crates = crates_from_array(&crates);
        self.coins = coins;
        self.tonics = tonics;
        self.chart = chart;
        self.report = report;
        self.sq = sq;
        self.vg = vg;
        self.fc = fc;
    }

    #[func]
    fn state(&self) -> Dictionary<Variant, Variant> {
        self.state_dict()
    }

    #[func]
    fn reset(&mut self) {
        self.map_id = 0;
        self.flags = 0;
        self.enemies = vec![false; self.enemy_total() as usize];
        self.trainers = vec![false; self.trainer_total() as usize];
        self.crates.clear();
        for map in 0..self.map_count() {
            let mut group = Vec::new();
            for tile in self.crate_tiles_of_map(map).iter_shared() {
                let pair = variant_array(&tile);
                group.push(Vector2i::new(
                    pair.get(0).map(|v| variant_i64(&v)).unwrap_or(0) as i32,
                    pair.get(1).map(|v| variant_i64(&v)).unwrap_or(0) as i32,
                ));
            }
            self.crates.push(group);
        }
        self.coins = DEFAULT_COINS;
        self.tonics = DEFAULT_TONICS;
        self.chart = false;
        self.report = false;
        self.sq = 0;
        self.vg = false;
        self.fc = 0;
    }

    #[func]
    fn set_map(&mut self, index: i64) {
        self.map_id = index.clamp(0, (self.map_count() - 1).max(0));
    }

    #[func]
    fn decode(&mut self, text: GString) -> Dictionary<Variant, Variant> {
        let text = text.to_string();
        if text.is_empty() {
            return VvResult::ok(fields_changed(false));
        }
        for part in text.split('|') {
            let Some(separator) = part.find('=') else {
                continue;
            };
            let key = &part[..separator];
            let value = &part[separator + 1..];
            match key {
                "f" => {
                    let parsed = parse_u8(value);
                    if parsed >= 0 {
                        self.flags = parsed;
                    }
                }
                "e" => apply_bits(&mut self.enemies, value),
                "t" => apply_bits(&mut self.trainers, value),
                "c" => self.apply_crates(value),
                "coins" => {
                    let coin_value = parse_u16(value);
                    self.coins = if coin_value >= 0 {
                        coin_value
                    } else {
                        DEFAULT_COINS
                    };
                }
                "tonics" => {
                    let tonic_value = parse_u8(value);
                    self.tonics = MAX_TONICS.min(if tonic_value >= 0 {
                        tonic_value
                    } else {
                        DEFAULT_TONICS
                    });
                }
                "chart" => self.chart = value == "1",
                "report" => self.report = value == "1",
                "sq" => {
                    let sq_value = parse_u8(value);
                    self.sq = MAX_SQ.min(if sq_value >= 0 { sq_value } else { 0 });
                }
                "vg" => self.vg = value == "1",
                "fc" => {
                    let fc_value = parse_u8(value);
                    self.fc = MAX_FC.min(if fc_value >= 0 { fc_value } else { 0 });
                }
                _ => {}
            }
        }
        self.sanitize_crates();
        VvResult::ok(fields_changed(true))
    }

    #[func]
    fn encode(&self) -> GString {
        GString::from(
            format!(
                "{}|f={}|e={}|t={}|c={}|coins={}|tonics={}|chart={}|report={}|sq={}|vg={}|fc={}",
                FORMAT_VERSION,
                self.flags,
                bits_text(&self.enemies),
                bits_text(&self.trainers),
                crates_text(&self.crates),
                self.coins,
                self.tonics,
                i64::from(self.chart),
                i64::from(self.report),
                self.sq,
                i64::from(self.vg),
                self.fc,
            )
            .as_str(),
        )
    }

    #[func]
    fn enemy_count(&self) -> i64 {
        if !self.catalog_present {
            return 0;
        }
        let mut alive = 0;
        for enemy in self.enemies_of_map(self.map_id).iter_shared() {
            let row = match enemy.try_to::<Dictionary<Variant, Variant>>() {
                Ok(row) => row,
                Err(_) => continue,
            };
            let offset = dict_dict(&row, "save_bit")
                .get("global_offset")
                .map(|value| variant_i64(&value))
                .unwrap_or(-1);
            if offset >= 0
                && (offset as usize) < self.enemies.len()
                && !self.enemies[offset as usize]
            {
                alive += 1;
            }
        }
        alive
    }

    #[func]
    fn trainer_count(&self) -> i64 {
        if !self.catalog_present {
            return 0;
        }
        let mut alive = 0;
        for trainer in self.trainers_of_map(self.map_id).iter_shared() {
            let row = match trainer.try_to::<Dictionary<Variant, Variant>>() {
                Ok(row) => row,
                Err(_) => continue,
            };
            let offset = dict_dict(&row, "save_bit")
                .get("global_offset")
                .map(|value| variant_i64(&value))
                .unwrap_or(-1);
            if offset >= 0
                && (offset as usize) < self.trainers.len()
                && !self.trainers[offset as usize]
            {
                alive += 1;
            }
        }
        alive
    }

    #[func]
    fn cleared_enemy_ids(&self) -> Array<Variant> {
        let mut ids = Array::<Variant>::new();
        if !self.catalog_present {
            return ids;
        }
        for enemy in self.enemies_catalog.iter_shared() {
            let row = match enemy.try_to::<Dictionary<Variant, Variant>>() {
                Ok(row) => row,
                Err(_) => continue,
            };
            let offset = dict_dict(&row, "save_bit")
                .get("global_offset")
                .map(|value| variant_i64(&value))
                .unwrap_or(-1);
            if offset >= 0
                && (offset as usize) < self.enemies.len()
                && self.enemies[offset as usize]
            {
                let stable_id = row
                    .get("stable_id")
                    .map(|value| variant_str(&value))
                    .unwrap_or_default();
                ids.push(&stable_id.to_variant());
            }
        }
        ids
    }

    #[func]
    fn cleared_trainer_ids(&self) -> Array<Variant> {
        let mut ids = Array::<Variant>::new();
        if !self.catalog_present {
            return ids;
        }
        for trainer in self.trainers_catalog.iter_shared() {
            let row = match trainer.try_to::<Dictionary<Variant, Variant>>() {
                Ok(row) => row,
                Err(_) => continue,
            };
            let offset = dict_dict(&row, "save_bit")
                .get("global_offset")
                .map(|value| variant_i64(&value))
                .unwrap_or(-1);
            if offset >= 0
                && (offset as usize) < self.trainers.len()
                && self.trainers[offset as usize]
            {
                let stable_id = row
                    .get("stable_id")
                    .map(|value| variant_str(&value))
                    .unwrap_or_default();
                ids.push(&stable_id.to_variant());
            }
        }
        ids
    }

    #[func]
    fn is_enemy_cleared(&self, stable_id: GString) -> bool {
        if !self.catalog_present {
            return false;
        }
        for enemy in self.enemies_catalog.iter_shared() {
            let row = match enemy.try_to::<Dictionary<Variant, Variant>>() {
                Ok(row) => row,
                Err(_) => continue,
            };
            let id = row
                .get("stable_id")
                .map(|value| variant_str(&value))
                .unwrap_or_default();
            if id == stable_id {
                let offset = dict_dict(&row, "save_bit")
                    .get("global_offset")
                    .map(|value| variant_i64(&value))
                    .unwrap_or(-1);
                return offset >= 0
                    && (offset as usize) < self.enemies.len()
                    && self.enemies[offset as usize];
            }
        }
        false
    }

    #[func]
    fn set_enemy_cleared(&mut self, stable_id: GString, cleared: bool) -> bool {
        if !self.catalog_present {
            return false;
        }
        for enemy in self.enemies_catalog.iter_shared() {
            let row = match enemy.try_to::<Dictionary<Variant, Variant>>() {
                Ok(row) => row,
                Err(_) => continue,
            };
            let id = row
                .get("stable_id")
                .map(|value| variant_str(&value))
                .unwrap_or_default();
            if id == stable_id {
                let offset = dict_dict(&row, "save_bit")
                    .get("global_offset")
                    .map(|value| variant_i64(&value))
                    .unwrap_or(-1);
                if offset >= 0 && (offset as usize) < self.enemies.len() {
                    self.enemies[offset as usize] = cleared;
                    return true;
                }
            }
        }
        false
    }

    /// A crate standing on the Danau plate opens gate 2.
    #[func]
    fn gate_open(&self, gate_map: i64) -> bool {
        for plate in self.plate_tiles_of_map(gate_map).iter_shared() {
            let tile_pair = variant_array(&plate);
            let tile = Vector2i::new(
                tile_pair.get(0).map(|v| variant_i64(&v)).unwrap_or(0) as i32,
                tile_pair.get(1).map(|v| variant_i64(&v)).unwrap_or(0) as i32,
            );
            if gate_map >= 0
                && (gate_map as usize) < self.crates.len()
                && self.crates[gate_map as usize]
                    .iter()
                    .any(|pair| *pair == tile)
            {
                return true;
            }
        }
        false
    }

    #[func]
    fn crate_tile(&self, map: i64) -> Vector2i {
        if map < 0 || map as usize >= self.crates.len() || self.crates[map as usize].is_empty() {
            return Vector2i::new(-1, -1);
        }
        self.crates[map as usize][0]
    }

    #[func]
    fn to_dict(&self) -> Dictionary<Variant, Variant> {
        let mut crate_rows = Array::<Variant>::new();
        for group in &self.crates {
            let mut row = Array::<Variant>::new();
            for pair in group {
                let mut pair_row = Array::<Variant>::new();
                pair_row.push(&pair.x.to_variant());
                pair_row.push(&pair.y.to_variant());
                row.push(&pair_row.to_variant());
            }
            crate_rows.push(&row.to_variant());
        }
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("map_id", &self.map_id.to_variant());
        out.insert("flags", &self.flags.to_variant());
        out.insert("enemies", &bits_array(&self.enemies).to_variant());
        out.insert("trainers", &bits_array(&self.trainers).to_variant());
        out.insert("crates", &crate_rows.to_variant());
        out.insert("coins", &self.coins.to_variant());
        out.insert("tonics", &self.tonics.to_variant());
        out.insert("chart", &self.chart.to_variant());
        out.insert("report", &self.report.to_variant());
        out.insert("sq", &self.sq.to_variant());
        out.insert("vg", &self.vg.to_variant());
        out.insert("fc", &self.fc.to_variant());
        out
    }

    #[func]
    fn from_dict(&mut self, data: Dictionary<Variant, Variant>) {
        self.reset();
        self.map_id = data.get("map_id").map(|v| variant_i64(&v)).unwrap_or(0);
        self.flags = data.get("flags").map(|v| variant_i64(&v)).unwrap_or(0);
        let enemy_rows = dict_array(&data, "enemies");
        for index in 0..enemy_rows.len().min(self.enemies.len()) {
            self.enemies[index] = enemy_rows
                .get(index)
                .map(|value| variant_bool(&value))
                .unwrap_or(false);
        }
        let trainer_rows = dict_array(&data, "trainers");
        for index in 0..trainer_rows.len().min(self.trainers.len()) {
            self.trainers[index] = trainer_rows
                .get(index)
                .map(|value| variant_bool(&value))
                .unwrap_or(false);
        }
        let crate_rows = dict_array(&data, "crates");
        for map in 0..crate_rows.len().min(self.crates.len()) {
            let group_rows = crate_rows
                .get(map)
                .map(|value| variant_array(&value))
                .unwrap_or_default();
            let mut group = Vec::new();
            for pair in group_rows.iter_shared() {
                let pair_row = variant_array(&pair);
                group.push(Vector2i::new(
                    pair_row.get(0).map(|v| variant_i64(&v)).unwrap_or(0) as i32,
                    pair_row.get(1).map(|v| variant_i64(&v)).unwrap_or(0) as i32,
                ));
            }
            self.crates[map] = group;
        }
        self.coins = data
            .get("coins")
            .map(|v| variant_i64(&v))
            .unwrap_or(DEFAULT_COINS);
        self.tonics = data
            .get("tonics")
            .map(|v| variant_i64(&v))
            .unwrap_or(DEFAULT_TONICS)
            .clamp(0, MAX_TONICS);
        self.chart = data.get("chart").map(|v| variant_bool(&v)).unwrap_or(false);
        self.report = data.get("report").map(|v| variant_bool(&v)).unwrap_or(false);
        self.sq = data.get("sq").map(|v| variant_i64(&v)).unwrap_or(0).clamp(0, MAX_SQ);
        self.vg = data.get("vg").map(|v| variant_bool(&v)).unwrap_or(false);
        self.fc = data.get("fc").map(|v| variant_i64(&v)).unwrap_or(0).clamp(0, MAX_FC);
        self.sanitize_crates();
    }
}

fn bools_from_array(values: &Array<Variant>) -> Vec<bool> {
    values.iter_shared().map(|value| variant_bool(&value)).collect()
}

fn crates_from_array(values: &Array<Variant>) -> Vec<Vec<Vector2i>> {
    let mut out = Vec::new();
    for group in values.iter_shared() {
        let rows = variant_array(&group);
        let mut pairs = Vec::new();
        for pair in rows.iter_shared() {
            if let Ok(tile) = pair.try_to::<Vector2i>() {
                pairs.push(tile);
            }
        }
        out.push(pairs);
    }
    out
}

fn bits_text(bits: &[bool]) -> String {
    let mut out = String::new();
    for bit in bits {
        out.push(if *bit { '1' } else { '0' });
    }
    out
}

fn crates_text(crates: &[Vec<Vector2i>]) -> String {
    let groups: Vec<String> = crates
        .iter()
        .map(|group| {
            let pairs: Vec<String> = group
                .iter()
                .map(|pair| format!("{},{}", pair.x, pair.y))
                .collect();
            pairs.join(";")
        })
        .collect();
    groups.join("/")
}

fn fields_changed(changed: bool) -> Dictionary<Variant, Variant> {
    let mut fields: Dictionary<Variant, Variant> = Dictionary::new();
    fields.insert("changed", &changed.to_variant());
    fields
}

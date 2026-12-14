use godot::prelude::*;

use crate::core::math_model::math_rules::VvMathRules;

/// Pure state for the Hutan Titik current puzzle (legacy progress key `fc`).
///
/// Legacy contract (data/legacy/v1/quests.json -> forest_current):
/// - reading the sign sets fc = max(fc, 1)
/// - toggling is allowed only while fc == 1, at most two currents selected
/// - trying requires exactly two; a wrong sum is free and clears the selection
/// - a correct sum sets fc = 2 and grants 20 coins once
/// - the try text index is chosen by the selected pair bitmask:
///   0b110 -> 0, 0b101 -> 1, otherwise 2
///
/// The target sum is held privately and never returned; previews only ever
/// show pond_tile + the sum the player selected.
///
/// PROGRESS_KEY, MAP_INDEX, the tile constants and CURRENT_NAMES stay in the
/// GDScript file; the values the Rust implementation needs are mirrored here
/// as private constants.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvForestCurrent {
    base: Base<RefCounted>,
    currents: Vec<Vector2i>,
    selected: Vec<i64>,
    stage: i64,
    target: Vector2i,
}

const PROGRESS_KEY: &str = "fc";
const MAP_INDEX: i64 = 1;
const REWARD_COINS: i64 = 20;
const MAX_SELECTED: usize = 2;
const STAGE_LOCKED: i64 = 0;
const STAGE_ACTIVE: i64 = 1;
const STAGE_DONE: i64 = 2;
const POND_TILE: Vector2i = Vector2i { x: 43, y: 19 };
const HINT_DELTA: Vector2i = Vector2i { x: 3, y: -2 };
const CURRENT_NAMES: [&str; 3] = ["arus barat", "arus utara", "pusar"];
const TRY_EXTRA_KEYS: [&str; 5] = [
    "correct",
    "sum",
    "preview_tile",
    "text_index",
    "reward_coins",
];

fn convert_currents(currents: &Array<Variant>) -> Vec<Vector2i> {
    currents
        .iter_shared()
        .map(|current| VvMathRules::to_vec2i(current))
        .collect()
}

fn currents_to_array(currents: &[Vector2i]) -> Array<Variant> {
    currents
        .iter()
        .map(|current| current.to_variant())
        .collect()
}

fn selected_to_array(selected: &[i64]) -> Array<Variant> {
    selected.iter().map(|index| index.to_variant()).collect()
}

/// GDScript `int(data[PROGRESS_KEY])`: ints first, then floats, then numeric
/// text, then bools; anything else yields 0.
fn stage_value(data: &Dictionary<Variant, Variant>, key: &str) -> i64 {
    data.get(key)
        .map(|raw| {
            if let Ok(int_value) = raw.try_to::<i64>() {
                return int_value;
            }
            if let Ok(float_value) = raw.try_to::<f64>() {
                return float_value as i64;
            }
            if let Ok(text) = raw.try_to::<GString>() {
                return text.to_string().trim().parse::<i64>().unwrap_or(0);
            }
            if let Ok(flag) = raw.try_to::<bool>() {
                return i64::from(flag);
            }
            0
        })
        .unwrap_or(0)
}

#[godot_api]
impl VvForestCurrent {
    #[func]
    fn create(currents: Array<Variant>, target: Vector2i) -> Gd<Self> {
        let converted = convert_currents(&currents);
        Gd::from_init_fn(|base| Self {
            base,
            currents: converted,
            selected: Vec::new(),
            stage: STAGE_LOCKED,
            target,
        })
    }

    #[func]
    fn setup(&mut self, currents: Array<Variant>, target: Vector2i) {
        self.currents = convert_currents(&currents);
        self.selected.clear();
        self.stage = STAGE_LOCKED;
        self.target = target;
    }

    #[func]
    fn currents(&self) -> Array<Variant> {
        currents_to_array(&self.currents)
    }

    #[func]
    fn stage(&self) -> i64 {
        self.stage
    }

    #[func]
    fn is_done(&self) -> bool {
        self.stage == STAGE_DONE
    }

    #[func]
    fn selected_indices(&self) -> Array<Variant> {
        selected_to_array(&self.selected)
    }

    #[func]
    fn selected_mask(&self) -> i64 {
        let mut mask: i64 = 0;
        for &index in &self.selected {
            mask |= 1i64 << index;
        }
        mask
    }

    /// Reading the sign is idempotent and never regresses a finished puzzle.
    #[func]
    fn read_sign(&mut self) -> i64 {
        if self.stage < STAGE_ACTIVE {
            self.stage = STAGE_ACTIVE;
        }
        self.stage
    }

    #[func]
    fn can_toggle(&self) -> bool {
        self.stage == STAGE_ACTIVE
    }

    /// Select/deselect one current. Returns {"changed", "reason", "selected",
    /// "mask"}; reason is "selected", "deselected", "full", "invalid" or
    /// "locked".
    #[func]
    fn toggle(&mut self, index: i64) -> Dictionary<Variant, Variant> {
        if self.stage != STAGE_ACTIVE {
            return self.toggle_result(false, "locked");
        }
        if index < 0 || index >= self.currents.len() as i64 {
            return self.toggle_result(false, "invalid");
        }
        if let Some(position) = self.selected.iter().position(|&value| value == index) {
            self.selected.remove(position);
            return self.toggle_result(true, "deselected");
        }
        if self.selected.len() >= MAX_SELECTED {
            return self.toggle_result(false, "full");
        }
        self.selected.push(index);
        self.toggle_result(true, "selected")
    }

    /// Add the two selected currents. Returns a fixed-shape result:
    /// {"tried", "reason", "correct", "sum", "preview_tile", "text_index",
    /// "reward_coins", "stage"}. A wrong sum clears the selection but keeps
    /// fc = 1.
    #[func]
    fn try_sum(&mut self) -> Dictionary<Variant, Variant> {
        if self.stage != STAGE_ACTIVE {
            return self.try_result(false, "locked", Dictionary::new());
        }
        if self.selected.len() != MAX_SELECTED {
            return self.try_result(false, "need_two", Dictionary::new());
        }
        let mut total = Vector2i::new(0, 0);
        for &index in &self.selected {
            let current = self.currents[index as usize];
            total.x += current.x;
            total.y += current.y;
        }
        let mask = self.selected_mask();
        let text_index = Self::text_index_for_mask(mask);
        let preview = Vector2i::new(POND_TILE.x + total.x, POND_TILE.y + total.y);
        let correct = total.x == self.target.x && total.y == self.target.y;
        let mut reward: i64 = 0;
        if correct {
            self.stage = STAGE_DONE;
            reward = REWARD_COINS;
        } else {
            self.selected.clear();
        }
        let mut extra: Dictionary<Variant, Variant> = Dictionary::new();
        extra.insert("correct", &correct.to_variant());
        extra.insert("sum", &total.to_variant());
        extra.insert("preview_tile", &preview.to_variant());
        extra.insert("text_index", &text_index.to_variant());
        extra.insert("reward_coins", &reward.to_variant());
        self.try_result(true, "ok", extra)
    }

    /// Legacy text selection: 0b110 -> text 0, 0b101 -> text 1, otherwise
    /// text 2.
    #[func]
    fn text_index_for_mask(mask: i64) -> i64 {
        if mask == 0b110 {
            return 0;
        }
        if mask == 0b101 {
            return 1;
        }
        2
    }

    /// Data for the pond diagram. No target/answer key is included.
    #[func]
    fn diagram(&self) -> Dictionary<Variant, Variant> {
        let mut arrows = Array::<Variant>::new();
        for (index, current) in self.currents.iter().enumerate() {
            let mut arrow: Dictionary<Variant, Variant> = Dictionary::new();
            arrow.insert("index", &(index as i64).to_variant());
            arrow.insert("x", &current.x.to_variant());
            arrow.insert("y", &current.y.to_variant());
            let name = if index < CURRENT_NAMES.len() {
                CURRENT_NAMES[index]
            } else {
                "arus"
            };
            arrow.insert("name", &GString::from(name).to_variant());
            arrow.insert(
                "selected",
                &self
                    .selected
                    .iter()
                    .any(|&value| value == index as i64)
                    .to_variant(),
            );
            arrows.push(&arrow.to_variant());
        }
        let mut preview = Array::<Variant>::new();
        if self.selected.len() == MAX_SELECTED {
            let total = self.selected_total();
            let tile = Vector2i::new(POND_TILE.x + total.x, POND_TILE.y + total.y);
            preview.push(&tile.x.to_variant());
            preview.push(&tile.y.to_variant());
        }
        let mut pond_tile = Array::<Variant>::new();
        pond_tile.push(&POND_TILE.x.to_variant());
        pond_tile.push(&POND_TILE.y.to_variant());
        let mut hint_delta = Array::<Variant>::new();
        hint_delta.push(&HINT_DELTA.x.to_variant());
        hint_delta.push(&HINT_DELTA.y.to_variant());
        let mut out = Dictionary::new();
        out.insert("kind", &"vector_sum".to_variant());
        out.insert("map_index", &MAP_INDEX.to_variant());
        out.insert("pond_tile", &pond_tile.to_variant());
        out.insert("hint_delta", &hint_delta.to_variant());
        out.insert("currents", &arrows.to_variant());
        out.insert("selected_mask", &self.selected_mask().to_variant());
        out.insert("preview_tile", &preview.to_variant());
        out.insert("stage", &self.stage.to_variant());
        out
    }

    #[func]
    fn to_dict(&self) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        out.insert(PROGRESS_KEY, &self.stage.to_variant());
        out
    }

    /// Mirror the legacy stage-state parse: invalid => 0, then clamp to 2.
    #[func]
    fn from_dict(&mut self, data: Dictionary<Variant, Variant>) -> bool {
        if !data.contains_key(PROGRESS_KEY) {
            return false;
        }
        self.stage = stage_value(&data, PROGRESS_KEY).clamp(STAGE_LOCKED, STAGE_DONE);
        true
    }
}

impl VvForestCurrent {
    fn toggle_result(&self, changed: bool, reason: &str) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        out.insert("changed", &changed.to_variant());
        out.insert("reason", &GString::from(reason).to_variant());
        out.insert("selected", &selected_to_array(&self.selected).to_variant());
        out.insert("mask", &self.selected_mask().to_variant());
        out
    }

    fn selected_total(&self) -> Vector2i {
        let mut total = Vector2i::new(0, 0);
        for &index in &self.selected {
            let current = self.currents[index as usize];
            total.x += current.x;
            total.y += current.y;
        }
        total
    }

    fn try_result(
        &self,
        tried: bool,
        reason: &str,
        extra: Dictionary<Variant, Variant>,
    ) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        out.insert("tried", &tried.to_variant());
        out.insert("reason", &GString::from(reason).to_variant());
        out.insert("correct", &false.to_variant());
        out.insert("sum", &Vector2i::new(0, 0).to_variant());
        out.insert("preview_tile", &Vector2i::new(0, 0).to_variant());
        out.insert("text_index", &(-1i64).to_variant());
        out.insert("reward_coins", &0i64.to_variant());
        out.insert("stage", &self.stage.to_variant());
        for key in TRY_EXTRA_KEYS {
            if let Some(value) = extra.get(key) {
                out.insert(key, &value);
            }
        }
        out
    }
}
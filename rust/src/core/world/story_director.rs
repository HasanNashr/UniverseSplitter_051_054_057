use godot::prelude::*;

/// Port of `core/world/story_director.gd`: pure Phase 9 story logic for all
/// eight Vector Valley regions.
///
/// The director owns no rules of its own; it drives three kinds of objects
/// through their public GDScript APIs:
///   * `WorldDefs` (defs) - the frozen legacy contract,
///   * `WorldState` (state) - mutable world state, `RpgStageState` flags,
///   * the pure puzzle models (vector gate, forest current, harbor chart,
///     basis bridge, weather chain).
///
/// Those objects are still GDScript classes, so this instance holds them as
/// objects and talks to them through dynamic calls. The puzzle models are the
/// same shared instances exposed by the shim (`vector_gate`, ...), so an
/// external caller mutating `director.basis_bridge` keeps one source of truth.
/// The public GDScript fields stay on `story_director.gd`; `last_events` is
/// mirrored back to the shim after every call (`_pull`).
///
/// Every method returns an Array of event dictionaries; the controller
/// applies them (open dialogue, set a flag, start a battle, reward coins...).
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvStoryDirector {
    base: Base<RefCounted>,
    defs: Option<Gd<Object>>,
    state: Option<Gd<Object>>,
    vector_gate: Option<Gd<Object>>,
    forest_current: Option<Gd<Object>>,
    harbor_chart: Option<Gd<Object>>,
    basis_bridge: Option<Gd<Object>>,
    basis_data: Option<Gd<Object>>,
    last_events: Array<Variant>,
}

// Values the Rust implementation needs from the GDScript constants.
const NEAR_RADIUS: f64 = 24.0;
const VECTOR_MAP_INDEX: i64 = 5;
const VECTOR_SIGN_TILE: Vector2i = Vector2i { x: 12, y: 3 };
const HARBOR_MAP_INDEX: i64 = 7;
const STAGE_LOCKED: i64 = 0;
const STAGE_ACTIVE: i64 = 1;
const STAGE_DONE: i64 = 2;
const FOREST_REWARD_COINS: i64 = 20;
const HARBOR_REWARD_COINS: i64 = 30;
const MAX_TONICS: i64 = 9;
const SIDE_QUEST_TITLE: &str = "Gema yang Hilang";
const HARBOR_ENEMY_ID: &str = "enemy:07-pelabuhan-titik:00";
const BOSS_ID: &str = "enemy:07-pelabuhan-titik:01";
const CURRENT_NAMES: [&str; 3] = ["arus barat", "arus utara", "pusar"];
const BASIS_LETTERS: [&str; 4] = ["A", "B", "C", "D"];
const FOUR_EVIDENCE: [&str; 4] = ["FLAG_QUEST", "FLAG_KEY", "FLAG_RELIC", "FLAG_TOKEN"];
const WEATHER_STATES: [&str; 3] = ["Cerah", "Gerimis", "Badai"];
const WEATHER_MATRIX: [[f64; 3]; 3] = [[0.7, 0.3, 0.2], [0.2, 0.5, 0.4], [0.1, 0.2, 0.4]];

// --- Variant / object helpers -------------------------------------------

fn object_of(value: &Variant) -> Option<Gd<Object>> {
    value.try_to::<Gd<Object>>().ok()
}

fn call(object: &Gd<Object>, method: &str, args: &[Variant]) -> Variant {
    let mut object = object.clone();
    object.call(method, args)
}

fn call0(object: &Gd<Object>, method: &str) -> Variant {
    call(object, method, &[])
}

fn call1(object: &Gd<Object>, method: &str, arg: Variant) -> Variant {
    call(object, method, &[arg])
}

fn get_field(object: &Gd<Object>, name: &str) -> Variant {
    object.get(name)
}

fn set_field(object: &Gd<Object>, name: &str, value: Variant) {
    let mut object = object.clone();
    object.set(name, &value);
}

/// Reads an Array of any element type as a plain Variant array.
fn plain_array(value: &Variant) -> Array<Variant> {
    if let Ok(array) = value.try_to::<Array<Variant>>() {
        return array;
    }
    let mut out = Array::<Variant>::new();
    if let Ok(any) = value.try_to::<AnyArray>() {
        for entry in any.iter_shared() {
            out.push(&entry);
        }
    }
    out
}

fn dict_of(value: &Variant) -> Dictionary<Variant, Variant> {
    value
        .try_to::<Dictionary<Variant, Variant>>()
        .unwrap_or_default()
}

fn dict_get(dict: &Dictionary<Variant, Variant>, key: &str) -> Variant {
    dict.get(key).unwrap_or_default()
}

fn dict_dict(dict: &Dictionary<Variant, Variant>, key: &str) -> Dictionary<Variant, Variant> {
    dict_of(&dict_get(dict, key))
}

fn dict_array(dict: &Dictionary<Variant, Variant>, key: &str) -> Array<Variant> {
    plain_array(&dict_get(dict, key))
}

/// GDScript `int(value)`: ints first, then floats, numeric text and bools.
fn to_i64(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    if let Ok(text) = value.try_to::<GString>() {
        return text.to_string().trim().parse::<i64>().unwrap_or(0);
    }
    if let Ok(flag) = value.try_to::<bool>() {
        return i64::from(flag);
    }
    0
}

/// GDScript `float(value)`: floats first, then ints, bools and numeric text.
fn to_f64(value: &Variant) -> f64 {
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value;
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value as f64;
    }
    if let Ok(flag) = value.try_to::<bool>() {
        return if flag { 1.0 } else { 0.0 };
    }
    if let Ok(text) = value.try_to::<GString>() {
        return text.to_string().trim().parse::<f64>().unwrap_or(0.0);
    }
    0.0
}

/// GDScript `bool(value)` for the value kinds this director receives.
fn to_bool(value: &Variant) -> bool {
    if let Ok(flag) = value.try_to::<bool>() {
        return flag;
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value != 0;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value != 0.0;
    }
    if let Ok(text) = value.try_to::<GString>() {
        return text.len() > 0;
    }
    false
}

/// GDScript `str(value)` for the value kinds this director receives.
fn to_text(value: &Variant) -> GString {
    if let Ok(text) = value.try_to::<GString>() {
        return text;
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return GString::from(int_value.to_string().as_str());
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return GString::from(float_value.to_string().as_str());
    }
    if let Ok(flag) = value.try_to::<bool>() {
        return GString::from(if flag { "true" } else { "false" });
    }
    GString::from("")
}

fn text_of(value: &Variant) -> String {
    to_text(value).to_string()
}

fn dict_int(dict: &Dictionary<Variant, Variant>, key: &str, default: i64) -> i64 {
    dict.get(key).map(|value| to_i64(&value)).unwrap_or(default)
}

fn dict_float(dict: &Dictionary<Variant, Variant>, key: &str, default: f64) -> f64 {
    dict.get(key).map(|value| to_f64(&value)).unwrap_or(default)
}

fn dict_bool(dict: &Dictionary<Variant, Variant>, key: &str) -> bool {
    dict.get(key).map(|value| to_bool(&value)).unwrap_or(false)
}

fn dict_text(dict: &Dictionary<Variant, Variant>, key: &str, default: &str) -> String {
    dict.get(key)
        .map(|value| text_of(&value))
        .unwrap_or_else(|| default.to_string())
}

fn strings_to_array(values: &[&str]) -> Array<Variant> {
    values
        .iter()
        .map(|value| GString::from(*value).to_variant())
        .collect()
}

fn sq_label(stage: i64) -> &'static str {
    match stage {
        0 => "none",
        1 => "active",
        2 => "boss_down",
        3 => "done",
        _ => "none",
    }
}

fn basis_letter(index: i64) -> &'static str {
    if index < 0 || index as usize >= BASIS_LETTERS.len() {
        return "";
    }
    BASIS_LETTERS[index as usize]
}

fn weather_clamp(index: i64) -> i64 {
    index.clamp(0, WEATHER_STATES.len() as i64 - 1)
}

fn weather_label(index: i64) -> GString {
    GString::from(WEATHER_STATES[weather_clamp(index) as usize])
}

fn weather_tint(index: i64) -> Color {
    match weather_clamp(index) {
        1 => Color::from_rgba(0.10, 0.20, 0.28, 0.16),
        2 => Color::from_rgba(0.04, 0.07, 0.14, 0.30),
        _ => Color::from_rgba(0.0, 0.0, 0.0, 0.0),
    }
}

fn weather_next_odds(from_index: i64) -> Array<Variant> {
    let source = weather_clamp(from_index) as usize;
    let mut out = Array::<Variant>::new();
    for row in WEATHER_MATRIX {
        out.push(row[source]);
    }
    out
}

fn weather_next_index(from_index: i64, roll: f64) -> i64 {
    let probabilities = weather_next_odds(from_index);
    let mut total = 0.0f64;
    let clamped = roll.clamp(0.0, 0.999999);
    for index in 0..probabilities.len() {
        total += probabilities
            .get(index)
            .and_then(|value| value.try_to::<f64>().ok())
            .unwrap_or(0.0);
        if clamped < total {
            return index as i64;
        }
    }
    (probabilities.len() as i64 - 1).max(0)
}

// --- Object accessors and pure helpers -----------------------------------

impl VvStoryDirector {
    fn defs(&self) -> Gd<Object> {
        self.defs
            .clone()
            .expect("VvStoryDirector: defs belum di-set")
    }

    fn state(&self) -> Gd<Object> {
        self.state
            .clone()
            .expect("VvStoryDirector: state belum di-set")
    }

    fn stage(&self) -> Gd<Object> {
        self.state()
            .get("stage")
            .try_to::<Gd<Object>>()
            .expect("VvStoryDirector: state.stage tidak tersedia")
    }

    fn party(&self) -> Gd<Object> {
        self.state()
            .get("party")
            .try_to::<Gd<Object>>()
            .expect("VvStoryDirector: state.party tidak tersedia")
    }

    fn vector_gate(&self) -> Gd<Object> {
        self.vector_gate
            .clone()
            .expect("VvStoryDirector: vector_gate belum di-set")
    }

    fn forest_current(&self) -> Gd<Object> {
        self.forest_current
            .clone()
            .expect("VvStoryDirector: forest_current belum di-set")
    }

    fn harbor_chart(&self) -> Gd<Object> {
        self.harbor_chart
            .clone()
            .expect("VvStoryDirector: harbor_chart belum di-set")
    }

    fn basis_bridge(&self) -> Gd<Object> {
        self.basis_bridge
            .clone()
            .expect("VvStoryDirector: basis_bridge belum di-set")
    }

    fn basis_data(&self) -> Gd<Object> {
        self.basis_data
            .clone()
            .expect("VvStoryDirector: basis_data belum di-set")
    }

    fn action_text(&self, key: &str, default: &str) -> String {
        let forest_def = dict_of(&call0(&self.defs(), "forest_current_def"));
        let action_texts = dict_dict(&forest_def, "action_texts");
        dict_text(&action_texts, key, default)
    }

    fn push_toast(&mut self, text: &str) {
        let mut event: Dictionary<Variant, Variant> = Dictionary::new();
        event.insert("type", &"toast".to_variant());
        event.insert("text", &GString::from(text).to_variant());
        self.last_events.push(&event.to_variant());
    }

    fn push_reward(&mut self, coins: i64, tonics: i64) {
        let mut event: Dictionary<Variant, Variant> = Dictionary::new();
        event.insert("type", &"reward".to_variant());
        event.insert("coins", &coins.to_variant());
        event.insert("tonics", &tonics.to_variant());
        self.last_events.push(&event.to_variant());
    }

    fn finish_path(&mut self, npc: &Dictionary<Variant, Variant>, pages: Array<Variant>) {
        let pa = dict_dict(npc, "path_action");
        let text_id = dict_text(&pa, "text_id", "");
        let mut event: Dictionary<Variant, Variant> = Dictionary::new();
        event.insert("type", &"dialogue".to_variant());
        event.insert("id", &GString::from(text_id.as_str()).to_variant());
        event.insert(
            "speaker",
            &call1(
                &self.defs(),
                "dialogue_speaker",
                GString::from(text_id.as_str()).to_variant(),
            ),
        );
        event.insert("pages", &pages.to_variant());
        event.insert(
            "source",
            &GString::from(dict_text(npc, "stable_id", "").as_str()).to_variant(),
        );
        event.insert("set_flag", &"".to_variant());
        self.last_events.push(&event.to_variant());
    }

    fn heal_party(&self) -> i64 {
        let party = self.party();
        let mut healed = 0i64;
        let hp_value = get_field(&party, "hp");
        if let Ok(mut hp) = hp_value.try_to::<Array<i64>>() {
            for index in 0..hp.len() {
                let before = hp.get(index).unwrap_or(0);
                let max_hp = to_i64(&call1(&party, "max_hp", (index as i64).to_variant()));
                hp.set(index, max_hp);
                healed += max_hp - before;
            }
        } else if let Ok(mut hp) = hp_value.try_to::<Array<Variant>>() {
            for index in 0..hp.len() {
                let before = to_i64(&hp.get(index).unwrap_or_default());
                let max_hp = to_i64(&call1(&party, "max_hp", (index as i64).to_variant()));
                hp.set(index, &max_hp.to_variant());
                healed += max_hp - before;
            }
        }
        set_field(&self.state(), "stamina", 100.0f64.to_variant());
        healed
    }

    fn side_quest_action(&mut self) {
        let sq_def = dict_of(&call0(&self.defs(), "side_quest_def"));
        let texts = dict_dict(&sq_def, "action_texts");
        let stage = self.stage();
        let stage_value = to_i64(&get_field(&stage, "sq"));
        if stage_value == 0 {
            set_field(&stage, "sq", 1i64.to_variant());
            let accept = dict_text(&texts, "accept", "Misi diterima.");
            self.push_toast(&accept);
            let mut event: Dictionary<Variant, Variant> = Dictionary::new();
            event.insert("type", &"quest".to_variant());
            event.insert(
                "id",
                &GString::from(dict_text(&sq_def, "id", "").as_str()).to_variant(),
            );
            self.last_events.push(&event.to_variant());
        } else if stage_value == 2 {
            set_field(&stage, "sq", 3i64.to_variant());
            let reward = dict_dict(&sq_def, "reward");
            let coins = dict_int(&reward, "coins", 0);
            let tonics = dict_int(&reward, "tonics", 0);
            let current_coins = to_i64(&get_field(&stage, "coins"));
            set_field(&stage, "coins", (current_coins + coins).to_variant());
            let current_tonics = to_i64(&get_field(&stage, "tonics"));
            set_field(
                &stage,
                "tonics",
                (current_tonics + tonics).min(MAX_TONICS).to_variant(),
            );
            self.push_reward(coins, tonics);
            let turn_in = dict_text(&texts, "turn_in", "Hadiah diterima.");
            self.push_toast(&turn_in);
        } else {
            let lines_by_stage = dict_dict(&sq_def, "lines_by_stage");
            let mut lines = dict_array(&lines_by_stage, sq_label(stage_value));
            if lines.is_empty() {
                let active = dict_text(&texts, "active", SIDE_QUEST_TITLE);
                lines.push(&GString::from(active.as_str()).to_variant());
            }
            let mut event: Dictionary<Variant, Variant> = Dictionary::new();
            event.insert("type", &"dialogue".to_variant());
            event.insert("id", &"dlg:path:07-pelabuhan-titik:05".to_variant());
            event.insert("speaker", &"Penjaga Mercusuar".to_variant());
            event.insert("pages", &lines.to_variant());
            event.insert("source", &"npc:07-pelabuhan-titik:05".to_variant());
            event.insert("set_flag", &"".to_variant());
            self.last_events.push(&event.to_variant());
        }
    }

    fn forest_toggle_text(&self, result: &Dictionary<Variant, Variant>) -> String {
        match text_of(&dict_get(result, "reason")).as_str() {
            "selected" => {
                let selected = dict_array(result, "selected");
                if selected.len() == 2 {
                    return "Dua arus dipilih: P lagi untuk mencoba jumlah.".to_string();
                }
                format!("Arus dipilih: {}.", self.current_name(result))
            }
            "deselected" => "Arus dilepas.".to_string(),
            "full" => "Maksimal dua arus. Lepas satu dulu.".to_string(),
            "locked" => "Kolam belum bisa diakses.".to_string(),
            _ => "Arus tidak dikenal.".to_string(),
        }
    }

    fn current_name(&self, result: &Dictionary<Variant, Variant>) -> String {
        let selected = dict_array(result, "selected");
        if selected.is_empty() {
            return "?".to_string();
        }
        let index = to_i64(&selected.get(selected.len() - 1).unwrap_or_default());
        if index >= 0 && (index as usize) < CURRENT_NAMES.len() {
            return CURRENT_NAMES[index as usize].to_string();
        }
        "arus".to_string()
    }

    fn plate_tile(&self, map_index: i64) -> Vector2i {
        let plates = plain_array(&call1(&self.defs(), "plates_on", map_index.to_variant()));
        if plates.is_empty() {
            return Vector2i::new(-1, -1);
        }
        let row = dict_of(&plates.get(0).unwrap_or_default());
        let tile = dict_array(&row, "tile");
        Vector2i::new(
            to_i64(&tile.get(0).unwrap_or_default()) as i32,
            to_i64(&tile.get(1).unwrap_or_default()) as i32,
        )
    }

    fn solid_tile(&self, map_index: i64, tile: Vector2i) -> bool {
        to_bool(&call(
            &self.defs(),
            "is_solid_tile",
            &[
                map_index.to_variant(),
                tile.x.to_variant(),
                tile.y.to_variant(),
            ],
        ))
    }

    fn center_of_player(&self) -> Vector2 {
        get_field(&self.state(), "player_pos")
            .try_to::<Vector2>()
            .unwrap_or(Vector2::ZERO)
            + Vector2::new(8.0, 8.0)
    }

    fn center_of(&self, rec: &Dictionary<Variant, Variant>) -> Vector2 {
        if rec.contains_key("center") {
            let center = dict_array(rec, "center");
            return Vector2::new(
                to_f64(&center.get(0).unwrap_or_default()) as f32,
                to_f64(&center.get(1).unwrap_or_default()) as f32,
            );
        }
        if rec.contains_key("tile") {
            let tile = dict_array(rec, "tile");
            return Vector2::new(
                to_f64(&tile.get(0).unwrap_or_default()) as f32 * 16.0 + 8.0,
                to_f64(&tile.get(1).unwrap_or_default()) as f32 * 16.0 + 8.0,
            );
        }
        if rec.contains_key("position") {
            let position = dict_array(rec, "position");
            return Vector2::new(
                to_f64(&position.get(0).unwrap_or_default()) as f32 + 8.0,
                to_f64(&position.get(1).unwrap_or_default()) as f32 + 8.0,
            );
        }
        Vector2::ZERO
    }

    fn target_dict(map_index: i64, position: Vector2, label: &str) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("map", &map_index.to_variant());
        out.insert("pos", &position.to_variant());
        out.insert("label", &GString::from(label).to_variant());
        out
    }
}

// --- Godot API ----------------------------------------------------------

#[godot_api]
impl VvStoryDirector {
    #[func]
    fn create(
        defs: Variant,
        state: Variant,
        vector_gate: Variant,
        forest_current: Variant,
        harbor_chart: Variant,
        basis_bridge: Variant,
        basis_data: Variant,
    ) -> Gd<Self> {
        Gd::from_init_fn(|base| Self {
            base,
            defs: object_of(&defs),
            state: object_of(&state),
            vector_gate: object_of(&vector_gate),
            forest_current: object_of(&forest_current),
            harbor_chart: object_of(&harbor_chart),
            basis_bridge: object_of(&basis_bridge),
            basis_data: object_of(&basis_data),
            last_events: Array::new(),
        })
    }

    /// Re-push the shared objects before a call (`_sync` in the shim).
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn set_objects(
        &mut self,
        defs: Variant,
        state: Variant,
        vector_gate: Variant,
        forest_current: Variant,
        harbor_chart: Variant,
        basis_bridge: Variant,
        basis_data: Variant,
    ) {
        self.defs = object_of(&defs);
        self.state = object_of(&state);
        self.vector_gate = object_of(&vector_gate);
        self.forest_current = object_of(&forest_current);
        self.harbor_chart = object_of(&harbor_chart);
        self.basis_bridge = object_of(&basis_bridge);
        self.basis_data = object_of(&basis_data);
    }

    /// The events produced by the last call, mirrored back to the shim.
    #[func]
    fn last_events(&self) -> Array<Variant> {
        self.last_events.clone()
    }

    /// Rebuild every puzzle model from the authoritative stage payload so a
    /// loaded save behaves exactly like the live session (no drift after
    /// reload).
    #[func]
    fn sync_from_stage(&self) {
        let stage = self.stage();

        let mut vector_data: Dictionary<Variant, Variant> = Dictionary::new();
        vector_data.insert(
            "vg",
            &(if to_bool(&get_field(&stage, "vg")) {
                1i64
            } else {
                0i64
            })
            .to_variant(),
        );
        call(&self.vector_gate(), "from_dict", &[vector_data.to_variant()]);

        let mut forest_data: Dictionary<Variant, Variant> = Dictionary::new();
        forest_data.insert("fc", &get_field(&stage, "fc"));
        call(
            &self.forest_current(),
            "from_dict",
            &[forest_data.to_variant()],
        );

        let mut harbor_data: Dictionary<Variant, Variant> = Dictionary::new();
        harbor_data.insert(
            "chart",
            &(if to_bool(&get_field(&stage, "chart")) {
                1i64
            } else {
                0i64
            })
            .to_variant(),
        );
        harbor_data.insert(
            "report",
            &(if to_bool(&get_field(&stage, "report")) {
                1i64
            } else {
                0i64
            })
            .to_variant(),
        );
        call(&self.harbor_chart(), "from_dict", &[harbor_data.to_variant()]);
        if to_bool(&call1(
            &stage,
            "is_enemy_cleared",
            GString::from(HARBOR_ENEMY_ID).to_variant(),
        )) {
            call0(&self.harbor_chart(), "mark_enemy_cleared");
        }

        let mut basis_data: Dictionary<Variant, Variant> = Dictionary::new();
        basis_data.insert(
            "basis_open",
            &(if to_bool(&get_field(&self.state(), "basis_open")) {
                1i64
            } else {
                0i64
            })
            .to_variant(),
        );
        basis_data.insert("basis_pair", &get_field(&self.state(), "basis_pair"));
        call(&self.basis_bridge(), "from_dict", &[basis_data.to_variant()]);
    }

    /// Interaction radius from formulas.json (interaction.radius).
    #[func]
    fn near_tile(&self, tile: Vector2i, radius: f64) -> bool {
        let center = self.center_of_player();
        let target = Vector2::new(
            tile.x as f32 * 16.0 + 8.0,
            tile.y as f32 * 16.0 + 8.0,
        );
        center.distance_to(target) < radius as f32
    }

    #[func]
    fn captain_tile(&self) -> Vector2i {
        let npcs = plain_array(&call1(
            &self.defs(),
            "npcs_on",
            HARBOR_MAP_INDEX.to_variant(),
        ));
        for npc in npcs.iter_shared() {
            let row = dict_of(&npc);
            if text_of(&dict_get(&row, "name")) == "Kapten Perahu" {
                let tile = dict_array(&row, "tile");
                return Vector2i::new(
                    to_i64(&tile.get(0).unwrap_or_default()) as i32,
                    to_i64(&tile.get(1).unwrap_or_default()) as i32,
                );
            }
        }
        Vector2i::new(-1, -1)
    }

    #[func]
    fn near_vector_sign(&self) -> bool {
        to_i64(&get_field(&self.state(), "map_index")) == VECTOR_MAP_INDEX
            && self.near_tile(VECTOR_SIGN_TILE, NEAR_RADIUS)
    }

    #[func]
    fn near_captain(&self) -> bool {
        to_i64(&get_field(&self.state(), "map_index")) == HARBOR_MAP_INDEX
            && self.near_tile(self.captain_tile(), NEAR_RADIUS)
    }

    /// Legacy gate parity: a flag gate uses its requires_flag; the Danau gate
    /// is opened by the crate on the plate; the Menara gate by the vector
    /// puzzle.
    #[func]
    fn gate_open(&self, gate: Dictionary<Variant, Variant>) -> bool {
        if gate.is_empty() {
            return false;
        }
        let req = dict_get(&gate, "requires_flag");
        if let Ok(req_dict) = req.try_to::<Dictionary<Variant, Variant>>() {
            let raw_name = dict_get(&req_dict, "name");
            if !raw_name.is_nil() {
                let name = text_of(&raw_name);
                if !name.is_empty() {
                    return to_bool(&call1(
                        &self.state(),
                        "has_flag_name",
                        GString::from(name.as_str()).to_variant(),
                    ));
                }
            }
        }
        match dict_int(&gate, "map", -1) {
            2 => to_bool(&call0(&self.state(), "plate_gate_open")),
            5 => to_bool(&get_field(&self.stage(), "vg")),
            _ => true,
        }
    }

    #[func]
    fn gate_open_by_id(&self, map_index: i64, gate_id: i64) -> bool {
        let gate = dict_of(&call(
            &self.defs(),
            "gate_by_id",
            &[map_index.to_variant(), gate_id.to_variant()],
        ));
        self.gate_open(gate)
    }

    // --- NPC dialogue ---------------------------------------------------

    #[func]
    fn dialogue_pages_for(&self, id: GString, source_id: GString) -> Array<Variant> {
        if to_bool(&call1(
            &self.state(),
            "was_talked",
            source_id.to_variant(),
        )) {
            let repeat = plain_array(&call1(
                &self.defs(),
                "dialogue_repeat_pages",
                id.to_variant(),
            ));
            if !repeat.is_empty() {
                return repeat;
            }
        }
        plain_array(&call1(&self.defs(), "dialogue_pages", id.to_variant()))
    }

    #[func]
    fn talk(&mut self, npc: Dictionary<Variant, Variant>) -> Array<Variant> {
        self.last_events = Array::new();
        let id = dict_text(&npc, "dialogue_id", "");
        let source = dict_text(&npc, "stable_id", "");
        if id.is_empty() {
            return self.last_events.clone();
        }
        let pages = self.dialogue_pages_for(
            GString::from(id.as_str()),
            GString::from(source.as_str()),
        );
        let mut set_flag = String::new();
        if !to_bool(&call1(
            &self.state(),
            "was_talked",
            GString::from(source.as_str()).to_variant(),
        )) {
            let doc = dict_of(&call1(
                &self.defs(),
                "dialogue_doc",
                GString::from(id.as_str()).to_variant(),
            ));
            let mut flag_name = dict_get(&doc, "set_flag_name");
            if flag_name.is_nil() {
                let sf = dict_dict(&npc, "set_flag");
                flag_name = dict_get(&sf, "name");
            }
            if !flag_name.is_nil() {
                let text = text_of(&flag_name);
                if !text.is_empty() {
                    set_flag = text;
                }
            }
        }
        let mut event: Dictionary<Variant, Variant> = Dictionary::new();
        event.insert("type", &"dialogue".to_variant());
        event.insert("id", &GString::from(id.as_str()).to_variant());
        event.insert(
            "speaker",
            &call1(
                &self.defs(),
                "dialogue_speaker",
                GString::from(id.as_str()).to_variant(),
            ),
        );
        event.insert("pages", &pages.to_variant());
        event.insert("source", &GString::from(source.as_str()).to_variant());
        event.insert("set_flag", &GString::from(set_flag.as_str()).to_variant());
        self.last_events.push(&event.to_variant());
        call1(
            &self.state(),
            "mark_talked",
            GString::from(source.as_str()).to_variant(),
        );
        self.last_events.clone()
    }

    // --- Signs ----------------------------------------------------------

    #[func]
    fn read_sign(&mut self, sign: Dictionary<Variant, Variant>) -> Array<Variant> {
        self.last_events = Array::new();
        let id = dict_text(&sign, "text_id", "");
        if id.is_empty() {
            return self.last_events.clone();
        }
        let pages = plain_array(&call1(
            &self.defs(),
            "dialogue_pages",
            GString::from(id.as_str()).to_variant(),
        ));
        if pages.is_empty() {
            return self.last_events.clone();
        }
        let clue_text = text_of(&pages.get(0).unwrap_or_default());
        if to_bool(&call(
            &self.state(),
            "add_clue",
            &[
                GString::from(id.as_str()).to_variant(),
                GString::from(clue_text.as_str()).to_variant(),
            ],
        )) {
            let mut event: Dictionary<Variant, Variant> = Dictionary::new();
            event.insert("type", &"clue".to_variant());
            event.insert("id", &GString::from(id.as_str()).to_variant());
            event.insert("text", &GString::from(clue_text.as_str()).to_variant());
            self.last_events.push(&event.to_variant());
        }
        let forest_def = dict_of(&call0(&self.defs(), "forest_current_def"));
        if id == dict_text(&forest_def, "sign_dialogue_id", "") {
            let stage = self.stage();
            let fc = to_i64(&get_field(&stage, "fc")).max(STAGE_ACTIVE);
            set_field(&stage, "fc", fc.to_variant());
            let mut data: Dictionary<Variant, Variant> = Dictionary::new();
            data.insert("fc", &fc.to_variant());
            call(&self.forest_current(), "from_dict", &[data.to_variant()]);
            self.push_toast("Patok arus: dua arus di tepi kolam menunggu dijumlahkan.");
        }
        let mut event: Dictionary<Variant, Variant> = Dictionary::new();
        event.insert("type", &"dialogue".to_variant());
        event.insert("id", &GString::from(id.as_str()).to_variant());
        event.insert(
            "speaker",
            &call1(
                &self.defs(),
                "dialogue_speaker",
                GString::from(id.as_str()).to_variant(),
            ),
        );
        event.insert("pages", &pages.to_variant());
        event.insert(
            "source",
            &GString::from(dict_text(&sign, "stable_id", "").as_str()).to_variant(),
        );
        event.insert("set_flag", &"".to_variant());
        self.last_events.push(&event.to_variant());
        self.last_events.clone()
    }

    // --- Chests ---------------------------------------------------------

    #[func]
    fn open_chest(&mut self, chest: Dictionary<Variant, Variant>) -> Array<Variant> {
        self.last_events = Array::new();
        let id = dict_text(&chest, "text_id", "");
        let doc = dict_of(&call1(
            &self.defs(),
            "dialogue_doc",
            GString::from(id.as_str()).to_variant(),
        ));
        let grant = dict_dict(&chest, "grant_flag");
        let flag_name = dict_text(&grant, "name", "");
        let stable = dict_text(&chest, "stable_id", "");
        let state = self.state();
        let mut chest_taken = dict_of(&get_field(&state, "chest_taken"));
        let taken = chest_taken.contains_key(stable.as_str())
            || (!flag_name.is_empty()
                && to_bool(&call1(
                    &state,
                    "has_flag_name",
                    GString::from(flag_name.as_str()).to_variant(),
                )));
        if taken {
            let mut pages = Array::<Variant>::new();
            let empty_text = dict_text(&doc, "empty_text", "Peti tua itu sudah kosong.");
            pages.push(&GString::from(empty_text.as_str()).to_variant());
            let mut event: Dictionary<Variant, Variant> = Dictionary::new();
            event.insert("type", &"dialogue".to_variant());
            event.insert("id", &GString::from(id.as_str()).to_variant());
            event.insert(
                "speaker",
                &call1(
                    &self.defs(),
                    "dialogue_speaker",
                    GString::from(id.as_str()).to_variant(),
                ),
            );
            event.insert("pages", &pages.to_variant());
            event.insert("source", &GString::from(stable.as_str()).to_variant());
            event.insert("set_flag", &"".to_variant());
            self.last_events.push(&event.to_variant());
            return self.last_events.clone();
        }
        chest_taken.insert(stable.as_str(), &true.to_variant());
        set_field(&state, "chest_taken", chest_taken.to_variant());
        if !flag_name.is_empty()
            && to_bool(&call1(
                &state,
                "set_flag_name",
                GString::from(flag_name.as_str()).to_variant(),
            ))
        {
            let mut event: Dictionary<Variant, Variant> = Dictionary::new();
            event.insert("type", &"flag".to_variant());
            event.insert("name", &GString::from(flag_name.as_str()).to_variant());
            event.insert(
                "bit",
                &call1(
                    &state,
                    "flag_bit",
                    GString::from(flag_name.as_str()).to_variant(),
                ),
            );
            self.last_events.push(&event.to_variant());
            let item_text = self.item_text_for_flag(GString::from(flag_name.as_str()));
            if item_text.len() > 0 {
                self.push_toast(&format!("Barang: {}", item_text));
            }
        }
        let pages = plain_array(&call1(
            &self.defs(),
            "dialogue_pages",
            GString::from(id.as_str()).to_variant(),
        ));
        let mut event: Dictionary<Variant, Variant> = Dictionary::new();
        event.insert("type", &"dialogue".to_variant());
        event.insert("id", &GString::from(id.as_str()).to_variant());
        event.insert(
            "speaker",
            &call1(
                &self.defs(),
                "dialogue_speaker",
                GString::from(id.as_str()).to_variant(),
            ),
        );
        event.insert("pages", &pages.to_variant());
        event.insert("source", &GString::from(stable.as_str()).to_variant());
        event.insert("set_flag", &"".to_variant());
        self.last_events.push(&event.to_variant());
        self.last_events.clone()
    }

    #[func]
    fn item_text_for_flag(&self, flag_name: GString) -> GString {
        let flags_doc = dict_of(&call0(&self.defs(), "flags_doc"));
        let table = dict_dict(&flags_doc, "item_text_by_flag");
        let key = flag_name.to_variant();
        if table.contains_key(&key) {
            return to_text(&table.get(&key).unwrap_or_default());
        }
        GString::from("")
    }

    // --- NPC path actions (P) -------------------------------------------

    #[func]
    fn path_action(&mut self, npc: Dictionary<Variant, Variant>) -> Array<Variant> {
        self.last_events = Array::new();
        let pa = dict_dict(&npc, "path_action");
        if pa.is_empty() {
            return self.last_events.clone();
        }
        let action = dict_text(&pa, "name", "");
        let text_id = dict_text(&pa, "text_id", "");
        let pages = plain_array(&call1(
            &self.defs(),
            "dialogue_pages",
            GString::from(text_id.as_str()).to_variant(),
        ));
        match action.as_str() {
            "Selidik" => {
                self.finish_path(&npc, pages.clone());
                let clue = if pages.is_empty() {
                    String::new()
                } else {
                    text_of(&pages.get(0).unwrap_or_default())
                };
                if to_bool(&call(
                    &self.state(),
                    "add_clue",
                    &[
                        GString::from(text_id.as_str()).to_variant(),
                        GString::from(clue.as_str()).to_variant(),
                    ],
                )) {
                    let mut event: Dictionary<Variant, Variant> = Dictionary::new();
                    event.insert("type", &"clue".to_variant());
                    event.insert("id", &GString::from(text_id.as_str()).to_variant());
                    event.insert("text", &GString::from(clue.as_str()).to_variant());
                    self.last_events.push(&event.to_variant());
                }
            }
            "Kutil" => {
                self.finish_path(&npc, pages);
                if to_bool(&call1(
                    &self.state(),
                    "set_flag_name",
                    "FLAG_KEY".to_variant(),
                )) {
                    let mut event: Dictionary<Variant, Variant> = Dictionary::new();
                    event.insert("type", &"flag".to_variant());
                    event.insert("name", &"FLAG_KEY".to_variant());
                    event.insert(
                        "bit",
                        &call1(&self.state(), "flag_bit", "FLAG_KEY".to_variant()),
                    );
                    self.last_events.push(&event.to_variant());
                    self.push_toast("Barang: Kunci Danau");
                }
            }
            "Pulihkan" | "Istirahat" => {
                let healed = self.heal_party();
                self.finish_path(&npc, pages);
                let mut event: Dictionary<Variant, Variant> = Dictionary::new();
                event.insert("type", &"heal".to_variant());
                event.insert("amount", &healed.to_variant());
                self.last_events.push(&event.to_variant());
            }
            "Coba arus" => {
                self.finish_path(&npc, pages);
                let stage_fc = to_i64(&get_field(&self.stage(), "fc"));
                if stage_fc == STAGE_LOCKED {
                    let text = self.action_text("before_reading", "Baca dulu patok arus.");
                    self.push_toast(&text);
                } else {
                    self.push_toast("P: pilih arus · P lagi: coba jumlah · maks 2 arus");
                }
            }
            "Lapor" => {
                self.finish_path(&npc, pages);
                let evidence = strings_to_array(&FOUR_EVIDENCE);
                if to_bool(&call(
                    &self.state(),
                    "all_flags",
                    &[evidence.to_variant()],
                )) {
                    if to_bool(&call1(
                        &self.state(),
                        "set_flag_name",
                        "FLAG_BLESSING".to_variant(),
                    )) {
                        let mut event: Dictionary<Variant, Variant> = Dictionary::new();
                        event.insert("type", &"flag".to_variant());
                        event.insert("name", &"FLAG_BLESSING".to_variant());
                        event.insert(
                            "bit",
                            &call1(&self.state(), "flag_bit", "FLAG_BLESSING".to_variant()),
                        );
                        self.last_events.push(&event.to_variant());
                        self.push_toast("Juru Catat membuka gerbang teluk tersegel.");
                    }
                } else {
                    self.push_toast(
                        "Catatan belum lengkap: butuh cerita kampung, kunci danau, relik reruntuhan, kenang-kenangan pasar.",
                    );
                }
            }
            "Bantu" => self.side_quest_action(),
            _ => self.finish_path(&npc, pages),
        }
        self.last_events.clone()
    }

    // --- Forest current puzzle ------------------------------------------

    #[func]
    fn toggle_forest_current(&mut self, index: i64) -> Array<Variant> {
        self.last_events = Array::new();
        let stage = self.stage();
        let fc = to_i64(&get_field(&stage, "fc"));
        if fc == STAGE_LOCKED {
            let text = self.action_text("before_reading", "Baca dulu patok arus.");
            self.push_toast(&text);
            return self.last_events.clone();
        }
        if fc >= STAGE_DONE {
            let text = self.action_text("done", "Kolam sudah tenang.");
            self.push_toast(&text);
            return self.last_events.clone();
        }
        let mut data: Dictionary<Variant, Variant> = Dictionary::new();
        data.insert("fc", &fc.to_variant());
        call(&self.forest_current(), "from_dict", &[data.to_variant()]);
        let result = dict_of(&call1(
            &self.forest_current(),
            "toggle",
            index.to_variant(),
        ));
        let text = self.forest_toggle_text(&result);
        self.push_toast(&text);
        self.last_events.clone()
    }

    #[func]
    fn try_forest_current(&mut self) -> Array<Variant> {
        self.last_events = Array::new();
        let stage = self.stage();
        let fc = to_i64(&get_field(&stage, "fc"));
        if fc != STAGE_ACTIVE {
            self.push_toast("Baca patok dulu / hadiah sudah diambil.");
            return self.last_events.clone();
        }
        let mut data: Dictionary<Variant, Variant> = Dictionary::new();
        data.insert("fc", &fc.to_variant());
        call(&self.forest_current(), "from_dict", &[data.to_variant()]);
        let result = dict_of(&call0(&self.forest_current(), "try_sum"));
        if !dict_bool(&result, "tried") {
            let message = if text_of(&dict_get(&result, "reason")) == "need_two" {
                "Pilih tepat dua arus dulu."
            } else {
                "Kolam belum aktif."
            };
            self.push_toast(message);
            return self.last_events.clone();
        }
        let forest_def = dict_of(&call0(&self.defs(), "forest_current_def"));
        let texts = dict_array(&forest_def, "try_texts");
        let index = dict_int(&result, "text_index", 2);
        if index >= 0 && (index as usize) < texts.len() {
            let text = text_of(&texts.get(index as usize).unwrap_or_default());
            self.push_toast(&text);
        }
        if dict_bool(&result, "correct") {
            set_field(&stage, "fc", STAGE_DONE.to_variant());
            let coins = to_i64(&get_field(&stage, "coins"));
            set_field(&stage, "coins", (coins + FOREST_REWARD_COINS).to_variant());
            self.push_reward(FOREST_REWARD_COINS, 0);
        }
        self.last_events.clone()
    }

    // --- Vector gate ----------------------------------------------------

    #[func]
    fn submit_vector_gate(&mut self, answer: Vector2i) -> Array<Variant> {
        self.last_events = Array::new();
        let stage = self.stage();
        if to_bool(&get_field(&stage, "vg")) {
            self.push_toast("Gerbang vektor sudah terbuka.");
            return self.last_events.clone();
        }
        let mut data: Dictionary<Variant, Variant> = Dictionary::new();
        data.insert("vg", &0i64.to_variant());
        call(&self.vector_gate(), "from_dict", &[data.to_variant()]);
        let near = self.near_vector_sign();
        let result = dict_of(&call(
            &self.vector_gate(),
            "solve",
            &[answer.to_variant(), near.to_variant()],
        ));
        if dict_bool(&result, "accepted") {
            set_field(&stage, "vg", true.to_variant());
            self.push_toast("Resultan tepat. Gerbang vektor terbuka!");
        } else {
            let text = match text_of(&dict_get(&result, "reason")).as_str() {
                "not_near" => "Tulis jawaban saat dekat papan Menara Prisma.",
                "wrong_x" => "Komponen X belum tepat.",
                "wrong_y" => "Komponen Y belum tepat.",
                "wrong_xy" => "Kedua komponen belum tepat.",
                _ => "Jawaban ditolak.",
            };
            self.push_toast(text);
        }
        self.last_events.clone()
    }

    // --- Harbor chart ---------------------------------------------------

    #[func]
    fn submit_harbor_chart(&mut self, answer: i64) -> Array<Variant> {
        self.last_events = Array::new();
        let stage = self.stage();
        if to_bool(&get_field(&stage, "chart")) {
            self.push_toast("Bagan sudah selesai.");
            return self.last_events.clone();
        }
        let mut data: Dictionary<Variant, Variant> = Dictionary::new();
        data.insert("chart", &0i64.to_variant());
        data.insert("report", &0i64.to_variant());
        call(&self.harbor_chart(), "from_dict", &[data.to_variant()]);
        if to_bool(&call1(
            &stage,
            "is_enemy_cleared",
            GString::from(HARBOR_ENEMY_ID).to_variant(),
        )) {
            call0(&self.harbor_chart(), "mark_enemy_cleared");
        }
        let near = self.near_captain();
        let result = dict_of(&call(
            &self.harbor_chart(),
            "solve_chart",
            &[answer.to_variant(), near.to_variant(), false.to_variant()],
        ));
        if dict_bool(&result, "accepted") {
            set_field(&stage, "chart", true.to_variant());
            self.push_toast("Bagan pelabuhan cocok. Kapten mengangguk.");
        } else {
            let text = match text_of(&dict_get(&result, "reason")).as_str() {
                "not_near" => "Temui Kapten Perahu dulu.",
                _ => "Hasil titik belum tepat.",
            };
            self.push_toast(text);
        }
        self.last_events.clone()
    }

    #[func]
    fn submit_harbor_report(&mut self) -> Array<Variant> {
        self.last_events = Array::new();
        let stage = self.stage();
        if to_bool(&get_field(&stage, "report")) {
            self.push_toast("Laporan sudah diserahkan.");
            return self.last_events.clone();
        }
        let mut data: Dictionary<Variant, Variant> = Dictionary::new();
        data.insert(
            "chart",
            &(if to_bool(&get_field(&stage, "chart")) {
                1i64
            } else {
                0i64
            })
            .to_variant(),
        );
        data.insert("report", &0i64.to_variant());
        call(&self.harbor_chart(), "from_dict", &[data.to_variant()]);
        if to_bool(&call1(
            &stage,
            "is_enemy_cleared",
            GString::from(HARBOR_ENEMY_ID).to_variant(),
        )) {
            call0(&self.harbor_chart(), "mark_enemy_cleared");
        }
        let near = self.near_captain();
        let result = dict_of(&call(
            &self.harbor_chart(),
            "report",
            &[near.to_variant(), false.to_variant()],
        ));
        if dict_bool(&result, "accepted") {
            set_field(&stage, "report", true.to_variant());
            let reward = dict_int(&result, "reward_coins", HARBOR_REWARD_COINS);
            let coins = to_i64(&get_field(&stage, "coins"));
            set_field(&stage, "coins", (coins + reward).to_variant());
            self.push_reward(reward, 0);
            self.push_toast("Laporan diterima: 30 koin.");
        } else if text_of(&dict_get(&result, "reason")) == "enemy_not_cleared" {
            self.push_toast("Kalahkan Arus Penjaga di pelabuhan dulu.");
        } else {
            self.push_toast("Temui Kapten Perahu untuk melapor.");
        }
        self.last_events.clone()
    }

    // --- Basis bridge (Bab 4) -------------------------------------------

    /// The authored board marker in Hutan, with the resource fallback when the
    /// region scene has no marker.
    #[func]
    fn basis_board_tile(&self) -> Vector2i {
        let defs = self.defs();
        let basis_data = self.basis_data();
        let mut point: Vector2 = get_field(&basis_data, "board_fallback")
            .try_to::<Vector2>()
            .unwrap_or(Vector2::ZERO);
        if defs.has_method("puzzle_point") {
            let authored = call(
                &defs,
                "puzzle_point",
                &[
                    get_field(&basis_data, "map_index"),
                    get_field(&basis_data, "marker_id"),
                ],
            );
            if let Ok(value) = authored.try_to::<Vector2>() {
                point = value;
            }
        }
        Vector2i::new(
            (point.x as f64 / 16.0).floor() as i32,
            (point.y as f64 / 16.0).floor() as i32,
        )
    }

    #[func]
    fn near_basis_board(&self) -> bool {
        let map_index = to_i64(&get_field(&self.basis_data(), "map_index"));
        to_i64(&get_field(&self.state(), "map_index")) == map_index
            && self.near_tile(self.basis_board_tile(), NEAR_RADIUS)
    }

    #[func]
    fn bridge_open(&self) -> bool {
        to_bool(&call0(&self.basis_bridge(), "is_open"))
    }

    /// Water tiles covered by the bridge, in pixels. Used by the controller
    /// for collision and by the view for the plank art.
    #[func]
    fn bridge_rect_px(&self) -> Rect2 {
        let rect = get_field(&self.basis_data(), "bridge_rect")
            .try_to::<Rect2i>()
            .unwrap_or_default();
        Rect2::new(
            Vector2::new(rect.position.x as f32 * 16.0, rect.position.y as f32 * 16.0),
            Vector2::new(rect.size.x as f32 * 16.0, rect.size.y as f32 * 16.0),
        )
    }

    /// True when the tile is water under the bridge and the bridge is still
    /// closed. The water itself is already solid, so only the open state
    /// changes collision.
    #[func]
    fn bridge_blocks_tile(&self, map_index: i64, tile: Vector2i) -> bool {
        let basis_data = self.basis_data();
        if map_index != to_i64(&get_field(&basis_data, "map_index"))
            || to_bool(&call0(&self.basis_bridge(), "is_open"))
        {
            return false;
        }
        get_field(&basis_data, "bridge_rect")
            .try_to::<Rect2i>()
            .map(|rect| rect.contains_point(tile))
            .unwrap_or(false)
    }

    /// True when the finished bridge turns that water tile into a walkable
    /// plank.
    #[func]
    fn bridge_walkable_tile(&self, map_index: i64, tile: Vector2i) -> bool {
        let basis_data = self.basis_data();
        if map_index != to_i64(&get_field(&basis_data, "map_index"))
            || !to_bool(&call0(&self.basis_bridge(), "is_open"))
        {
            return false;
        }
        get_field(&basis_data, "bridge_rect")
            .try_to::<Rect2i>()
            .map(|rect| rect.contains_point(tile))
            .unwrap_or(false)
    }

    /// Drop the selected columns when the player deselects one in the panel.
    #[func]
    fn clear_basis_pair(&self) {
        let basis_bridge = self.basis_bridge();
        call0(&basis_bridge, "clear_pair");
        set_field(
            &self.state(),
            "basis_pair",
            call0(&basis_bridge, "pair_indices"),
        );
    }

    #[func]
    fn select_basis_pair(&mut self, first: i64, second: i64) -> Array<Variant> {
        self.last_events = Array::new();
        let basis_bridge = self.basis_bridge();
        if to_bool(&call0(&basis_bridge, "is_open")) {
            self.push_toast("Jembatan vektor sudah terbuka.");
            return self.last_events.clone();
        }
        let result = dict_of(&call(
            &basis_bridge,
            "select_pair",
            &[first.to_variant(), second.to_variant()],
        ));
        set_field(
            &self.state(),
            "basis_pair",
            call0(&basis_bridge, "pair_indices"),
        );
        match text_of(&dict_get(&result, "reason")).as_str() {
            "ok" => {
                let determinant = dict_float(&result, "determinant", 0.0);
                let text = format!(
                    "{} dan {} membentuk basis: det = {:.0}. Tentukan koordinat target.",
                    basis_letter(first),
                    basis_letter(second),
                    determinant,
                );
                self.push_toast(&text);
            }
            "dependent" => {
                let text = format!(
                    "{} dan {} sejajar, determinan 0: pasangan ini tidak membentuk basis.",
                    basis_letter(first),
                    basis_letter(second),
                );
                self.push_toast(&text);
            }
            "same_vector" => self.push_toast("Pilih dua vektor yang berbeda."),
            _ => self.push_toast("Pasangan vektor tidak dikenal."),
        }
        self.last_events.clone()
    }

    /// Submit c = (c1, c2) for B c = t. Only accepted next to the board,
    /// exactly like the other field puzzles.
    #[func]
    fn submit_basis_coordinates(&mut self, coordinates: Vector2) -> Array<Variant> {
        self.last_events = Array::new();
        let basis_bridge = self.basis_bridge();
        if to_bool(&call0(&basis_bridge, "is_open")) {
            self.push_toast("Jembatan vektor sudah terbuka.");
            return self.last_events.clone();
        }
        let near = self.near_basis_board();
        let result = dict_of(&call(
            &basis_bridge,
            "submit_coordinates",
            &[coordinates.to_variant(), near.to_variant()],
        ));
        if dict_bool(&result, "accepted") {
            let state = self.state();
            set_field(&state, "basis_open", true.to_variant());
            set_field(
                &state,
                "basis_pair",
                Array::<Variant>::new().to_variant(),
            );
            let reward = to_i64(&get_field(&self.basis_data(), "reward_coins"));
            let stage = self.stage();
            let coins = to_i64(&get_field(&stage, "coins"));
            set_field(&stage, "coins", (coins + reward).to_variant());
            self.push_reward(reward, 0);
            self.push_toast("Koordinat tepat. Jembatan vektor terbuka!");
            return self.last_events.clone();
        }
        let text = match text_of(&dict_get(&result, "reason")).as_str() {
            "not_near" => "Tulis jawaban saat dekat papan jembatan.",
            "no_pair" => "Pilih dulu dua vektor basis.",
            "dependent_basis" => "Pasangan itu dependen: pilih basis lain.",
            "wrong_first" => "Koordinat pertama belum tepat.",
            "wrong_second" => "Koordinat kedua belum tepat.",
            "wrong_both" => "Koordinat belum tepat.",
            _ => "Jawaban ditolak.",
        };
        self.push_toast(text);
        self.last_events.clone()
    }

    // --- Weather (Bab 5) ------------------------------------------------

    #[func]
    fn weather_label(&self) -> GString {
        weather_label(to_i64(&get_field(&self.state(), "weather_index")))
    }

    #[func]
    fn weather_tint(&self) -> Color {
        weather_tint(to_i64(&get_field(&self.state(), "weather_index")))
    }

    #[func]
    fn weather_odds(&self) -> Array<Variant> {
        weather_next_odds(to_i64(&get_field(&self.state(), "weather_index")))
    }

    /// One Markov step for the weather. `roll` keeps the call deterministic in
    /// tests; the live field passes randf().
    #[func]
    fn advance_weather(&self, roll: f64) -> i64 {
        let state = self.state();
        let next = weather_next_index(to_i64(&get_field(&state, "weather_index")), roll);
        set_field(&state, "weather_index", next.to_variant());
        let turn = to_i64(&get_field(&state, "weather_turn"));
        set_field(&state, "weather_turn", (turn + 1).to_variant());
        next
    }

    // --- Encounters / boss ----------------------------------------------

    #[func]
    fn enemy_spawn_allowed(&self, enemy: Dictionary<Variant, Variant>) -> bool {
        if to_bool(&call1(
            &self.state(),
            "enemy_cleared",
            GString::from(dict_text(&enemy, "stable_id", "").as_str()).to_variant(),
        )) {
            return false;
        }
        match dict_text(&enemy, "spawn_gate", "").as_str() {
            "harbor_chart" => to_bool(&get_field(&self.stage(), "chart")),
            "side_quest_active" => to_i64(&get_field(&self.stage(), "sq")) == 1,
            _ => true,
        }
    }

    #[func]
    fn trainer_spawn_allowed(&self, trainer: Dictionary<Variant, Variant>) -> bool {
        !to_bool(&call1(
            &self.state(),
            "trainer_cleared",
            GString::from(dict_text(&trainer, "stable_id", "").as_str()).to_variant(),
        ))
    }

    #[func]
    fn is_boss(&self, enemy: Dictionary<Variant, Variant>) -> bool {
        dict_text(&enemy, "stable_id", "") == BOSS_ID
    }

    #[func]
    fn on_enemy_defeated(&mut self, enemy: Dictionary<Variant, Variant>) -> Array<Variant> {
        self.last_events = Array::new();
        let id = dict_text(&enemy, "stable_id", "");
        call1(
            &self.state(),
            "mark_enemy_cleared",
            GString::from(id.as_str()).to_variant(),
        );
        if self.is_boss(enemy) {
            set_field(&self.stage(), "sq", 2i64.to_variant());
            self.push_toast("Gema Karang tenang. Kembali ke Penjaga Mercusuar.");
        }
        self.last_events.clone()
    }

    // --- Crates ---------------------------------------------------------

    #[func]
    fn crate_on_plate(&self) -> bool {
        to_bool(&call0(&self.state(), "plate_gate_open"))
    }

    /// Corner rule: a push is refused when it corners the crate (blocked on a
    /// horizontal and a vertical side) unless the landing tile is the plate.
    #[func]
    fn crate_push(&self, dir: Vector2i, solid: Callable) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        let state = self.state();
        let crate_tile = call1(&state, "crate_tile", 2i64.to_variant())
            .try_to::<Vector2i>()
            .unwrap_or(Vector2i::new(-1, -1));
        if crate_tile.x < 0 {
            out.insert("moved", &false.to_variant());
            out.insert("reason", &"no_crate".to_variant());
            return out;
        }
        let target = crate_tile + dir;
        if callable_bool(&solid, target) {
            out.insert("moved", &false.to_variant());
            out.insert("reason", &"blocked".to_variant());
            return out;
        }
        let blocked_x = callable_bool(&solid, Vector2i::new(target.x + 1, target.y))
            || callable_bool(&solid, Vector2i::new(target.x - 1, target.y));
        let blocked_y = callable_bool(&solid, Vector2i::new(target.x, target.y + 1))
            || callable_bool(&solid, Vector2i::new(target.x, target.y - 1));
        let plate = self.plate_tile(2);
        if blocked_x && blocked_y && target != plate {
            out.insert("moved", &false.to_variant());
            out.insert("reason", &"corner".to_variant());
            return out;
        }
        call(
            &state,
            "set_crate_tile",
            &[2i64.to_variant(), target.to_variant()],
        );
        out.insert("moved", &true.to_variant());
        out.insert("tile", &target.to_variant());
        out.insert("on_plate", &(target == plate).to_variant());
        out
    }

    #[func]
    fn sanitize_crates(&self, map_index: i64) {
        let state = self.state();
        let crate_tile = call1(&state, "crate_tile", map_index.to_variant())
            .try_to::<Vector2i>()
            .unwrap_or(Vector2i::new(-1, -1));
        if crate_tile.x < 0 {
            return;
        }
        let plate = self.plate_tile(map_index);
        if crate_tile == plate {
            return;
        }
        let blocked_x = self.solid_tile(map_index, crate_tile + Vector2i::new(1, 0))
            || self.solid_tile(map_index, crate_tile + Vector2i::new(-1, 0));
        let blocked_y = self.solid_tile(map_index, crate_tile + Vector2i::new(0, 1))
            || self.solid_tile(map_index, crate_tile + Vector2i::new(0, -1));
        if blocked_x && blocked_y {
            let crates = plain_array(&call1(&self.defs(), "crates_on", map_index.to_variant()));
            if !crates.is_empty() {
                let row = dict_of(&crates.get(0).unwrap_or_default());
                let tile = dict_array(&row, "tile");
                let target = Vector2i::new(
                    to_i64(&tile.get(0).unwrap_or_default()) as i32,
                    to_i64(&tile.get(1).unwrap_or_default()) as i32,
                );
                call(
                    &state,
                    "set_crate_tile",
                    &[map_index.to_variant(), target.to_variant()],
                );
            }
        }
    }

    // --- Objective / journal -------------------------------------------

    #[func]
    fn objective_text(&self) -> GString {
        to_text(&call1(
            &self.defs(),
            "main_quest_text",
            get_field(&self.state(), "flags"),
        ))
    }

    #[func]
    fn side_quest_objective(&self) -> GString {
        let sq_def = dict_of(&call0(&self.defs(), "side_quest_def"));
        let by_stage = dict_dict(&sq_def, "objective_by_stage");
        let stage = to_i64(&get_field(&self.stage(), "sq"));
        to_text(&dict_get(&by_stage, sq_label(stage)))
    }

    #[func]
    fn side_quest_state_name(&self) -> GString {
        GString::from(sq_label(to_i64(&get_field(&self.stage(), "sq"))))
    }

    #[func]
    fn boss_active(&self) -> bool {
        to_i64(&get_field(&self.stage(), "sq")) == 1
    }

    #[func]
    fn ending_reached(&self) -> bool {
        to_bool(&call1(
            &self.state(),
            "has_flag_name",
            "FLAG_ENDING".to_variant(),
        ))
    }

    #[func]
    fn objective_target(&self) -> Dictionary<Variant, Variant> {
        let state = self.state();
        let defs = self.defs();
        if !to_bool(&call1(&state, "has_flag_name", "FLAG_QUEST".to_variant())) {
            for npc in plain_array(&call1(&defs, "npcs_on", 0i64.to_variant())).iter_shared() {
                let row = dict_of(&npc);
                if text_of(&dict_get(&row, "name")).contains("Kakek") {
                    return Self::target_dict(0, self.center_of(&row), "Kakek Vektor");
                }
            }
        }
        if !to_bool(&call1(&state, "has_flag_name", "FLAG_KEY".to_variant())) {
            for chest in plain_array(&call1(&defs, "chests_on", 1i64.to_variant())).iter_shared() {
                let row = dict_of(&chest);
                return Self::target_dict(1, self.center_of(&row), "Peti tua");
            }
        }
        if !to_bool(&call1(&state, "has_flag_name", "FLAG_ENDING".to_variant())) {
            for npc in plain_array(&call1(&defs, "npcs_on", 3i64.to_variant())).iter_shared() {
                let row = dict_of(&npc);
                if text_of(&dict_get(&row, "name")).contains("Kristal") {
                    return Self::target_dict(3, self.center_of(&row), "Penjaga Kristal");
                }
            }
        }
        if to_i64(&get_field(&stage_of(&state), "sq")) == 1 {
            for enemy in plain_array(&call1(&defs, "enemies_on", 7i64.to_variant())).iter_shared() {
                let row = dict_of(&enemy);
                if self.is_boss(row.clone()) {
                    return Self::target_dict(7, self.center_of(&row), "Gema Karang");
                }
            }
        }
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("map", &get_field(&state, "map_index"));
        out.insert("pos", &self.center_of_player().to_variant());
        out.insert("label", &"".to_variant());
        out
    }
}

// --- Callable helper ----------------------------------------------------

fn callable_bool(solid: &Callable, tile: Vector2i) -> bool {
    let mut args = Array::<Variant>::new();
    args.push(&(tile.x as f64 * 16.0 + 8.0).to_variant());
    args.push(&(tile.y as f64 * 16.0 + 8.0).to_variant());
    to_bool(&solid.callv(&args.upcast_any_array()))
}

fn stage_of(state: &Gd<Object>) -> Gd<Object> {
    state
        .get("stage")
        .try_to::<Gd<Object>>()
        .expect("VvStoryDirector: state.stage tidak tersedia")
}

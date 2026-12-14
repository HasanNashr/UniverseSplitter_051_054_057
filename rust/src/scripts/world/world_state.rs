use godot::prelude::*;

/// Port of `scripts/world/world_state.gd`: mutable world state for the eight
/// Vector Valley regions.
///
/// The script keeps the live fields (catalog/stage/party objects, map,
/// position, chests, clues...) and the property views over `RpgStageState`.
/// This helper owns the pure bookkeeping rules: flag masks, clue/talk/visit
/// marks, the idempotent battle-log append, chest sync from grant flags and
/// the save dictionary projection.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvWorldState {
    base: Base<RefCounted>,
}

fn dict_of(value: Variant) -> Dictionary<Variant, Variant> {
    value
        .try_to::<Dictionary<Variant, Variant>>()
        .unwrap_or_default()
}

fn plain_array(value: Variant) -> Array<Variant> {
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

fn to_int(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    if let Ok(flag) = value.try_to::<bool>() {
        return i64::from(flag);
    }
    if let Ok(text) = value.try_to::<GString>() {
        return text.to_string().trim().parse::<i64>().unwrap_or(0);
    }
    0
}

fn to_float(value: &Variant) -> f64 {
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value;
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value as f64;
    }
    if let Ok(text) = value.try_to::<GString>() {
        return text.to_string().trim().parse::<f64>().unwrap_or(0.0);
    }
    0.0
}

fn to_text(value: &Variant) -> String {
    if let Ok(text) = value.try_to::<GString>() {
        return text.to_string();
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value.to_string();
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return format!("{}", float_value);
    }
    if let Ok(flag) = value.try_to::<bool>() {
        return flag.to_string();
    }
    String::new()
}

#[godot_api]
impl VvWorldState {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self { base })
    }

    #[func]
    fn has_flag(flags: i64, bit: i64) -> bool {
        bit != 0 && (flags & bit) != 0
    }

    /// OR-merge one flag bit. Returns {"changed", "flags"} - the shim writes
    /// the new mask back to the stage.
    #[func]
    fn set_flag(flags: i64, bit: i64) -> Dictionary<Variant, Variant> {
        let changed = bit != 0 && (flags & bit) == 0;
        let mut out = Dictionary::new();
        out.insert("changed", &changed.to_variant());
        out.insert("flags", &(if changed { flags | bit } else { flags }).to_variant());
        out
    }

    /// Adds one clue when the id is new and not empty (mutates the dictionary).
    #[func]
    fn add_clue(
        mut clues: Dictionary<Variant, Variant>,
        id: GString,
        text: GString,
    ) -> bool {
        if id.is_empty() || clues.contains_key(id.to_string().as_str()) {
            return false;
        }
        clues.insert(id.to_string().as_str(), &text.to_variant());
        true
    }

    #[func]
    fn mark_talked(mut talked: Dictionary<Variant, Variant>, id: GString) {
        if !id.is_empty() {
            talked.insert(id.to_string().as_str(), &true.to_variant());
        }
    }

    #[func]
    fn was_talked(talked: Dictionary<Variant, Variant>, id: GString) -> bool {
        talked.contains_key(id.to_string().as_str())
    }

    #[func]
    fn mark_visited(mut visited: Dictionary<Variant, Variant>, index: i64) {
        visited.insert(&index.to_variant(), &true.to_variant());
    }

    /// Append one battle stance record under a unique key. Returns false when
    /// the key already exists, so retrying the same save is idempotent.
    #[func]
    fn record_battle_entry(
        mut battle_log: Dictionary<Variant, Variant>,
        key: GString,
        row: Dictionary<Variant, Variant>,
    ) -> bool {
        if key.is_empty() || battle_log.contains_key(key.to_string().as_str()) {
            return false;
        }
        battle_log.insert(key.to_string().as_str(), &row.duplicate_deep().to_variant());
        true
    }

    #[func]
    fn battle_log_size(battle_log: Dictionary<Variant, Variant>) -> i64 {
        battle_log.len() as i64
    }

    /// Stage fields are authoritative for chests: a chest whose grant flag is
    /// set cannot be reopened after a reload. Mutates `chest_taken`.
    #[func]
    fn sync_chests_from_flags(
        mut chest_taken: Dictionary<Variant, Variant>,
        sources: Array<Variant>,
        flags: i64,
    ) {
        for source in sources.iter_shared() {
            let source = dict_of(source);
            let bit = source
                .get("flag_bit")
                .map(|value| to_int(&value))
                .unwrap_or(0);
            if Self::has_flag(flags, bit) {
                let chest = source
                    .get("chest")
                    .map(|value| to_text(&value))
                    .unwrap_or_default();
                chest_taken.insert(chest.as_str(), &true.to_variant());
            }
        }
    }

    /// Save projection: the exact key order and value shapes of `to_dict()`.
    /// `values` carries the live fields (player_pos/facing as Vector2,
    /// stage/party already projected by their own GDScript classes).
    #[func]
    fn to_dict(values: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        let map_index = values
            .get("map_index")
            .map(|value| to_int(&value))
            .unwrap_or(0);
        let player_pos = values
            .get("player_pos")
            .and_then(|value| value.try_to::<Vector2>().ok())
            .unwrap_or(Vector2::ZERO);
        let facing = values
            .get("facing")
            .and_then(|value| value.try_to::<Vector2>().ok())
            .unwrap_or(Vector2::DOWN);
        let stamina = values
            .get("stamina")
            .map(|value| to_float(&value))
            .unwrap_or(0.0);
        let stage_data = values.get("stage").map(dict_of).unwrap_or_default();
        let party_data = values.get("party").map(dict_of).unwrap_or_default();
        let chest_taken = values.get("chest_taken").map(dict_of).unwrap_or_default();
        let visited = values.get("visited").map(dict_of).unwrap_or_default();
        let clues = values.get("clues").map(dict_of).unwrap_or_default();
        let talked = values.get("talked").map(dict_of).unwrap_or_default();
        let portal_uses = values
            .get("portal_uses")
            .map(|value| to_int(&value))
            .unwrap_or(0);
        let ticks = values
            .get("ticks")
            .map(|value| to_int(&value))
            .unwrap_or(0);
        let basis_open = values
            .get("basis_open")
            .and_then(|value| value.try_to::<bool>().ok())
            .unwrap_or(false);
        let basis_pair = values
            .get("basis_pair")
            .map(plain_array)
            .unwrap_or_default();
        let weather_index = values
            .get("weather_index")
            .map(|value| to_int(&value))
            .unwrap_or(0);
        let weather_turn = values
            .get("weather_turn")
            .map(|value| to_int(&value))
            .unwrap_or(0);
        let battle_log = values.get("battle_log").map(dict_of).unwrap_or_default();

        let mut out = Dictionary::new();
        out.insert("map_index", &map_index.to_variant());
        out.insert("player_x", &(player_pos.x as f64).to_variant());
        out.insert("player_y", &(player_pos.y as f64).to_variant());
        out.insert("facing_x", &(facing.x as f64).to_variant());
        out.insert("facing_y", &(facing.y as f64).to_variant());
        out.insert("stamina", &stamina.to_variant());
        out.insert("stage", &stage_data.to_variant());
        out.insert("party", &party_data.to_variant());
        out.insert("chest_taken", &chest_taken.keys_array().to_variant());
        out.insert("visited", &visited.keys_array().to_variant());
        out.insert("clues", &clues.duplicate_shallow().to_variant());
        out.insert("talked", &talked.keys_array().to_variant());
        out.insert("portal_uses", &portal_uses.to_variant());
        out.insert("ticks", &ticks.to_variant());
        out.insert("basis_open", &basis_open.to_variant());
        out.insert("basis_pair", &basis_pair.duplicate_shallow().to_variant());
        out.insert("weather_index", &weather_index.to_variant());
        out.insert("weather_turn", &weather_turn.to_variant());
        out.insert("battle_log", &battle_log.duplicate_deep().to_variant());
        out
    }
}

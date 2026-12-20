use godot::classes::RandomNumberGenerator;
use godot::prelude::*;
use std::sync::atomic::{AtomicI64, Ordering};

use crate::core::combat::battle_rules::VvBattleRules;
use crate::core::combat::combat_types::VvCombatTypes;

/// Deterministic battle state machine, ported from `GameEngine::update_battle`
/// and its helpers in `game_wasm/src/lib.rs`.
///
/// Pure: no Node, no clock, no input device. Callers feed one input bitmask per
/// tick (`step(mask)`) exactly like the legacy engine's `set_input()` +
/// `update()` pair, and read `snapshot()` which mirrors `get_battle_ui()`.
/// Presentation consumes `events` and never mutates this object directly.
///
/// The public GDScript fields stay on battle_state.gd (and its inner
/// `AllyState` class); the shim pushes them in with `sync()` before every call
/// and mirrors `state_fields()` back afterwards. TUNING is the shared
/// GameTuning resource, passed in so the .tres stays the single source of
/// truth. `data` is the CombatData object, driven through dynamic calls.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBattleState {
    base: Base<RefCounted>,
    data: Option<Gd<Object>>,
    tuning: Option<Gd<Object>>,

    // --- Party ---
    allies: Vec<Ally>,
    talisman: i64,
    equipment: Array<Variant>,
    secondary_jobs: Array<Variant>,
    job_progress: Array<Variant>,
    job_learned: Array<Variant>,

    // --- Enemy / battle fields (same names as the Rust `Battle` struct) ---
    enemy_hp: i64,
    enemy_max: i64,
    enemy_atk: i64,
    enemy_speed: f64,
    kind: i64,
    foe_type: GString,
    foe_index: i64,
    phase: i64,
    timer: i64,
    menu: i64,
    boost: i64,
    boost_fx: i64,
    ap: i64,
    bp: i64,
    order: Array<Variant>,
    turn: i64,
    target: i64,
    reaction: i64,
    break_gauge: i64,
    weak: i64,
    revealed: i64,
    next_target: i64,
    break_recovery: bool,
    phase_two: bool,
    heal_target: i64,
    effect: i64,
    strike_status: i64,
    burn: i64,
    poison: i64,
    strike_damage: i64,
    strike_vector_pressure: i64,
    strike_timing: Option<bool>,
    remove_enemy: bool,
    message: GString,

    // --- Session outcome ---
    active: bool,
    ended: bool,
    outcome: GString,
    reward_pending: Dictionary<Variant, Variant>,
    reward_taken: bool,
    encounter_id: GString,

    // --- Bab 5 - Markov stance chain ---
    markov_enabled: bool,
    stance: i64,
    stance_vector: Vector2,
    stance_history: Array<Variant>,
    stance_rng: Option<Gd<RandomNumberGenerator>>,

    // --- Edge detection, mirroring GameEngine::prev_* booleans ---
    prev_a: bool,
    prev_b: bool,
    prev_p: bool,
    prev_left: bool,
    prev_right: bool,
    prev_up: bool,
    prev_down: bool,

    // --- Presentation events produced by the last step()/setup call ---
    events: Array<Variant>,

    timing_assist_enabled: bool,
}

const NO_JOB: i64 = 255;
const ENEMY: i64 = -1;

// CombatTypes.Phase ordinals.
const PHASE_INTRO: i64 = 0;
const PHASE_MENU: i64 = 1;
const PHASE_PLAYER_PREP: i64 = 2;
const PHASE_PLAYER_ANIM: i64 = 3;
const PHASE_ENEMY_WINDUP: i64 = 4;
const PHASE_ENEMY_ANIM: i64 = 5;
const PHASE_BROKEN: i64 = 6;
const PHASE_WON: i64 = 7;
const PHASE_LOST: i64 = 8;

// CombatTypes.Reaction ordinals.
const REACTION_PENDING: i64 = 0;
const REACTION_MISS: i64 = 1;
const REACTION_DODGE: i64 = 2;
const REACTION_PARRY: i64 = 3;

// CombatTypes.SkillKind ordinals.
const SKILL_ATTACK: i64 = 0;
const SKILL_HEAVY: i64 = 1;
const SKILL_HEAL: i64 = 2;
const SKILL_GUARD: i64 = 3;

// CombatTypes.Status ordinals.
const STATUS_NONE: i64 = 0;
const STATUS_BURN: i64 = 1;
const STATUS_POISON: i64 = 2;

// CombatTypes.BTN_* bits.
const BTN_UP: i64 = 1;
const BTN_DOWN: i64 = 2;
const BTN_LEFT: i64 = 4;
const BTN_RIGHT: i64 = 8;
const BTN_A: i64 = 16;
const BTN_B: i64 = 32;
const BTN_P: i64 = 64;

// MarkovChain stance vocabulary (kept in markov_chain.gd).
const STANCE_ATTACK: i64 = 0;
const STANCE_DEFEND: i64 = 1;

/// `BattleState._battle_serial` static counter.
static BATTLE_SERIAL: AtomicI64 = AtomicI64::new(0);

/// Mirror of the inner `AllyState` class: plain data owned here, mirrored to
/// and from the GDScript objects by the shim.
struct Ally {
    index: i64,
    name: GString,
    role: GString,
    variant: i64,
    hp: i64,
    max_hp: i64,
    atk: i64,
    def: i64,
    speed: f64,
    guarding: bool,
    downed: bool,
}

impl Default for Ally {
    fn default() -> Self {
        Self {
            index: 0,
            name: GString::new(),
            role: GString::new(),
            variant: 0,
            hp: 1,
            max_hp: 1,
            atk: 0,
            def: 0,
            speed: 0.0,
            guarding: false,
            downed: false,
        }
    }
}

// ---------------------------------------------------------------------------
// Variant helpers (same conventions as the other combat ports).
// ---------------------------------------------------------------------------

/// GDScript `int(value)`: ints first, then floats, bools and numeric text.
fn to_i64(value: &Variant) -> i64 {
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

/// GDScript `float(value)`: floats first, then ints.
fn to_f64(value: &Variant) -> f64 {
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value;
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value as f64;
    }
    0.0
}

fn to_bool(value: &Variant) -> bool {
    value.try_to::<bool>().unwrap_or(false)
}

fn to_gstring(value: &Variant) -> GString {
    if let Ok(text) = value.try_to::<GString>() {
        return text;
    }
    value.stringify()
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

fn as_dict(value: &Variant) -> Dictionary<Variant, Variant> {
    value
        .try_to::<Dictionary<Variant, Variant>>()
        .unwrap_or_default()
}

/// Copy of a Variant array so callers never alias Rust-side storage.
fn copy_array(source: &Array<Variant>) -> Array<Variant> {
    let mut out = Array::<Variant>::new();
    for entry in source.iter_shared() {
        out.push(&entry);
    }
    out
}

fn new_event(kind: &str) -> Dictionary<Variant, Variant> {
    let mut event: Dictionary<Variant, Variant> = Dictionary::new();
    event.insert("type", &kind.to_variant());
    event
}

fn ally_from_dict(entry: &Dictionary<Variant, Variant>) -> Ally {
    Ally {
        index: entry.get("index").map(|value| to_i64(&value)).unwrap_or(0),
        name: entry.get("name").map(|value| to_gstring(&value)).unwrap_or_default(),
        role: entry.get("role").map(|value| to_gstring(&value)).unwrap_or_default(),
        variant: entry.get("variant").map(|value| to_i64(&value)).unwrap_or(0),
        hp: entry.get("hp").map(|value| to_i64(&value)).unwrap_or(1),
        max_hp: entry.get("max_hp").map(|value| to_i64(&value)).unwrap_or(1),
        atk: entry.get("atk").map(|value| to_i64(&value)).unwrap_or(0),
        def: entry.get("def").map(|value| to_i64(&value)).unwrap_or(0),
        speed: entry.get("speed").map(|value| to_f64(&value)).unwrap_or(0.0),
        guarding: entry.get("guarding").map(|value| to_bool(&value)).unwrap_or(false),
        downed: entry.get("downed").map(|value| to_bool(&value)).unwrap_or(false),
    }
}

fn ally_to_dict(ally: &Ally) -> Dictionary<Variant, Variant> {
    let mut out: Dictionary<Variant, Variant> = Dictionary::new();
    out.insert("index", &ally.index.to_variant());
    out.insert("name", &ally.name.to_variant());
    out.insert("role", &ally.role.to_variant());
    out.insert("variant", &ally.variant.to_variant());
    out.insert("hp", &ally.hp.to_variant());
    out.insert("max_hp", &ally.max_hp.to_variant());
    out.insert("atk", &ally.atk.to_variant());
    out.insert("def", &ally.def.to_variant());
    out.insert("speed", &ally.speed.to_variant());
    out.insert("guarding", &ally.guarding.to_variant());
    out.insert("downed", &ally.downed.to_variant());
    out
}

fn allies_from_variant(value: &Variant) -> Vec<Ally> {
    let rows = plain_array(value);
    rows.iter_shared()
        .map(|row| ally_from_dict(&as_dict(&row)))
        .collect()
}

fn allies_to_array(allies: &[Ally]) -> Array<Variant> {
    let mut out = Array::<Variant>::new();
    for ally in allies {
        out.push(&ally_to_dict(ally).to_variant());
    }
    out
}

fn job_property(jobs: &Array<Variant>, index: i64, property: &str) -> Variant {
    if index < 0 || index as usize >= jobs.len() {
        return Variant::nil();
    }
    // CombatData exposes typed JobDef objects to BattleState.
    jobs.get(index as usize)
        .and_then(|job| job.try_to::<Gd<Object>>().ok())
        .map(|job| job.get(property))
        .unwrap_or_default()
}

fn progress_at(progress: &Array<Variant>, index: i64) -> i64 {
    if index < 0 || index as usize >= progress.len() {
        return 0;
    }
    progress
        .get(index as usize)
        .map(|value| to_i64(&value))
        .unwrap_or(0)
}

// MarkovChain.ATTACK_DEFEND = [[0.8, 0.3], [0.2, 0.7]] (column-stochastic).
fn advance_stance(x: Vector2) -> Vector2 {
    let x0 = x.x as f64;
    let x1 = x.y as f64;
    Vector2::new((0.8 * x0 + 0.3 * x1) as f32, (0.2 * x0 + 0.7 * x1) as f32)
}

/// Inverse-CDF sampling, same as MarkovChain.sample.
fn sample_stance(probabilities: [f64; 2], roll: f64) -> i64 {
    let mut total = 0.0;
    let clamped = roll.clamp(0.0, 0.999999);
    for (index, probability) in probabilities.iter().enumerate() {
        total += *probability;
        if clamped < total {
            return index as i64;
        }
    }
    (probabilities.len() as i64 - 1).max(0)
}

fn stance_name(stance: i64) -> GString {
    match stance.clamp(0, 1) {
        0 => "Serang".into(),
        _ => "Bertahan".into(),
    }
}

// ---------------------------------------------------------------------------
// Godot-facing API
// ---------------------------------------------------------------------------

#[godot_api]
impl VvBattleState {
    #[func]
    fn create(data: Variant, tuning: Variant) -> Gd<Self> {
        let data_object = data.try_to::<Gd<Object>>().ok();
        let tuning_object = tuning.try_to::<Gd<Object>>().ok();
        let rng = RandomNumberGenerator::new_gd();
        let mut instance = Gd::from_init_fn(|base| Self {
            base,
            data: data_object,
            tuning: tuning_object,
            allies: Vec::new(),
            talisman: 0,
            equipment: Array::new(),
            secondary_jobs: Array::new(),
            job_progress: Array::new(),
            job_learned: Array::new(),
            enemy_hp: 0,
            enemy_max: 0,
            enemy_atk: 0,
            enemy_speed: 0.0,
            kind: 0,
            foe_type: GString::new(),
            foe_index: 0,
            phase: PHASE_INTRO,
            timer: 0,
            menu: 0,
            boost: 0,
            boost_fx: 0,
            ap: 0,
            bp: 0,
            order: Array::new(),
            turn: 0,
            target: 0,
            reaction: REACTION_PENDING,
            break_gauge: 0,
            weak: 0,
            revealed: 0,
            next_target: 0,
            break_recovery: false,
            phase_two: false,
            heal_target: 0,
            effect: SKILL_ATTACK,
            strike_status: STATUS_NONE,
            burn: 0,
            poison: 0,
            strike_damage: 0,
            strike_vector_pressure: 0,
            strike_timing: None,
            remove_enemy: false,
            message: GString::new(),
            active: true,
            ended: false,
            outcome: GString::new(),
            reward_pending: Dictionary::new(),
            reward_taken: false,
            encounter_id: GString::new(),
            markov_enabled: false,
            stance: STANCE_ATTACK,
            stance_vector: Vector2::new(1.0, 0.0),
            stance_history: Array::new(),
            stance_rng: Some(rng),
            prev_a: false,
            prev_b: false,
            prev_p: false,
            prev_left: false,
            prev_right: false,
            prev_up: false,
            prev_down: false,
            events: Array::new(),
            timing_assist_enabled: false,
        });
        instance.bind_mut().reset_allies_full();
        instance
    }

    /// Push the GDScript-side fields before every call: tests, the world
    /// controller and the battle scene write them directly.
    #[func]
    fn sync(&mut self, fields: Dictionary<Variant, Variant>) {
        if let Some(value) = fields.get("data") {
            self.data = value.try_to::<Gd<Object>>().ok();
        }
        if let Some(value) = fields.get("allies") {
            self.allies = allies_from_variant(&value);
        }
        if let Some(value) = fields.get("talisman") {
            self.talisman = to_i64(&value);
        }
        if let Some(value) = fields.get("equipment") {
            self.equipment = plain_array(&value);
        }
        if let Some(value) = fields.get("secondary_jobs") {
            self.secondary_jobs = plain_array(&value);
        }
        if let Some(value) = fields.get("job_progress") {
            self.job_progress = plain_array(&value);
        }
        if let Some(value) = fields.get("job_learned") {
            self.job_learned = plain_array(&value);
        }
        if let Some(value) = fields.get("enemy_hp") {
            self.enemy_hp = to_i64(&value);
        }
        if let Some(value) = fields.get("enemy_max") {
            self.enemy_max = to_i64(&value);
        }
        if let Some(value) = fields.get("enemy_atk") {
            self.enemy_atk = to_i64(&value);
        }
        if let Some(value) = fields.get("enemy_speed") {
            self.enemy_speed = to_f64(&value);
        }
        if let Some(value) = fields.get("kind") {
            self.kind = to_i64(&value);
        }
        if let Some(value) = fields.get("foe_type") {
            self.foe_type = to_gstring(&value);
        }
        if let Some(value) = fields.get("foe_index") {
            self.foe_index = to_i64(&value);
        }
        if let Some(value) = fields.get("phase") {
            self.phase = to_i64(&value);
        }
        if let Some(value) = fields.get("timer") {
            self.timer = to_i64(&value);
        }
        if let Some(value) = fields.get("menu") {
            self.menu = to_i64(&value);
        }
        if let Some(value) = fields.get("boost") {
            self.boost = to_i64(&value);
        }
        if let Some(value) = fields.get("boost_fx") {
            self.boost_fx = to_i64(&value);
        }
        if let Some(value) = fields.get("ap") {
            self.ap = to_i64(&value);
        }
        if let Some(value) = fields.get("bp") {
            self.bp = to_i64(&value);
        }
        if let Some(value) = fields.get("order") {
            self.order = plain_array(&value);
        }
        if let Some(value) = fields.get("turn") {
            self.turn = to_i64(&value);
        }
        if let Some(value) = fields.get("target") {
            self.target = to_i64(&value);
        }
        if let Some(value) = fields.get("reaction") {
            self.reaction = to_i64(&value);
        }
        if let Some(value) = fields.get("break_gauge") {
            self.break_gauge = to_i64(&value);
        }
        if let Some(value) = fields.get("weak") {
            self.weak = to_i64(&value);
        }
        if let Some(value) = fields.get("revealed") {
            self.revealed = to_i64(&value);
        }
        if let Some(value) = fields.get("next_target") {
            self.next_target = to_i64(&value);
        }
        if let Some(value) = fields.get("break_recovery") {
            self.break_recovery = to_bool(&value);
        }
        if let Some(value) = fields.get("phase_two") {
            self.phase_two = to_bool(&value);
        }
        if let Some(value) = fields.get("heal_target") {
            self.heal_target = to_i64(&value);
        }
        if let Some(value) = fields.get("effect") {
            self.effect = to_i64(&value);
        }
        if let Some(value) = fields.get("strike_status") {
            self.strike_status = to_i64(&value);
        }
        if let Some(value) = fields.get("burn") {
            self.burn = to_i64(&value);
        }
        if let Some(value) = fields.get("poison") {
            self.poison = to_i64(&value);
        }
        if let Some(value) = fields.get("strike_damage") {
            self.strike_damage = to_i64(&value);
        }
        if let Some(value) = fields.get("strike_vector_pressure") {
            self.strike_vector_pressure = to_i64(&value);
        }
        if let Some(value) = fields.get("strike_timing") {
            self.strike_timing = if value.is_nil() {
                None
            } else {
                Some(to_bool(&value))
            };
        }
        if let Some(value) = fields.get("remove_enemy") {
            self.remove_enemy = to_bool(&value);
        }
        if let Some(value) = fields.get("message") {
            self.message = to_gstring(&value);
        }
        if let Some(value) = fields.get("active") {
            self.active = to_bool(&value);
        }
        if let Some(value) = fields.get("ended") {
            self.ended = to_bool(&value);
        }
        if let Some(value) = fields.get("outcome") {
            self.outcome = to_gstring(&value);
        }
        if let Some(value) = fields.get("reward_pending") {
            self.reward_pending = as_dict(&value);
        }
        if let Some(value) = fields.get("reward_taken") {
            self.reward_taken = to_bool(&value);
        }
        if let Some(value) = fields.get("encounter_id") {
            self.encounter_id = to_gstring(&value);
        }
        if let Some(value) = fields.get("markov_enabled") {
            self.markov_enabled = to_bool(&value);
        }
        if let Some(value) = fields.get("stance") {
            self.stance = to_i64(&value);
        }
        if let Some(value) = fields.get("stance_vector") {
            self.stance_vector = value.try_to::<Vector2>().unwrap_or(Vector2::ZERO);
        }
        if let Some(value) = fields.get("stance_history") {
            self.stance_history = plain_array(&value);
        }
        if let Some(value) = fields.get("timing_assist_enabled") {
            self.timing_assist_enabled = to_bool(&value);
        }
        if let Some(value) = fields.get("events") {
            self.events = plain_array(&value);
        }
    }

    /// Mirror the Rust-side state back into the GDScript fields.
    #[func]
    fn state_fields(&self) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("allies", &allies_to_array(&self.allies).to_variant());
        out.insert("talisman", &self.talisman.to_variant());
        out.insert("equipment", &self.equipment.duplicate_shallow().to_variant());
        out.insert(
            "secondary_jobs",
            &self.secondary_jobs.duplicate_shallow().to_variant(),
        );
        out.insert(
            "job_progress",
            &self.job_progress.duplicate_deep().to_variant(),
        );
        out.insert("job_learned", &self.job_learned.duplicate_deep().to_variant());
        out.insert("enemy_hp", &self.enemy_hp.to_variant());
        out.insert("enemy_max", &self.enemy_max.to_variant());
        out.insert("enemy_atk", &self.enemy_atk.to_variant());
        out.insert("enemy_speed", &self.enemy_speed.to_variant());
        out.insert("kind", &self.kind.to_variant());
        out.insert("foe_type", &self.foe_type.to_variant());
        out.insert("foe_index", &self.foe_index.to_variant());
        out.insert("phase", &self.phase.to_variant());
        out.insert("timer", &self.timer.to_variant());
        out.insert("menu", &self.menu.to_variant());
        out.insert("boost", &self.boost.to_variant());
        out.insert("boost_fx", &self.boost_fx.to_variant());
        out.insert("ap", &self.ap.to_variant());
        out.insert("bp", &self.bp.to_variant());
        out.insert("order", &self.order.duplicate_shallow().to_variant());
        out.insert("turn", &self.turn.to_variant());
        out.insert("target", &self.target.to_variant());
        out.insert("reaction", &self.reaction.to_variant());
        out.insert("break_gauge", &self.break_gauge.to_variant());
        out.insert("weak", &self.weak.to_variant());
        out.insert("revealed", &self.revealed.to_variant());
        out.insert("next_target", &self.next_target.to_variant());
        out.insert("break_recovery", &self.break_recovery.to_variant());
        out.insert("phase_two", &self.phase_two.to_variant());
        out.insert("heal_target", &self.heal_target.to_variant());
        out.insert("effect", &self.effect.to_variant());
        out.insert("strike_status", &self.strike_status.to_variant());
        out.insert("burn", &self.burn.to_variant());
        out.insert("poison", &self.poison.to_variant());
        out.insert("strike_damage", &self.strike_damage.to_variant());
        out.insert("strike_vector_pressure", self.strike_vector_pressure);
        out.insert(
            "strike_timing",
            &match self.strike_timing {
                Some(value) => value.to_variant(),
                None => Variant::nil(),
            },
        );
        out.insert("remove_enemy", &self.remove_enemy.to_variant());
        out.insert("message", &self.message.to_variant());
        out.insert("active", &self.active.to_variant());
        out.insert("ended", &self.ended.to_variant());
        out.insert("outcome", &self.outcome.to_variant());
        out.insert(
            "reward_pending",
            &self.reward_pending.duplicate_shallow().to_variant(),
        );
        out.insert("reward_taken", &self.reward_taken.to_variant());
        out.insert("encounter_id", &self.encounter_id.to_variant());
        out.insert("markov_enabled", &self.markov_enabled.to_variant());
        out.insert("stance", &self.stance.to_variant());
        out.insert("enemy_formation", &self.active_enemy_formation().to_variant());
        out.insert("stance_vector", &self.stance_vector.to_variant());
        out.insert(
            "stance_history",
            &copy_array(&self.stance_history).to_variant(),
        );
        out.insert(
            "timing_assist_enabled",
            &self.timing_assist_enabled.to_variant(),
        );
        out.insert("events", &copy_array(&self.events).to_variant());
        out
    }

    // --- Encounters ------------------------------------------------------

    /// Start an overworld enemy encounter exactly like `player_attack()`
    /// followed by `start_enemy_battle()`: the opening strike removes 15 HP
    /// but never kills.
    #[func]
    fn start_enemy_encounter(
        &mut self,
        enemy_kind: i64,
        world_hp: i64,
        world_max_hp: i64,
        opening_strike: bool,
        ally_hp: Array<Variant>,
    ) {
        self.events.clear();
        self.kind = enemy_kind;
        self.enemy_max = world_max_hp;
        self.enemy_hp = if opening_strike {
            (world_hp - self.tune_i("opening_strike_damage")).max(1)
        } else {
            world_hp
        };
        let profile = VvBattleRules::enemy_profile(
            enemy_kind,
            self.tune_f("enemy_default_speed"),
            self.tune_i("enemy_default_atk"),
        );
        self.enemy_speed = profile.get(0).map(|value| to_f64(&value)).unwrap_or(0.0);
        self.enemy_atk = profile.get(1).map(|value| to_i64(&value)).unwrap_or(0);
        self.foe_type = "enemy".into();
        self.foe_index = 0;
        self.encounter_id = GString::from(
            format!("enemy:{}:{}", enemy_kind, self.enemy_max).as_str(),
        );
        self.start_battle(PHASE_INTRO, "Musuh menghadang!".into(), ally_hp);
    }

    #[func]
    fn start_trainer_encounter(&mut self, trainer_index: i64, ally_hp: Array<Variant>) {
        self.events.clear();
        self.kind = 3;
        self.enemy_max = self.tune_i("trainer_hp");
        self.enemy_hp = self.tune_i("trainer_hp");
        self.enemy_atk = self.tune_i("trainer_atk");
        self.enemy_speed = self.tune_f("trainer_speed");
        self.foe_type = "trainer".into();
        self.foe_index = trainer_index;
        self.encounter_id = GString::from(format!("trainer:{}", trainer_index).as_str());
        self.start_battle(PHASE_INTRO, "Pengawas menghadang!".into(), ally_hp);
    }

    // --- Input -----------------------------------------------------------

    /// One discrete press from the UI (mouse/touch/gamepad action), bypassing
    /// edge detection: unlike step(), each call is a fresh press even if the
    /// previous call used the same button.
    #[func]
    fn press(&mut self, button: GString) {
        self.events.clear();
        if !self.active {
            return;
        }
        match button.to_string().as_str() {
            "a" => self.update_battle(true, false, false, false, false, false, false),
            "b" => self.update_battle(false, true, false, false, false, false, false),
            "p" => self.update_battle(false, false, true, false, false, false, false),
            "left" => self.update_battle(false, false, false, true, false, false, false),
            "right" => self.update_battle(false, false, false, false, true, false, false),
            "up" => self.update_battle(false, false, false, false, false, true, false),
            "down" => self.update_battle(false, false, false, false, false, false, true),
            _ => {}
        }
    }

    /// One legacy engine frame: edge-detect the mask, then update the battle.
    #[func]
    fn step(&mut self, mask: i64) {
        self.events.clear();
        let a = (mask & BTN_A) != 0;
        let a_pressed = a && !self.prev_a;
        self.prev_a = a;
        let b = (mask & BTN_B) != 0;
        let b_pressed = b && !self.prev_b;
        self.prev_b = b;
        let p = (mask & BTN_P) != 0;
        let p_pressed = p && !self.prev_p;
        self.prev_p = p;
        let left = (mask & BTN_LEFT) != 0;
        let left_pressed = left && !self.prev_left;
        self.prev_left = left;
        let right = (mask & BTN_RIGHT) != 0;
        let right_pressed = right && !self.prev_right;
        self.prev_right = right;
        let up = (mask & BTN_UP) != 0;
        let up_pressed = up && !self.prev_up;
        self.prev_up = up;
        let down = (mask & BTN_DOWN) != 0;
        let down_pressed = down && !self.prev_down;
        self.prev_down = down;
        if !self.active {
            return;
        }
        self.update_battle(
            a_pressed,
            b_pressed,
            p_pressed,
            left_pressed,
            right_pressed,
            up_pressed,
            down_pressed,
        );
    }

    // --- Turn flow -------------------------------------------------------

    #[func]
    fn begin_turn(&mut self) {
        if self.party_downed() {
            self.begin_lost();
            return;
        }
        while self.turn < self.order.len() as i64 {
            let actor = self.order_at(self.turn);
            let downed = self
                .allies
                .get(actor as usize)
                .map(|ally| ally.downed)
                .unwrap_or(false);
            if actor != ENEMY && downed {
                self.turn += 1;
            } else {
                break;
            }
        }
        if self.turn >= self.order.len() as i64 {
            self.bp = (self.bp + 1).min(self.tune_i("max_bp"));
            let order = self.build_order();
            self.order = order;
            self.turn = 0;
            while self.turn < self.order.len() as i64 {
                let actor = self.order_at(self.turn);
                let downed = self
                    .allies
                    .get(actor as usize)
                    .map(|ally| ally.downed)
                    .unwrap_or(false);
                if actor != ENEMY && downed {
                    self.turn += 1;
                } else {
                    break;
                }
            }
        }
        if self.turn >= self.order.len() as i64 {
            return;
        }
        self.boost_fx = 0;
        let current = self.order_at(self.turn);
        if current != ENEMY {
            if let Some(ally) = self.allies.get_mut(current as usize) {
                ally.guarding = false;
            }
            self.phase = PHASE_MENU;
            self.menu = 0;
            let skills = self.skills_for(current);
            for index in 0..skills.len() {
                let cost = skills
                    .get(index)
                    .and_then(|value| value.try_to::<Gd<Object>>().ok())
                    .map(|skill| to_i64(&skill.get("cost")))
                    .unwrap_or(0);
                if cost <= self.ap {
                    self.menu = index as i64;
                    break;
                }
            }
            self.boost = 0;
            self.message = "Pilih aksi.".into();
            let mut event = new_event("turn");
            event.insert("actor", &current.to_variant());
            self.events.push(&event.to_variant());
        } else {
            self.enemy_turn();
        }
    }

    #[func]
    fn next_turn(&mut self) {
        self.turn += 1;
        self.begin_turn();
    }

    // --- Bab 5: Markov stance chain --------------------------------------

    /// Turn the Markov stance chain on for this battle. `rng_seed` keeps a
    /// field encounter reproducible (0 = leave the generator alone).
    #[func]
    fn set_markov_stance(&mut self, enabled: bool, rng_seed: i64) {
        self.markov_enabled = enabled;
        self.stance = STANCE_ATTACK;
        self.stance_vector = Vector2::new(1.0, 0.0);
        self.stance_history.clear();
        if enabled && rng_seed != 0 {
            if let Some(rng) = self.stance_rng.as_mut() {
                rng.set_seed(rng_seed as u64);
            }
        }
    }

    /// Probabilities of the next enemy stance WITHOUT committing the step.
    #[func]
    fn stance_odds(&self) -> Dictionary<Variant, Variant> {
        if !self.markov_enabled {
            return Dictionary::new();
        }
        let next = advance_stance(self.stance_vector);
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("attack", &(next.x as f64).to_variant());
        out.insert("defend", &(next.y as f64).to_variant());
        out
    }

    // --- Rewards and outcome --------------------------------------------

    /// Consume the pending victory reward exactly once (ledger lives in the
    /// caller).
    #[func]
    fn take_reward(&mut self) -> Dictionary<Variant, Variant> {
        if self.reward_pending.is_empty() {
            return Dictionary::new();
        }
        let reward = self.reward_pending.duplicate_shallow();
        self.reward_pending = Dictionary::new();
        reward
    }

    // --- Rules helpers ---------------------------------------------------

    #[func]
    fn attack_stat(&self, ally: i64) -> i64 {
        let entries = plain_array(&self.data_get("equipment"));
        let equipment_index = self
            .equipment
            .get(ally as usize)
            .map(|value| to_i64(&value))
            .unwrap_or(0);
        let mut bonus = 0i64;
        if equipment_index >= 0 && (equipment_index as usize) < entries.len() {
            let entry = as_dict(&entries.get(equipment_index as usize).unwrap_or_default());
            bonus = entry
                .get("atk_bonus")
                .or_else(|| entry.get("atk"))
                .map(|value| to_i64(&value))
                .unwrap_or(0);
        }
        self.allies.get(ally as usize).map(|state| state.atk).unwrap_or(0) + bonus
    }

    #[func]
    fn defense_stat(&self, ally: i64) -> i64 {
        let entries = plain_array(&self.data_get("equipment"));
        let equipment_index = self
            .equipment
            .get(ally as usize)
            .map(|value| to_i64(&value))
            .unwrap_or(0);
        let mut bonus = 0i64;
        if equipment_index >= 0 && (equipment_index as usize) < entries.len() {
            let entry = as_dict(&entries.get(equipment_index as usize).unwrap_or_default());
            bonus = entry
                .get("def_bonus")
                .or_else(|| entry.get("def"))
                .map(|value| to_i64(&value))
                .unwrap_or(0);
        }
        self.allies.get(ally as usize).map(|state| state.def).unwrap_or(0) + bonus
    }

    #[func]
    fn injured_ally(&self) -> i64 {
        let mut best = -1i64;
        for (index, ally) in self.allies.iter().enumerate() {
            if ally.downed || ally.hp >= ally.max_hp {
                continue;
            }
            if best < 0 {
                best = index as i64;
                continue;
            }
            let current = &self.allies[best as usize];
            // a.hp/a.max_hp > ally.hp/ally.max_hp  <=>  a.hp*ally.max_hp > ally.hp*a.max_hp
            if ally.hp * current.max_hp < current.hp * ally.max_hp {
                best = index as i64;
            }
        }
        best
    }

    #[func]
    fn incoming_damage(&self, target_index: i64) -> i64 {
        let armor = if self.talisman == 2 { 3 } else { 0 };
        (self.enemy_atk - self.defense_stat(target_index) / 2 - armor).max(1)
    }

    #[func]
    fn strike_ready(&self, t: i64) -> bool {
        if self.timing_assist_enabled {
            return t >= self.tune_i("assist_strike_min") && t <= self.tune_i("assist_strike_max");
        }
        t >= self.tune_i("strike_window_min") && t <= self.tune_i("strike_window_max")
    }

    #[func]
    fn parry_window(&self) -> i64 {
        if self.timing_assist_enabled {
            self.tune_i("assist_parry_window")
        } else {
            self.tune_i("parry_window")
        }
    }

    #[func]
    fn dodge_window(&self) -> i64 {
        if self.timing_assist_enabled {
            self.tune_i("assist_dodge_window")
        } else {
            self.tune_i("dodge_window")
        }
    }

    #[func]
    fn adjust_boost(&mut self, delta: i64) -> bool {
        let cap = self.tune_i("max_boost").min(self.bp);
        let next = (self.boost + delta).clamp(0, cap);
        let changed = self.boost != next;
        self.boost = next;
        changed
    }

    #[func]
    fn spend_boost(&mut self) -> i64 {
        self.boost_fx = self.boost;
        self.boost = 0;
        self.bp -= self.boost_fx;
        self.boost_fx
    }

    #[func]
    fn hit_weakness(&mut self, skill_kind: i64) -> bool {
        let bit = VvBattleRules::weakness_bit(skill_kind);
        if bit == 0 || (self.weak & bit) == 0 {
            return false;
        }
        self.revealed |= bit;
        self.break_gauge = (self.break_gauge + 1).min(self.tune_i("break_max"));
        true
    }

    #[func]
    fn broken_bonus(&self, damage: i64) -> i64 {
        if self.break_recovery {
            damage * 3 / 2
        } else {
            damage
        }
    }

    #[func]
    fn awaken_boss(&mut self) -> bool {
        if self.kind == 5 && self.tune_i("vector_bonus_cap") > 0 && self.enemy_hp <= 0 {
            return false;
        }
        if self.phase_two
            || !(self.kind == 4 || self.kind == 5 || self.kind == 6)
            || self.enemy_hp > self.enemy_max / 2
        {
            return false;
        }
        self.phase_two = true;
        self.enemy_hp = (self.enemy_hp + self.enemy_max / 4).min(self.enemy_max);
        self.enemy_atk += self.tune_i("boss_awaken_atk_bonus");
        self.enemy_speed += self.tune_f("boss_awaken_speed_bonus");
        self.break_gauge = 0;
        let mut event = new_event("awaken");
        event.insert("hp", &self.enemy_hp.to_variant());
        self.events.push(&event.to_variant());
        true
    }

    #[func]
    fn phase_two_message(&self) -> GString {
        match self.kind {
            5 => "Arus Penjaga menguat! Fase kedua!".into(),
            6 => "Gema Karang memecah! Fase kedua!".into(),
            _ => "Penjaga Prisma memecah! Fase kedua!".into(),
        }
    }

    // --- Skills ----------------------------------------------------------

    #[func]
    fn skills_for(&self, ally: i64) -> Array<Variant> {
        let secondary = if ally >= 0 && (ally as usize) < self.secondary_jobs.len() {
            to_i64(&self.secondary_jobs.get(ally as usize).unwrap_or_default())
        } else {
            NO_JOB
        };
        let mut skills = Array::<Variant>::new();
        let base_skills = plain_array(&self.data_call("skills_for_ally", &[ally.to_variant()]));
        for base_skill in base_skills.iter_shared() {
            if let Ok(mut skill) = base_skill.try_to::<Gd<Object>>() {
                let copy = skill.call("duplicate_skill", &[]);
                skills.push(&copy);
            }
        }
        let base = to_i64(&self.data_call("base_job", &[ally.to_variant()]));
        if ally < 0 || (ally as usize) >= self.job_progress.len() {
            return skills;
        }
        let progress = plain_array(&self.job_progress.get(ally as usize).unwrap_or_default());
        let jp_per_level = self.tune_i("jp_per_level").max(1);
        let jobs = plain_array(&self.data_get("jobs"));
        for index in 0..skills.len() {
            let Ok(mut skill) = skills.get(index).unwrap_or_default().try_to::<Gd<Object>>() else {
                continue;
            };
            let mut owner = base;
            let mut owned_by_base = false;
            for skill_id in plain_array(&job_property(&jobs, base, "skill_ids")).iter_shared()
            {
                let catalog = self.data_call("skill", &[skill_id]);
                if let Ok(catalog_object) = catalog.try_to::<Gd<Object>>() {
                    if catalog_object.get("name") == skill.get("name") {
                        owned_by_base = true;
                        break;
                    }
                }
            }
            if !owned_by_base && secondary != NO_JOB {
                owner = secondary;
            }
            let power = to_i64(&skill.get("power"));
            if power > 0 {
                let level = VvBattleRules::job_level(progress_at(&progress, owner), jp_per_level);
                skill.set("power", &(power + level - 1).to_variant());
            }
        }
        let base_jp = progress_at(&progress, base);
        let mastery_ids = plain_array(&self.data_get("mastery_skill_ids"));
        if base_jp >= self.tune_i("max_job_jp") && (base as usize) < mastery_ids.len() {
            let mastery = self.data_call("skill", &[mastery_ids.get(base as usize).unwrap_or_default()]);
            if let Ok(mut mastery_object) = mastery.try_to::<Gd<Object>>() {
                let copy = mastery_object.call("duplicate_skill", &[]);
                if let Ok(mut copy_object) = copy.try_to::<Gd<Object>>() {
                    let power = to_i64(&copy_object.get("power"));
                    copy_object.set(
                        "power",
                        &(power + VvBattleRules::job_level(base_jp, jp_per_level) - 1).to_variant(),
                    );
                }
                skills.push(&copy);
            }
        }
        let mut jobs_to_scan: Vec<i64> = vec![base];
        if secondary != NO_JOB {
            jobs_to_scan.push(secondary);
        }
        for job_index in jobs_to_scan {
            let tree = plain_array(&job_property(&jobs, job_index, "tree"));
            let mask = if (ally as usize) < self.job_learned.len() {
                let row = plain_array(&self.job_learned.get(ally as usize).unwrap_or_default());
                row.get(job_index.max(0) as usize)
                    .map(|value| to_i64(&value))
                    .unwrap_or(0)
            } else {
                0
            };
            for index in 0..tree.len() {
                let bit = 1i64.checked_shl(index as u32).unwrap_or(0);
                if bit == 0 || mask & bit == 0 {
                    continue;
                }
                let entry = as_dict(&tree.get(index).unwrap_or_default());
                let skill_id = entry
                    .get("skill_id")
                    .map(|value| to_gstring(&value))
                    .unwrap_or_default();
                let catalog = self.data_call("skill", &[skill_id.to_variant()]);
                let Ok(catalog_object) = catalog.try_to::<Gd<Object>>() else {
                    continue;
                };
                let mut already = false;
                for skill_any in skills.iter_shared() {
                    if let Ok(skill_object) = skill_any.try_to::<Gd<Object>>() {
                        if skill_object.get("name") == catalog_object.get("name") {
                            already = true;
                            break;
                        }
                    }
                }
                if already {
                    continue;
                }
                let learned = catalog_object.clone().call("duplicate_skill", &[]);
                if let Ok(mut learned_object) = learned.try_to::<Gd<Object>>() {
                    let power = to_i64(&learned_object.get("power"));
                    if power > 0 {
                        let level = VvBattleRules::job_level(
                            progress_at(&progress, job_index),
                            jp_per_level,
                        );
                        learned_object.set("power", &(power + level - 1).to_variant());
                    }
                    skills.push(&learned);
                }
            }
        }
        skills
    }

    // --- Read model ------------------------------------------------------

    #[func]
    fn active_ally(&self) -> i64 {
        match self.phase {
            PHASE_ENEMY_WINDUP | PHASE_ENEMY_ANIM => self.target,
            PHASE_MENU | PHASE_PLAYER_PREP | PHASE_PLAYER_ANIM => {
                if self.turn >= 0 && self.turn < self.order.len() as i64 {
                    let actor = self.order_at(self.turn);
                    if actor != ENEMY {
                        return actor;
                    }
                }
                -1
            }
            _ => -1,
        }
    }

    #[func]
    fn foe_name(&self) -> GString {
        VvBattleRules::foe_name(self.kind)
    }

    /// Mirrors `GameEngine::get_battle_ui()` (same keys, same values).
    /// A presentation may inspect another skill without selecting it in
    /// combat.
    #[func]
    fn snapshot(&self, selected_skill: i64) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        if !self.active && self.ended {
            return out;
        }
        let actor = self.active_ally();
        let mut skills = Array::<Variant>::new();
        let mut preview: Variant = Variant::nil();
        if self.phase == PHASE_MENU && actor >= 0 {
            let available = self.skills_for(actor);
            let preview_index = if selected_skill >= 0 {
                selected_skill
            } else {
                self.menu
            };
            if preview_index >= 0 && (preview_index as usize) < available.len() {
                if let Ok(skill) = available
                    .get(preview_index as usize)
                    .unwrap_or_default()
                    .try_to::<Gd<Object>>()
                {
                    let kind = to_i64(&skill.get("kind"));
                    match kind {
                        SKILL_ATTACK | SKILL_HEAVY => {
                            let (bonus, _, vector) = self.vector_bonus(&skill, self.boost);
                            let dmg = bonus + VvBattleRules::boosted(
                                to_i64(&skill.get("power")) + self.attack_stat(actor) / 2,
                                self.boost,
                            );
                            let mut data: Dictionary<Variant, Variant> = Dictionary::new();
                            data.insert("kind", &"damage".to_variant());
                            if !vector.is_empty() {
                                data.insert("vector", &vector.to_variant());
                            }
                            data.insert("normal", &self.broken_bonus(dmg).to_variant());
                            data.insert("precise", &self.broken_bonus(dmg * 5 / 4).to_variant());
                            preview = data.to_variant();
                        }
                        SKILL_HEAL => {
                            let who = self.injured_ally();
                            let mut amount = 0i64;
                            if who >= 0 {
                                if let Some(ally) = self.allies.get(who as usize) {
                                    amount = VvBattleRules::boosted(
                                        to_i64(&skill.get("power")),
                                        self.boost,
                                    )
                                    .min(ally.max_hp - ally.hp);
                                }
                            }
                            let mut data: Dictionary<Variant, Variant> = Dictionary::new();
                            data.insert("kind", &"heal".to_variant());
                            data.insert("target", &who.to_variant());
                            data.insert("amount", &amount.to_variant());
                            preview = data.to_variant();
                        }
                        SKILL_GUARD => {
                            let normal = self.incoming_damage(actor);
                            let mut data: Dictionary<Variant, Variant> = Dictionary::new();
                            data.insert("kind", &"guard".to_variant());
                            data.insert("normal", &normal.to_variant());
                            data.insert("guarded", &(normal / 2).max(1).to_variant());
                            preview = data.to_variant();
                        }
                        _ => {}
                    }
                }
            }
            for skill_any in available.iter_shared() {
                let Ok(skill) = skill_any.try_to::<Gd<Object>>() else {
                    continue;
                };
                let status = to_i64(&skill.get("status"));
                let status_value: Variant = if status != STATUS_NONE {
                    VvCombatTypes::status_label(status).to_variant()
                } else {
                    Variant::nil()
                };
                let mut row: Dictionary<Variant, Variant> = Dictionary::new();
                row.insert("name", &skill.get("name"));
                row.insert("cost", &skill.get("cost"));
                row.insert("status", &status_value);
                skills.push(&row.to_variant());
            }
        }
        let mut order_view = Array::<Variant>::new();
        let length = self.order.len() as i64;
        let mut position = self.turn;
        while position < length {
            let index = if position < 0 { length + position } else { position };
            if index >= 0 && index < length {
                let entry = self.order_at(index);
                if entry == ENEMY {
                    order_view.push(&(-1i64).to_variant());
                } else if let Some(ally) = self.allies.get(entry as usize) {
                    if !ally.downed {
                        order_view.push(&entry.to_variant());
                    }
                }
            }
            position += 1;
        }
        let reward: Variant = if self.phase == PHASE_WON && self.remove_enemy {
            let mut data: Dictionary<Variant, Variant> = Dictionary::new();
            data.insert("coins", &VvBattleRules::foe_coin_reward(self.kind).to_variant());
            data.insert("jp", &2i64.to_variant());
            data.to_variant()
        } else {
            Variant::nil()
        };
        out.insert("phase", &VvCombatTypes::phase_name(self.phase).to_variant());
        out.insert("actor", &actor.to_variant());
        out.insert("foe", &self.foe_name().to_variant());
        out.insert("reward", &reward);
        out.insert("hp", &self.enemy_hp.max(0).to_variant());
        out.insert("max_hp", &self.enemy_max.to_variant());
        out.insert("ap", &self.ap.to_variant());
        out.insert("bp", &self.bp.to_variant());
        out.insert("boost", &self.boost.to_variant());
        out.insert("boost_fx", &self.boost_fx.to_variant());
        out.insert("break_gauge", &self.break_gauge.to_variant());
        out.insert("weak", &self.weak.to_variant());
        out.insert("revealed", &self.revealed.to_variant());
        out.insert("broken", &self.break_recovery.to_variant());
        out.insert("burn", &self.burn.to_variant());
        out.insert("poison", &self.poison.to_variant());
        out.insert("skills", &skills.to_variant());
        out.insert("preview", &preview);
        out.insert(
            "selected",
            &(if selected_skill >= 0 {
                selected_skill
            } else {
                self.menu
            })
            .to_variant(),
        );
        out.insert("order", &order_view.to_variant());
        out
    }

    /// Subset compared by golden replays: the trace's sample_fields.
    #[func]
    fn replay_row(&self) -> Array<Variant> {
        let snap = self.snapshot(-1);
        let mut ally_hp = Array::<Variant>::new();
        for ally in &self.allies {
            ally_hp.push(&ally.hp.to_variant());
        }
        let mut row = Array::<Variant>::new();
        if snap.is_empty() {
            row.push(&"ended".to_variant());
            for value in [-2i64, -1, -1, -1, -1, -1] {
                row.push(&value.to_variant());
            }
            row.push(&ally_hp.to_variant());
            return row;
        }
        row.push(&snap.get("phase").unwrap_or_default());
        row.push(&snap.get("actor").unwrap_or_default());
        row.push(&snap.get("hp").unwrap_or_default());
        row.push(&snap.get("ap").unwrap_or_default());
        row.push(&snap.get("bp").unwrap_or_default());
        row.push(&snap.get("boost").unwrap_or_default());
        row.push(&snap.get("break_gauge").unwrap_or_default());
        row.push(&ally_hp.to_variant());
        row
    }
}

// ---------------------------------------------------------------------------
// Internal helpers (same algorithm as the GDScript, one function per method).
// ---------------------------------------------------------------------------

impl VvBattleState {
    fn reset_allies_full(&mut self) {
        self.allies.clear();
        self.equipment = Array::new();
        for value in [0i64, 0, 0, 0] {
            self.equipment.push(&value.to_variant());
        }
        self.secondary_jobs = Array::new();
        for _ in 0..4 {
            self.secondary_jobs.push(&NO_JOB.to_variant());
        }
        self.job_progress = Self::zero_matrix();
        self.job_learned = Self::zero_matrix();
        self.talisman = 0;
        let defs = plain_array(&self.data_get("allies"));
        for raw in defs.iter_shared() {
            let def = raw.try_to::<Gd<Object>>();
            let Ok(def) = def else {
                continue;
            };
            let max_hp = to_i64(&def.get("max_hp"));
            self.allies.push(Ally {
                index: to_i64(&def.get("index")),
                name: to_gstring(&def.get("name")),
                role: to_gstring(&def.get("role")),
                variant: to_i64(&def.get("variant")),
                hp: max_hp,
                max_hp,
                atk: to_i64(&def.get("atk")),
                def: to_i64(&def.get("def")),
                speed: to_f64(&def.get("speed")),
                guarding: false,
                downed: false,
            });
        }
    }

    fn zero_matrix() -> Array<Variant> {
        let mut matrix = Array::<Variant>::new();
        for _ in 0..4 {
            let mut row = Array::<Variant>::new();
            for _ in 0..4 {
                row.push(&0i64.to_variant());
            }
            matrix.push(&row.to_variant());
        }
        matrix
    }

    fn start_battle(&mut self, start_phase: i64, start_message: GString, ally_hp: Array<Variant>) {
        let serial = BATTLE_SERIAL.fetch_add(1, Ordering::SeqCst) + 1;
        self.encounter_id = GString::from(format!("{}#{}", self.encounter_id, serial).as_str());
        if !ally_hp.is_empty() {
            let count = (ally_hp.len() as i64).min(self.allies.len() as i64);
            for i in 0..count {
                let index = i as usize;
                let max_hp = self.allies[index].max_hp;
                let hp = to_i64(&ally_hp.get(index).unwrap_or_default()).clamp(0, max_hp);
                self.allies[index].hp = hp;
                self.allies[index].downed = hp == 0;
            }
        }
        self.active = true;
        self.ended = false;
        self.outcome = GString::new();
        self.reward_pending = Dictionary::new();
        self.reward_taken = false;
        self.phase = start_phase;
        self.timer = self.tune_i("intro_timer");
        self.menu = 0;
        self.boost = 0;
        self.boost_fx = 0;
        self.ap = self.tune_i("battle_start_ap") + if self.talisman == 1 { 1 } else { 0 };
        self.bp = self.tune_i("battle_start_bp") + if self.talisman == 3 { 1 } else { 0 };
        self.order = self.build_order();
        self.turn = 0;
        self.target = 0;
        self.reaction = REACTION_PENDING;
        self.effect = SKILL_ATTACK;
        self.strike_damage = 0;
        self.strike_vector_pressure = 0;
        self.strike_timing = None;
        self.strike_status = STATUS_NONE;
        self.break_gauge = 0;
        self.next_target = 0;
        self.break_recovery = false;
        self.phase_two = false;
        self.heal_target = 0;
        self.remove_enemy = false;
        self.burn = 0;
        self.poison = 0;
        self.stance = STANCE_ATTACK;
        self.stance_vector = Vector2::new(1.0, 0.0);
        self.stance_history.clear();
        self.weak = VvBattleRules::weakness_for(self.kind);
        self.revealed = 0;
        self.message = start_message;
        self.prev_a = false;
        self.prev_b = false;
        self.prev_p = false;
        self.prev_left = false;
        self.prev_right = false;
        self.prev_up = false;
        self.prev_down = false;
    }

    fn update_battle(
        &mut self,
        a: bool,
        b_btn: bool,
        p: bool,
        left: bool,
        right: bool,
        up: bool,
        down: bool,
    ) {
        match self.phase {
            PHASE_INTRO => {
                if self.timer > 0 {
                    self.timer -= 1;
                }
                if self.timer == 0 {
                    self.begin_turn();
                }
            }
            PHASE_MENU => self.update_menu(a, b_btn, p, left, right, up, down),
            PHASE_PLAYER_PREP => {
                if a && self.strike_timing.is_none() {
                    self.strike_timing = Some(self.strike_ready(self.timer));
                }
                self.timer = (self.timer - 1).max(0);
                if self.timer == 0 {
                    self.resolve_strike();
                }
            }
            PHASE_PLAYER_ANIM => {
                if self.timer > 0 {
                    self.timer -= 1;
                }
                if self.timer == 0 {
                    if self.enemy_hp <= 0 {
                        self.begin_won("Musuh kalah!".into());
                    } else {
                        self.next_turn();
                    }
                }
            }
            PHASE_ENEMY_WINDUP => {
                if self.reaction == REACTION_PENDING && (p || b_btn) {
                    if p && self.timer <= self.parry_window() {
                        self.reaction = REACTION_PARRY;
                    } else if !p && self.timer <= self.dodge_window() {
                        self.reaction = REACTION_DODGE;
                    } else {
                        self.reaction = REACTION_MISS;
                    }
                }
                if self.timer > 0 {
                    self.timer -= 1;
                }
                if self.timer == 0 {
                    self.resolve_enemy_attack();
                }
            }
            PHASE_ENEMY_ANIM => {
                if self.timer > 0 {
                    self.timer -= 1;
                }
                if self.timer == 0 {
                    if self.enemy_hp <= 0 {
                        self.begin_won("Musuh kalah oleh serangan balik!".into());
                    } else if self.party_downed() {
                        self.begin_lost();
                    } else {
                        self.next_turn();
                    }
                }
            }
            PHASE_BROKEN => {
                self.timer = (self.timer - 1).max(0);
                if self.timer == 0 {
                    self.next_turn();
                }
            }
            PHASE_WON => {
                if self.timer > 0 {
                    self.timer -= 1;
                }
                if self.timer == 0 {
                    self.finish_victory();
                }
            }
            PHASE_LOST => {
                if self.timer > 0 {
                    self.timer -= 1;
                }
                if self.timer == 0 {
                    self.finish_defeat();
                }
            }
            _ => {}
        }
    }

    fn update_menu(
        &mut self,
        a: bool,
        b_btn: bool,
        p: bool,
        left: bool,
        right: bool,
        up: bool,
        down: bool,
    ) {
        let actor = self.active_ally();
        if actor < 0 {
            return;
        }
        let skills = self.skills_for(actor);
        let count = skills.len() as i64;
        if count == 0 {
            return;
        }
        self.menu = self.menu.min(count - 1);
        if left || right {
            self.menu = (self.menu + if right { 1 } else { count - 1 }) % count;
            self.message = "Pilih aksi.".into();
            let mut event = new_event("menu_changed");
            event.insert("selected", &self.menu.to_variant());
            self.events.push(&event.to_variant());
        }
        if up != down && self.adjust_boost(if up { 1 } else { -1 }) {
            let mut event = new_event("boost_changed");
            event.insert("boost", &self.boost.to_variant());
            self.events.push(&event.to_variant());
        }

        if a {
            let Some(skill_variant) = skills.get(self.menu as usize) else {
                return;
            };
            let Ok(skill) = skill_variant.try_to::<Gd<Object>>() else {
                return;
            };
            let kind = to_i64(&skill.get("kind"));
            let recipient = if kind == SKILL_HEAL {
                self.injured_ally()
            } else {
                -1
            };
            if kind == SKILL_HEAL && recipient < 0 {
                self.message = "Tidak memakai AP.".into();
            } else if self.ap < to_i64(&skill.get("cost")) {
                self.message = "AP tidak cukup!".into();
            } else {
                self.ap -= to_i64(&skill.get("cost"));
                let used_boost = if kind == SKILL_GUARD {
                    0
                } else {
                    self.spend_boost()
                };
                self.effect = kind;
                self.phase = PHASE_PLAYER_ANIM;
                self.timer = self.tune_i("strike_anim_timer");
                let mut event = new_event("skill_used");
                event.insert("actor", &actor.to_variant());
                event.insert("skill", &skill.get("name"));
                event.insert("kind", &kind.to_variant());
                event.insert("boost", &used_boost.to_variant());
                self.events.push(&event.to_variant());
                match kind {
                    SKILL_ATTACK | SKILL_HEAVY => {
                        let power = to_i64(&skill.get("power"));
                        let (bonus, pressure, _) = self.vector_bonus(&skill, used_boost);
                        self.strike_vector_pressure = pressure;
                        self.strike_damage = bonus + VvBattleRules::boosted(
                            power + self.attack_stat(actor) / 2,
                            used_boost,
                        );
                        self.strike_status = to_i64(&skill.get("status"));
                        self.strike_timing = None;
                        self.phase = PHASE_PLAYER_PREP;
                        self.timer = self.tune_i("strike_time");
                    }
                    SKILL_HEAL => {
                        let heal = VvBattleRules::boosted(to_i64(&skill.get("power")), used_boost);
                        self.heal_target = if recipient >= 0 { recipient } else { actor };
                        if let Some(ally) = self.allies.get_mut(self.heal_target as usize) {
                            let before = ally.hp;
                            ally.hp = (ally.hp + heal).min(ally.max_hp);
                            let healed = ally.hp - before;
                            self.message = "HP pulih!".into();
                            let mut event = new_event("heal");
                            event.insert("target", &self.heal_target.to_variant());
                            event.insert("amount", &healed.to_variant());
                            self.events.push(&event.to_variant());
                        }
                    }
                    SKILL_GUARD => {
                        if let Some(ally) = self.allies.get_mut(actor as usize) {
                            ally.guarding = true;
                        }
                        self.message = "Bersiap menangkis.".into();
                        let mut event = new_event("guard");
                        event.insert("target", &actor.to_variant());
                        self.events.push(&event.to_variant());
                    }
                    _ => {}
                }
                self.boost = 0;
            }
        } else if b_btn {
            let atk = self.attack_stat(actor);
            self.ap = (self.ap + 1).min(self.tune_i("max_ap"));
            let used_boost = self.spend_boost();
            let quick_power = self.tune_i("quick_attack_power");
            let damage = VvBattleRules::boosted(quick_power + atk / 2, used_boost);
            self.enemy_hp -= self.broken_bonus(damage);
            self.break_gauge = (self.break_gauge + 1).min(self.tune_i("break_max"));
            let was_weak = self.hit_weakness(SKILL_ATTACK);
            let awakened = self.awaken_boss();
            if awakened {
                self.message = self.phase_two_message();
            } else if was_weak {
                self.message = "KELEMAHAN! Break bertambah.".into();
            } else if used_boost > 0 {
                self.message = "Serangan Boost!".into();
            } else {
                self.message = "Serangan cepat!".into();
            }
            self.effect = SKILL_ATTACK;
            self.phase = PHASE_PLAYER_ANIM;
            self.timer = self.tune_i("quick_attack_timer");
            let mut event = new_event("quick_attack");
            event.insert("actor", &actor.to_variant());
            event.insert(
                "damage",
                &VvBattleRules::boosted(quick_power + atk / 2, used_boost).to_variant(),
            );
            event.insert("weak", &was_weak.to_variant());
            event.insert("awakened", &awakened.to_variant());
            self.events.push(&event.to_variant());
        } else if p {
            if let Some(ally) = self.allies.get_mut(actor as usize) {
                ally.guarding = true;
            }
            self.ap = (self.ap + 1).min(self.tune_i("max_ap"));
            self.message = "Bersiap menangkis.".into();
            self.effect = SKILL_GUARD;
            self.phase = PHASE_PLAYER_ANIM;
            self.timer = self.tune_i("guard_timer");
            let mut event = new_event("guard");
            event.insert("target", &actor.to_variant());
            self.events.push(&event.to_variant());
        }
    }

    fn resolve_strike(&mut self) {
        let precise = self.strike_timing == Some(true);
        let damage = if precise {
            self.strike_damage * 5 / 4
        } else {
            self.strike_damage
        };
        let applied = self.broken_bonus(damage);
        self.enemy_hp -= applied;
        let pressure = (if self.effect == SKILL_HEAVY { 2 } else { 1 }) + self.strike_vector_pressure;
        self.strike_vector_pressure = 0;
        self.break_gauge = (self.break_gauge + pressure).min(self.tune_i("break_max"));
        let was_weak = self.hit_weakness(self.effect);
        let awakened = self.awaken_boss();
        if self.strike_status != STATUS_NONE && self.enemy_hp > 0 {
            match self.strike_status {
                STATUS_BURN => {
                    self.burn = to_i64(&self.data_call("status_turns", &[STATUS_BURN.to_variant()]))
                }
                STATUS_POISON => {
                    self.poison =
                        to_i64(&self.data_call("status_turns", &[STATUS_POISON.to_variant()]))
                }
                _ => {}
            }
            let mut event = new_event("status_applied");
            event.insert("status", &self.strike_status.to_variant());
            self.events.push(&event.to_variant());
        }
        self.strike_status = STATUS_NONE;
        if awakened {
            self.message = self.phase_two_message();
        } else if was_weak {
            self.message = "KELEMAHAN! Break bertambah.".into();
        } else if precise {
            self.message = "Tepat waktu · +25% daya!".into();
        } else if self.boost_fx > 0 {
            self.message = "Serangan Boost!".into();
        } else {
            self.message = "Serangan kena!".into();
        }
        self.phase = PHASE_PLAYER_ANIM;
        self.timer = self.tune_i("strike_anim_timer");
        let mut event = new_event("strike");
        event.insert("damage", &applied.to_variant());
        event.insert("precise", &precise.to_variant());
        event.insert("weak", &was_weak.to_variant());
        event.insert("awakened", &awakened.to_variant());
        self.events.push(&event.to_variant());
    }

    fn resolve_enemy_attack(&mut self) {
        if self.allies.is_empty() {
            return;
        }
        let t = self.target.clamp(0, self.allies.len() as i64 - 1);
        let guarding = self.allies[t as usize].guarding;
        let mut dmg = self.incoming_damage(t);
        if guarding {
            dmg = (dmg / 2).max(1);
        }
        self.allies[t as usize].guarding = false;
        match self.reaction {
            REACTION_PARRY => {
                self.ap = (self.ap + 1).min(self.tune_i("max_ap"));
                let counter = self.tune_i("parry_counter_power") + self.attack_stat(t) / 2;
                self.enemy_hp -= counter;
                self.message = "Parry! Serangan balik · +1 AP".into();
                let mut event = new_event("parry");
                event.insert("target", &t.to_variant());
                event.insert("counter", &counter.to_variant());
                self.events.push(&event.to_variant());
                if self.kind == 5 && self.tune_i("vector_bonus_cap") > 0 && self.awaken_boss() {
                    self.message = self.phase_two_message();
                }
            }
            REACTION_DODGE => {
                self.message = "Berhasil mengelak!".into();
                let mut event = new_event("dodge");
                event.insert("target", &t.to_variant());
                self.events.push(&event.to_variant());
            }
            _ => {
                let before = self.allies[t as usize].hp;
                self.allies[t as usize].hp = (before - dmg).max(0);
                let downed = self.allies[t as usize].hp == 0;
                self.allies[t as usize].downed = downed;
                self.message = if guarding {
                    "Ditangkis sebagian!".into()
                } else {
                    "Serangan musuh kena!".into()
                };
                let mut event = new_event("enemy_hit");
                event.insert("target", &t.to_variant());
                event.insert("damage", &(before - self.allies[t as usize].hp).to_variant());
                event.insert("downed", &downed.to_variant());
                self.events.push(&event.to_variant());
            }
        }
        self.phase = PHASE_ENEMY_ANIM;
        self.timer = self.tune_i("enemy_attack_anim_timer");
    }

    fn enemy_turn(&mut self) {
        let status_damage = self.tick_status(STATUS_BURN, true)
            + self.tick_status(STATUS_POISON, false);
        let mut awakened = false;
        if status_damage > 0 {
            self.enemy_hp = (self.enemy_hp - status_damage).max(0);
            awakened = self.awaken_boss();
            if self.enemy_hp == 0 {
                self.remove_enemy = true;
                self.begin_won("Musuh kalah karena efek status!".into());
                return;
            }
        }
        if self.break_gauge == self.tune_i("break_max") && !self.break_recovery {
            self.break_gauge = 0;
            self.break_recovery = true;
            self.phase = PHASE_BROKEN;
            self.timer = self.tune_i("break_timer");
            self.message = "Break! Musuh kehilangan giliran.".into();
            self.events.push(&new_event("break").to_variant());
            return;
        }
        // Bab 5: one Markov step decides Serang / Bertahan before the windup.
        if self.markov_enabled && self.roll_stance() {
            self.break_recovery = false;
            self.phase = PHASE_ENEMY_ANIM;
            self.timer = self.tune_i("enemy_attack_anim_timer");
            self.reaction = REACTION_PENDING;
            self.message = "Musuh memasang kuda-kuda (Bertahan).".into();
            let mut event = new_event("enemy_guard");
            event.insert("stance", &self.stance.to_variant());
            self.events.push(&event.to_variant());
            return;
        }
        // Target: round-robin among living allies (min_by_key distance).
        let mut best = -1i64;
        let mut best_key = 1i64 << 30;
        let size = self.allies.len() as i64;
        for i in 0..size {
            if self.allies[i as usize].downed {
                continue;
            }
            let key = (i + size - self.next_target) % size;
            if key < best_key {
                best_key = key;
                best = i;
            }
        }
        self.target = if best >= 0 { best } else { 0 };
        self.next_target = (self.target + 1) % size.max(1);
        self.break_recovery = false;
        self.phase = PHASE_ENEMY_WINDUP;
        self.timer = self.tune_i("enemy_windup_timer");
        self.reaction = REACTION_PENDING;
        if awakened {
            self.message = self.phase_two_message();
        } else if status_damage > 0 {
            self.message = "Efek status mengurangi HP musuh. Musuh menyerang!".into();
        } else {
            self.message = "Musuh menyerang!".into();
        }
        let mut event = new_event("enemy_turn");
        event.insert("target", &self.target.to_variant());
        event.insert("status_damage", &status_damage.to_variant());
        event.insert("awakened", &awakened.to_variant());
        self.events.push(&event.to_variant());
    }

    fn tick_status(&mut self, status: i64, is_burn: bool) -> i64 {
        let mut turns = if is_burn { self.burn } else { self.poison };
        if turns <= 0 {
            return 0;
        }
        turns -= 1;
        if is_burn {
            self.burn = turns;
        } else {
            self.poison = turns;
        }
        to_i64(&self.data_call("status_tick", &[status.to_variant()]))
    }

    fn roll_stance(&mut self) -> bool {
        let odds = self.stance_odds();
        let next = advance_stance(self.stance_vector);
        self.stance_vector = next;
        let roll = self
            .stance_rng
            .as_mut()
            .map(|rng| rng.randf() as f64)
            .unwrap_or(0.0);
        self.stance = sample_stance([next.x as f64, next.y as f64], roll);
        let stance = self.stance;
        let odds_attack = odds
            .get("attack")
            .map(|value| to_f64(&value))
            .unwrap_or(next.x as f64);
        let odds_defend = odds
            .get("defend")
            .map(|value| to_f64(&value))
            .unwrap_or(next.y as f64);
        let mut entry: Dictionary<Variant, Variant> = Dictionary::new();
        entry.insert("turn", &(self.stance_history.len() as i64 + 1).to_variant());
        entry.insert("stance", &stance.to_variant());
        entry.insert("stance_name", &stance_name(stance).to_variant());
        entry.insert("odds_attack", &odds_attack.to_variant());
        entry.insert("odds_defend", &odds_defend.to_variant());
        self.stance_history.push(&entry.to_variant());
        let mut event = new_event("stance");
        event.insert("stance", &stance.to_variant());
        event.insert("odds", &odds.to_variant());
        self.events.push(&event.to_variant());
        stance == STANCE_DEFEND
    }

    fn begin_won(&mut self, text: GString) {
        self.remove_enemy = true;
        self.phase = PHASE_WON;
        self.timer = self.tune_i("victory_timer");
        self.message = text.clone();
        let mut event = new_event("won");
        event.insert("message", &text.to_variant());
        self.events.push(&event.to_variant());
    }

    fn begin_lost(&mut self) {
        self.phase = PHASE_LOST;
        self.timer = self.tune_i("defeat_timer");
        self.message = "Party pingsan...".into();
        self.events.push(&new_event("lost").to_variant());
    }

    fn finish_victory(&mut self) {
        if self.remove_enemy && !self.reward_taken {
            self.reward_taken = true;
            let mut reward: Dictionary<Variant, Variant> = Dictionary::new();
            reward.insert("encounter_id", &self.encounter_id.to_variant());
            reward.insert(
                "coins",
                &VvBattleRules::foe_coin_reward(self.kind).to_variant(),
            );
            reward.insert("jp_primary", &2i64.to_variant());
            reward.insert("jp_secondary", &1i64.to_variant());
            reward.insert("foe", &VvBattleRules::foe_name(self.kind).to_variant());
            self.reward_pending = reward;
        }
        for ally in self.allies.iter_mut() {
            if ally.downed {
                ally.downed = false;
                ally.hp = (ally.max_hp / 4).max(1);
            }
        }
        self.ended = true;
        self.active = false;
        self.outcome = "won".into();
        let mut event = new_event("victory");
        event.insert(
            "reward",
            &self.reward_pending.duplicate_shallow().to_variant(),
        );
        self.events.push(&event.to_variant());
    }

    fn finish_defeat(&mut self) {
        // Legacy `respawn()`: the whole party returns at full HP.
        for ally in self.allies.iter_mut() {
            ally.hp = ally.max_hp;
            ally.downed = false;
            ally.guarding = false;
        }
        self.ended = true;
        self.active = false;
        self.outcome = "lost".into();
        self.events.push(&new_event("defeat").to_variant());
    }

    fn party_downed(&self) -> bool {
        self.allies.iter().all(|ally| ally.downed)
    }

    fn order_at(&self, index: i64) -> i64 {
        let length = self.order.len() as i64;
        if length == 0 {
            return ENEMY;
        }
        let resolved = if index < 0 { length + index } else { index };
        if resolved < 0 || resolved >= length {
            return ENEMY;
        }
        self.order
            .get(resolved as usize)
            .map(|value| to_i64(&value))
            .unwrap_or(ENEMY)
    }

    /// Same ordering as TurnScheduler.build_order: speed descending, stable
    /// ties keep party order, the enemy goes last on a tie. Downed allies are
    /// skipped.
    fn build_order(&self) -> Array<Variant> {
        let mut entries: Vec<(i64, f64, i64)> = Vec::new();
        for (index, ally) in self.allies.iter().enumerate() {
            if ally.downed {
                continue;
            }
            entries.push((index as i64, ally.speed, entries.len() as i64));
        }
        entries.push((ENEMY, self.enemy_speed, entries.len() as i64));
        entries.sort_by(|a, b| {
            if a.1 == b.1 {
                a.2.cmp(&b.2)
            } else {
                b.1.partial_cmp(&a.1).unwrap_or(std::cmp::Ordering::Equal)
            }
        });
        let mut out = Array::<Variant>::new();
        for entry in entries {
            out.push(&entry.0.to_variant());
        }
        out
    }

    fn data_get(&self, property: &str) -> Variant {
        self.data
            .as_ref()
            .map(|data| data.get(property))
            .unwrap_or_else(|| Variant::nil())
    }

    fn data_call(&self, method: &str, args: &[Variant]) -> Variant {
        match self.data.as_ref() {
            Some(data) => {
                let mut data = data.clone();
                data.call(method, args)
            }
            None => Variant::nil(),
        }
    }

    fn enemy_vector_profile(&self) -> Dictionary<Variant, Variant> {
        let Some(tuning) = &self.tuning else { return Dictionary::new() };
        let encounters = as_dict(&tuning.get("encounter_vectors"));
        as_dict(&encounters.get(self.kind).unwrap_or_default())
    }

    fn enemy_formation(&self, profile: &Dictionary<Variant, Variant>) -> GString {
        if self.break_recovery || self.ended {
            return GString::new();
        }
        if self.tune_i("vector_bonus_cap") <= 0 {
            return GString::new();
        }
        let phase_formation = self.phase_two && profile.contains_key("phase_two_tactic");
        if !phase_formation && (!self.markov_enabled || self.stance != STANCE_DEFEND) {
            return GString::new();
        }
        let disruption_key = if phase_formation { "phase_two_disrupt_status" } else { "disrupt_status" };
        let disruption = profile.get(disruption_key).and_then(|v| v.try_to::<GString>().ok());
        if let Some(status) = disruption {
            match status.to_string().as_str() {
                "burn" if self.burn > 0 => return GString::new(),
                "poison" if self.poison > 0 => return GString::new(),
                _ => {}
            }
        }
        let tactic_key = if phase_formation { "phase_two_tactic" } else { "guard_tactic" };
        profile.get(tactic_key).and_then(|v| v.try_to::<GString>().ok()).unwrap_or_default()
    }

    fn active_enemy_formation(&self) -> GString {
        if (!self.phase_two && (!self.markov_enabled || self.stance != STANCE_DEFEND))
            || self.break_recovery || self.ended {
            return GString::new();
        }
        self.enemy_formation(&self.enemy_vector_profile())
    }

    fn vector_bonus(&self, skill: &Gd<Object>, boost: i64) -> (i64, i64, Dictionary<Variant, Variant>) {
        let Some(tuning) = &self.tuning else { return Default::default() };
        let profile = self.enemy_vector_profile();
        let skills = as_dict(&tuning.get("skill_vectors"));
        let read = |value: Option<Variant>| value.and_then(|v| v.try_to::<Vector2>().ok());
        let id = skill.get("id");
        let (Some(s), Some(mut field), Some(mut axis)) = (
            read(skills.get(&id)), read(profile.get("field")), read(profile.get("axis")),
        ) else { return Default::default() };
        let formation = self.enemy_formation(&profile);
        if !formation.is_empty() {
            let (field_key, axis_key) = if self.phase_two && profile.contains_key("phase_two_tactic") {
                ("phase_two_field", "phase_two_axis")
            } else {
                ("guard_field", "guard_axis")
            };
            field = read(profile.get(field_key)).unwrap_or(field);
            axis = read(profile.get(axis_key)).unwrap_or(axis);
        }
        let mut effect = VvBattleRules::vector_effect(s, field, axis, boost, self.tune_i("vector_bonus_cap"));
        if effect.is_empty() {
            return Default::default();
        }
        if !formation.is_empty() {
            effect.insert("formation", &formation.to_variant());
        }
        let bonus = to_i64(&effect.get("bonus").unwrap_or_default());
        let synergies = as_dict(&tuning.get("vector_synergies"));
        let Some(synergy) = synergies.get(&id).and_then(|value| value.try_to::<GString>().ok()) else {
            return (bonus, 0, effect);
        };
        let aligned = to_f64(&effect.get("signed").unwrap_or_default()) > 0.000001;
        let (damage, pressure) = match synergy.to_string().as_str() {
            "poison" if aligned && self.poison > 0 => (self.tune_i("vector_synergy_damage"), 0),
            "broken" if aligned && self.break_recovery => (self.tune_i("vector_synergy_damage"), 0),
            "pressure" if aligned => {
                let kind = to_i64(&skill.get("kind"));
                let base = if kind == SKILL_HEAVY { 2 } else { 1 };
                let weakness = i64::from(self.weak & VvBattleRules::weakness_bit(kind) != 0);
                let room = (self.tune_i("break_max") - self.break_gauge - base - weakness).max(0);
                (0, room.min(self.tune_i("vector_synergy_pressure")))
            }
            _ => (0, 0),
        };
        effect.insert("synergy", &synergy.to_variant());
        effect.insert("synergy_damage", damage);
        effect.insert("synergy_pressure", pressure);
        (bonus + damage, pressure, effect)
    }

    fn tune_i(&self, key: &str) -> i64 {
        match self.tuning.as_ref() {
            Some(tuning) => to_i64(&tuning.get(key)),
            None => default_tuning(key),
        }
    }

    fn tune_f(&self, key: &str) -> f64 {
        match self.tuning.as_ref() {
            Some(tuning) => to_f64(&tuning.get(key)),
            None => default_tuning_f(key),
        }
    }
}

/// Fallback when TUNING is not passed: the canonical values from
/// game_tuning.tres (the resource always wins when present).
fn default_tuning(key: &str) -> i64 {
    match key {
        "max_ap" => 5,
        "max_bp" => 5,
        "max_boost" => 3,
        "break_max" => 3,
        "max_job_jp" => 12,
        "jp_per_level" => 4,
        "strike_time" => 24,
        "strike_window_min" => 6,
        "strike_window_max" => 12,
        "dodge_window" => 10,
        "parry_window" => 5,
        "assist_strike_min" => 3,
        "assist_strike_max" => 18,
        "assist_parry_window" => 13,
        "assist_dodge_window" => 21,
        "enemy_default_atk" => 11,
        "trainer_hp" => 50,
        "trainer_atk" => 8,
        "battle_start_ap" => 3,
        "battle_start_bp" => 1,
        "opening_strike_damage" => 15,
        "quick_attack_power" => 8,
        "parry_counter_power" => 5,
        "intro_timer" => 50,
        "strike_anim_timer" => 30,
        "quick_attack_timer" => 25,
        "guard_timer" => 20,
        "enemy_attack_anim_timer" => 35,
        "break_timer" => 35,
        "enemy_windup_timer" => 45,
        "victory_timer" => 40,
        "defeat_timer" => 50,
        "boss_awaken_atk_bonus" => 4,
        _ => 0,
    }
}

fn default_tuning_f(key: &str) -> f64 {
    match key {
        "enemy_default_speed" => 7.5,
        "trainer_speed" => 6.5,
        "boss_awaken_speed_bonus" => 1.5,
        _ => default_tuning(key) as f64,
    }
}

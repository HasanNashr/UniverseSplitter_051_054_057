use godot::prelude::*;

/// Session glue around the pure BattleState: owns the reward ledger, applies
/// job JP exactly once and exposes a small result record for the battle scene.
///
/// BattleState and RewardLedger are still script classes, so this instance
/// holds them as objects and talks to them through dynamic calls; the ledger
/// shim itself forwards to VvRewardLedger. The public GDScript fields stay on
/// battle_controller.gd and are mirrored in and out on every call.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBattleController {
    base: Base<RefCounted>,
    state: Option<Gd<Object>>,
    ledger: Option<Gd<Object>>,
    last_reward: Dictionary<Variant, Variant>,
    last_result: Dictionary<Variant, Variant>,
    battles_started: i64,
    max_job_jp: i64,
    no_job: i64,
}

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

fn ally_hp_of(state: &Gd<Object>) -> Array<Variant> {
    let mut out = Array::<Variant>::new();
    let allies = plain_array(&state.get("allies"));
    for ally in allies.iter_shared() {
        if let Ok(object) = ally.try_to::<Gd<Object>>() {
            out.push(&object.get("hp"));
        }
    }
    out
}

#[godot_api]
impl VvBattleController {
    #[func]
    fn create(state: Variant, ledger: Variant, max_job_jp: i64, no_job: i64) -> Gd<Self> {
        let state_object = state.try_to::<Gd<Object>>().ok();
        let ledger_object = ledger.try_to::<Gd<Object>>().ok();
        Gd::from_init_fn(|base| Self {
            base,
            state: state_object,
            ledger: ledger_object,
            last_reward: Dictionary::new(),
            last_result: Dictionary::new(),
            battles_started: 0,
            max_job_jp,
            no_job,
        })
    }

    #[func]
    fn set_objects(&mut self, state: Variant, ledger: Variant) {
        self.state = state.try_to::<Gd<Object>>().ok();
        self.ledger = ledger.try_to::<Gd<Object>>().ok();
    }

    #[func]
    fn set_progress(
        &mut self,
        last_reward: Dictionary<Variant, Variant>,
        last_result: Dictionary<Variant, Variant>,
        battles_started: i64,
    ) {
        self.last_reward = last_reward;
        self.last_result = last_result;
        self.battles_started = battles_started;
    }

    #[func]
    fn last_reward(&self) -> Dictionary<Variant, Variant> {
        self.last_reward.clone()
    }

    #[func]
    fn last_result(&self) -> Dictionary<Variant, Variant> {
        self.last_result.clone()
    }

    #[func]
    fn battles_started(&self) -> i64 {
        self.battles_started
    }

    #[func]
    fn start_enemy(
        &mut self,
        enemy_kind: i64,
        world_hp: i64,
        world_max_hp: i64,
        ally_hp: Array<Variant>,
    ) {
        if let Some(state) = self.state.as_mut() {
            state.call(
                "start_enemy_encounter",
                &[
                    enemy_kind.to_variant(),
                    world_hp.to_variant(),
                    world_max_hp.to_variant(),
                    true.to_variant(),
                    ally_hp.to_variant(),
                ],
            );
        }
        self.battles_started += 1;
        self.last_reward = Dictionary::new();
        self.last_result = Dictionary::new();
    }

    #[func]
    fn start_trainer(&mut self, trainer_index: i64, ally_hp: Array<Variant>) {
        if let Some(state) = self.state.as_mut() {
            state.call(
                "start_trainer_encounter",
                &[trainer_index.to_variant(), ally_hp.to_variant()],
            );
        }
        self.battles_started += 1;
        self.last_reward = Dictionary::new();
        self.last_result = Dictionary::new();
    }

    /// Advance one frame and settle any pending reward through the ledger.
    #[func]
    fn tick(&mut self, mask: i64) -> Dictionary<Variant, Variant> {
        if let Some(state) = self.state.as_mut() {
            state.call("step", &[mask.to_variant()]);
        }
        self.settle()
    }

    /// Discrete pointer command shares the same reward ledger as fixed ticks.
    #[func]
    fn press(&mut self, button: GString) -> Dictionary<Variant, Variant> {
        if let Some(state) = self.state.as_mut() {
            state.call("press", &[button.to_variant()]);
        }
        self.settle()
    }

    #[func]
    fn job_progress_jp(&self, ally: i64, job: i64) -> i64 {
        let Some(state) = self.state.as_ref() else {
            return 0;
        };
        let job_progress = plain_array(&state.get("job_progress"));
        if ally < 0 || ally >= job_progress.len() as i64 {
            return 0;
        }
        let inner = plain_array(&job_progress.get(ally as usize).unwrap_or_default());
        if job < 0 || job >= inner.len() as i64 {
            return 0;
        }
        inner.get(job as usize).map(|value| to_i64(&value)).unwrap_or(0)
    }
}

impl VvBattleController {
    fn settle(&mut self) -> Dictionary<Variant, Variant> {
        let reward = match self.state.as_mut() {
            Some(state) => state.call("take_reward", &[]),
            None => return self.last_result.clone(),
        };
        let reward = reward
            .try_to::<Dictionary<Variant, Variant>>()
            .unwrap_or_default();
        if !reward.is_empty() {
            let claim = match self.ledger.as_mut() {
                Some(ledger) => ledger.call("claim", &[reward.to_variant()]),
                None => Variant::nil(),
            };
            let claim = claim
                .try_to::<Dictionary<Variant, Variant>>()
                .unwrap_or_default();
            let ok = claim
                .get("ok")
                .map(|value| value.try_to::<bool>().unwrap_or(false))
                .unwrap_or(false);
            if ok {
                self.apply_job_rewards();
                let mut last_reward = claim;
                let jp = reward
                    .get("jp_primary")
                    .map(|value| to_i64(&value))
                    .unwrap_or(2);
                last_reward.insert("jp", &jp.to_variant());
                self.last_reward = last_reward;
            }
        }
        let (ended, outcome, enemy_hp) = match self.state.as_ref() {
            Some(state) => (
                state.get("ended").try_to::<bool>().unwrap_or(false),
                state.get("outcome"),
                to_i64(&state.get("enemy_hp")),
            ),
            None => (false, Variant::nil(), 0),
        };
        if ended && self.last_result.is_empty() {
            let mut result = Dictionary::<Variant, Variant>::new();
            result.insert("outcome", &outcome);
            result.insert("reward", &self.last_reward.duplicate_shallow().to_variant());
            result.insert("ally_hp", &ally_hp_of(self.state.as_ref().unwrap()).to_variant());
            result.insert("enemy_hp", &enemy_hp.max(0).to_variant());
            self.last_result = result;
        }
        self.last_result.clone()
    }

    fn apply_job_rewards(&mut self) {
        let Some(state) = self.state.as_mut() else {
            return;
        };
        let allies = plain_array(&state.get("allies"));
        let mut data = state.get("data").try_to::<Gd<Object>>().ok();
        let mut job_progress = plain_array(&state.get("job_progress"));
        let secondary_jobs = plain_array(&state.get("secondary_jobs"));
        let max_job_jp = self.max_job_jp;
        let no_job = self.no_job;
        for ally in 0..allies.len() {
            let base = match data.as_mut() {
                Some(object) => to_i64(&object.call("base_job", &[(ally as i64).to_variant()])),
                None => 0,
            };
            let mut inner = plain_array(&job_progress.get(ally).unwrap_or_default());
            if (ally as i64) < job_progress.len() as i64 && base < inner.len() as i64 {
                let current = inner.get(base as usize).map(|value| to_i64(&value)).unwrap_or(0);
                inner.set(
                    base as usize,
                    &(current + 2).min(max_job_jp).to_variant(),
                );
            }
            let secondary = if (ally as i64) < secondary_jobs.len() as i64 {
                secondary_jobs
                    .get(ally)
                    .map(|value| to_i64(&value))
                    .unwrap_or(no_job)
            } else {
                no_job
            };
            if secondary != no_job && secondary < inner.len() as i64 {
                let current = inner
                    .get(secondary as usize)
                    .map(|value| to_i64(&value))
                    .unwrap_or(0);
                inner.set(
                    secondary as usize,
                    &(current + 1).min(max_job_jp).to_variant(),
                );
            }
            if ally < job_progress.len() {
                job_progress.set(ally, &inner.to_variant());
            }
        }
        state.set("job_progress", &job_progress.to_variant());
    }
}

use godot::prelude::*;

/// Idempotent reward bookkeeping for battle victories.
///
/// The legacy engine pays a won encounter exactly once because the battle
/// object is dropped when the victory timer ends. The Godot battle scene can
/// receive duplicate confirmations (button + keyboard + touch) or be restarted
/// by a presenter, so the ledger keeps the same guarantee by encounter id.
///
/// The public GDScript fields (`claimed`, `coins_total`, `claims`) stay on the
/// shim, which mirrors them into this instance before and after every call.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRewardLedger {
    base: Base<RefCounted>,
    claimed: Dictionary<Variant, Variant>,
    coins_total: i64,
    claims: i64,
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

#[godot_api]
impl VvRewardLedger {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self {
            base,
            claimed: Dictionary::new(),
            coins_total: 0,
            claims: 0,
        })
    }

    #[func]
    fn set_state(
        &mut self,
        claimed: Dictionary<Variant, Variant>,
        coins_total: i64,
        claims: i64,
    ) {
        self.claimed = claimed;
        self.coins_total = coins_total;
        self.claims = claims;
    }

    #[func]
    fn claimed(&self) -> Dictionary<Variant, Variant> {
        self.claimed.clone()
    }

    #[func]
    fn coins_total(&self) -> i64 {
        self.coins_total
    }

    #[func]
    fn claims(&self) -> i64 {
        self.claims
    }

    #[func]
    fn has_claimed(&self, encounter_id: GString) -> bool {
        !encounter_id.is_empty() && self.claimed.contains_key(&encounter_id.to_variant())
    }

    /// Returns {"ok": true, ...} the first time an encounter id is seen and
    /// {"ok": false, "reason": "already_claimed"} afterwards.
    #[func]
    fn claim(&mut self, reward: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        let encounter_id = reward
            .get("encounter_id")
            .map(|value| value.stringify())
            .unwrap_or_default();
        if !encounter_id.is_empty()
            && self
                .claimed
                .contains_key(&encounter_id.to_variant())
        {
            let mut out = Dictionary::<Variant, Variant>::new();
            out.insert("ok", &false.to_variant());
            out.insert("reason", &"already_claimed".to_variant());
            out.insert("encounter_id", &encounter_id.to_variant());
            return out;
        }
        if !encounter_id.is_empty() {
            self.claimed.insert(
                &encounter_id.to_variant(),
                &reward.duplicate_deep().to_variant(),
            );
        }
        let coins = reward
            .get("coins")
            .map(|value| to_i64(&value))
            .unwrap_or(0);
        self.coins_total += coins;
        self.claims += 1;
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("ok", &true.to_variant());
        out.insert("encounter_id", &encounter_id.to_variant());
        out.insert("coins", &coins.to_variant());
        out.insert("coins_total", &self.coins_total.to_variant());
        out
    }
}

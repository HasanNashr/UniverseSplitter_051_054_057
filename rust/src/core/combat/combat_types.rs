use godot::prelude::*;

/// Shared vocabulary for the Phase 6 combat core.
///
/// The GDScript enums, PHASE_NAMES and BTN_* constants stay in combat_types.gd;
/// the enum ordinals they describe are mirrored here as private values so the
/// Rust helpers can answer without touching the script.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvCombatTypes {
    base: Base<RefCounted>,
}

const PHASE_NAMES: [&str; 9] = [
    "intro", "menu", "strike", "player", "enemy", "resolve", "broken", "won", "lost",
];
const SKILL_ATTACK: i64 = 0;
const SKILL_HEAVY: i64 = 1;
const SKILL_HEAL: i64 = 2;
const SKILL_GUARD: i64 = 3;
const STATUS_NONE: i64 = 0;
const STATUS_BURN: i64 = 1;
const STATUS_POISON: i64 = 2;

#[godot_api]
impl VvCombatTypes {
    #[func]
    pub(crate) fn phase_name(phase: i64) -> GString {
        if phase < 0 || phase >= PHASE_NAMES.len() as i64 {
            return "unknown".into();
        }
        PHASE_NAMES[phase as usize].into()
    }

    #[func]
    fn phase_from_name(name: GString) -> i64 {
        let text = name.to_string();
        PHASE_NAMES
            .iter()
            .position(|entry| *entry == text)
            .map(|index| index as i64)
            .unwrap_or(-1)
    }

    #[func]
    fn skill_kind_name(kind: i64) -> GString {
        match kind {
            SKILL_ATTACK => "Attack".into(),
            SKILL_HEAVY => "Heavy".into(),
            SKILL_HEAL => "Heal".into(),
            SKILL_GUARD => "Guard".into(),
            _ => "?".into(),
        }
    }

    /// Parse the contract's Rust-debug status field, e.g.
    /// `{'__some__': {'__path__': 'StatusEffect::Burn'}}`.
    #[func]
    pub(crate) fn status_from_contract(value: Variant) -> i64 {
        if value.is_nil() {
            return STATUS_NONE;
        }
        let text = value.stringify().to_string();
        if text.contains("Burn") {
            return STATUS_BURN;
        }
        if text.contains("Poison") {
            return STATUS_POISON;
        }
        STATUS_NONE
    }

    #[func]
    fn status_name(status: i64) -> GString {
        match status {
            STATUS_BURN => "Burn".into(),
            STATUS_POISON => "Poison".into(),
            _ => "None".into(),
        }
    }

    #[func]
    pub(crate) fn status_label(status: i64) -> GString {
        match status {
            STATUS_BURN => "Bakar".into(),
            STATUS_POISON => "Racun".into(),
            _ => "".into(),
        }
    }
}

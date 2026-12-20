use godot::prelude::*;
use crate::core::math_model::math_rules::VvMathRules;

/// Numeric battle rules ported one-to-one from `game_wasm/src/lib.rs`.
///
/// The constants and the TUNING-backed static vars stay in battle_rules.gd;
/// values that come from the GameTuning resource (JP_PER_LEVEL, the default
/// enemy profile) are passed in by the shim so the resource stays the single
/// source of truth. The legacy profile table and foe names are mirrored here
/// as private values, like the other ported classes do.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBattleRules {
    base: Base<RefCounted>,
}

const WEAK_ATTACK: i64 = 1;
const WEAK_HEAVY: i64 = 2;
const SKILL_ATTACK: i64 = 0;
const SKILL_HEAVY: i64 = 1;

/// Rust-style truncating integer division (Rust `i32 / i32` truncates toward
/// zero, GDScript integer division does the same).
fn idiv(a: i64, b: i64) -> i64 {
    if a >= 0 {
        a / b
    } else {
        -((-a) / b)
    }
}

fn foe_name_for(kind: i64) -> &'static str {
    match kind {
        0 => "Lumut Liar",
        1 => "Roh Danau",
        2 => "Kelelawar Gua",
        3 => "Pengawas",
        4 => "Penjaga Prisma",
        5 => "Arus Penjaga",
        6 => "Gema Karang",
        _ => "Makhluk Liar",
    }
}

#[godot_api]
impl VvBattleRules {
    /// The signed component is mathematical. Only the separate damage bonus
    /// is rounded and capped. Reject invalid profiles before integer conversion.
    #[func]
    pub(crate) fn vector_effect(
        skill: Vector2, field: Vector2, axis: Vector2, boost: i64, cap: i64,
    ) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        if cap <= 0 || boost < 0 || ![skill, field, axis].iter().all(|v| v.is_finite()) {
            return out;
        }
        let scalar = 1.0 + 0.5 * boost as f64;
        let result = field + skill * scalar as f32;
        let unit = VvMathRules::normalize(axis);
        let signed = VvMathRules::dot(result, unit);
        let projection = VvMathRules::project_onto(result, axis);
        if !result.is_finite() || !signed.is_finite() || !projection.is_finite()
            || unit == Vector2::ZERO {
            return out;
        }
        let bonus = (signed + 1e-6).floor().clamp(0.0, cap.min(100) as f64) as i64;
        out.insert("backend", "rust");
        out.insert("skill", skill);
        out.insert("field", field);
        out.insert("scalar", scalar);
        out.insert("result", result);
        out.insert("unit", unit);
        out.insert("signed", signed);
        out.insert("projection", projection);
        out.insert("bonus", bonus);
        out
    }

    /// `boosted(v, b) = v * (10 + 5b) / 10` with Rust integer division.
    #[func]
    pub(crate) fn boosted(value: i64, boost: i64) -> i64 {
        idiv(value * (10 + 5 * boost), 10)
    }

    /// `weakness_for(kind)`.
    #[func]
    pub(crate) fn weakness_for(kind: i64) -> i64 {
        match kind {
            0 => WEAK_ATTACK,
            1 => WEAK_HEAVY,
            2 => WEAK_ATTACK | WEAK_HEAVY,
            4 | 5 | 6 => WEAK_HEAVY,
            _ => 0,
        }
    }

    #[func]
    pub(crate) fn weakness_bit(skill_kind: i64) -> i64 {
        match skill_kind {
            SKILL_ATTACK => WEAK_ATTACK,
            SKILL_HEAVY => WEAK_HEAVY,
            _ => 0,
        }
    }

    #[func]
    pub(crate) fn foe_name(kind: i64) -> GString {
        foe_name_for(kind).into()
    }

    /// `foe_coin_reward(kind)`.
    #[func]
    pub(crate) fn foe_coin_reward(kind: i64) -> i64 {
        if kind == 6 {
            return 20;
        }
        if kind == 5 {
            return 15;
        }
        5
    }

    /// Enemy battle profile `[speed, atk]`; unknown kinds use the tuning
    /// defaults passed by the shim.
    #[func]
    pub(crate) fn enemy_profile(
        kind: i64,
        default_speed: f64,
        default_atk: i64,
    ) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        let (speed, atk) = match kind {
            1 => (8.0, 13),
            2 => (8.5, 15),
            5 => (9.0, 16),
            6 => (9.5, 18),
            _ => (default_speed, default_atk),
        };
        out.push(&speed.to_variant());
        out.push(&atk.to_variant());
        out
    }

    /// Ringkasan kelemahan seperti `weakness_text`; "?" sampai ikon terungkap.
    #[func]
    fn weakness_text(weak: i64, revealed: i64) -> GString {
        let mut parts: Vec<String> = Vec::new();
        for (bit, label) in [(WEAK_ATTACK, "Serang"), (WEAK_HEAVY, "Berat")] {
            if weak & bit == 0 {
                continue;
            }
            let mark = if revealed & bit != 0 { "v" } else { "?" };
            parts.push(format!("{label} {mark}"));
        }
        if parts.is_empty() {
            return "tidak ada".into();
        }
        GString::from(parts.join(" · ").as_str())
    }

    #[func]
    pub(crate) fn job_level(jp: i64, jp_per_level: i64) -> i64 {
        1 + jp / jp_per_level
    }

    /// Damage helpers shared by the core and the UI preview.
    #[func]
    fn preview_damage(power: i64, atk: i64, boost: i64, broken: bool) -> Dictionary<Variant, Variant> {
        let dmg = Self::boosted(power + atk / 2, boost);
        let normal = if broken { dmg * 3 / 2 } else { dmg };
        let precise = if broken {
            dmg * 5 / 4 * 3 / 2
        } else {
            dmg * 5 / 4
        };
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("normal", &normal.to_variant());
        out.insert("precise", &precise.to_variant());
        out
    }

    #[func]
    fn incoming_damage(enemy_atk: i64, target_def: i64, talisman: i64, guarding: bool) -> i64 {
        let armor = if talisman == 2 { 3 } else { 0 };
        let mut dmg = (enemy_atk - target_def / 2 - armor).max(1);
        if guarding {
            dmg = (dmg / 2).max(1);
        }
        dmg
    }
}

use godot::prelude::*;

/// Shared gameplay tuning defaults (Rust side of game_tuning.gd).
///
/// The `@export` fields stay on the GDScript Resource: the .tres points at the
/// script and the inspector edits it. This class owns the canonical default
/// table; the shim calls `apply_defaults` from `_init`, before the .tres values
/// are restored, so a stored value always wins and behaviour never changes.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvGameTuning {
    base: Base<RefCounted>,
}

/// Every default in declaration order, keyed by its GDScript property name.
/// Types matter: GDScript `int` properties need Int variants, `float`
/// properties need Float variants, or the typed assignment fails.
fn default_entries() -> Vec<(&'static str, Variant)> {
    vec![
        // Movement (PlayerMover).
        ("box_min", Vector2::new(2.0, 2.0).to_variant()),
        ("box_max", Vector2::new(13.9, 13.9).to_variant()),
        ("walk_speed", 0.9f64.to_variant()),
        ("sprint_speed", 1.5f64.to_variant()),
        ("ice_walk_speed", 1.1f64.to_variant()),
        ("ice_sprint_speed", 1.9f64.to_variant()),
        ("sprint_start_min", 8.0f64.to_variant()),
        ("sprint_drain", 0.15f64.to_variant()),
        ("stamina_regen", 0.1f64.to_variant()),
        ("stamina_max", 100.0f64.to_variant()),
        ("moving_threshold", 0.25f64.to_variant()),
        ("cam_view", Vector2::new(240.0, 160.0).to_variant()),
        ("cam_lerp", 0.18f64.to_variant()),
        ("cam_snap", 0.4f64.to_variant()),
        // World interaction / encounters (WorldController).
        ("interact_radius", 24.0f64.to_variant()),
        ("portal_lock_ticks", 24i64.to_variant()),
        ("encounter_contact", 14.0f64.to_variant()),
        ("trainer_engage", 40.0f64.to_variant()),
        ("trainer_range", 72.0f64.to_variant()),
        ("trainer_fov_cos", 0.8660254f64.to_variant()),
        ("puzzle_radius", 44.0f64.to_variant()),
        ("crate_push_cooldown", 12i64.to_variant()),
        ("crate_probe_offset", 3.0f64.to_variant()),
        ("route_waypoint_tolerance", 1.5f64.to_variant()),
        ("route_direction_threshold", 0.35f64.to_variant()),
        ("route_stuck_ticks", 180i64.to_variant()),
        ("route_stuck_distance", 0.02f64.to_variant()),
        // Battle (BattleRules / BattleState).
        ("max_ap", 5i64.to_variant()),
        ("max_bp", 5i64.to_variant()),
        ("max_boost", 3i64.to_variant()),
        ("break_max", 3i64.to_variant()),
        ("max_job_jp", 12i64.to_variant()),
        ("jp_per_level", 4i64.to_variant()),
        ("strike_time", 24i64.to_variant()),
        ("strike_window_min", 6i64.to_variant()),
        ("strike_window_max", 12i64.to_variant()),
        ("dodge_window", 10i64.to_variant()),
        ("parry_window", 5i64.to_variant()),
        ("assist_strike_min", 3i64.to_variant()),
        ("assist_strike_max", 18i64.to_variant()),
        ("assist_parry_window", 13i64.to_variant()),
        ("assist_dodge_window", 21i64.to_variant()),
        ("enemy_default_speed", 7.5f64.to_variant()),
        ("enemy_default_atk", 11i64.to_variant()),
        ("trainer_hp", 50i64.to_variant()),
        ("trainer_atk", 8i64.to_variant()),
        ("trainer_speed", 6.5f64.to_variant()),
        // Battle pacing (BattleState).
        ("battle_start_ap", 3i64.to_variant()),
        ("battle_start_bp", 1i64.to_variant()),
        ("opening_strike_damage", 15i64.to_variant()),
        ("quick_attack_power", 8i64.to_variant()),
        ("parry_counter_power", 5i64.to_variant()),
        ("intro_timer", 50i64.to_variant()),
        ("strike_anim_timer", 30i64.to_variant()),
        ("quick_attack_timer", 25i64.to_variant()),
        ("guard_timer", 20i64.to_variant()),
        ("enemy_attack_anim_timer", 35i64.to_variant()),
        ("break_timer", 35i64.to_variant()),
        ("enemy_windup_timer", 45i64.to_variant()),
        ("victory_timer", 40i64.to_variant()),
        ("defeat_timer", 50i64.to_variant()),
        ("boss_awaken_atk_bonus", 4i64.to_variant()),
        ("boss_awaken_speed_bonus", 1.5f64.to_variant()),
    ]
}

#[godot_api]
impl VvGameTuning {
    /// Write every default onto the given tuning resource. Called by the shim
    /// in `_init`; the .tres restores stored values afterwards.
    #[func]
    fn apply_defaults(target: Gd<Object>) {
        let mut target = target;
        for (key, value) in default_entries() {
            target.set(key, &value);
        }
    }

    /// Every tuning default keyed by its GDScript property name.
    #[func]
    fn defaults() -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        for (key, value) in default_entries() {
            out.insert(key, &value);
        }
        out
    }

    /// One default by property name; null when the key is unknown.
    #[func]
    fn default_value(name: GString) -> Variant {
        let wanted = name.to_string();
        default_entries()
            .into_iter()
            .find(|(key, _)| *key == wanted)
            .map(|(_, value)| value)
            .unwrap_or(Variant::nil())
    }

    /// Property names in declaration order.
    #[func]
    fn keys() -> Array<Variant> {
        default_entries()
            .iter()
            .map(|(key, _)| GString::from(*key).to_variant())
            .collect()
    }
}

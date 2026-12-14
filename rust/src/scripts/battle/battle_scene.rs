use godot::classes::Input;
use godot::global::Key;
use godot::prelude::*;

/// Port of the pure logic of `scripts/battle/battle_scene.gd`.
///
/// The battle screen stays a Control node in GDScript: it binds the scene
/// skeleton, wires signals and draws. This helper owns the pieces that are
/// plain computation - input mask, order line, stance odds text, party HP
/// text, responsive metrics and the skill -> effect mapping - so they can be
/// tested without a scene tree.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBattleScene {
    base: Base<RefCounted>,
}

// CombatTypes.BTN_* mirrored privately; the constants stay in GDScript.
const BTN_UP: i64 = 1;
const BTN_DOWN: i64 = 2;
const BTN_LEFT: i64 = 4;
const BTN_RIGHT: i64 = 8;
const BTN_A: i64 = 16;
const BTN_B: i64 = 32;
const BTN_P: i64 = 64;

// CombatTypes.SkillKind: ATTACK 0, HEAVY 1, HEAL 2, GUARD 3.
const SKILL_HEAVY: i64 = 1;
const SKILL_HEAL: i64 = 2;
const SKILL_GUARD: i64 = 3;

// TurnScheduler.ENEMY.
const ENEMY: i64 = -1;

// CombatTypes.Phase: INTRO 0, MENU 1, PLAYER_PREP 2, PLAYER_ANIM 3,
// ENEMY_WINDUP 4, ENEMY_ANIM 5, BROKEN 6, WON 7, LOST 8.
const PHASE_PLAYER_PREP: i64 = 2;
const PHASE_ENEMY_WINDUP: i64 = 4;

/// GDScript `int(value)` for numbers coming out of an Array.
fn variant_to_int(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    0
}

#[godot_api]
impl VvBattleScene {
    /// Keyboard/gamepad mask for one 60 Hz tick.
    #[func]
    fn keyboard_mask() -> i64 {
        let input = Input::singleton();
        let mut mask = 0i64;
        if input.is_action_pressed("ui_up") || input.is_physical_key_pressed(Key::W) {
            mask |= BTN_UP;
        }
        if input.is_action_pressed("ui_down") || input.is_physical_key_pressed(Key::S) {
            mask |= BTN_DOWN;
        }
        if input.is_action_pressed("ui_left") || input.is_physical_key_pressed(Key::A) {
            mask |= BTN_LEFT;
        }
        if input.is_action_pressed("ui_right") || input.is_physical_key_pressed(Key::D) {
            mask |= BTN_RIGHT;
        }
        if input.is_action_pressed("ui_accept") || input.is_physical_key_pressed(Key::SPACE) {
            mask |= BTN_A;
        }
        if input.is_physical_key_pressed(Key::B) || input.is_physical_key_pressed(Key::Q) {
            mask |= BTN_B;
        }
        if input.is_physical_key_pressed(Key::P) || input.is_physical_key_pressed(Key::G) {
            mask |= BTN_P;
        }
        mask
    }

    /// Command requested by one timing input event; "" when the event is not
    /// a timing command for the current phase. Key codes stay in GDScript.
    #[func]
    fn timing_command(
        phase: i64,
        accept_pressed: bool,
        is_key: bool,
        dodge_key: bool,
        parry_key: bool,
    ) -> GString {
        if phase == PHASE_PLAYER_PREP && accept_pressed {
            return GString::from("timing");
        }
        if phase == PHASE_ENEMY_WINDUP && is_key {
            if dodge_key {
                return GString::from("dodge");
            }
            if parry_key {
                return GString::from("parry");
            }
        }
        GString::from("")
    }

    /// SkillKind -> supplied effect. Only the four kinds the engine has.
    #[func]
    fn effect_for(kind: i64) -> GString {
        match kind {
            SKILL_HEAVY => GString::from("vfx_impact"),
            SKILL_HEAL => GString::from("vfx_healing"),
            SKILL_GUARD => GString::from("vfx_shield"),
            _ => GString::from("vfx_crystal_slash"),
        }
    }

    /// "Serang X% / Bertahan Y%" for the Markov stance label.
    #[func]
    fn stance_text(attack: f64, defend: f64) -> GString {
        GString::from(
            format!(
                "Serang {:.0}% / Bertahan {:.0}%",
                attack * 100.0,
                defend * 100.0
            )
            .as_str(),
        )
    }

    /// Party card HP line: "hp/max" plus the KO marker.
    #[func]
    fn party_hp_text(hp: i64, max_hp: i64, downed: bool) -> GString {
        if downed {
            return GString::from(format!("{}/{} · KO", hp, max_hp).as_str());
        }
        GString::from(format!("{}/{}", hp, max_hp).as_str())
    }

    /// "Giliran: A > B > ..." for the next four turns from `turn` on.
    #[func]
    fn order_text(
        order: Array<Variant>,
        turn: i64,
        foe_name: GString,
        ally_names: Array<Variant>,
    ) -> GString {
        let mut names: Vec<String> = Vec::new();
        let start = turn.max(0) as usize;
        for index in start..order.len() {
            let entry = order
                .get(index)
                .map(|value| variant_to_int(&value))
                .unwrap_or(0);
            if entry == ENEMY {
                names.push(foe_name.to_string());
            } else {
                names.push(
                    ally_names
                        .get(entry.max(0) as usize)
                        .and_then(|value| value.try_to::<GString>().ok())
                        .map(|value| value.to_string())
                        .unwrap_or_default(),
                );
            }
        }
        let joined = names
            .iter()
            .take(4)
            .cloned()
            .collect::<Vec<String>>()
            .join("  >  ");
        GString::from(format!("Giliran: {}", joined).as_str())
    }

    /// Responsive layout numbers used by `_apply_responsive()`.
    #[func]
    fn responsive_metrics(size: Vector2) -> Dictionary<Variant, Variant> {
        let compact = size.x < 680.0 || size.y < 460.0;
        let short = size.y < 500.0;
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("compact", &compact.to_variant());
        out.insert("short", &short.to_variant());
        out.insert("margin", &(if compact { 12i64 } else { 22i64 }).to_variant());
        out.insert(
            "margin_vertical",
            &(if compact { 8i64 } else { 16i64 }).to_variant(),
        );
        out.insert("separation", &(if short { 4i64 } else { 8i64 }).to_variant());
        out.insert("hint_visible", &(size.y >= 480.0).to_variant());
        out.insert(
            "foe_font",
            &(if compact { 18i64 } else { 22i64 }).to_variant(),
        );
        out.insert(
            "hp_width",
            &(if compact { 130i64 } else { 210i64 }).to_variant(),
        );
        out.insert("lower_vertical", &(size.x < 680.0).to_variant());
        out.insert("resources_vertical", &(size.x < 680.0).to_variant());
        out.insert("party_columns", &2i64.to_variant());
        out.insert(
            "arena_height",
            &(if short { 88i64 } else { 150i64 }).to_variant(),
        );
        out.insert(
            "command_button_height",
            &(if short { 32i64 } else { 40i64 }).to_variant(),
        );
        out.insert(
            "skill_button_height",
            &(if short { 30i64 } else { 38i64 }).to_variant(),
        );
        out.insert(
            "message_font",
            &(if short { 12i64 } else { 14i64 }).to_variant(),
        );
        out.insert(
            "message_height",
            &(if short { 14i64 } else { 20i64 }).to_variant(),
        );
        out.insert("portrait_visible", &(!compact).to_variant());
        out.insert("role_visible", &(!compact).to_variant());
        out.insert("hp_label_visible", &(!short).to_variant());
        out.insert("panel_short", &short.to_variant());
        out
    }
}

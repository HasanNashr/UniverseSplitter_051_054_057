use godot::classes::{ResourceLoader, SpriteFrames};
use godot::prelude::*;

/// Port of `scripts/battle/enemy_presentation.gd`.
///
/// Maps verified combat identities to the accepted Vol.3 SpriteFrames.
/// FRAMES_PATH, LEGACY_FRAMES_PATH, the kind constants and the `_frames`
/// cache stay in the GDScript file; this helper owns the identity ->
/// animation mapping and the resource load. Nothing here touches combat
/// state.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvEnemyPresentation {
    base: Base<RefCounted>,
}

const BOSS_KIND: i64 = 4;
const BAT_KIND: i64 = 1;

#[godot_api]
impl VvEnemyPresentation {
    /// Looping idle animation, or "" when this kind keeps its existing art.
    #[func]
    fn idle_animation(kind: i64, _phase_two: bool) -> StringName {
        if kind == BOSS_KIND {
            return StringName::from("boss_idle");
        }
        if kind == BAT_KIND {
            return StringName::from("kind_1");
        }
        StringName::from("")
    }

    /// One-shot animation when the enemy acts (the boss strip is a charge cue).
    #[func]
    fn attack_animation(kind: i64, _phase_two: bool) -> StringName {
        if kind == BOSS_KIND {
            return StringName::from("boss_attack");
        }
        StringName::from("")
    }

    /// One-shot hurt reaction, only where the pack supplies one AND the
    /// identity matches. The slime hurt strip is staged (no slime enemy yet).
    #[func]
    fn hurt_animation(_kind: i64) -> StringName {
        StringName::from("")
    }

    /// Legacy animation name for the original 32x32 enemy sheet.
    #[func]
    fn legacy_animation(kind: i64) -> StringName {
        StringName::from(format!("kind_{}", kind.rem_euclid(4)).as_str())
    }

    /// `load(path) as SpriteFrames`, shared by `frames()` and `legacy_frames()`.
    /// The GDScript shim keeps the cache, so this never stores engine values.
    #[func]
    fn load_frames(path: GString) -> Option<Gd<SpriteFrames>> {
        let mut loader = ResourceLoader::singleton();
        if !loader.exists(&path) {
            return None;
        }
        let resource = loader.load(&path)?;
        resource.try_cast::<SpriteFrames>().ok()
    }
}

use godot::prelude::*;

/// Pure planning behind the M7 battle preview capture.
///
/// The Node keeps the BattleScene, the command path and the PNG writes; this
/// helper resolves the shot directory, the attack shot key and the
/// presentation probe plan. BATTLE stays in GDScript.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunM7AnimationBattleCapture {
    base: Base<RefCounted>,
}

const SHOT_DIR_PREFIX: &str = "--shot-dir=";

fn arg_text(arg: &Variant) -> String {
    arg.try_to::<GString>()
        .map(|value| value.to_string())
        .unwrap_or_default()
}

#[godot_api]
impl VvRunM7AnimationBattleCapture {
    /// Mirror of the `--shot-dir=` scan: the last occurrence wins.
    #[func]
    fn shot_dir(args: Array<Variant>) -> GString {
        let mut dir = String::new();
        for arg in args.iter_shared() {
            let text = arg_text(&arg);
            if let Some(rest) = text.strip_prefix(SHOT_DIR_PREFIX) {
                dir = rest.to_string();
            }
        }
        GString::from(dir.as_str())
    }

    /// `real-attack-ally%d`.
    #[func]
    fn attack_shot(attacker: i64) -> GString {
        GString::from(format!("real-attack-ally{}", attacker).as_str())
    }

    /// Presentation probes forced through the arena: ally index, animation
    /// and shot name, in capture order.
    #[func]
    fn probe_plan() -> Array<Variant> {
        let entries: [(i64, &str, &str); 3] = [
            (3, "cast", "sari-cast-probe"),
            (0, "attack", "vektor-attack-probe"),
            (1, "attack", "lina-attack-probe"),
        ];
        let mut out = Array::<Variant>::new();
        for (index, animation, shot) in entries {
            let mut entry = Dictionary::<Variant, Variant>::new();
            entry.insert("index", &index.to_variant());
            entry.insert("animation", &GString::from(animation).to_variant());
            entry.insert("shot", &GString::from(shot).to_variant());
            out.push(&entry.to_variant());
        }
        out
    }
}

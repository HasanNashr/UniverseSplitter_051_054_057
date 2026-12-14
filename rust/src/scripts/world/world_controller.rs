use godot::prelude::*;

/// Port of `scripts/world/world_controller.gd`: fixed-step world controller.
///
/// The script stays the Node that owns sequencing, signals, interaction and the
/// mutable `WorldState`. This helper owns the pure rules it consults every tick:
/// pixel -> tile conversion, entity centres, trainer patrol position/direction,
/// merchant proximity, the interaction context text and edge-triggered button
/// consumption.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvWorldController {
    base: Base<RefCounted>,
}

const TILE: f64 = 16.0;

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

fn array_field(dict: &Dictionary<Variant, Variant>, key: &str) -> Array<Variant> {
    dict.get(key).map(plain_array).unwrap_or_default()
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
    String::new()
}

fn number_at(values: &Array<Variant>, index: usize) -> f64 {
    values.get(index).map(|value| to_float(&value)).unwrap_or(0.0)
}

#[godot_api]
impl VvWorldController {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self { base })
    }

    #[func]
    fn tile_of(px: Vector2) -> Vector2i {
        Vector2i::new(
            (px.x as f64 / TILE).floor() as i32,
            (px.y as f64 / TILE).floor() as i32,
        )
    }

    /// Interaction centre of an entity record (center > tile > position).
    /// Records carrying only a trainer patrol are resolved by
    /// `trainer_position` on the GDScript side.
    #[func]
    fn center_of(rec: Dictionary<Variant, Variant>) -> Vector2 {
        if let Some(value) = rec.get("center") {
            let c = plain_array(value);
            return Vector2::new(number_at(&c, 0) as f32, number_at(&c, 1) as f32);
        }
        if let Some(value) = rec.get("tile") {
            let t = plain_array(value);
            return Vector2::new(
                (number_at(&t, 0) * TILE + 8.0) as f32,
                (number_at(&t, 1) * TILE + 8.0) as f32,
            );
        }
        if let Some(value) = rec.get("position") {
            let p = plain_array(value);
            return Vector2::new(
                number_at(&p, 0) as f32 + 8.0,
                number_at(&p, 1) as f32 + 8.0,
            );
        }
        Vector2::ZERO
    }

    #[func]
    fn patrol_point(patrol: Dictionary<Variant, Variant>, key: GString) -> Vector2 {
        let p = array_field(&patrol, key.to_string().as_str());
        Vector2::new(number_at(&p, 0) as f32 + 8.0, number_at(&p, 1) as f32 + 8.0)
    }

    /// Trainer actor position: walks between patrol.a and patrol.b. The phase
    /// is derived from the global tick, so it is deterministic and needs no
    /// extra save state.
    #[func]
    fn trainer_position(rec: Dictionary<Variant, Variant>, ticks: i64, speed: f64) -> Vector2 {
        let patrol = rec.get("patrol").map(dict_of).unwrap_or_default();
        if patrol.is_empty() {
            return Self::center_of(rec);
        }
        let pa = Self::patrol_point(patrol.clone(), "a".into());
        let pb = Self::patrol_point(patrol, "b".into());
        let span = (pa - pb).length() as f64;
        if span < 1.0 {
            return pa;
        }
        let travel = (ticks as f64 * speed) % (span * 2.0);
        let t = if travel <= span {
            travel / span
        } else {
            (span * 2.0 - travel) / span
        };
        pa + (pb - pa) * t as f32
    }

    /// Unit direction of the current patrol leg (facing and the FOV cone).
    #[func]
    fn trainer_direction(rec: Dictionary<Variant, Variant>, ticks: i64, speed: f64) -> Vector2 {
        let patrol = rec.get("patrol").map(dict_of).unwrap_or_default();
        if patrol.is_empty() {
            return Vector2::ZERO;
        }
        let pa = Self::patrol_point(patrol.clone(), "a".into());
        let pb = Self::patrol_point(patrol, "b".into());
        let span = (pa - pb).length() as f64;
        if span < 1.0 {
            return Vector2::ZERO;
        }
        let travel = (ticks as f64 * speed) % (span * 2.0);
        if travel <= span {
            (pb - pa).normalized()
        } else {
            (pa - pb).normalized()
        }
    }

    #[func]
    fn is_near_merchant(nearest: Dictionary<Variant, Variant>) -> bool {
        nearest
            .get("kind")
            .map(|value| to_text(&value) == "npc")
            .unwrap_or(false)
            && nearest
                .get("name")
                .map(|value| to_text(&value).to_lowercase().contains("pedagang"))
                .unwrap_or(false)
    }

    /// `_consume_interact` / `_consume_path`: edge-triggered button press.
    /// Returns {"pressed", "queued"} - the shim stores `queued` back.
    #[func]
    fn consume_press(
        mask: i64,
        prev_mask: i64,
        external_mask: i64,
        queued: bool,
        bit: i64,
    ) -> Dictionary<Variant, Variant> {
        let mut pressed = false;
        if external_mask >= 0 {
            pressed = (mask & bit) != 0 && (prev_mask & bit) == 0;
        }
        let mut queued_left = queued;
        if queued_left {
            pressed = true;
            queued_left = false;
        }
        let mut out = Dictionary::new();
        out.insert("pressed", &pressed.to_variant());
        out.insert("queued", &queued_left.to_variant());
        out
    }

    /// Presentation readout of the interaction targets used by field input.
    /// `puzzle_name` is resolved by the shim from `puzzle_kind()`.
    #[func]
    fn interaction_context(
        nearest: Dictionary<Variant, Variant>,
        puzzle_name: GString,
    ) -> Dictionary<Variant, Variant> {
        let puzzle_name = puzzle_name.to_string();
        if nearest.is_empty() {
            if puzzle_name.is_empty() {
                return Dictionary::new();
            }
            let mut out = Dictionary::new();
            out.insert("action", &"Periksa".to_variant());
            out.insert("name", &GString::from(puzzle_name.as_str()).to_variant());
            out.insert("key", &"F".to_variant());
            return out;
        }
        let kind = nearest
            .get("kind")
            .map(|value| to_text(&value))
            .unwrap_or_default();
        let name = nearest
            .get("name")
            .map(|value| to_text(&value))
            .unwrap_or_default();
        let action = match kind.as_str() {
            "npc" => "Bicara",
            "sign" => "Baca",
            "chest" => "Buka",
            _ => "",
        };
        let mut out = Dictionary::new();
        out.insert("action", &GString::from(action).to_variant());
        out.insert("name", &GString::from(name.as_str()).to_variant());
        out.insert("key", &"E".to_variant());
        let mut alternate: Vec<String> = Vec::new();
        if !puzzle_name.is_empty() {
            alternate.push(format!("F · {}", puzzle_name));
        }
        if Self::is_near_merchant(nearest.clone()) {
            alternate.push("M · Belanja di Inventori".to_string());
        } else if kind == "npc" {
            let npc = nearest.get("data").map(dict_of).unwrap_or_default();
            let path = npc.get("path_action").map(dict_of).unwrap_or_default();
            let path_name = path
                .get("name")
                .map(|value| to_text(&value))
                .unwrap_or_default();
            if !path_name.is_empty() {
                alternate.push(format!("P · {}", path_name));
            }
        }
        if !alternate.is_empty() {
            out.insert("alternate", &alternate.join("   ").to_variant());
        }
        out
    }

    /// `cmd.split(":", true, 1)` -> {"head", "arg"} for the QA command parsers.
    #[func]
    fn split_command(cmd: GString) -> Dictionary<Variant, Variant> {
        let text = cmd.to_string();
        let mut parts = text.splitn(2, ':');
        let head = parts.next().unwrap_or("").to_string();
        let arg = parts.next().unwrap_or("").to_string();
        let mut out = Dictionary::new();
        out.insert("head", &GString::from(head.as_str()).to_variant());
        out.insert("arg", &GString::from(arg.as_str()).to_variant());
        out
    }

    /// Reward toast: coins plus the tonic suffix only when tonics > 0.
    #[func]
    fn reward_toast(coins: i64, tonics: i64) -> GString {
        let suffix = if tonics > 0 {
            format!(", {} tonik", tonics)
        } else {
            String::new()
        };
        GString::from(format!("Hadiah: {} koin{}", coins, suffix).as_str())
    }
}

use godot::prelude::*;

/// Port of `scripts/world/world_visuals.gd`: asset lookup for the high-density
/// presentation.
///
/// The script stays a RefCounted static table (texture preloads, the per-NPC
/// override cache and ResourceLoader access). This helper owns the pure index
/// and path decisions: hero direction/frame, NPC archetype index, the
/// per-NPC override slug and the prop clamp.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvWorldVisuals {
    base: Base<RefCounted>,
}

fn posmod(a: i64, b: i64) -> i64 {
    if b == 0 {
        return 0;
    }
    let r = a % b;
    if r < 0 {
        r + b
    } else {
        r
    }
}

fn to_int(value: &Variant) -> i64 {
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

#[godot_api]
impl VvWorldVisuals {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self { base })
    }

    /// `hero()` direction row: 0 down, 1 left, 2 right, 3 up.
    #[func]
    fn hero_direction(facing: Vector2) -> i64 {
        if facing.y < -0.5 {
            3
        } else if facing.x < -0.5 {
            1
        } else if facing.x > 0.5 {
            2
        } else {
            0
        }
    }

    /// Atlas column for the 4x2 actor sheet: direction plus the walk row.
    #[func]
    fn hero_frame(facing: Vector2, walk: bool) -> i64 {
        Self::hero_direction(facing) + if walk { 4 } else { 0 }
    }

    /// `npc()` archetype index for the shared npcs.png sheet.
    #[func]
    fn npc_index(record: Dictionary<Variant, Variant>) -> i64 {
        let label = record
            .get("name")
            .map(|value| to_text(&value).to_lowercase())
            .unwrap_or_default();
        let mut index = posmod(
            record.get("variant").map(|value| to_int(&value)).unwrap_or(0),
            5,
        );
        if label.contains("kakek") {
            index = 1;
        } else if label.contains("kapten") || label.contains("nelayan") {
            index = 5;
        } else if label.contains("pedagang") {
            index = 6;
        } else if label.contains("penjaga") || label.contains("pengawas") {
            index = 7;
        }
        index
    }

    /// Path slug of the per-NPC override, or "" when the stable id is not
    /// `npc:<region>:<index>-<slug>` shaped. The directory, suffix and cache
    /// stay in the GDScript shim.
    #[func]
    fn npc_override_slug(stable_id: GString) -> GString {
        let stable_id = stable_id.to_string();
        if stable_id.matches(':').count() < 2 {
            return GString::new();
        }
        let mut suffix = stable_id.split(':').nth(2).unwrap_or("").to_string();
        if let Some(dash) = suffix.find('-') {
            suffix = suffix[dash + 1..].to_string();
        }
        GString::from(suffix.replace('-', "_").as_str())
    }

    /// `prop()` atlas index, clamped to the 4x2 landmarks sheet.
    #[func]
    fn prop_index(index: i64) -> i64 {
        index.clamp(0, 7)
    }
}

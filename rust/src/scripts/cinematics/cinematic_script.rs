use godot::prelude::*;

/// Pure logic for CinematicScript (data for one scripted cinematic).
///
/// The GDScript class stays the Godot-facing instance: its public fields are
/// read and appended to directly by the player, the demo host and the tests
/// (`shots`, `cues`, `dialogue_pages`, ...), and a Rust object could not be
/// returned where `CinematicScript` is expected. This helper therefore owns the
/// derivation/query logic; the shim keeps the data and appends the entries the
/// helper normalizes.
///
/// KIND_* and PHASE_NAMES stay in cinematic_script.gd.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvCinematicScript {
    base: Base<RefCounted>,
}

/// Mirror GDScript `float(value)`: int first, then float, then text/bool.
fn number(value: &Variant) -> f64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value as f64;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value;
    }
    if let Ok(text) = value.try_to::<GString>() {
        return text.to_string().trim().parse::<f64>().unwrap_or(0.0);
    }
    if let Ok(flag) = value.try_to::<bool>() {
        return if flag { 1.0 } else { 0.0 };
    }
    0.0
}

/// Mirror GDScript `str(value)` for the types carried by cue/subtitle data.
fn text(value: &Variant) -> GString {
    if let Ok(text) = value.try_to::<GString>() {
        return text;
    }
    if let Ok(name) = value.try_to::<StringName>() {
        return GString::from(name.to_string().as_str());
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return GString::from(int_value.to_string().as_str());
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return GString::from(float_value.to_string().as_str());
    }
    if let Ok(flag) = value.try_to::<bool>() {
        return GString::from(if flag { "true" } else { "false" });
    }
    GString::new()
}

#[godot_api]
impl VvCinematicScript {
    #[func]
    fn duration(pan: f64, insert: f64, ret: f64) -> f64 {
        pan + insert + ret
    }

    #[func]
    pub(crate) fn insert_start(pan: f64) -> f64 {
        pan
    }

    #[func]
    pub(crate) fn return_start(pan: f64, insert: f64) -> f64 {
        pan + insert
    }

    /// Normalized cue entry; the shim appends it to `cues`.
    #[func]
    pub(crate) fn make_cue(
        at: f64,
        kind: GString,
        cue_id: GString,
        data: Dictionary<Variant, Variant>,
    ) -> Dictionary<Variant, Variant> {
        let mut cue = Dictionary::new();
        cue.insert("at", &at.max(0.0).to_variant());
        cue.insert("kind", &kind.to_variant());
        cue.insert("id", &cue_id.to_variant());
        cue.insert("data", &data.to_variant());
        cue
    }

    /// Normalized subtitle entry; the shim appends it to `subtitles`.
    #[func]
    pub(crate) fn make_subtitle(at: f64, label: GString) -> Dictionary<Variant, Variant> {
        let mut entry = Dictionary::new();
        entry.insert("at", &at.max(0.0).to_variant());
        entry.insert("text", &label.to_variant());
        entry
    }

    #[func]
    fn cues_of(kind: GString, cues: Array<Variant>) -> Array<Variant> {
        let wanted = kind.to_string();
        cues.iter_shared()
            .filter(|cue| {
                cue.try_to::<Dictionary<Variant, Variant>>()
                    .ok()
                    .and_then(|entry| entry.get("kind"))
                    .map(|value| text(&value).to_string() == wanted)
                    .unwrap_or(false)
            })
            .collect()
    }

    #[func]
    fn subtitle_at(time: f64, subtitles: Array<Variant>) -> GString {
        let mut out = GString::new();
        for entry in subtitles.iter_shared() {
            let Ok(entry) = entry.try_to::<Dictionary<Variant, Variant>>() else {
                continue;
            };
            let at = entry.get("at").map(|value| number(&value)).unwrap_or(0.0);
            if time >= at {
                out = entry
                    .get("text")
                    .map(|value| text(&value))
                    .unwrap_or_default();
            }
        }
        out
    }

    #[func]
    fn shot_at(time: f64, shots: Array<Variant>) -> i64 {
        for (index, shot) in shots.iter_shared().enumerate() {
            let Ok(shot) = shot.try_to::<Dictionary<Variant, Variant>>() else {
                continue;
            };
            let start = shot.get("start").map(|value| number(&value)).unwrap_or(0.0);
            let end = shot.get("end").map(|value| number(&value)).unwrap_or(0.0);
            if time >= start && time < end {
                return index as i64;
            }
        }
        -1
    }
}

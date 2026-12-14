use godot::prelude::*;

use crate::scripts::cinematics::cinematic_script::VvCinematicScript;

/// Pure assembly logic for the "Kristal di Timur" opening cinematic.
///
/// The GDScript shim loads the legacy contract documents and the authored
/// timing resource and passes them in; constants (KAKEK_SPEAKER, TIMING, PANEL)
/// stay in east_crystal_script.gd. The KIND_* strings mirror cinematic_script.gd.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvEastCrystalScript {
    base: Base<RefCounted>,
}

const PANEL_X: f64 = 1280.0;
const PANEL_Y: f64 = 720.0;

const KIND_SUBTITLE: &str = "subtitle";
const KIND_SFX: &str = "sfx";
const KIND_MUSIC: &str = "music";
const KIND_AMBIENCE: &str = "ambience";
const KIND_CRYSTAL: &str = "crystal";
const KIND_FLAG: &str = "flag";
const KIND_PHASE: &str = "phase";

/// Legacy CSS keyframes: slow push-in / pan per shot.
const ZOOM_FROM: [f64; 3] = [1.10, 1.02, 1.05];
const ZOOM_TO: [f64; 3] = [1.03, 1.12, 1.13];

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

/// Mirror GDScript `str(value)` for the types carried by the legacy contract.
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

fn drift(index: usize) -> Vector2 {
    match index {
        0 => Vector2::new(-36.0, 0.0),
        1 => Vector2::new(0.0, -10.0),
        _ => Vector2::new(0.0, -14.0),
    }
}

fn cue(at: f64, kind: &str, cue_id: &GString, data: Dictionary<Variant, Variant>) -> Variant {
    VvCinematicScript::make_cue(at, GString::from(kind), cue_id.clone(), data).to_variant()
}

fn push_subtitle(subtitles: &mut Array<Variant>, cues: &mut Array<Variant>, at: f64, label: &GString) {
    subtitles.push(&VvCinematicScript::make_subtitle(at, label.clone()).to_variant());
    cues.push(&cue(at, KIND_SUBTITLE, label, Dictionary::new()));
}

fn light_data(value: f64) -> Dictionary<Variant, Variant> {
    let mut data = Dictionary::new();
    data.insert("value", &value.to_variant());
    data
}

fn pages(source: &Dictionary<Variant, Variant>, key: &str) -> Array<Variant> {
    let mut out = Array::<Variant>::new();
    if let Some(values) = source
        .get(key)
        .and_then(|value| value.try_to::<Array<Variant>>().ok())
    {
        for value in values.iter_shared() {
            out.push(&text(&value).to_variant());
        }
    }
    out
}

#[godot_api]
impl VvEastCrystalScript {
    /// All CinematicScript data for the opening cinematic: header fields,
    /// shots, cues and subtitles, already in timeline order.
    #[func]
    fn build(
        quest: Dictionary<Variant, Variant>,
        kakek: Dictionary<Variant, Variant>,
        speaker: GString,
        insert_duration: f64,
        return_duration: f64,
        pan_fallback_ticks: f64,
        shot_marks: Array<Variant>,
        shot_titles: Array<Variant>,
        subtitle_marks: Array<Variant>,
    ) -> Dictionary<Variant, Variant> {
        let pan_ticks = quest
            .get("pan_ticks")
            .map(|value| number(&value))
            .unwrap_or(pan_fallback_ticks);
        let id = quest
            .get("id")
            .map(|value| text(&value))
            .unwrap_or_else(|| GString::from("cutscene:kristal-di-timur"));
        let completion_flag = quest
            .get("completion_flag")
            .map(|value| text(&value))
            .unwrap_or_else(|| GString::from("FLAG_CUTSCENE_EAST"));
        let pan_duration = pan_ticks / 60.0;
        let insert_start = VvCinematicScript::insert_start(pan_duration);
        let return_start = VvCinematicScript::return_start(pan_duration, insert_duration);

        let mut shots = Array::<Variant>::new();
        for index in 0..shot_titles.len() {
            let start = insert_start
                + shot_marks
                    .get(index)
                    .map(|value| number(&value))
                    .unwrap_or(0.0);
            let end = if index + 1 < shot_marks.len() {
                insert_start
                    + shot_marks
                        .get(index + 1)
                        .map(|value| number(&value))
                        .unwrap_or(0.0)
            } else {
                insert_start + insert_duration
            };
            let mut shot = Dictionary::<Variant, Variant>::new();
            shot.insert("index", &(index as i64).to_variant());
            shot.insert(
                "title",
                &shot_titles
                    .get(index)
                    .map(|value| text(&value))
                    .unwrap_or_default()
                    .to_variant(),
            );
            shot.insert("start", &start.to_variant());
            shot.insert("end", &end.to_variant());
            shot.insert(
                "camera",
                &Vector2::new(
                    (PANEL_X * (index as f64 + 0.5)) as f32,
                    (PANEL_Y * 0.5) as f32,
                )
                .to_variant(),
            );
            shot.insert(
                "zoom_from",
                &ZOOM_FROM.get(index).copied().unwrap_or(1.0).to_variant(),
            );
            shot.insert(
                "zoom_to",
                &ZOOM_TO.get(index).copied().unwrap_or(1.0).to_variant(),
            );
            shot.insert("drift", &drift(index).to_variant());
            shots.push(&shot.to_variant());
        }

        let mut cues = Array::<Variant>::new();
        let mut subtitles = Array::<Variant>::new();

        // Phase cues mirror the Rust phase machine (1 pan, 2 insert, 3 return).
        cues.push(&cue(0.0, KIND_PHASE, &GString::from("pan"), Dictionary::new()));
        cues.push(&cue(
            insert_start,
            KIND_PHASE,
            &GString::from("insert"),
            Dictionary::new(),
        ));
        cues.push(&cue(
            return_start,
            KIND_PHASE,
            &GString::from("return"),
            Dictionary::new(),
        ));
        // The story step is completed when the insert ends, exactly like legacy
        // (finish_east_crystal_insert sets the flag before the camera returns).
        cues.push(&cue(
            return_start,
            KIND_FLAG,
            &completion_flag,
            Dictionary::new(),
        ));

        // Kakek's pointing line during the pan (legacy sets it as the dialogue).
        let mut pan_line = GString::from("Ke timur, Vektor. Lihat kristal di perbukitan itu.");
        if let Some(lines) = quest
            .get("dialogue")
            .and_then(|value| value.try_to::<Array<Variant>>().ok())
        {
            if let Some(first) = lines.get(0) {
                pan_line = text(&first);
            }
        }
        push_subtitle(&mut subtitles, &mut cues, 0.15, &pan_line);
        for entry in subtitle_marks.iter_shared() {
            let Ok(entry) = entry.try_to::<Array<Variant>>() else {
                continue;
            };
            let at = entry.get(0).map(|value| number(&value)).unwrap_or(0.0);
            let label = entry.get(1).map(|value| text(&value)).unwrap_or_default();
            push_subtitle(&mut subtitles, &mut cues, insert_start + at, &label);
        }

        cues.push(&cue(
            0.0,
            KIND_MUSIC,
            &GString::from("cinematic_east"),
            Dictionary::new(),
        ));
        cues.push(&cue(
            0.0,
            KIND_AMBIENCE,
            &GString::from("village_dawn"),
            Dictionary::new(),
        ));
        cues.push(&cue(0.1, KIND_SFX, &GString::from("wind_gust"), Dictionary::new()));
        cues.push(&cue(
            insert_start + 3.0,
            KIND_SFX,
            &GString::from("wind_gust"),
            Dictionary::new(),
        ));
        cues.push(&cue(
            insert_start + 7.0,
            KIND_SFX,
            &GString::from("crystal_chime"),
            Dictionary::new(),
        ));
        cues.push(&cue(
            insert_start + 9.8,
            KIND_SFX,
            &GString::from("crystal_dim"),
            Dictionary::new(),
        ));
        cues.push(&cue(
            insert_start + 11.4,
            KIND_SFX,
            &GString::from("crystal_chime"),
            Dictionary::new(),
        ));
        cues.push(&cue(
            return_start,
            KIND_SFX,
            &GString::from("whoosh"),
            Dictionary::new(),
        ));

        // Crystal light fades exactly with the third shot (matches the CSS glow).
        cues.push(&cue(
            insert_start + 7.0,
            KIND_CRYSTAL,
            &GString::from("light"),
            light_data(1.0),
        ));
        cues.push(&cue(
            insert_start + 10.2,
            KIND_CRYSTAL,
            &GString::from("light"),
            light_data(0.55),
        ));
        cues.push(&cue(
            insert_start + 12.0,
            KIND_CRYSTAL,
            &GString::from("light"),
            light_data(0.15),
        ));
        cues.push(&cue(
            insert_start + 14.0,
            KIND_CRYSTAL,
            &GString::from("light"),
            light_data(0.0),
        ));

        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("id", &id.to_variant());
        out.insert("title", &GString::from("Kristal di Timur").to_variant());
        out.insert("pan_duration", &pan_duration.to_variant());
        out.insert(
            "pan_px",
            &quest
                .get("pan_px")
                .map(|value| number(&value))
                .unwrap_or(170.0)
                .to_variant(),
        );
        out.insert("insert_duration", &insert_duration.to_variant());
        out.insert("return_duration", &return_duration.to_variant());
        out.insert("completion_flag", &completion_flag.to_variant());
        out.insert("quest_id", &id.to_variant());
        out.insert("dialogue_speaker", &speaker.to_variant());
        out.insert("dialogue_pages", &pages(&kakek, "pages").to_variant());
        out.insert("repeat_pages", &pages(&kakek, "repeat_pages").to_variant());
        out.insert("shots", &shots.to_variant());
        out.insert("cues", &cues.to_variant());
        out.insert("subtitles", &subtitles.to_variant());
        out
    }

    /// Kakek's dialogue record from the dialogues document (speaker + npc kind).
    #[func]
    fn kakek_record(
        dialogues: Dictionary<Variant, Variant>,
        speaker: GString,
    ) -> Dictionary<Variant, Variant> {
        let wanted = speaker.to_string();
        if let Some(records) = dialogues
            .get("dialogues")
            .and_then(|value| value.try_to::<Array<Variant>>().ok())
        {
            for record in records.iter_shared() {
                let Ok(record) = record.try_to::<Dictionary<Variant, Variant>>() else {
                    continue;
                };
                let record_speaker = record
                    .get("speaker")
                    .map(|value| text(&value).to_string())
                    .unwrap_or_default();
                let record_kind = record
                    .get("kind")
                    .map(|value| text(&value).to_string())
                    .unwrap_or_default();
                if record_speaker == wanted && record_kind == "npc" {
                    return record;
                }
            }
        }
        Dictionary::new()
    }
}

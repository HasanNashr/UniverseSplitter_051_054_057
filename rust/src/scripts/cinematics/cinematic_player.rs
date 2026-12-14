use godot::classes::animation::{InterpolationType, LoopMode, TrackType, UpdateMode};
use godot::classes::Animation;
use godot::prelude::*;

/// Port of `scripts/cinematics/cinematic_player.gd`: the timeline builder of
/// the cinematic player. The Control node keeps the scene wiring, signals,
/// phase state machine and the AnimationPlayer; this helper turns a
/// `CinematicScript` into the `Animation` timeline it plays.
///
/// The script object is still the GDScript shim, so its data is read through
/// dynamic calls/properties (`duration`, `insert_start`, `return_start`,
/// `cues`, `shots`, `pan_duration`, `pan_px`) exactly like the GDScript code.
/// `PHASE_NAMES` stays in `cinematic_script.gd`; the names are mirrored here.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvCinematicPlayer {
    base: Base<RefCounted>,
}

const ANIMATION_METHOD: &str = "_on_cue";
const KIND_PHASE: &str = "phase";
const KIND_SUBTITLE: &str = "subtitle";
const KIND_SFX: &str = "sfx";
const KIND_MUSIC: &str = "music";
const KIND_AMBIENCE: &str = "ambience";
const KIND_CRYSTAL: &str = "crystal";
const KIND_FLAG: &str = "flag";
const PHASE_NAMES: [&str; 4] = ["none", "pan", "insert", "return"];

fn object_of(value: &Variant) -> Option<Gd<Object>> {
    value.try_to::<Gd<Object>>().ok()
}

fn call0(object: &Gd<Object>, method: &str) -> Variant {
    let mut object = object.clone();
    object.call(method, &[])
}

fn get_field(object: &Gd<Object>, name: &str) -> Variant {
    object.get(name)
}

/// Reads an Array of any element type as a plain Variant array.
fn plain_array(value: &Variant) -> Array<Variant> {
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

fn dict_of(value: &Variant) -> Dictionary<Variant, Variant> {
    value
        .try_to::<Dictionary<Variant, Variant>>()
        .unwrap_or_default()
}

fn dict_get(dict: &Dictionary<Variant, Variant>, key: &str) -> Variant {
    dict.get(key).unwrap_or_default()
}

/// GDScript `int(value)`: ints first, then floats and numeric text.
fn to_i64(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    if let Ok(text) = value.try_to::<GString>() {
        return text.to_string().trim().parse::<i64>().unwrap_or(0);
    }
    0
}

/// GDScript `float(value)`: floats first, then ints and numeric text.
fn to_f64(value: &Variant) -> f64 {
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

/// GDScript `str(value)` for the value kinds the script data holds.
fn to_text(value: &Variant) -> GString {
    if let Ok(text) = value.try_to::<GString>() {
        return text;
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
    GString::from("")
}

fn add_camera_key(
    anim: &mut Gd<Animation>,
    cam_track: i32,
    zoom_track: i32,
    at: f64,
    position: Vector2,
    zoom: Vector2,
) {
    anim.track_insert_key(cam_track, at.max(0.0), &position.to_variant());
    anim.track_insert_key(zoom_track, at.max(0.0), &zoom.to_variant());
}

#[godot_api]
impl VvCinematicPlayer {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self { base })
    }

    /// The whole `_build_animation()` timeline: cue method tracks, shot
    /// visibility, camera pan/zoom, crystal light and fade keys.
    #[func]
    fn build_timeline(
        script_data: Variant,
        reduced_motion: bool,
        base_camera: Vector2,
    ) -> Gd<Animation> {
        let mut anim = Animation::new_gd();
        let Some(script) = object_of(&script_data) else {
            return anim;
        };
        let duration = to_f64(&call0(&script, "duration"));
        let insert_start = to_f64(&call0(&script, "insert_start"));
        let return_start = to_f64(&call0(&script, "return_start"));
        let pan_duration = to_f64(&get_field(&script, "pan_duration"));
        let pan_px = to_f64(&get_field(&script, "pan_px"));
        let cues = plain_array(&get_field(&script, "cues"));
        let shots = plain_array(&get_field(&script, "shots"));
        let unit = Vector2::new(1.0, 1.0);

        anim.set_length(duration);
        anim.set_loop_mode(LoopMode::NONE);

        // Cue tracks: one method track per cue kind so cues that share a
        // timestamp (e.g. phase + subtitle at the insert start) never
        // overwrite each other.
        let mut cue_tracks: Dictionary<Variant, Variant> = Dictionary::new();
        for kind in [
            KIND_PHASE,
            KIND_SUBTITLE,
            KIND_SFX,
            KIND_MUSIC,
            KIND_AMBIENCE,
            KIND_FLAG,
        ] {
            let track = anim.add_track(TrackType::METHOD);
            anim.track_set_path(track, &NodePath::from("."));
            cue_tracks.insert(kind, &(track as i64).to_variant());
        }
        for cue in cues.iter_shared() {
            let row = dict_of(&cue);
            let kind = to_text(&dict_get(&row, "kind")).to_string();
            let Some(track) = cue_tracks.get(kind.as_str()) else {
                continue;
            };
            let track = to_i64(&track) as i32;
            let at = to_f64(&dict_get(&row, "at")).max(0.01);
            let mut key: Dictionary<Variant, Variant> = Dictionary::new();
            key.insert("method", &GString::from(ANIMATION_METHOD).to_variant());
            let mut args = Array::<Variant>::new();
            args.push(&GString::from(kind.as_str()).to_variant());
            args.push(&to_text(&dict_get(&row, "id")).to_variant());
            key.insert("args", &args.to_variant());
            anim.track_insert_key(track, at, &key.to_variant());
        }

        // Shot visibility (discrete int forwarded to ShotStage.active_shot).
        let shot_track = anim.add_track(TrackType::VALUE);
        anim.track_set_path(shot_track, &NodePath::from(".:shot_index"));
        anim.track_set_interpolation_type(shot_track, InterpolationType::NEAREST);
        anim.value_track_set_update_mode(shot_track, UpdateMode::DISCRETE);
        anim.track_insert_key(shot_track, 0.0, &0i64.to_variant());
        for shot in shots.iter_shared() {
            let row = dict_of(&shot);
            let start = to_f64(&dict_get(&row, "start"));
            let index = to_i64(&dict_get(&row, "index"));
            anim.track_insert_key(shot_track, start, &index.to_variant());
        }
        anim.track_insert_key(shot_track, return_start + 0.01, &(-1i64).to_variant());

        // Camera position and zoom.
        let cam_track = anim.add_track(TrackType::VALUE);
        anim.track_set_path(cam_track, &NodePath::from(".:camera_position"));
        let zoom_track = anim.add_track(TrackType::VALUE);
        anim.track_set_path(zoom_track, &NodePath::from(".:camera_zoom"));
        anim.track_insert_key(cam_track, 0.0, &base_camera.to_variant());
        anim.track_insert_key(zoom_track, 0.0, &unit.to_variant());
        if reduced_motion {
            add_camera_key(&mut anim, cam_track, zoom_track, 0.01, base_camera, unit);
        } else {
            add_camera_key(
                &mut anim,
                cam_track,
                zoom_track,
                pan_duration,
                base_camera + Vector2::new(pan_px as f32, 0.0),
                unit * 1.04,
            );
        }
        for shot in shots.iter_shared() {
            let row = dict_of(&shot);
            let index = to_i64(&dict_get(&row, "index"));
            // Offset by 0.01 s so a shot's first key never overwrites the
            // previous segment's last key at the same timestamp.
            let start = to_f64(&dict_get(&row, "start")) + 0.01;
            let end = to_f64(&dict_get(&row, "end"));
            let mut center = dict_get(&row, "camera")
                .try_to::<Vector2>()
                .unwrap_or(Vector2::ZERO);
            if index == 0 && !reduced_motion {
                // Shot 0 continues the legacy eastward pan instead of jumping
                // back.
                center = base_camera + Vector2::new(pan_px as f32, 0.0);
            }
            if reduced_motion {
                add_camera_key(&mut anim, cam_track, zoom_track, start, center, unit);
                add_camera_key(&mut anim, cam_track, zoom_track, end, center, unit);
            } else {
                add_camera_key(
                    &mut anim,
                    cam_track,
                    zoom_track,
                    start,
                    center,
                    unit * to_f64(&dict_get(&row, "zoom_from")) as f32,
                );
                let drift = dict_get(&row, "drift")
                    .try_to::<Vector2>()
                    .unwrap_or(Vector2::ZERO);
                add_camera_key(
                    &mut anim,
                    cam_track,
                    zoom_track,
                    end,
                    center + drift,
                    unit * to_f64(&dict_get(&row, "zoom_to")) as f32,
                );
            }
        }
        add_camera_key(
            &mut anim,
            cam_track,
            zoom_track,
            return_start + 0.01,
            base_camera,
            unit,
        );
        add_camera_key(
            &mut anim,
            cam_track,
            zoom_track,
            duration,
            base_camera,
            unit,
        );

        // Crystal light (float on ShotStage.crystal_light).
        let light_track = anim.add_track(TrackType::VALUE);
        anim.track_set_path(
            light_track,
            &NodePath::from("WorldViewport/ShotLayer/ShotStage:crystal_light"),
        );
        anim.track_insert_key(light_track, 0.0, &1.0f64.to_variant());
        for cue in cues.iter_shared() {
            let row = dict_of(&cue);
            if to_text(&dict_get(&row, "kind")).to_string() != KIND_CRYSTAL {
                continue;
            }
            let at = to_f64(&dict_get(&row, "at"));
            let data = dict_of(&dict_get(&row, "data"));
            let value = data
                .get("value")
                .map(|entry| to_f64(&entry))
                .unwrap_or(1.0);
            anim.track_insert_key(light_track, at, &value.to_variant());
        }

        // Fade to black at shot cuts (and back in at the start).
        let fade_track = anim.add_track(TrackType::VALUE);
        anim.track_set_path(fade_track, &NodePath::from("UiLayer/Fade:modulate"));
        let black = Color::from_rgba(0.0, 0.0, 0.0, 1.0);
        let clear = Color::from_rgba(0.0, 0.0, 0.0, 0.0);
        anim.track_insert_key(fade_track, 0.0, &black.to_variant());
        anim.track_insert_key(fade_track, 0.5, &clear.to_variant());
        anim.track_insert_key(fade_track, insert_start - 0.05, &clear.to_variant());
        anim.track_insert_key(fade_track, insert_start + 0.01, &black.to_variant());
        anim.track_insert_key(fade_track, insert_start + 0.35, &clear.to_variant());
        for shot in shots.iter_shared() {
            let row = dict_of(&shot);
            let start = to_f64(&dict_get(&row, "start"));
            if start <= insert_start + 0.02 {
                continue;
            }
            anim.track_insert_key(fade_track, start - 0.05, &clear.to_variant());
            anim.track_insert_key(fade_track, start + 0.01, &black.to_variant());
            anim.track_insert_key(fade_track, start + 0.35, &clear.to_variant());
        }
        anim.track_insert_key(fade_track, return_start - 0.05, &clear.to_variant());
        anim.track_insert_key(fade_track, return_start + 0.01, &black.to_variant());
        anim.track_insert_key(fade_track, return_start + 0.35, &clear.to_variant());

        anim
    }

    /// `_phase_name(value)`: the phase label, `"none"` outside the table.
    #[func]
    fn phase_name(value: i64) -> GString {
        if value >= 0 && (value as usize) < PHASE_NAMES.len() {
            return GString::from(PHASE_NAMES[value as usize]);
        }
        GString::from("none")
    }
}

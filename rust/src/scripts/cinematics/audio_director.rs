use godot::classes::ConfigFile;
use godot::prelude::*;

/// Port of `scripts/cinematics/audio_director.gd`: the plain decisions of the
/// audio director, while the Node keeps the players, buses and signals.
///
/// This helper owns:
/// - the cue dedupe window (`_cue_last_ms` no longer lives in GDScript when the
///   extension is loaded),
/// - volume clamping (`MIN_DB`/`MAX_DB` are mirrored from the constants),
/// - the free SFX voice pick in the 8-voice pool,
/// - settings persistence through `ConfigFile`.
///
/// Stream loading, bus routing and the whole player/tween lifecycle stay in
/// the GDScript Node.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvAudioDirector {
    base: Base<RefCounted>,
    cue_last_ms: Dictionary<Variant, Variant>,
}

const MIN_DB: f64 = -40.0;
const MAX_DB: f64 = 6.0;
const CUE_DEDUPE_MS: i64 = 60;

fn to_i64(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    0
}

fn to_f64(value: &Variant) -> f64 {
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value;
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value as f64;
    }
    0.0
}

fn to_bool(value: &Variant) -> bool {
    if let Ok(flag) = value.try_to::<bool>() {
        return flag;
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value != 0;
    }
    false
}

#[godot_api]
impl VvAudioDirector {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self {
            base,
            cue_last_ms: Dictionary::new(),
        })
    }

    #[func]
    fn clamp_volume(db: f64) -> f64 {
        db.clamp(MIN_DB, MAX_DB)
    }

    /// Dedupe gate for `play_cue`: a repeated cue inside the window is dropped
    /// and does not refresh the timestamp, exactly like the GDScript code.
    #[func]
    fn cue_allowed(&mut self, cue_id: GString, now_ms: i64) -> bool {
        let key = cue_id.to_variant();
        let last = self
            .cue_last_ms
            .get(&key)
            .map(|value| to_i64(&value))
            .unwrap_or(-1000);
        if now_ms - last < CUE_DEDUPE_MS {
            return false;
        }
        self.cue_last_ms.insert(&key, &now_ms.to_variant());
        true
    }

    /// Round-robin pick in the SFX voice pool. `playing` is one bool per voice
    /// and `cursor` is the previous `_sfx_cursor`. Returns `{index, cursor}`.
    #[func]
    fn pick_voice(playing: Array<Variant>, cursor: i64) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        let size = playing.len() as i64;
        if size <= 0 {
            out.insert("index", &0i64.to_variant());
            out.insert("cursor", &0i64.to_variant());
            return out;
        }
        let start = cursor.rem_euclid(size);
        for step in 0..size {
            let index = (start + step) % size;
            let is_playing = playing
                .get(index as usize)
                .map(|value| to_bool(&value))
                .unwrap_or(true);
            if !is_playing {
                out.insert("index", &index.to_variant());
                out.insert("cursor", &((index + 1) % size).to_variant());
                return out;
            }
        }
        let fallback = start % size;
        out.insert("index", &fallback.to_variant());
        out.insert("cursor", &((fallback + 1) % size).to_variant());
        out
    }

    #[func]
    fn save_settings(&self, path: GString, music_db: f64, sfx_db: f64, muted: bool) -> i64 {
        let mut config = ConfigFile::new_gd();
        config.set_value("audio", "music_db", &music_db.to_variant());
        config.set_value("audio", "sfx_db", &sfx_db.to_variant());
        config.set_value("audio", "muted", &muted.to_variant());
        config.save(&path).ord() as i64
    }

    /// Loads the settings file and returns `{ok, music_db, sfx_db, muted}`.
    /// The current values act as defaults, like the optional arguments in
    /// `config.get_value("audio", key, current)`.
    #[func]
    fn load_settings(
        &self,
        path: GString,
        music_db: f64,
        sfx_db: f64,
        muted: bool,
    ) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("ok", &false.to_variant());
        out.insert("music_db", &music_db.to_variant());
        out.insert("sfx_db", &sfx_db.to_variant());
        out.insert("muted", &muted.to_variant());

        let mut config = ConfigFile::new_gd();
        if config.load(&path) != godot::global::Error::OK {
            return out;
        }
        let stored_music = config.get_value("audio", "music_db");
        let music = if stored_music.get_type() == VariantType::NIL {
            music_db
        } else {
            to_f64(&stored_music).clamp(MIN_DB, MAX_DB)
        };
        let stored_sfx = config.get_value("audio", "sfx_db");
        let sfx = if stored_sfx.get_type() == VariantType::NIL {
            sfx_db
        } else {
            to_f64(&stored_sfx).clamp(MIN_DB, MAX_DB)
        };
        let stored_muted = config.get_value("audio", "muted");
        let mute = if stored_muted.get_type() == VariantType::NIL {
            muted
        } else {
            to_bool(&stored_muted)
        };
        out.insert("ok", &true.to_variant());
        out.insert("music_db", &music.to_variant());
        out.insert("sfx_db", &sfx.to_variant());
        out.insert("muted", &mute.to_variant());
        out
    }
}

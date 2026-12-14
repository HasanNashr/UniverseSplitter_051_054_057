use godot::classes::file_access::ModeFlags;
use godot::classes::{DirAccess, FileAccess, Json, Os, Time};
use godot::global::error_string;
use godot::prelude::*;

/// Port of `autoload/save_service.gd`: local save/load for the proof.
///
/// The autoload script stays a Node singleton and only mirrors `last_error`.
/// This helper owns the save path, the schema version and the JSON/file IO.
fn file_name(path: &str) -> &str {
    path.rsplit('/').next().unwrap_or(path)
}

/// Mirror GDScript `int(value)` for numbers coming out of JSON.
fn variant_i64(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    if let Ok(text) = value.try_to::<GString>() {
        let text = text.to_string();
        let text = text.trim();
        if let Ok(parsed) = text.parse::<i64>() {
            return parsed;
        }
        if let Ok(parsed) = text.parse::<f64>() {
            return parsed as i64;
        }
        return 0;
    }
    if let Ok(flag) = value.try_to::<bool>() {
        return i64::from(flag);
    }
    0
}

#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvSaveService {
    base: Base<RefCounted>,
    save_path: GString,
    save_version: i64,
    last_error: GString,
}

#[godot_api]
impl VvSaveService {
    #[func]
    fn create(save_path: GString, save_version: i64) -> Gd<Self> {
        Gd::from_init_fn(|base| Self {
            base,
            save_path,
            save_version,
            last_error: GString::from(""),
        })
    }

    /// Push the GDScript-visible field before every call.
    #[func]
    fn sync(&mut self, last_error: GString) {
        self.last_error = last_error;
    }

    #[func]
    fn state(&self) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("save_path", &self.save_path.to_variant());
        out.insert("save_version", &self.save_version.to_variant());
        out.insert("last_error", &self.last_error.to_variant());
        out
    }

    #[func]
    fn last_error(&self) -> GString {
        self.last_error.clone()
    }

    #[func]
    fn has_save(&self) -> bool {
        FileAccess::file_exists(&self.save_path)
    }

    #[func]
    fn is_persistent(&self) -> bool {
        Os::singleton().is_userfs_persistent()
    }

    #[func]
    fn save_game(&mut self, data: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        let mut payload = data.duplicate_deep();
        payload.insert("schema_version", &self.save_version.to_variant());
        let saved_at = Time::singleton().get_datetime_string_from_system();
        payload.insert("saved_at", &saved_at.to_variant());
        let text = Json::stringify_ex(&payload.to_variant())
            .indent("\t")
            .done();
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        let Some(mut file) = FileAccess::open(&self.save_path, ModeFlags::WRITE) else {
            let err = FileAccess::get_open_error();
            self.last_error = error_string(err.ord() as i64);
            out.insert("error", &(err.ord() as i64).to_variant());
            out.insert("last_error", &self.last_error.to_variant());
            return out;
        };
        file.store_string(&text);
        file.close();
        self.last_error = GString::from("");
        out.insert("error", &0i64.to_variant());
        out.insert("last_error", &self.last_error.to_variant());
        out
    }

    #[func]
    fn load_game(&mut self) -> Dictionary<Variant, Variant> {
        self.last_error = GString::from("");
        let mut data: Dictionary<Variant, Variant> = Dictionary::new();
        if FileAccess::file_exists(&self.save_path) {
            if let Some(mut file) = FileAccess::open(&self.save_path, ModeFlags::READ) {
                let text = file.get_as_text();
                file.close();
                let parsed = Json::parse_string(&text);
                if parsed.get_type() != VariantType::DICTIONARY {
                    self.last_error = GString::from("save tidak valid (bukan dictionary)");
                } else {
                    let envelope = parsed
                        .try_to::<Dictionary<Variant, Variant>>()
                        .unwrap_or_default();
                    let version = envelope
                        .get("schema_version")
                        .map(|value| variant_i64(&value))
                        .unwrap_or(0);
                    if version != self.save_version {
                        self.last_error = GString::from("schema save tidak dikenal");
                    } else {
                        data = envelope;
                    }
                }
            } else {
                self.last_error = error_string(FileAccess::get_open_error().ord() as i64);
            }
        }
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("data", &data.to_variant());
        out.insert("last_error", &self.last_error.to_variant());
        out
    }

    #[func]
    fn clear_save(&mut self) -> i64 {
        if !FileAccess::file_exists(&self.save_path) {
            return 0;
        }
        let user_dir = GString::from("user://");
        let Some(mut dir) = DirAccess::open(&user_dir) else {
            return DirAccess::get_open_error().ord() as i64;
        };
        let name = GString::from(file_name(&self.save_path.to_string()));
        dir.remove(&name).ord() as i64
    }
}

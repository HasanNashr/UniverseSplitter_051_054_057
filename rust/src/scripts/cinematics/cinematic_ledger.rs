use godot::classes::file_access::ModeFlags;
use godot::classes::{FileAccess, Json};
use godot::global::error_string;
use godot::prelude::*;

/// Port of `scripts/cinematics/cinematic_ledger.gd`: records cinematic story
/// steps exactly once (watched or skipped) and keeps a per-quest mark count so
/// a replay can never double-advance a quest.
///
/// The GDScript fields (`flags`, `quest_marks`, `host`, `last_error`) stay
/// visible to callers, so the shim pushes them before every call and pulls the
/// mutated state back afterwards. The optional host adapter (`has_flag_name` /
/// `set_flag_name`) is passed per call because it is a plain Object.
///
/// `DEFAULT_PATH` stays in the GDScript file; save/load take the path as an
/// argument.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvCinematicLedger {
    base: Base<RefCounted>,
    flags: Dictionary<Variant, Variant>,
    quest_marks: Dictionary<Variant, Variant>,
    last_error: GString,
}

const SCHEMA_VERSION: i64 = 1;

fn object_of(value: &Variant) -> Option<Gd<Object>> {
    value.try_to::<Gd<Object>>().ok()
}

/// GDScript `int(value)`: ints first, then floats, numeric text and bools.
fn to_i64(value: &Variant) -> i64 {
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

/// GDScript `bool(value)` for the value kinds a ledger stores.
fn to_bool(value: &Variant) -> bool {
    if let Ok(flag) = value.try_to::<bool>() {
        return flag;
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value != 0;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value != 0.0;
    }
    if let Ok(text) = value.try_to::<GString>() {
        return !text.is_empty();
    }
    false
}

#[godot_api]
impl VvCinematicLedger {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self {
            base,
            flags: Dictionary::new(),
            quest_marks: Dictionary::new(),
            last_error: GString::from(""),
        })
    }

    /// Push the GDScript-visible fields before every call (`_sync` in shim).
    #[func]
    fn sync(
        &mut self,
        flags: Dictionary<Variant, Variant>,
        quest_marks: Dictionary<Variant, Variant>,
    ) {
        self.flags = flags;
        self.quest_marks = quest_marks;
    }

    /// Mutated state mirrored back to the shim after every call (`_pull`).
    #[func]
    fn state(&self) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("flags", &self.flags.to_variant());
        out.insert("quest_marks", &self.quest_marks.to_variant());
        out.insert("last_error", &self.last_error.to_variant());
        out
    }

    #[func]
    fn mark_once(&mut self, flag_name: GString, quest_id: GString, host: Variant) -> bool {
        if flag_name.is_empty() {
            return false;
        }
        if self.has_flag(flag_name.clone(), host.clone()) {
            return false;
        }
        self.flags.insert(&flag_name.to_variant(), &true.to_variant());
        if !quest_id.is_empty() {
            let key = quest_id.to_variant();
            let count = self
                .quest_marks
                .get(&key)
                .map(|value| to_i64(&value))
                .unwrap_or(0);
            self.quest_marks.insert(&key, &(count + 1).to_variant());
        }
        if let Some(mut host) = object_of(&host) {
            if host.has_method("set_flag_name") {
                host.call("set_flag_name", &[flag_name.to_variant()]);
            }
        }
        true
    }

    #[func]
    fn has_flag(&self, flag_name: GString, host: Variant) -> bool {
        if let Some(mut host) = object_of(&host) {
            if host.has_method("has_flag_name") {
                let result = host.call("has_flag_name", &[flag_name.to_variant()]);
                if to_bool(&result) {
                    return true;
                }
            }
        }
        self.flags
            .get(&flag_name.to_variant())
            .map(|value| to_bool(&value))
            .unwrap_or(false)
    }

    #[func]
    fn quest_mark_count(&self, quest_id: GString) -> i64 {
        self.quest_marks
            .get(&quest_id.to_variant())
            .map(|value| to_i64(&value))
            .unwrap_or(0)
    }

    #[func]
    fn reset(&mut self) {
        self.flags.clear();
        self.quest_marks.clear();
    }

    #[func]
    fn to_dict(&self) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("version", &SCHEMA_VERSION.to_variant());
        out.insert("flags", &self.flags.duplicate_deep().to_variant());
        out.insert("quest_marks", &self.quest_marks.duplicate_deep().to_variant());
        out
    }

    #[func]
    fn from_dict(&mut self, data: Dictionary<Variant, Variant>) -> bool {
        let version = data.get("version").map(|value| to_i64(&value)).unwrap_or(0);
        if version != SCHEMA_VERSION {
            self.last_error = GString::from("versi ledger tidak dikenal");
            return false;
        }
        let raw_flags = data.get("flags").unwrap_or_default();
        let raw_marks = data.get("quest_marks").unwrap_or_default();
        if let Ok(flags) = raw_flags.try_to::<Dictionary<Variant, Variant>>() {
            self.flags = flags.duplicate_deep();
        }
        if let Ok(marks) = raw_marks.try_to::<Dictionary<Variant, Variant>>() {
            self.quest_marks = marks.duplicate_deep();
        }
        self.last_error = GString::from("");
        true
    }

    #[func]
    fn save_to(&mut self, path: GString) -> i64 {
        let Some(mut file) = FileAccess::open(&path, ModeFlags::WRITE) else {
            let err = FileAccess::get_open_error();
            self.last_error = error_string(err.ord() as i64);
            return err.ord() as i64;
        };
        let text = Json::stringify_ex(&self.to_dict().to_variant())
            .indent("\t")
            .done();
        file.store_string(&text);
        file.close();
        self.last_error = GString::from("");
        0
    }

    #[func]
    fn load_from(&mut self, path: GString) -> bool {
        if !FileAccess::file_exists(&path) {
            return false;
        }
        let Some(mut file) = FileAccess::open(&path, ModeFlags::READ) else {
            self.last_error = error_string(FileAccess::get_open_error().ord() as i64);
            return false;
        };
        let text = file.get_as_text();
        file.close();
        let parsed = Json::parse_string(&text);
        if parsed.get_type() != VariantType::DICTIONARY {
            self.last_error = GString::from("ledger bukan dictionary");
            return false;
        }
        let data = parsed
            .try_to::<Dictionary<Variant, Variant>>()
            .unwrap_or_default();
        self.from_dict(data)
    }
}

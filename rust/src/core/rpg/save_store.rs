use godot::classes::Json;
use godot::prelude::*;

use crate::core::rpg::result::{dict_dict, variant_bool, variant_i64, VvResult};

/// Port of `core/rpg/save_store.gd`: persistence for the Phase 8 RPG save.
/// Two physically separate stores per profile, mirroring the legacy split:
///   slotN.json  server-shaped slot data (world/stage_state, position)
///   local.json  browser-local data (equipment, talisman, journal, bestiary)
/// Writes are temp-file + rename and revision-checked (the temp/rename dance
/// stays inside the GDScript backend object).
///
/// The backend is a GDScript object (`FileBackend`/`MemoryBackend` and test
/// doubles); every call receives it as an Object argument and only uses
/// exists/read_text/write_text/remove, so the file IO stays GDScript-side while
/// all store rules (sanitising, paths, revision guard, JSON envelope) run in
/// Rust.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvSaveStore {
    base: Base<RefCounted>,
    root: GString,
    profile: GString,
}

const DEFAULT_ROOT: &str = "user://vector_valley";
const SLOT_MIN: i64 = 1;
const SLOT_MAX: i64 = 3;

fn sanitize(raw: &GString) -> GString {
    let trimmed = raw.to_string();
    let trimmed = trimmed.trim();
    let mut clean = String::new();
    for ch in trimmed.chars() {
        if ch.is_ascii_alphanumeric() || ch == '.' || ch == '_' || ch == '-' {
            clean.push(ch);
        } else {
            clean.push('_');
        }
    }
    if clean.is_empty() || clean == "." || clean == ".." {
        return "lokal".into();
    }
    GString::from(clean.as_str())
}

fn path_join(base: &GString, child: &GString) -> GString {
    let base = base.to_string();
    let child = child.to_string();
    if base.is_empty() {
        return GString::from(child.as_str());
    }
    if base.ends_with('/') {
        return GString::from(format!("{}{}", base, child).as_str());
    }
    GString::from(format!("{}/{}", base, child).as_str())
}

fn backend_exists(backend: &Gd<RefCounted>, path: &GString) -> bool {
    if !backend.is_instance_valid() {
        return false;
    }
    let mut handle = backend.clone();
    handle
        .call("exists", &[path.to_variant()])
        .try_to::<bool>()
        .unwrap_or(false)
}

fn backend_read_text(backend: &Gd<RefCounted>, path: &GString) -> Option<GString> {
    if !backend.is_instance_valid() {
        return None;
    }
    let mut handle = backend.clone();
    let value = handle.call("read_text", &[path.to_variant()]);
    if value.get_type() == VariantType::NIL {
        return None;
    }
    value.try_to::<GString>().ok()
}

fn backend_write_text(backend: &Gd<RefCounted>, path: &GString, text: &GString) -> GString {
    if !backend.is_instance_valid() {
        return "Backend simpanan tidak tersedia.".into();
    }
    let mut handle = backend.clone();
    handle
        .call("write_text", &[path.to_variant(), text.to_variant()])
        .try_to::<GString>()
        .unwrap_or_default()
}

fn backend_remove(backend: &Gd<RefCounted>, path: &GString) -> GString {
    if !backend.is_instance_valid() {
        return "Backend simpanan tidak tersedia.".into();
    }
    let mut handle = backend.clone();
    handle
        .call("remove", &[path.to_variant()])
        .try_to::<GString>()
        .unwrap_or_default()
}

fn fail(reason: GString) -> Dictionary<Variant, Variant> {
    VvResult::fail(reason, Dictionary::new())
}

fn ok_fields(fields: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
    VvResult::ok(fields)
}

impl VvSaveStore {
    fn profile_dir_value(&self) -> GString {
        path_join(&self.root, &self.profile)
    }

    fn slot_path_value(&self, slot: i64) -> GString {
        path_join(
            &self.profile_dir_value(),
            &GString::from(format!("slot{}.json", slot).as_str()),
        )
    }

    fn local_path_value(&self) -> GString {
        path_join(&self.profile_dir_value(), &"local.json".into())
    }
}

#[godot_api]
impl VvSaveStore {
    #[func]
    fn create(root: GString, profile: GString) -> Gd<Self> {
        Gd::from_init_fn(|base| Self {
            base,
            root,
            profile: sanitize(&profile),
        })
    }

    /// Push the GDScript-visible fields before every call.
    #[func]
    fn sync(&mut self, root: GString, profile: GString) {
        self.root = root;
        self.profile = profile;
    }

    #[func]
    fn state(&self) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("root", &self.root.to_variant());
        out.insert("profile", &self.profile.to_variant());
        out
    }

    #[func]
    fn set_profile(&mut self, profile: GString) -> GString {
        self.profile = sanitize(&profile);
        self.profile.clone()
    }

    #[func]
    fn sanitize_profile(raw: GString) -> GString {
        sanitize(&raw)
    }

    #[func]
    fn profile_dir(&self) -> GString {
        self.profile_dir_value()
    }

    #[func]
    fn slot_path(&self, slot: i64) -> GString {
        self.slot_path_value(slot)
    }

    #[func]
    fn local_path(&self) -> GString {
        self.local_path_value()
    }

    // --- Slots ---------------------------------------------------------

    #[func]
    fn read_slot(&self, slot: i64, backend: Gd<RefCounted>) -> Dictionary<Variant, Variant> {
        if slot < SLOT_MIN || slot > SLOT_MAX {
            return fail("Slot simpan tidak valid (1-3).".into());
        }
        let path = self.slot_path_value(slot);
        if !backend_exists(&backend, &path) {
            return fail(GString::from(format!("Slot {} kosong.", slot).as_str()));
        }
        let Some(text) = backend_read_text(&backend, &path) else {
            return fail(GString::from(
                format!("Slot {} tidak bisa dibaca.", slot).as_str(),
            ));
        };
        let data = Json::parse_string(&text);
        if data.get_type() == VariantType::NIL
            || data
                .try_to::<Dictionary<Variant, Variant>>()
                .is_err()
        {
            return fail(GString::from(
                format!("Slot {} rusak: bukan JSON objek.", slot).as_str(),
            ));
        }
        let mut fields: Dictionary<Variant, Variant> = Dictionary::new();
        fields.insert("path", &path.to_variant());
        fields.insert("envelope", &data);
        ok_fields(fields)
    }

    #[func]
    fn write_slot(
        &self,
        slot: i64,
        envelope: Dictionary<Variant, Variant>,
        expected_revision: i64,
        backend: Gd<RefCounted>,
    ) -> Dictionary<Variant, Variant> {
        if slot < SLOT_MIN || slot > SLOT_MAX {
            return fail("Slot simpan tidak valid (1-3).".into());
        }
        let new_revision = envelope
            .get("revision")
            .map(|value| variant_i64(&value))
            .unwrap_or(0);
        let existing = self.read_slot(slot, backend.clone());
        let exists = existing
            .get("ok")
            .map(|value| variant_bool(&value))
            .unwrap_or(false);
        if exists {
            let old_revision = existing
                .get("envelope")
                .and_then(|value| value.try_to::<Dictionary<Variant, Variant>>().ok())
                .and_then(|envelope| envelope.get("revision"))
                .map(|value| variant_i64(&value))
                .unwrap_or(0);
            if expected_revision >= 0 && old_revision != expected_revision {
                return fail(GString::from(
                    format!(
                        "Revisi simpanan berubah (diharapkan {}, ada {}).",
                        expected_revision, old_revision
                    )
                    .as_str(),
                ));
            }
            if new_revision <= old_revision {
                return fail(GString::from(
                    format!(
                        "Slot {} sudah berisi revisi {}; muat dulu sebelum menimpa.",
                        slot, old_revision
                    )
                    .as_str(),
                ));
            }
        } else if expected_revision > 0 {
            return fail(GString::from(
                format!("Slot {} tidak punya revisi {}.", slot, expected_revision).as_str(),
            ));
        }
        let path = self.slot_path_value(slot);
        let text = Json::stringify_ex(&envelope.to_variant())
            .indent("\t")
            .done();
        let error = backend_write_text(&backend, &path, &text);
        if !error.is_empty() {
            return fail(error);
        }
        let mut fields: Dictionary<Variant, Variant> = Dictionary::new();
        fields.insert("path", &path.to_variant());
        fields.insert("revision", &new_revision.to_variant());
        ok_fields(fields)
    }

    #[func]
    fn clear_slot(&self, slot: i64, backend: Gd<RefCounted>) -> Dictionary<Variant, Variant> {
        if slot < SLOT_MIN || slot > SLOT_MAX {
            return fail("Slot simpan tidak valid (1-3).".into());
        }
        let path = self.slot_path_value(slot);
        if !backend_exists(&backend, &path) {
            let mut fields: Dictionary<Variant, Variant> = Dictionary::new();
            fields.insert("removed", &false.to_variant());
            return ok_fields(fields);
        }
        let error = backend_remove(&backend, &path);
        if !error.is_empty() {
            return fail(error);
        }
        let mut fields: Dictionary<Variant, Variant> = Dictionary::new();
        fields.insert("removed", &true.to_variant());
        ok_fields(fields)
    }

    /// Lightweight rows for the Simpan page; a corrupt slot is reported, not
    /// hidden.
    #[func]
    fn slot_summaries(&self, backend: Gd<RefCounted>) -> Array<Variant> {
        let mut rows = Array::<Variant>::new();
        for slot in SLOT_MIN..=SLOT_MAX {
            let read = self.read_slot(slot, backend.clone());
            let read_ok = read
                .get("ok")
                .map(|value| variant_bool(&value))
                .unwrap_or(false);
            let path = self.slot_path_value(slot);
            if !read_ok {
                let mut row: Dictionary<Variant, Variant> = Dictionary::new();
                row.insert("slot", &slot.to_variant());
                row.insert("exists", &backend_exists(&backend, &path).to_variant());
                row.insert("ok", &false.to_variant());
                row.insert(
                    "reason",
                    &read.get("reason").unwrap_or_else(Variant::nil),
                );
                rows.push(&row.to_variant());
                continue;
            }
            let envelope = read
                .get("envelope")
                .and_then(|value| value.try_to::<Dictionary<Variant, Variant>>().ok())
                .unwrap_or_default();
            let world = dict_dict(&envelope, "world");
            let mut row: Dictionary<Variant, Variant> = Dictionary::new();
            row.insert("slot", &slot.to_variant());
            row.insert("exists", &true.to_variant());
            row.insert("ok", &true.to_variant());
            row.insert(
                "revision",
                &envelope
                    .get("revision")
                    .map(|value| variant_i64(&value))
                    .unwrap_or(0)
                    .to_variant(),
            );
            row.insert(
                "saved_at",
                &envelope
                    .get("saved_at")
                    .map(|value| value.stringify())
                    .unwrap_or_else(|| "?".into())
                    .to_variant(),
            );
            row.insert(
                "map_id",
                &world
                    .get("map_id")
                    .map(|value| variant_i64(&value))
                    .unwrap_or(0)
                    .to_variant(),
            );
            row.insert(
                "map_name",
                &world
                    .get("map_name")
                    .map(|value| value.stringify())
                    .unwrap_or_default()
                    .to_variant(),
            );
            row.insert(
                "stage_state",
                &world
                    .get("stage_state")
                    .map(|value| value.stringify())
                    .unwrap_or_default()
                    .to_variant(),
            );
            rows.push(&row.to_variant());
        }
        rows
    }

    // --- Local profile store ------------------------------------------

    #[func]
    fn read_local(&self, backend: Gd<RefCounted>) -> Dictionary<Variant, Variant> {
        let path = self.local_path_value();
        if !backend_exists(&backend, &path) {
            return fail("Data lokal profil belum ada.".into());
        }
        let Some(text) = backend_read_text(&backend, &path) else {
            return fail("Data lokal profil tidak bisa dibaca.".into());
        };
        let data = Json::parse_string(&text);
        if data.get_type() == VariantType::NIL
            || data
                .try_to::<Dictionary<Variant, Variant>>()
                .is_err()
        {
            return fail("Data lokal profil rusak: bukan JSON objek.".into());
        }
        let mut fields: Dictionary<Variant, Variant> = Dictionary::new();
        fields.insert("path", &path.to_variant());
        fields.insert("envelope", &data);
        ok_fields(fields)
    }

    #[func]
    fn write_local(
        &self,
        envelope: Dictionary<Variant, Variant>,
        backend: Gd<RefCounted>,
    ) -> Dictionary<Variant, Variant> {
        let path = self.local_path_value();
        let text = Json::stringify_ex(&envelope.to_variant())
            .indent("\t")
            .done();
        let error = backend_write_text(&backend, &path, &text);
        if !error.is_empty() {
            return fail(error);
        }
        let mut fields: Dictionary<Variant, Variant> = Dictionary::new();
        fields.insert("path", &path.to_variant());
        ok_fields(fields)
    }

    #[func]
    fn clear_local(&self, backend: Gd<RefCounted>) -> Dictionary<Variant, Variant> {
        let path = self.local_path_value();
        if !backend_exists(&backend, &path) {
            let mut fields: Dictionary<Variant, Variant> = Dictionary::new();
            fields.insert("removed", &false.to_variant());
            return ok_fields(fields);
        }
        let error = backend_remove(&backend, &path);
        if !error.is_empty() {
            return fail(error);
        }
        let mut fields: Dictionary<Variant, Variant> = Dictionary::new();
        fields.insert("removed", &true.to_variant());
        ok_fields(fields)
    }
}

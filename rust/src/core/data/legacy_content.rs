use godot::classes::file_access::ModeFlags;
use godot::classes::{FileAccess, Json, ResourceLoader};
use godot::global::push_error;
use godot::prelude::*;

use crate::core::data::legacy_content_document::VvLegacyContentDocument;

/// Resolves content documents from the editable resources under
/// `resources/legacy/` and falls back to the frozen legacy JSON contract.
///
/// The `DOCUMENTS` map and `LEGACY_DIR` stay in legacy_content.gd and are
/// passed in by the shim, so the constants have exactly one home. The cache
/// lives in the GDScript shim: a Rust thread-local holding Godot values would
/// be dropped after engine shutdown and abort the process.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvLegacyContent {
    base: Base<RefCounted>,
}

fn text_at(source: &Dictionary<Variant, Variant>, key: &str) -> GString {
    source
        .get(key)
        .and_then(|value| value.try_to::<GString>().ok())
        .unwrap_or_default()
}

#[godot_api]
impl VvLegacyContent {
    /// The authored document when present, otherwise the legacy JSON file.
    #[func]
    fn load_document(
        name: GString,
        documents: Dictionary<Variant, Variant>,
        legacy_dir: GString,
    ) -> Dictionary<Variant, Variant> {
        let key = name.to_string();
        let mut data = Dictionary::<Variant, Variant>::new();
        let resource_path = text_at(&documents, &key);
        if !resource_path.is_empty() {
            let mut loader = ResourceLoader::singleton();
            if loader.exists(&resource_path) {
                if let Some(resource) = loader.load(&resource_path) {
                    if let Ok(payload) =
                        resource.get("payload").try_to::<Dictionary<Variant, Variant>>()
                    {
                        let meta = VvLegacyContentDocument::metadata(payload.clone());
                        let doc = VvLegacyContentDocument::create(
                            name.clone(),
                            text_at(&meta, "contract_version"),
                            text_at(&meta, "schema"),
                            payload,
                        );
                        let doc = doc.bind();
                        if doc.is_usable() {
                            data = doc.payload();
                        }
                    }
                }
            }
        }
        if data.is_empty() {
            data = Self::read_legacy_json(name, legacy_dir);
        }
        data
    }

    /// Reads the frozen JSON contract directly (bake tool, guards, oracle tests).
    #[func]
    fn read_legacy_json(
        name: GString,
        legacy_dir: GString,
    ) -> Dictionary<Variant, Variant> {
        let path = GString::from(
            format!("{}{}.json", legacy_dir.to_string(), name.to_string()).as_str(),
        );
        let mut loader = ResourceLoader::singleton();
        if loader.exists(&path) {
            if let Some(resource) = loader.load(&path) {
                if let Ok(json) = resource.try_cast::<Json>() {
                    if let Ok(data) = json.get_data().try_to::<Dictionary<Variant, Variant>>() {
                        return data;
                    }
                }
            }
        }
        let Some(mut handle) = FileAccess::open(&path, ModeFlags::READ) else {
            push_error(&[GString::from(
                format!("LegacyContent: gagal membaca {}", path.to_string()).as_str(),
            )
            .to_variant()]);
            return Dictionary::new();
        };
        let text = handle.get_as_text();
        handle.close();
        match Json::parse_string(&text).try_to::<Dictionary<Variant, Variant>>() {
            Ok(parsed) => parsed,
            Err(_) => Dictionary::new(),
        }
    }
}

use godot::prelude::*;

/// Pure helpers behind tests/data/run_legacy_content_tests.gd.
///
/// The runner, its `_check` assertions and every golden value stay in
/// GDScript: they are the oracle for the legacy content port. Only the
/// document-name lookup and ordering are shared with the Rust path.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvLegacyContentRunTests {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvLegacyContentRunTests {
    /// `str(documents.get(name, ""))`: the registered resource path for one
    /// content document, or "" when the document is unknown.
    #[func]
    fn document_path(documents: Dictionary<Variant, Variant>, name: GString) -> GString {
        documents
            .get(&name.to_variant())
            .map(|value| GString::from(value.to_string().as_str()))
            .unwrap_or_else(|| GString::from(""))
    }

    /// Sorted document names, matching `DOCUMENTS.keys(); Array.sort()`.
    #[func]
    fn sorted_names(documents: Dictionary<Variant, Variant>) -> Array<Variant> {
        let mut keys = documents.keys_array().upcast_any_array();
        keys.sort_unstable();
        match keys.try_cast_var_array() {
            Ok(array) => array,
            Err(_) => Array::new(),
        }
    }
}

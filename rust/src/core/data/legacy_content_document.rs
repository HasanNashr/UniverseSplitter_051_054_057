use godot::prelude::*;

/// Rust mirror of LegacyContentDocument (editor-authored legacy content).
///
/// The `@export` fields stay on the GDScript Resource (the .tres points at the
/// script and the inspector edits it); this class mirrors that state so the
/// shim can delegate reads and writes. It also owns the payload metadata
/// extraction reused by VvLegacyContent when it loads a document resource.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvLegacyContentDocument {
    base: Base<RefCounted>,
    document: String,
    contract_version: String,
    schema: String,
    payload: Dictionary<Variant, Variant>,
}

fn text_at(source: &Dictionary<Variant, Variant>, key: &str) -> GString {
    source
        .get(key)
        .and_then(|value| value.try_to::<GString>().ok())
        .unwrap_or_default()
}

#[godot_api]
impl VvLegacyContentDocument {
    /// Factory used by the shim's `_init`.
    #[func]
    pub(crate) fn create(
        document: GString,
        contract_version: GString,
        schema: GString,
        payload: Dictionary<Variant, Variant>,
    ) -> Gd<Self> {
        Gd::from_init_fn(|base| Self {
            base,
            document: document.to_string(),
            contract_version: contract_version.to_string(),
            schema: schema.to_string(),
            payload,
        })
    }

    /// Push the complete GDScript state in one call (shim `_sync`).
    #[func]
    fn set_data(
        &mut self,
        document: GString,
        contract_version: GString,
        schema: GString,
        payload: Dictionary<Variant, Variant>,
    ) {
        self.document = document.to_string();
        self.contract_version = contract_version.to_string();
        self.schema = schema.to_string();
        self.payload = payload;
    }

    #[func]
    fn set_document(&mut self, value: GString) {
        self.document = value.to_string();
    }

    #[func]
    fn set_contract_version(&mut self, value: GString) {
        self.contract_version = value.to_string();
    }

    #[func]
    fn set_schema(&mut self, value: GString) {
        self.schema = value.to_string();
    }

    #[func]
    fn set_payload(&mut self, value: Dictionary<Variant, Variant>) {
        self.payload = value;
    }

    #[func]
    fn document(&self) -> GString {
        GString::from(self.document.as_str())
    }

    #[func]
    fn contract_version(&self) -> GString {
        GString::from(self.contract_version.as_str())
    }

    #[func]
    fn schema(&self) -> GString {
        GString::from(self.schema.as_str())
    }

    #[func]
    pub(crate) fn payload(&self) -> Dictionary<Variant, Variant> {
        self.payload.clone()
    }

    /// An empty payload means the authored document is unusable and the
    /// legacy JSON contract must be read instead.
    #[func]
    pub(crate) fn is_usable(&self) -> bool {
        !self.payload.is_empty()
    }

    /// Metadata carried by a legacy payload: `contract_version` and `schema`.
    #[func]
    pub(crate) fn metadata(
        payload: Dictionary<Variant, Variant>,
    ) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        out.insert("contract_version", &text_at(&payload, "contract_version").to_variant());
        out.insert("schema", &text_at(&payload, "schema").to_variant());
        out
    }
}

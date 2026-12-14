use godot::prelude::*;

/// Pure decisions for `tools/bake_legacy_content.gd`.
///
/// The SceneTree script keeps the file access and the ResourceSaver call;
/// this helper owns the argument parsing, the overwrite policy and the
/// document contract fields (contract_version/schema).
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBakeLegacyContent {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvBakeLegacyContent {
    /// `--force` is the only user argument this tool understands.
    #[func]
    fn force_requested(args: PackedStringArray) -> bool {
        args.as_slice()
            .iter()
            .any(|arg| arg.to_string() == "--force")
    }

    /// An existing resource is authoritative unless the caller forces it.
    #[func]
    fn skip_existing(exists: bool, force: bool) -> bool {
        exists && !force
    }

    /// Contract fields of a legacy payload, always present (empty string when
    /// the document does not declare them). Values stay raw so the script's
    /// `str()` conversion is unchanged.
    #[func]
    fn document_fields(payload: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        let empty = GString::from("").to_variant();
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert(
            "contract_version",
            &payload.get("contract_version").unwrap_or(empty.clone()),
        );
        out.insert("schema", &payload.get("schema").unwrap_or(empty));
        out
    }
}

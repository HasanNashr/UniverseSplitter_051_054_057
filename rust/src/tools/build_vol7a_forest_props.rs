use godot::prelude::*;

/// Pure naming/anchor math for tools/build_vol7a_forest_props.gd.
///
/// The SceneTree script copies the runtime png, instantiates the shadow and
/// saves the prop scenes; this helper derives the short name, scene name,
/// prop id, sprite offset, shadow radius and scale from the pack metadata.
/// PACK, RUNTIME, SCENE_DIR, SHADOW_SCENE, PROP_SCRIPT and ACCEPTED stay in
/// the GDScript file as constants.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBuildVol7aForestProps {
    base: Base<RefCounted>,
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

fn vector_from(value: Option<Variant>) -> Vector2 {
    let Some(value) = value else {
        return Vector2::ZERO;
    };
    let Ok(array) = value.try_to::<Array<Variant>>() else {
        return Vector2::ZERO;
    };
    Vector2::new(
        array.get(0).map(|item| to_f64(&item) as f32).unwrap_or(0.0),
        array.get(1).map(|item| to_f64(&item) as f32).unwrap_or(0.0),
    )
}

/// Snake_case -> PascalCase for the lowercase prop ids (non-alphanumeric
/// separators are dropped, each word capitalized).
fn pascal_case(text: &str) -> String {
    let mut out = String::new();
    for word in text.split(|ch: char| !ch.is_alphanumeric()) {
        if word.is_empty() {
            continue;
        }
        let mut chars = word.chars();
        if let Some(first) = chars.next() {
            out.extend(first.to_uppercase());
            out.push_str(&chars.as_str().to_lowercase());
        }
    }
    out
}

#[godot_api]
impl VvBuildVol7aForestProps {
    /// `prop_forest_tree_pine` -> `tree_pine`.
    #[func]
    fn short_name(id: GString) -> GString {
        let text = id.to_string();
        let short = text.strip_prefix("prop_forest_").unwrap_or(&text);
        GString::from(short)
    }

    /// Editor-facing node name, e.g. `TreePine`.
    #[func]
    fn scene_name(short: GString) -> GString {
        GString::from(pascal_case(short.to_string().as_str()).as_str())
    }

    /// Stable prop identity: `prop:forest:<short>`.
    #[func]
    fn prop_id(short: GString) -> GString {
        GString::from(format!("prop:forest:{}", short.to_string()).as_str())
    }

    /// Size from the metadata `size` entry.
    #[func]
    fn meta_size(meta: Dictionary<Variant, Variant>) -> Vector2 {
        vector_from(meta.get("size"))
    }

    /// Anchor from the metadata `anchor` entry.
    #[func]
    fn meta_anchor(meta: Dictionary<Variant, Variant>) -> Vector2 {
        vector_from(meta.get("anchor"))
    }

    /// Suggested scale (0.5 when the metadata is silent).
    #[func]
    fn scale_suggestion(meta: Dictionary<Variant, Variant>) -> f64 {
        meta.get("scale_suggestion")
            .map(|value| to_f64(&value))
            .unwrap_or(0.5)
    }

    /// Shadow radius: at least 3 px, otherwise a fraction of the width.
    #[func]
    fn shadow_radius(size: Vector2) -> f64 {
        (size.x as f64 * 0.16).max(3.0)
    }

    /// Feet on the node origin: the estimated anchor is bottom-center.
    #[func]
    fn sprite_offset(size: Vector2, anchor: Vector2) -> Vector2 {
        Vector2::new(
            (size.x as f64 * 0.5 - anchor.x as f64) as f32,
            (size.y as f64 * 0.5 - anchor.y as f64) as f32,
        )
    }
}

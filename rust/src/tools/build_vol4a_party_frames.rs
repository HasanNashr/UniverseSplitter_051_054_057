use godot::prelude::*;

/// Pure strip/animation math for tools/build_vol4a_party_frames.gd.
///
/// The SceneTree script loads textures and saves the SpriteFrames resources;
/// this helper resolves the accepted animation list per character, builds the
/// asset ids and frame regions. PACK, RUNTIME, OUT_DIR, CHARACTERS and
/// ACCEPTED stay in the GDScript file as constants.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBuildVol4aPartyFrames {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvBuildVol4aPartyFrames {
    /// Accepted animation names for one character (empty when unknown).
    #[func]
    fn accepted_animations(
        accepted: Dictionary<Variant, Variant>,
        character: GString,
    ) -> Array<Variant> {
        accepted
            .get(&character.to_variant())
            .and_then(|value| value.try_to::<Array<Variant>>().ok())
            .unwrap_or_default()
    }

    /// Asset id: `chr_<character>_<animation>`.
    #[func]
    fn animation_id(character: GString, animation: GString) -> GString {
        GString::from(
            format!(
                "chr_{}_{}",
                character.to_string(),
                animation.to_string()
            )
            .as_str(),
        )
    }

    /// Column indices 0..columns-1.
    #[func]
    fn column_indices(columns: i64) -> Array<Variant> {
        (0..columns).map(|col| col.to_variant()).collect()
    }

    /// AtlasTexture region for one frame of a horizontal strip.
    #[func]
    fn frame_region(col: i64, cell: Vector2i) -> Rect2 {
        Rect2::new(
            Vector2::new((col * cell.x as i64) as f32, 0.0),
            Vector2::new(cell.x as f32, cell.y as f32),
        )
    }
}

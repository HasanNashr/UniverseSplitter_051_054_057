use godot::classes::{AtlasTexture, Texture2D};
use godot::prelude::*;

/// Pure helpers behind tests/assets/run_npc_art_tests.gd.
///
/// The runner, its `_check` assertions and every golden portrait key stay in
/// GDScript. Only the texture introspection helpers are shared with the Rust
/// path.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvNpcArtRunTests {
    base: Base<RefCounted>,
}

/// Mirror of SHARED_NPC_SHEET; the GDScript constant stays authoritative.
const SHARED_NPC_SHEET: &str = "res://assets/world/actors/npcs.png";

/// `tex as Texture2D` for a Variant that may hold null or another object type.
fn texture_of(tex: &Variant) -> Option<Gd<Texture2D>> {
    let object = tex.try_to::<Gd<Object>>().ok()?;
    object.try_cast::<Texture2D>().ok()
}

#[godot_api]
impl VvNpcArtRunTests {
    /// `resource_path` of a texture, or "<null>" for anything else.
    #[func]
    fn path(tex: Variant) -> GString {
        match texture_of(&tex) {
            Some(texture) => texture.upcast::<Resource>().get_path(),
            None => GString::from("<null>"),
        }
    }

    /// True when the texture is an AtlasTexture cut from the shared NPC sheet.
    #[func]
    fn is_shared(tex: Variant) -> bool {
        let Some(texture) = texture_of(&tex) else {
            return false;
        };
        let Ok(atlas_texture) = texture.try_cast::<AtlasTexture>() else {
            return false;
        };
        let Some(atlas) = atlas_texture.get_atlas() else {
            return false;
        };
        atlas.upcast::<Resource>().get_path() == SHARED_NPC_SHEET
    }
}

use std::collections::HashMap;

use godot::classes::{AtlasTexture, ResourceLoader, Texture2D};
use godot::prelude::*;

/// Port of `scripts/battle/combat_art.gd` (original artwork library).
///
/// BACKGROUND/PARTY/ENEMIES stay in the GDScript file (mirrored here as
/// private values); the shim creates one helper instance and keeps it in a
/// static var, so the texture cache lives in this RefCounted instance rather
/// than in a Rust thread-local (which would outlive the engine and abort at
/// shutdown).
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvCombatArt {
    base: Base<RefCounted>,
    textures: HashMap<String, Gd<Texture2D>>,
}

const BACKGROUND: &str = "res://assets/battle/biomes.png";
const PARTY: &str = "res://assets/battle/party-pixel.png";
const ENEMIES: &str = "res://assets/battle/enemies-pixel.png";

#[godot_api]
impl VvCombatArt {
    /// One cached helper instance per GDScript static var.
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self {
            base,
            textures: HashMap::new(),
        })
    }

    /// Cached atlas cell: `texture_at(path, columns, rows, index)`.
    #[func]
    fn texture_at(
        &mut self,
        path: GString,
        columns: i64,
        rows: i64,
        index: i64,
    ) -> Option<Gd<Texture2D>> {
        if columns <= 0 || rows <= 0 {
            return None;
        }
        let key = format!("{}:{}", path.to_string(), index);
        if let Some(texture) = self.textures.get(&key) {
            return Some(texture.clone());
        }
        let mut loader = ResourceLoader::singleton();
        if !loader.exists(&path) {
            return None;
        }
        let resource = loader.load(&path)?;
        let source = resource.try_cast::<Texture2D>().ok()?;
        let cell = Vector2::new(
            (source.get_width() as f64 / columns as f64).floor() as real,
            (source.get_height() as f64 / rows as f64).floor() as real,
        );
        let x = (index % columns) as real;
        // GDScript `int(index / float(columns))` truncates toward zero.
        let y = (index as f64 / columns as f64) as i64 as real;
        let mut art = AtlasTexture::new_gd();
        art.set_atlas(&source);
        art.set_region(Rect2::new(Vector2::new(x, y) * cell, cell));
        art.set_filter_clip(true);
        let texture: Gd<Texture2D> = art.upcast();
        self.textures.insert(key, texture.clone());
        Some(texture)
    }

    /// Background strip for a battle region.
    #[func]
    fn backdrop(&mut self, region: i64) -> Option<Gd<Texture2D>> {
        let biome = match region {
            3 => 1,
            4 | 5 => 2,
            6 | 7 => 3,
            _ => 0,
        };
        self.texture_at(GString::from(BACKGROUND), 2, 2, biome)
    }

    /// Party portrait cell (2x2 sheet, clamped to the four heroes).
    #[func]
    fn hero(&mut self, index: i64) -> Option<Gd<Texture2D>> {
        self.texture_at(GString::from(PARTY), 2, 2, index.clamp(0, 3))
    }

    /// Enemy cell (4x2 sheet); the awakened boss has its own cell.
    #[func]
    fn foe(&mut self, kind: i64, awakened: bool) -> Option<Gd<Texture2D>> {
        let index = if kind == 4 && awakened {
            7
        } else {
            kind.clamp(0, 6)
        };
        self.texture_at(GString::from(ENEMIES), 4, 2, index)
    }
}

use godot::prelude::*;

/// Pure geometry for the Vector Valley asset pack resources.
///
/// build_pack_resources.gd stays a SceneTree tool: it loads textures, builds
/// SpriteFrames/TileSet/prop scenes and saves them. This helper owns the
/// numbers those resources are made of: the 96x88 frame region, the tileset
/// collision square, the prop collider size/offsets and the overwrite rule.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBuildPackResources {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvBuildPackResources {
    /// True when the build may write the file: `--force`, or nothing there.
    #[func]
    fn should_save(exists: bool, force: bool) -> bool {
        force || !exists
    }

    /// Frame region inside a 96 px character cell: full width, feet height.
    #[func]
    fn cell_region(col: i64, row: i64, cell: i64, feet: i64) -> Rect2 {
        Rect2::new(
            Vector2::new((col * cell) as f32, (row * cell) as f32),
            Vector2::new(cell as f32, feet as f32),
        )
    }

    /// Collision polygon of one solid tile: a centred square of half a tile.
    #[func]
    fn collision_square(tile_size: Vector2i) -> PackedVector2Array {
        let half = tile_size.x as f32 * 0.5;
        let mut points = PackedVector2Array::new();
        points.push(Vector2::new(-half, -half));
        points.push(Vector2::new(half, -half));
        points.push(Vector2::new(half, half));
        points.push(Vector2::new(-half, half));
        points
    }

    /// Geometry of one prop scene derived from its texture:
    /// {"has_body", "size" (rounded collider), "shape_position",
    ///  "sprite_offset"}. `footprint` is the collider fraction of the sprite.
    #[func]
    fn prop_geometry(texture_size: Vector2, footprint: Vector2) -> Dictionary<Variant, Variant> {
        let size = Vector2::new(
            texture_size.x * footprint.x,
            texture_size.y * footprint.y,
        );
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("has_body", &(footprint != Vector2::ZERO).to_variant());
        out.insert("size", &size.round().to_variant());
        out.insert(
            "shape_position",
            &Vector2::new(0.0, -size.y * 0.5).to_variant(),
        );
        out.insert(
            "sprite_offset",
            &Vector2::new(0.0, -texture_size.y * 0.5).to_variant(),
        );
        out
    }
}

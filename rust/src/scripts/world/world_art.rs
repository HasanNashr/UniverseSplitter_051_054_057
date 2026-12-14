use godot::prelude::*;

/// Port of `scripts/world/world_art.gd`: deterministic pixel art for the
/// layered 2D world proof.
///
/// Painting stays in GDScript (Image/ImageTexture authoring and the sheet
/// cache); this helper owns the pure integer/colour math shared by every
/// painter: the spatial hash, channel shading, facing rows, water frames,
/// sheet indices, frame keys and atlas regions.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvWorldArt {
    base: Base<RefCounted>,
}

/// Godot's `posmod`: the remainder keeps the sign of a positive modulo.
fn posmod(value: i64, modulo: i64) -> i64 {
    if modulo == 0 {
        return 0;
    }
    let mut remainder = value % modulo;
    if remainder < 0 && modulo > 0 {
        remainder += modulo;
    }
    remainder
}

#[godot_api]
impl VvWorldArt {
    /// Stable spatial hash used by the procedural painters.
    #[func]
    fn hash(x: i64, y: i64) -> i64 {
        let mut h = x
            .wrapping_mul(374761393)
            .wrapping_add(y.wrapping_mul(668265263));
        h = (h ^ (h >> 13)).wrapping_mul(1274126177);
        (h ^ (h >> 16)).wrapping_abs()
    }

    /// Channel-wise shade; alpha is kept.
    #[func]
    fn shade(color: Color, factor: f64) -> Color {
        let f = factor as f32;
        Color::from_rgba(
            (color.r * f).clamp(0.0, 1.0),
            (color.g * f).clamp(0.0, 1.0),
            (color.b * f).clamp(0.0, 1.0),
            color.a,
        )
    }

    /// Row order shared by every actor sheet: 0 down, 1 left, 2 right, 3 up.
    #[func]
    fn dir_row(facing: Vector2) -> i64 {
        if facing.y < -0.5 {
            return 3;
        }
        if facing.x < -0.5 {
            return 1;
        }
        if facing.x > 0.5 {
            return 2;
        }
        0
    }

    /// Column of the first animated water frame in terrain-v2.png.
    #[func]
    fn water_column(frame: i64, terrain_v2_cols: i64, water_frames: i64) -> i64 {
        if water_frames <= 0 {
            return terrain_v2_cols;
        }
        (terrain_v2_cols - water_frames) + posmod(frame, water_frames)
    }

    /// Prop sheet index clamped to the authored prop count.
    #[func]
    fn prop_index(index: i64, prop_count: i64) -> i64 {
        if prop_count <= 0 {
            return 0;
        }
        index.clamp(0, prop_count - 1)
    }

    /// NPC palette row for a variant.
    #[func]
    fn npc_palette_index(variant: i64, palette_count: i64) -> i64 {
        if palette_count <= 0 {
            return 0;
        }
        posmod(variant, palette_count)
    }

    /// Cache key of one sheet frame.
    #[func]
    fn frame_key(path: GString, cols: i64, col: i64, row: i64, fw: i64, fh: i64) -> GString {
        GString::from(
            format!(
                "{}|{}|{}|{}|{}|{}",
                path.to_string(),
                cols,
                col,
                row,
                fw,
                fh
            )
            .as_str(),
        )
    }

    /// Atlas region of one sheet frame.
    #[func]
    fn atlas_region(col: i64, row: i64, cols: i64, fw: i64, fh: i64) -> Rect2 {
        let columns = cols.max(1);
        Rect2::from_components(
            (posmod(col, columns) * fw) as f32,
            (row * fh) as f32,
            fw as f32,
            fh as f32,
        )
    }
}

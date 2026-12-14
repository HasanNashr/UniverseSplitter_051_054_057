use godot::prelude::*;

/// Pure tile-plan math for tools/build_terrain_tileset.gd.
///
/// The SceneTree script still builds and saves the TileSet resource; this
/// helper only decides which atlas columns exist and how the water frames
/// are timed. TERRAIN_V2_COLS, TERRAIN_V2_ROWS, WATER_FRAMES and
/// WATER_FRAME_SECONDS stay in the GDScript file as constants.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBuildTerrainTileset {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvBuildTerrainTileset {
    /// Columns that carry static art: the water animation owns the rest.
    #[func]
    fn base_columns(columns: i64, water_frames: i64) -> i64 {
        columns - water_frames
    }

    /// One frame duration per water frame.
    #[func]
    fn water_frame_durations(water_frames: i64, frame_seconds: f64) -> Array<Variant> {
        (0..water_frames)
            .map(|_| frame_seconds.to_variant())
            .collect::<Array<Variant>>()
    }

    /// Static tiles created by the script (water base tiles excluded).
    #[func]
    fn tile_count(columns: i64, rows: i64, water_frames: i64) -> i64 {
        (columns - water_frames) * rows
    }
}

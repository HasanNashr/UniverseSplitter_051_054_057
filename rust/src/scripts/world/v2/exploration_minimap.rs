use godot::prelude::*;

/// Port of `scripts/world/v2/exploration_minimap.gd`: the region minimap.
///
/// The Control node stays in GDScript (texture upload, draw calls, @export
/// palette, @onready children). This helper owns the pure geometry and lookup
/// work: the compact sizing rule, the terrain fit scale/offset, the per-tile
/// minimap colours and the marker layout the node draws.
///
/// TILE_PX and the @export sizes/colours stay in the GDScript file; TILE_PX is
/// mirrored here as a private value.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvExplorationMinimap {
    base: Base<RefCounted>,
}

const TILE_PX: f64 = 16.0;

fn to_i64(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    0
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

fn to_bool(value: &Variant) -> bool {
    value.try_to::<bool>().unwrap_or(false)
}

/// GDScript `str(value)`.
fn variant_str(value: &Variant) -> String {
    value.stringify().to_string()
}

fn color_byte(value: f32) -> u8 {
    ((value as f64) * 255.0).round().clamp(0.0, 255.0) as u8
}

fn as_array(value: &Variant) -> Array<Variant> {
    value.try_to::<Array<Variant>>().unwrap_or_default()
}

fn as_dict(value: &Variant) -> Dictionary<Variant, Variant> {
    value
        .try_to::<Dictionary<Variant, Variant>>()
        .unwrap_or_default()
}

/// Four-point diamond used for portal/exit markers.
fn diamond(point: Vector2, extent: f32) -> PackedVector2Array {
    vec![
        point + Vector2::new(0.0, -extent),
        point + Vector2::new(extent, 0.0),
        point + Vector2::new(0.0, extent),
        point + Vector2::new(-extent, 0.0),
    ]
    .into()
}

#[godot_api]
impl VvExplorationMinimap {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self { base })
    }

    /// `custom_minimum_size` for `set_compact(compact, narrow)`.
    #[func]
    fn compact_min_size(
        narrow: bool,
        compact: bool,
        desktop: Vector2,
        compact_size: Vector2,
        narrow_size: Vector2,
    ) -> Vector2 {
        if narrow {
            narrow_size
        } else if compact {
            compact_size
        } else {
            desktop
        }
    }

    /// Fit scale, drawn map size and centering offset for `_sync_terrain`.
    #[func]
    fn terrain_view(tiles: Vector2i, panel: Vector2) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        let tx = tiles.x as f64;
        let ty = tiles.y as f64;
        if tx <= 0.0 || ty <= 0.0 || panel.x <= 0.0 || panel.y <= 0.0 {
            out.insert("scale", &1.0f64.to_variant());
            out.insert("map_size", &Vector2::ZERO.to_variant());
            out.insert("offset", &Vector2::ZERO.to_variant());
            out.insert("nearest", &true.to_variant());
            return out;
        }
        let fit = (panel.x as f64 / tx).min(panel.y as f64 / ty);
        // Whole pixels per tile when the map fits at 1:1 or larger; otherwise
        // the exact fit scale so the player marker stays inside the panel.
        let scale = if fit >= 1.0 { fit.floor() } else { fit };
        // GDScript multiplies Vector2 (32-bit components) by the float scale.
        let scale_f = scale as f32;
        let map_size = Vector2::new(tiles.x as f32 * scale_f, tiles.y as f32 * scale_f);
        let offset = Vector2::new(
            ((panel.x - map_size.x) * 0.5).round(),
            ((panel.y - map_size.y) * 0.5).round(),
        );
        out.insert("scale", &scale.to_variant());
        out.insert("map_size", &map_size.to_variant());
        out.insert("offset", &offset.to_variant());
        out.insert("nearest", &(scale >= 1.0).to_variant());
        out
    }

    /// RGB8 pixel bytes for the terrain image: walkable, water (minimap value
    /// 2) or solid, exactly like `_rebuild_terrain`.
    #[func]
    fn terrain_colors(
        mut defs: Gd<RefCounted>,
        map_index: i64,
        tiles: Vector2i,
        walkable: Color,
        water: Color,
        solid: Color,
    ) -> PackedByteArray {
        let mut data: Vec<u8> = Vec::new();
        if !defs.is_instance_valid() || tiles.x <= 0 || tiles.y <= 0 {
            return PackedByteArray::from(data);
        }
        data.reserve((tiles.x as usize) * (tiles.y as usize) * 3);
        for y in 0..tiles.y {
            for x in 0..tiles.x {
                let tile = defs.call(
                    "tile_at",
                    &[
                        map_index.to_variant(),
                        (x as i64).to_variant(),
                        (y as i64).to_variant(),
                    ],
                );
                let tile_id = to_i64(&tile);
                let mut color = walkable;
                let minimap = defs.call("minimap_value", &[tile_id.to_variant()]);
                if to_i64(&minimap) == 2 {
                    color = water;
                } else {
                    let is_solid = defs.call(
                        "is_solid_tile",
                        &[
                            map_index.to_variant(),
                            (x as i64).to_variant(),
                            (y as i64).to_variant(),
                        ],
                    );
                    if to_bool(&is_solid) {
                        color = solid;
                    }
                }
                data.push(color_byte(color.r));
                data.push(color_byte(color.g));
                data.push(color_byte(color.b));
            }
        }
        PackedByteArray::from(data)
    }

    /// Discovered exits and talked-to NPCs in map pixels for `_draw_markers`.
    #[func]
    fn discovery_plan(
        mut defs: Gd<RefCounted>,
        map_index: i64,
        visited: Dictionary<Variant, Variant>,
        talked: Dictionary<Variant, Variant>,
    ) -> Dictionary<Variant, Variant> {
        let mut exits = PackedVector2Array::new();
        let mut npcs = PackedVector2Array::new();
        if defs.is_instance_valid() {
            let portals = defs.call("portals_on", &[map_index.to_variant()]);
            for portal in as_array(&portals).iter_shared() {
                let portal = as_dict(&portal);
                let target = portal.get("target_map").map(|v| to_i64(&v)).unwrap_or(-1);
                if !visited.contains_key(&target.to_variant()) {
                    continue;
                }
                let rect = portal.get("rect").map(|v| as_array(&v)).unwrap_or_default();
                let x = rect.get(0).map(|v| to_f64(&v)).unwrap_or(0.0);
                let y = rect.get(1).map(|v| to_f64(&v)).unwrap_or(0.0);
                let w = rect.get(2).map(|v| to_f64(&v)).unwrap_or(0.0);
                let h = rect.get(3).map(|v| to_f64(&v)).unwrap_or(0.0);
                exits.push(Vector2::new((x + w * 0.5) as f32, (y + h * 0.5) as f32));
            }
            let records = defs.call("npcs_on", &[map_index.to_variant()]);
            for npc in as_array(&records).iter_shared() {
                let npc = as_dict(&npc);
                let stable = npc.get("stable_id").map(|v| variant_str(&v)).unwrap_or_default();
                if !talked.contains_key(&GString::from(stable.as_str()).to_variant()) {
                    continue;
                }
                if let Some(center) = npc.get("center").map(|v| as_array(&v)) {
                    let x = center.get(0).map(|v| to_f64(&v)).unwrap_or(0.0);
                    let y = center.get(1).map(|v| to_f64(&v)).unwrap_or(0.0);
                    npcs.push(Vector2::new(x as f32, y as f32));
                } else if let Some(tile) = npc.get("tile").map(|v| as_array(&v)) {
                    let x = tile.get(0).map(|v| to_f64(&v)).unwrap_or(0.0);
                    let y = tile.get(1).map(|v| to_f64(&v)).unwrap_or(0.0);
                    npcs.push(Vector2::new(
                        ((x + 0.5) * TILE_PX) as f32,
                        ((y + 0.5) * TILE_PX) as f32,
                    ));
                }
            }
        }
        let mut out = Dictionary::new();
        out.insert("exits", &exits.to_variant());
        out.insert("npcs", &npcs.to_variant());
        out
    }

    /// Everything `_draw_markers` needs: the frame rect, exit diamonds, NPC
    /// points, objective point and the player triangle + closed outline.
    #[func]
    fn marker_plan(
        tiles: Vector2i,
        scale: f64,
        offset: Vector2,
        exits: PackedVector2Array,
        npcs: PackedVector2Array,
        objective: Vector2,
        player: Vector2,
        facing: Vector2,
    ) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        if tiles.x <= 0 || tiles.y <= 0 {
            out.insert("valid", &false.to_variant());
            return out;
        }
        let scale_f = scale as f32;
        let map_size = Vector2::new(tiles.x as f32 * scale_f, tiles.y as f32 * scale_f);
        out.insert("valid", &true.to_variant());
        out.insert("rect", &Rect2::new(offset, map_size).to_variant());
        let pixels_to_ui = (scale / TILE_PX) as f32;

        let mut exit_shades: Array<Variant> = Array::new();
        let mut exit_marks: Array<Variant> = Array::new();
        for exit in exits.as_slice() {
            let point = offset + *exit * pixels_to_ui;
            exit_shades.push(&diamond(point, 4.0).to_variant());
            exit_marks.push(&diamond(point, 3.0).to_variant());
        }

        let mut npc_points = PackedVector2Array::new();
        for npc in npcs.as_slice() {
            npc_points.push(offset + *npc * pixels_to_ui);
        }

        let objective_finite = objective.x.is_finite() && objective.y.is_finite();
        let objective_point = if objective_finite {
            offset + objective * pixels_to_ui
        } else {
            Vector2::ZERO
        };

        let marker = offset + player * pixels_to_ui;
        // GDScript normalized() returns the zero vector for a zero vector;
        // godot-rust's normalized() panics there.
        let direction = facing.normalized_or_zero();
        let wing = direction.orthogonal();
        let arrow: PackedVector2Array = vec![
            marker + direction * 7.5,
            marker - direction * 3.8 + wing * 4.6,
            marker - direction * 3.8 - wing * 4.6,
        ]
        .into();
        let mut outline = arrow.clone();
        if let Some(first) = arrow.get(0) {
            outline.push(first);
        }

        out.insert("exit_shades", &exit_shades.to_variant());
        out.insert("exit_marks", &exit_marks.to_variant());
        out.insert("npc_points", &npc_points.to_variant());
        out.insert("objective_finite", &objective_finite.to_variant());
        out.insert("objective_point", &objective_point.to_variant());
        out.insert("player_point", &marker.to_variant());
        out.insert("player_arrow", &arrow.to_variant());
        out.insert("player_outline", &outline.to_variant());
        out
    }
}

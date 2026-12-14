use godot::prelude::*;

/// Pure helpers behind `tests/world/run_tests.gd`.
///
/// The runner keeps every check, the golden values and all Node/controller
/// interaction. This class only carries the deterministic data utilities used
/// by the reachability tests: entity tile resolution, the gate predicate, the
/// breadth-first walk over a map's solid grid and the small record accessors.
/// WorldDefs stays the source of the map data - the runner passes it in.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvWorldRunTests {
    base: Base<RefCounted>,
}

const OFFSETS: [Vector2i; 4] = [
    Vector2i::new(1, 0),
    Vector2i::new(-1, 0),
    Vector2i::new(0, 1),
    Vector2i::new(0, -1),
];

fn to_int(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    0
}

fn to_float(value: &Variant) -> f64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value as f64;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value;
    }
    0.0
}

fn plain_array(value: &Variant) -> Array<Variant> {
    value.try_to::<Array<Variant>>().unwrap_or_default()
}

fn plain_dict(value: &Variant) -> Dictionary<Variant, Variant> {
    value
        .try_to::<Dictionary<Variant, Variant>>()
        .unwrap_or_default()
}

fn array_float(values: &Array<Variant>, index: i64) -> f64 {
    values
        .get(index as usize)
        .map(|value| to_float(&value))
        .unwrap_or(0.0)
}

fn array_int(values: &Array<Variant>, index: i64) -> i64 {
    values
        .get(index as usize)
        .map(|value| to_int(&value))
        .unwrap_or(0)
}

fn solid_at(solid: &Array<Variant>, width: i64, x: i64, y: i64) -> bool {
    solid
        .get((y * width + x) as usize)
        .map(|value| value.try_to::<bool>().unwrap_or(false))
        .unwrap_or(false)
}

/// Tile coordinate of an entity record, from whichever placement field it
/// carries (tile, center, position, center_tile or patrol.a).
fn entity_tile_value(rec: &Dictionary<Variant, Variant>) -> Vector2i {
    if let Some(value) = rec.get("tile") {
        let tile = plain_array(&value);
        return Vector2i::new(array_int(&tile, 0) as i32, array_int(&tile, 1) as i32);
    }
    if let Some(value) = rec.get("center") {
        let center = plain_array(&value);
        return Vector2i::new(
            (array_float(&center, 0) / 16.0).floor() as i32,
            (array_float(&center, 1) / 16.0).floor() as i32,
        );
    }
    if let Some(value) = rec.get("position") {
        let position = plain_array(&value);
        return Vector2i::new(
            (array_float(&position, 0) / 16.0).floor() as i32,
            (array_float(&position, 1) / 16.0).floor() as i32,
        );
    }
    if let Some(value) = rec.get("center_tile") {
        let center_tile = plain_array(&value);
        return Vector2i::new(
            array_int(&center_tile, 0) as i32,
            array_int(&center_tile, 1) as i32,
        );
    }
    if let Some(value) = rec.get("patrol") {
        let patrol = plain_dict(&value);
        let a = plain_array(&patrol.get("a").unwrap_or_default());
        return Vector2i::new(
            (array_float(&a, 0) / 16.0).floor() as i32,
            (array_float(&a, 1) / 16.0).floor() as i32,
        );
    }
    Vector2i::new(-1, -1)
}

/// A gate blocks a tile when it is closed and its rect contains the tile
/// centre. Mirrors the runner's predicate exactly.
fn gate_blocks_value(
    gates: &Array<Variant>,
    map_index: i64,
    tile: Vector2i,
    flags: i64,
    vg: bool,
    plate: bool,
) -> bool {
    let center_x = tile.x as f64 * 16.0 + 8.0;
    let center_y = tile.y as f64 * 16.0 + 8.0;
    for gate_value in gates.iter_shared() {
        let gate = plain_dict(&gate_value);
        let mut open = true;
        let requires = gate.get("requires_flag").unwrap_or_default();
        if requires.get_type() == VariantType::DICTIONARY {
            let req = plain_dict(&requires);
            let name = req.get("name").unwrap_or_default();
            if name.get_type() != VariantType::NIL && !name.to_string().is_empty() {
                open = (flags & to_int(&req.get("bit").unwrap_or_default())) != 0;
            } else if map_index == 2 {
                open = plate;
            } else if map_index == 5 {
                open = vg;
            }
        } else if map_index == 2 {
            open = plate;
        } else if map_index == 5 {
            open = vg;
        }
        if open {
            continue;
        }
        let rect = plain_array(&gate.get("rect_px").unwrap_or_default());
        if center_x >= array_float(&rect, 0)
            && center_x < array_float(&rect, 0) + array_float(&rect, 2)
            && center_y >= array_float(&rect, 1)
            && center_y < array_float(&rect, 1) + array_float(&rect, 3)
        {
            return true;
        }
    }
    false
}

#[godot_api]
impl VvWorldRunTests {
    /// Tile coordinate of an entity record.
    #[func]
    fn entity_tile(rec: Dictionary<Variant, Variant>) -> Vector2i {
        entity_tile_value(&rec)
    }

    /// True when the entity tile is reachable (itself or 4-neighbour).
    #[func]
    fn entity_reachable(rec: Dictionary<Variant, Variant>, reach: Dictionary<Variant, Variant>) -> bool {
        let tile = entity_tile_value(&rec);
        if tile.x < 0 {
            return false;
        }
        if reach.contains_key(&tile.to_variant()) {
            return true;
        }
        for offset in OFFSETS {
            if reach.contains_key(&(tile + offset).to_variant()) {
                return true;
            }
        }
        false
    }

    /// First plate tile of a map, or (-1,-1) when it has none.
    #[func]
    fn plate_tile(plates: Array<Variant>) -> Vector2i {
        let first = match plates.get(0) {
            Some(value) => plain_dict(&value),
            None => return Vector2i::new(-1, -1),
        };
        let tile = plain_array(&first.get("tile").unwrap_or_default());
        Vector2i::new(array_int(&tile, 0) as i32, array_int(&tile, 1) as i32)
    }

    /// Gate predicate for one tile (see the runner's `_gate_blocks`).
    #[func]
    fn gate_blocks(
        gates: Array<Variant>,
        map_index: i64,
        tile: Vector2i,
        flags: i64,
        vg: bool,
        plate: bool,
    ) -> bool {
        gate_blocks_value(&gates, map_index, tile, flags, vg, plate)
    }

    /// Breadth-first reachable tiles from the spawn, blocked by solid tiles
    /// and closed gates. `solid` is the flat row-major solid grid computed by
    /// the runner from WorldDefs.is_solid_tile.
    #[func]
    fn reachable_tiles(
        size: Vector2i,
        start: Vector2i,
        solid: Array<Variant>,
        gates: Array<Variant>,
        map_index: i64,
        flags: i64,
        vg: bool,
        plate: bool,
    ) -> Dictionary<Variant, Variant> {
        let width = size.x as i64;
        let height = size.y as i64;
        let mut visited = Dictionary::<Variant, Variant>::new();
        visited.insert(&start.to_variant(), &true.to_variant());
        let mut queue: Vec<Vector2i> = vec![start];
        let mut head = 0_usize;
        while head < queue.len() {
            let current = queue[head];
            head += 1;
            for offset in OFFSETS {
                let next = current + offset;
                if next.x < 0
                    || next.y < 0
                    || next.x as i64 >= width
                    || next.y as i64 >= height
                {
                    continue;
                }
                if visited.contains_key(&next.to_variant()) {
                    continue;
                }
                if solid_at(&solid, width, next.x as i64, next.y as i64) {
                    continue;
                }
                if gate_blocks_value(&gates, map_index, next, flags, vg, plate) {
                    continue;
                }
                visited.insert(&next.to_variant(), &true.to_variant());
                queue.push(next);
            }
        }
        visited
    }
}

use godot::prelude::*;

/// Pure grid searches behind `tests/world/run_movement_zone_check.gd`.
///
/// The runner drives the real world controller and keeps every check; this
/// class only scans the authored map data. The solid flags are computed by the
/// GDScript side (it owns WorldDefs) and passed in as a flat row-major array,
/// so nothing here touches a Node or the live world.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunMovementZoneCheck {
    base: Base<RefCounted>,
}

fn to_int(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    0
}

fn tile_at(tiles: &Array<Variant>, width: i64, x: i64, y: i64) -> i64 {
    tiles
        .get((y * width + x) as usize)
        .map(|value| to_int(&value))
        .unwrap_or(0)
}

fn solid_at(solid: &Array<Variant>, width: i64, x: i64, y: i64) -> bool {
    solid
        .get((y * width + x) as usize)
        .map(|value| value.try_to::<bool>().unwrap_or(false))
        .unwrap_or(false)
}

#[godot_api]
impl VvRunMovementZoneCheck {
    /// First cell with tile id `id` and two open cells to the right.
    #[func]
    fn find_open_cell(
        tiles: Array<Variant>,
        solid: Array<Variant>,
        width: i64,
        height: i64,
        id: i64,
    ) -> Vector2i {
        let mut y = 1;
        while y < height - 1 {
            let mut x = 1;
            while x < width - 3 {
                if tile_at(&tiles, width, x, y) == id
                    && !solid_at(&solid, width, x + 1, y)
                    && !solid_at(&solid, width, x + 2, y)
                {
                    return Vector2i::new(x as i32, y as i32);
                }
                x += 1;
            }
            y += 1;
        }
        Vector2i::new(-1, -1)
    }

    /// First cell of a horizontal run of `length` non-solid cells with id `id`.
    #[func]
    fn find_run(
        tiles: Array<Variant>,
        solid: Array<Variant>,
        width: i64,
        height: i64,
        id: i64,
        length: i64,
    ) -> Vector2i {
        let mut y = 1;
        while y < height - 1 {
            let mut x = 1;
            while x < width - length - 1 {
                let mut ok = true;
                for offset in 0..length {
                    let cell_x = x + offset;
                    if tile_at(&tiles, width, cell_x, y) != id
                        || solid_at(&solid, width, cell_x, y)
                    {
                        ok = false;
                        break;
                    }
                }
                if ok {
                    return Vector2i::new(x as i32, y as i32);
                }
                x += 1;
            }
            y += 1;
        }
        Vector2i::new(-1, -1)
    }

    /// An ice cell with a solid tile to the right and open space below.
    #[func]
    fn find_ice_wall_corner(
        tiles: Array<Variant>,
        solid: Array<Variant>,
        width: i64,
        height: i64,
        ice_id: i64,
    ) -> Vector2i {
        let mut y = 1;
        while y < height - 3 {
            let mut x = 1;
            while x < width - 2 {
                if tile_at(&tiles, width, x, y) != ice_id {
                    x += 1;
                    continue;
                }
                if !solid_at(&solid, width, x + 1, y) {
                    x += 1;
                    continue;
                }
                if solid_at(&solid, width, x, y + 1) || solid_at(&solid, width, x, y + 2) {
                    x += 1;
                    continue;
                }
                return Vector2i::new(x as i32, y as i32);
            }
            y += 1;
        }
        Vector2i::new(-1, -1)
    }
}

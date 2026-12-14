use std::collections::HashSet;

use godot::prelude::*;

/// Pure placement geometry for `tools/bake_hutan_decor.gd`.
///
/// The SceneTree script keeps the region scene, the RNG and the prop
/// instancing; this helper owns the occupancy grid: claims, free-space tests
/// and the solid-tile proximity check.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBakeHutanDecor {
    base: Base<RefCounted>,
    width: i64,
    height: i64,
    tiles: Vec<i64>,
    occupied: HashSet<(i64, i64)>,
}

fn to_int(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    if let Ok(flag) = value.try_to::<bool>() {
        return i64::from(flag);
    }
    if let Ok(text) = value.try_to::<GString>() {
        return text.to_string().trim().parse::<i64>().unwrap_or(0);
    }
    0
}

#[godot_api]
impl VvBakeHutanDecor {
    /// Occupancy grid for one region map: width/height in tiles plus the
    /// legacy tile ids.
    #[func]
    fn create(width: i64, height: i64, tiles: Array<Variant>) -> Gd<Self> {
        let converted = tiles.iter_shared().map(|tile| to_int(&tile)).collect();
        Gd::from_init_fn(|base| Self {
            base,
            width,
            height,
            tiles: converted,
            occupied: HashSet::new(),
        })
    }

    /// Reserve a prop footprint: half width to both sides, half height
    /// upward from the anchor cell.
    #[func]
    fn claim(&mut self, cell: Vector2i, half_w: i64, half_h: i64) {
        for dy in -half_h..=0 {
            for dx in -half_w..=half_w {
                self.occupied
                    .insert((cell.x as i64 + dx, cell.y as i64 + dy));
            }
        }
    }

    /// Whole footprint inside the map and not claimed by another prop.
    #[func]
    fn is_free(&self, cell: Vector2i, half_w: i64, half_h: i64) -> bool {
        if cell.x as i64 - half_w < 0 || cell.x as i64 + half_w >= self.width {
            return false;
        }
        if cell.y as i64 - half_h < 0 || cell.y as i64 >= self.height {
            return false;
        }
        for dy in -half_h..=0 {
            for dx in -half_w..=half_w {
                if self
                    .occupied
                    .contains(&(cell.x as i64 + dx, cell.y as i64 + dy))
                {
                    return false;
                }
            }
        }
        true
    }

    /// True next to the map border or a solid tile (id 1): trees keep to the
    /// forest edges so open routes stay clear.
    #[func]
    fn near_solid(&self, cell: Vector2i, radius: i64) -> bool {
        for dy in -radius..=radius {
            for dx in -radius..=radius {
                let x = cell.x as i64 + dx;
                let y = cell.y as i64 + dy;
                if x < 0 || y < 0 || x >= self.width || y >= self.height {
                    return true;
                }
                let index = (y * self.width + x) as usize;
                if self.tiles.get(index).copied().unwrap_or(0) == 1 {
                    return true;
                }
            }
        }
        false
    }
}

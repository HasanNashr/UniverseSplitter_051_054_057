use std::collections::HashSet;

use godot::prelude::*;

/// Occupancy grid for `tools/bake_kampung_environment.gd`.
///
/// The SceneTree script keeps the region scene, the marker/decor traversal,
/// the RNG and the prop scene building; this helper owns the blocked-cell set
/// and the footprint tests used to place buildings and scatter.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBakeKampungEnvironment {
    base: Base<RefCounted>,
    width: i64,
    height: i64,
    occupied: HashSet<(i64, i64)>,
}

#[godot_api]
impl VvBakeKampungEnvironment {
    #[func]
    fn create(width: i64, height: i64) -> Gd<Self> {
        Gd::from_init_fn(|base| Self {
            base,
            width,
            height,
            occupied: HashSet::new(),
        })
    }

    #[func]
    fn mark(&mut self, cell: Vector2i) {
        self.occupied.insert((cell.x as i64, cell.y as i64));
    }

    #[func]
    fn has(&self, cell: Vector2i) -> bool {
        self.occupied.contains(&(cell.x as i64, cell.y as i64))
    }

    /// Square block around a cell (landmarks, canopy spots, existing decor).
    #[func]
    fn block(&mut self, cell: Vector2i, radius: i64) {
        for dy in -radius..=radius {
            for dx in -radius..=radius {
                self.occupied
                    .insert((cell.x as i64 + dx, cell.y as i64 + dy));
            }
        }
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

    /// Whole footprint inside the map and not blocked.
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
}

use godot::prelude::*;

use crate::core::rpg::result::{array_dict, dict_array, variant_bool, variant_f64, variant_i64};

/// Port of `scripts/render_ab/parity_check.gd`: headless parity verification.
///
/// The scene setup, node lookups and `_expect` bookkeeping stay in the
/// GDScript node; this helper owns the independent reference maths:
/// the legacy 12x12 collision box `[pos+2 .. pos+13.9]` against tiles, gates
/// and flags, plus the 3D anchor projection.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvParityCheck {
    base: Base<RefCounted>,
}

const TILE: f64 = 16.0;
const BOX_MIN: f64 = 2.0;
const BOX_MAX: f64 = 13.9;

#[godot_api]
impl VvParityCheck {
    /// Independent collision reference: solid tiles {1,6}, out-of-bounds
    /// solid, closed gates block. Mirrors `_ref_hits` exactly.
    #[func]
    fn ref_hits(
        p: Vector2,
        w: i64,
        h: i64,
        tiles: Array<Variant>,
        map_idx: i64,
        ents: Dictionary<Variant, Variant>,
        flags: Dictionary<Variant, Variant>,
    ) -> bool {
        let corners = [
            Vector2::new(p.x + BOX_MIN as real, p.y + BOX_MIN as real),
            Vector2::new(p.x + BOX_MAX as real, p.y + BOX_MIN as real),
            Vector2::new(p.x + BOX_MIN as real, p.y + BOX_MAX as real),
            Vector2::new(p.x + BOX_MAX as real, p.y + BOX_MAX as real),
        ];
        for c in corners {
            let x = c.x as f64;
            let y = c.y as f64;
            let tx = (x / TILE).floor() as i64;
            let ty = (y / TILE).floor() as i64;
            if tx < 0 || ty < 0 || tx >= w || ty >= h {
                return true;
            }
            let tile = tiles
                .get((ty * w + tx) as usize)
                .map(|value| variant_i64(&value))
                .unwrap_or(0);
            if tile == 1 || tile == 6 {
                return true;
            }
            let gates = dict_array(&ents, "gates");
            for index in 0..gates.len() {
                let gate = array_dict(&gates, index);
                if gate.get("map").map(|value| variant_i64(&value)).unwrap_or(0) != map_idx {
                    continue;
                }
                if flags
                    .get("FLAG_KEY")
                    .map(|value| variant_bool(&value))
                    .unwrap_or(false)
                {
                    continue;
                }
                let rect = dict_array(&gate, "rect_px");
                let rect_at =
                    |i: usize| rect.get(i).map(|value| variant_f64(&value)).unwrap_or(0.0);
                let (rx, ry, rw, rh) = (rect_at(0), rect_at(1), rect_at(2), rect_at(3));
                if x >= rx && x < rx + rw && y >= ry && y < ry + rh {
                    return true;
                }
            }
        }
        false
    }

    #[func]
    fn anchor3_xz(v: Vector3) -> Vector2 {
        Vector2::new(v.x, v.z)
    }
}

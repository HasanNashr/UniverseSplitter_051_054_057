use godot::prelude::*;

/// Pure tile rules for `tools/bake_kampung_visual_terrain.gd`.
///
/// The SceneTree script keeps the TileMapLayer work and the JSON metadata
/// loads; this helper owns the 8-neighbour blob mask and the deterministic
/// atlas variant choice. The Godot `hash(cell)` stays in GDScript and is
/// passed in, so both paths pick the same variant.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBakeKampungVisualTerrain {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvBakeKampungVisualTerrain {
    /// 8-neighbour blob mask; diagonals only count when both adjacent
    /// cardinals do.
    #[func]
    fn mask(x: i64, y: i64, foreground: Dictionary<Variant, Variant>) -> i64 {
        let has = |dx: i64, dy: i64| {
            foreground.contains_key(Vector2i::new((x + dx) as i32, (y + dy) as i32))
        };
        let n = has(0, -1);
        let e = has(1, 0);
        let s = has(0, 1);
        let w = has(-1, 0);
        let ne = n && e && has(1, -1);
        let se = e && s && has(1, 1);
        let sw = s && w && has(-1, 1);
        let nw = w && n && has(-1, -1);
        let mut mask = 0i64;
        if n {
            mask |= 1;
        }
        if ne {
            mask |= 2;
        }
        if e {
            mask |= 4;
        }
        if se {
            mask |= 8;
        }
        if s {
            mask |= 16;
        }
        if sw {
            mask |= 32;
        }
        if w {
            mask |= 64;
        }
        if nw {
            mask |= 128;
        }
        mask
    }

    /// Deterministic atlas variant for a mask; `hash_abs` is
    /// `absi(hash(cell))` from GDScript. Returns (-1, -1) when the mask has no
    /// entry so the script can keep its own `push_error`.
    #[func]
    fn pick(by_mask: Dictionary<Variant, Variant>, mask: i64, hash_abs: i64) -> Vector2i {
        let Some(value) = by_mask.get(mask) else {
            return Vector2i::new(-1, -1);
        };
        let Ok(variants) = value.try_to::<Array<Variant>>() else {
            return Vector2i::new(-1, -1);
        };
        pick_index(&variants, hash_abs, Vector2i::new(-1, -1))
    }

    /// Deterministic entry of a flat variant list (dirt road tiles).
    #[func]
    fn pick_list(variants: Array<Variant>, hash_abs: i64) -> Vector2i {
        pick_index(&variants, hash_abs, Vector2i::ZERO)
    }
}

fn pick_index(variants: &Array<Variant>, hash_abs: i64, fallback: Vector2i) -> Vector2i {
    if variants.is_empty() {
        return fallback;
    }
    let index = hash_abs.rem_euclid(variants.len() as i64) as usize;
    variants
        .get(index)
        .and_then(|variant| variant.try_to::<Vector2i>().ok())
        .unwrap_or(fallback)
}

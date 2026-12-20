use godot::prelude::*;

/// Pure math rules shared by the educational puzzles.
///
/// Integer rules (component addition and the dot product) drive the three
/// legacy puzzles; the float helpers mirror game_wasm/src/linalg.rs as recorded
/// in data/legacy/v1/formulas.json (math.*). Nothing here touches the scene
/// tree, the clock or IO, so the same code runs in headless tests and in game.
///
/// The two epsilon constants stay in the GDScript file; they are mirrored here
/// as private values because the Rust implementation needs them.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvMathRules {
    base: Base<RefCounted>,
}

/// ||v|| below this is treated as zero (math.normalize).
const NORMALIZE_EPSILON: f64 = 1e-6;
/// a.a below this projects to (0,0) (math.project_onto).
const PROJECT_EPSILON: f64 = 1e-12;

/// Numeric Variant (int or float) as f64; JSON arrays carry ints.
fn number(value: &Variant) -> f64 {
    if let Ok(i) = value.try_to::<i64>() {
        return i as f64;
    }
    if let Ok(f) = value.try_to::<f64>() {
        return f;
    }
    0.0
}

#[godot_api]
impl VvMathRules {
    /// Accept Vector2i, Vector2 or a two-element array (JSON shape).
    #[func]
    pub(crate) fn to_vec2i(value: Variant) -> Vector2i {
        if let Ok(v) = value.try_to::<Vector2i>() {
            return v;
        }
        if let Ok(f) = value.try_to::<Vector2>() {
            return Vector2i::new(f.x as i32, f.y as i32);
        }
        if let Ok(a) = value.try_to::<AnyArray>() {
            if a.len() >= 2 {
                let x = number(&a.get(0).unwrap_or_default());
                let y = number(&a.get(1).unwrap_or_default());
                return Vector2i::new(x as i32, y as i32);
            }
        }
        Vector2i::new(0, 0)
    }

    /// Component-wise addition of any number of integer terms.
    #[func]
    pub(crate) fn add_terms(terms: Array<Variant>) -> Vector2i {
        let mut total = Vector2i::new(0, 0);
        for i in 0..terms.len() {
            if let Some(term) = terms.get(i) {
                let t = Self::to_vec2i(term);
                total.x += t.x;
                total.y += t.y;
            }
        }
        total
    }

    /// Integer dot product: ux*vx + uy*vy (math.dot).
    #[func]
    pub(crate) fn dot_i(a: Vector2i, b: Vector2i) -> i64 {
        (a.x as i64) * (b.x as i64) + (a.y as i64) * (b.y as i64)
    }

    /// u.v for two float vectors (math.dot).
    #[func]
    pub(crate) fn dot(u: Vector2, v: Vector2) -> f64 {
        u.dot(v) as f64
    }

    /// Length of v (math.norm).
    #[func]
    fn norm(v: Vector2) -> f64 {
        Self::dot(v, v).sqrt()
    }

    /// v scaled to unit length; below NORMALIZE_EPSILON the zero vector
    /// (math.normalize).
    #[func]
    pub(crate) fn normalize(v: Vector2) -> Vector2 {
        let length = Self::norm(v);
        if length < NORMALIZE_EPSILON {
            return Vector2::ZERO;
        }
        Vector2::new(v.x / length as f32, v.y / length as f32)
    }

    /// Projection of u onto a; below PROJECT_EPSILON the zero vector
    /// (math.project_onto).
    #[func]
    pub(crate) fn project_onto(u: Vector2, a: Vector2) -> Vector2 {
        let aa = Self::dot(a, a);
        if aa < PROJECT_EPSILON {
            return Vector2::ZERO;
        }
        let t = Self::dot(u, a) / aa;
        Vector2::new(a.x * t as f32, a.y * t as f32)
    }

    /// The component of v perpendicular to the wall normal n
    /// (math.slide_along_wall).
    #[func]
    fn slide_along_wall(v: Vector2, n: Vector2) -> Vector2 {
        let p = Self::project_onto(v, n);
        Vector2::new(v.x - p.x, v.y - p.y)
    }

    /// Trainer vision rule: inside the cone when the normalized dot product is
    /// at least cos(fov/2) (formulas.json trainer.fov_cos).
    #[func]
    fn in_cone(direction_to_target: Vector2, facing: Vector2, fov_degrees: f64) -> bool {
        let a = Self::normalize(direction_to_target);
        let b = Self::normalize(facing);
        let half_angle = (fov_degrees * std::f64::consts::PI / 180.0) * 0.5;
        a.dot(b) as f64 >= half_angle.cos()
    }
}

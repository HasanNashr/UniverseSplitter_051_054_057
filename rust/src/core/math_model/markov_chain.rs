use godot::prelude::*;

/// Bab 5 - Rantai Markov: one-step matrix-vector multiply and the stationary
/// distribution.
///
/// A transition matrix P is stored row-major and column-stochastic:
/// P[i][j] = probability of moving from state j to state i, so every column
/// sums to one and x(n+1) = P x(n) keeps the probabilities summing to one.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvMarkovChain {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvMarkovChain {
    /// x(n+1) = P x(n) for a two-state column vector.
    #[func]
    fn advance(matrix: Array<Variant>, x: Vector2) -> Vector2 {
        let mut x_vec = Array::<Variant>::new();
        x_vec.push(x.x);
        x_vec.push(x.y);
        let next = Self::advance_state(matrix, x_vec);
        Vector2::new(
            next.get(0)
                .and_then(|v| v.try_to::<f64>().ok())
                .unwrap_or(0.0) as f32,
            next.get(1)
                .and_then(|v| v.try_to::<f64>().ok())
                .unwrap_or(0.0) as f32,
        )
    }

    /// Generic matrix-vector product, y[i] = sum_j P[i][j] * x[j].
    #[func]
    fn advance_state(matrix: Array<Variant>, x: Array<Variant>) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        for row in matrix.iter_shared() {
            let mut total = 0.0f64;
            if let Some(row_arr) = row.try_to::<Array<Variant>>().ok() {
                for j in 0..row_arr.len() {
                    if j >= x.len() {
                        break;
                    }
                    let a = row_arr
                        .get(j)
                        .and_then(|v| v.try_to::<f64>().ok())
                        .unwrap_or(0.0);
                    let b = x.get(j)
                        .and_then(|v| v.try_to::<f64>().ok())
                        .unwrap_or(0.0);
                    total += a * b;
                }
            }
            out.push(total);
        }
        out
    }

    /// Stationary distribution solved by power iteration (x(k+1) = P x(k)
    /// until the largest component change is below the tolerance). Returns a
    /// plain Array of probabilities summing to one; falls back to uniform for
    /// a non-stochastic matrix so callers never divide by zero.
    #[func]
    pub(crate) fn stationary(
        matrix: Array<Variant>,
        tolerance: f64,
        max_iterations: i64,
    ) -> Array<Variant> {
        let size = matrix.len();
        if size == 0 {
            return Array::<Variant>::new();
        }
        if !Self::columns_sum_to_one(matrix.clone(), 1e-6) {
            let mut uniform = Array::<Variant>::new();
            for _ in 0..size {
                uniform.push(1.0 / size as f64);
            }
            return uniform;
        }
        let mut x = Array::<Variant>::new();
        for _ in 0..size {
            x.push(1.0 / size as f64);
        }
        for _iteration in 0..max_iterations {
            let mut next = Self::advance_state(matrix.clone(), x.clone());
            next = Self::normalized(next);
            let mut delta = 0.0f64;
            for i in 0..size {
                let n = next
                    .get(i)
                    .and_then(|v| v.try_to::<f64>().ok())
                    .unwrap_or(0.0);
                let o = x.get(i)
                    .and_then(|v| v.try_to::<f64>().ok())
                    .unwrap_or(0.0);
                delta = delta.max((n - o).abs());
            }
            x = next;
            if delta <= tolerance {
                break;
            }
        }
        x
    }

    #[func]
    fn as_vec2(values: Array<Variant>) -> Vector2 {
        if values.len() < 2 {
            return Vector2::ZERO;
        }
        Vector2::new(
            values
                .get(0)
                .and_then(|v| v.try_to::<f64>().ok())
                .unwrap_or(0.0) as f32,
            values
                .get(1)
                .and_then(|v| v.try_to::<f64>().ok())
                .unwrap_or(0.0) as f32,
        )
    }

    /// True when every column sums to 1 within tolerance (a valid Markov matrix).
    #[func]
    fn columns_sum_to_one(matrix: Array<Variant>, tolerance: f64) -> bool {
        if matrix.is_empty() {
            return false;
        }
        let size = matrix.len();
        for row in matrix.iter_shared() {
            match row.try_to::<Array<Variant>>().ok() {
                Some(row_arr) if row_arr.len() == size => {}
                _ => return false,
            }
        }
        for j in 0..size {
            let mut total = 0.0f64;
            for i in 0..size {
                total += matrix
                    .get(i)
                    .and_then(|row| row.try_to::<Array<Variant>>().ok())
                    .and_then(|row| row.get(j))
                    .and_then(|v| v.try_to::<f64>().ok())
                    .unwrap_or(0.0);
            }
            if (total - 1.0).abs() > tolerance {
                return false;
            }
        }
        true
    }

    /// Inverse-CDF sampling: roll in [0, 1) picks the first state whose
    /// cumulative probability passes it. The final state absorbs rounding so a
    /// roll of 0.999 still returns a valid action.
    #[func]
    pub(crate) fn sample(probabilities: Array<Variant>, roll: f64) -> i64 {
        let mut total = 0.0f64;
        let clamped = roll.clamp(0.0, 0.999999);
        for i in 0..probabilities.len() {
            total += probabilities
                .get(i)
                .and_then(|v| v.try_to::<f64>().ok())
                .unwrap_or(0.0);
            if clamped < total {
                return i as i64;
            }
        }
        (probabilities.len() as i64 - 1).max(0)
    }

    /// Total-variation distance between two distributions (used by the tests
    /// to compare P*pi with pi).
    #[func]
    fn distance(a: Array<Variant>, b: Array<Variant>) -> f64 {
        let mut total = 0.0f64;
        for i in 0..a.len().min(b.len()) {
            let av = a.get(i)
                .and_then(|v| v.try_to::<f64>().ok())
                .unwrap_or(0.0);
            let bv = b.get(i)
                .and_then(|v| v.try_to::<f64>().ok())
                .unwrap_or(0.0);
            total += (av - bv).abs();
        }
        total
    }

    fn normalized(values: Array<Variant>) -> Array<Variant> {
        let mut total = 0.0f64;
        for value in values.iter_shared() {
            total += value.try_to::<f64>().ok().unwrap_or(0.0);
        }
        if total <= 0.0 {
            return values;
        }
        let mut out = Array::<Variant>::new();
        for value in values.iter_shared() {
            out.push(value.try_to::<f64>().ok().unwrap_or(0.0) / total);
        }
        out
    }
}